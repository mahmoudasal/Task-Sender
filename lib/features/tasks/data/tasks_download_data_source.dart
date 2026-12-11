import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/network/http_downloader.dart';
import '../domain/entities/tasks_progress.dart';
import 'drive_folder_listing.dart';

/// Thrown when the downloaded content has no "Course / Level / file.pdf"
/// structure.
class TasksContentException implements Exception {
  final String message;
  const TasksContentException(this.message);
}

/// Gets the tasks from Google Drive — either a shared folder or a .zip —
/// into private app storage. The previous copy is replaced only once the
/// new one is complete.
class TasksDownloadDataSource {
  static const _maxZipBytes = 1024 * 1024 * 1024;
  static const _maxFileBytes = 500 * 1024 * 1024;
  static const _parallelDownloads = 4;
  static const _dirName = 'tasks';

  final HttpDownloader _downloader;
  final Future<Directory> Function() _baseDir;
  final String Function(String folderId) _listingUrl;
  final String Function(String fileId) _fileUrl;

  TasksDownloadDataSource({
    HttpDownloader? downloader,
    Future<Directory> Function()? baseDir,
    String Function(String folderId)? listingUrl,
    String Function(String fileId)? fileUrl,
  }) : _downloader = downloader ?? HttpDownloader(),
       _baseDir = baseDir ?? getApplicationSupportDirectory,
       _listingUrl =
           listingUrl ??
           ((id) => 'https://drive.google.com/embeddedfolderview?id=$id'),
       _fileUrl =
           fileUrl ??
           ((id) =>
               'https://drive.usercontent.google.com/download?id=$id'
               '&export=download&confirm=t');

  /// Downloads every PDF of a shared folder laid out as
  /// Root / Course / Level / *.pdf.
  ///
  /// Throws [DownloadException], [TasksContentException] or
  /// [FileSystemException].
  Future<({String path, String name})> downloadFolder(
    String folderId, {
    TasksProgressCallback? onProgress,
  }) {
    return _install((staging) async {
      var foldersRead = 0;
      Future<DriveFolderPage> read(String id) async {
        final page = DriveFolderPage.parse(
          await _downloader.fetchText(_listingUrl(id)),
        );
        onProgress?.call(FolderScanning(++foldersRead));
        return page;
      }

      final root = await read(folderId);
      final files = <({String id, List<String> path, bool isPdf})>[];
      for (final course in root.entries.where((e) => e.isFolder)) {
        final levels = await read(course.id);
        for (final level in levels.entries.where((e) => e.isFolder)) {
          final sessions = await read(level.id);
          // PDFs, plus task videos that sit next to them ("Task 1.mp4").
          for (final f in sessions.entries.where((e) => e.isPdf || e.isVideo)) {
            files.add((
              id: f.id,
              path: [course.name, level.name, f.name].map(_safeName).toList(),
              isPdf: f.isPdf,
            ));
          }
        }
      }
      if (!files.any((f) => f.isPdf)) {
        throw const TasksContentException(
          'The Drive folder has no Course / Level / Session.pdf files.',
        );
      }

      var done = 0;
      onProgress?.call(FolderDownloadProgress(0, files.length));
      var next = 0;
      Future<void> worker() async {
        while (next < files.length) {
          final file = files[next++];
          final target = File(p.joinAll([staging.path, ...file.path]));
          await target.parent.create(recursive: true);
          await _downloader.downloadToFile(
            _fileUrl(file.id),
            target,
            maxBytes: _maxFileBytes,
            looksValid: file.isPdf ? startsWithPdfMagic : _looksLikeVideo,
          );
          onProgress?.call(FolderDownloadProgress(++done, files.length));
        }
      }

      await Future.wait([
        for (var i = 0; i < _parallelDownloads; i++) worker(),
      ]);
      return (relativeRoot: '.', name: _safeName(root.title ?? 'Tasks'));
    });
  }

  /// Downloads a .zip of the tasks folder and unpacks it.
  ///
  /// Throws [DownloadException], [TasksContentException] or
  /// [FileSystemException].
  Future<({String path, String name})> downloadZip(
    String url, {
    TasksProgressCallback? onProgress,
  }) {
    return _install((staging) async {
      final zip = File(p.join(staging.parent.path, 'tasks_download.zip'));
      try {
        await _downloader.downloadToFile(
          url,
          zip,
          maxBytes: _maxZipBytes,
          looksValid: startsWithZipMagic,
          onProgress: (received, total) =>
              onProgress?.call(ZipDownloadProgress(received, total)),
        );
        onProgress?.call(const ZipExtracting());
        await _unzip(zip.path, staging.path);
      } finally {
        if (await zip.exists()) await zip.delete();
      }
      final root = await _findRoot(staging);
      final relativeRoot = p.relative(root.path, from: staging.path);
      return (
        relativeRoot: relativeRoot,
        name: relativeRoot == '.' ? 'Tasks' : p.basename(root.path),
      );
    });
  }

  /// CPU-heavy: unzips off the UI isolate. Static so the isolate closure
  /// captures only the two paths. archive_io rejects entries that would
  /// escape the output folder ("zip slip").
  static Future<void> _unzip(String zipPath, String outPath) =>
      Isolate.run(() => extractFileToDisk(zipPath, outPath));

  /// Fills a fresh staging folder, then swaps it in as the tasks folder.
  Future<({String path, String name})> _install(
    Future<({String relativeRoot, String name})> Function(Directory staging)
    fill,
  ) async {
    final base = await _baseDir();
    final staging = Directory(p.join(base.path, 'tasks_staging'));
    final target = Directory(p.join(base.path, _dirName));
    try {
      if (await staging.exists()) await staging.delete(recursive: true);
      await staging.create(recursive: true);

      final result = await fill(staging);

      if (await target.exists()) await target.delete(recursive: true);
      await staging.rename(target.path);
      final rootPath = result.relativeRoot == '.'
          ? target.path
          : p.join(target.path, result.relativeRoot);
      return (path: rootPath, name: result.name);
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }

  /// Rejects an HTML page served instead of a video (not shared, quota).
  static bool _looksLikeVideo(List<int> head) =>
      head.isNotEmpty && head.first != 0x3C; // '<'

  /// File-system-safe single path segment.
  static String _safeName(String name) {
    final cleaned = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
        // No leading/trailing dots or spaces: rules out "." / ".." and
        // names Windows/FAT storage cannot hold.
        .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
    return cleaned.isEmpty ? '_' : cleaned;
  }

  /// The zip may contain the course folders directly or one wrapping
  /// folder ("Discovery Tasks/…"). Returns the folder that holds courses.
  static Future<Directory> _findRoot(Directory extracted) async {
    var dir = extracted;
    // Descend through wrapping folders until one holds Course/Level/*.pdf.
    for (var depth = 0; depth < 4; depth++) {
      if (await _isTasksRoot(dir)) return dir;
      final dirs = (await _visible(dir)).whereType<Directory>().toList();
      if (dirs.length != 1) break;
      dir = dirs.single;
    }
    throw const TasksContentException(
      'The .zip does not contain Course / Level / Session.pdf folders. '
      'Build it with tool/build_tasks_folder.py --zip.',
    );
  }

  /// True when some child folder (course) has a child folder (level) that
  /// directly contains a PDF.
  static Future<bool> _isTasksRoot(Directory dir) async {
    for (final course in (await _visible(dir)).whereType<Directory>()) {
      for (final level in (await _visible(course)).whereType<Directory>()) {
        final hasPdf = (await _visible(level))
            .any((e) => e is File && e.path.toLowerCase().endsWith('.pdf'));
        if (hasPdf) return true;
      }
    }
    return false;
  }

  static Future<List<FileSystemEntity>> _visible(Directory dir) async {
    return [
      await for (final e in dir.list())
        if (!p.basename(e.path).startsWith('.') &&
            p.basename(e.path) != '__MACOSX')
          e,
    ];
  }
}
