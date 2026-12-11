import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:task_sender/core/network/http_downloader.dart';
import 'package:task_sender/features/tasks/data/tasks_download_data_source.dart';
import 'package:task_sender/features/tasks/domain/entities/tasks_progress.dart';

List<int> _zip(Map<String, String> files) {
  final archive = Archive();
  for (final MapEntry(key: name, value: content) in files.entries) {
    archive.addFile(ArchiveFile(name, content.length, content.codeUnits));
  }
  return ZipEncoder().encode(archive)!;
}

/// Serves zips on loopback; a fresh temp dir stands in for app storage.
void main() {
  late HttpServer server;
  late String base;
  late Directory appDir;
  late TasksDownloadDataSource source;
  final served = <String, List<int>>{};

  setUp(() async {
    appDir = await Directory.systemTemp.createTemp('tasks_test');
    source = TasksDownloadDataSource(baseDir: () async => appDir);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://${server.address.host}:${server.port}';
    server.listen((req) async {
      final body = served[req.uri.path];
      if (body == null) {
        req.response.statusCode = HttpStatus.notFound;
      } else {
        req.response.headers.contentType = ContentType.binary;
        req.response.add(body);
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await appDir.delete(recursive: true);
  });

  test('unpacks a zip with a wrapping "Discovery Tasks" folder', () async {
    served['/tasks.zip'] = _zip({
      'Discovery Tasks/Python/L1 - Basic/Session 1 - Task.pdf': '%PDF',
      'Discovery Tasks/MAP.csv': 'new_path,original_path',
    });
    final root = await source.downloadZip('$base/tasks.zip');
    expect(root.name, 'Discovery Tasks');
    expect(
      File(p.join(root.path, 'Python', 'L1 - Basic', 'Session 1 - Task.pdf'))
          .existsSync(),
      isTrue,
    );
  });

  test('accepts course folders at the zip root', () async {
    served['/flat.zip'] = _zip({
      'Web/L1 - HTML/Session 1 - Summary.pdf': '%PDF',
    });
    final root = await source.downloadZip('$base/flat.zip');
    expect(Directory(p.join(root.path, 'Web')).existsSync(), isTrue);
  });

  test('reports progress while downloading', () async {
    served['/tasks.zip'] = _zip({'C++/L1/Task 1.pdf': '%PDF'});
    final progress = <int>[];
    await source.downloadZip(
      '$base/tasks.zip',
      onProgress: (p) => progress.add(p.hashCode),
    );
    expect(progress, isNotEmpty);
  });

  test('rejects a zip without course folders', () {
    served['/bad.zip'] = _zip({'readme.txt': 'hello'});
    expect(
      source.downloadZip('$base/bad.zip'),
      throwsA(isA<TasksContentException>()),
    );
  });

  test('does not write entries that escape the folder (zip slip)', () async {
    served['/evil.zip'] = _zip({
      'Python/L1/Task 1.pdf': '%PDF',
      '../../escaped.pdf': 'evil',
    });
    await source.downloadZip('$base/evil.zip');
    expect(
      File(p.join(appDir.parent.path, 'escaped.pdf')).existsSync(),
      isFalse,
    );
    expect(File(p.join(appDir.path, 'escaped.pdf')).existsSync(), isFalse);
  });

  test('keeps the previous copy when a new download fails', () async {
    served['/tasks.zip'] = _zip({'Python/L1/Task 1.pdf': '%PDF'});
    final first = await source.downloadZip('$base/tasks.zip');

    await expectLater(
      source.downloadZip('$base/missing.zip'),
      throwsA(
        isA<DownloadException>().having(
          (e) => e.error,
          'error',
          DownloadError.notFound,
        ),
      ),
    );
    expect(
      File(p.join(first.path, 'Python', 'L1', 'Task 1.pdf')).existsSync(),
      isTrue,
    );
  });

  test('rejects a body that is not a zip', () {
    served['/page'] = 'not a zip at all'.codeUnits;
    expect(
      source.downloadZip('$base/page'),
      throwsA(
        isA<DownloadException>().having(
          (e) => e.error,
          'error',
          DownloadError.invalidContent,
        ),
      ),
    );
  });

  group('shared Drive folder', () {
    String listing(
      String title,
      List<(String id, String name, bool folder)> items,
    ) {
      final entries = [
        for (final (id, name, folder) in items)
          '<div class="flip-entry" id="entry-$id" tabindex="0" role="link">'
              '<div class="flip-entry-info"><a href="https://drive.google.com/'
              '${folder ? 'drive/folders/$id' : 'file/d/$id/view?usp=drive_web'}"'
              ' target="_blank"><div class="flip-entry-visual"></div>'
              '<div class="flip-entry-title">$name</div></a></div></div>',
      ].join();
      return '<html><head><title>$title</title></head><body>$entries</body></html>';
    }

    late TasksDownloadDataSource folderSource;

    setUp(() {
      folderSource = TasksDownloadDataSource(
        baseDir: () async => appDir,
        listingUrl: (id) => '$base/list/$id',
        fileUrl: (id) => '$base/file/$id',
      );
    });

    void serveHtml(String path, String html) => served[path] = html.codeUnits;

    test('downloads Course / Level / PDFs keeping names', () async {
      serveHtml(
        '/list/root',
        listing('Discovery Tasks', [
          ('py', 'Python', true),
          ('map', 'MAP.csv', false),
        ]),
      );
      serveHtml('/list/py', listing('Python', [('l1', 'L1 - Basic', true)]));
      serveHtml(
        '/list/l1',
        listing('L1 - Basic', [
          ('f1', 'Session 1 - Task.pdf', false),
          ('f2', 'Session 1 - Summary.pdf', false),
          ('x', 'notes.txt', false),
        ]),
      );
      served['/file/f1'] = '%PDF-1.7 task'.codeUnits;
      served['/file/f2'] = '%PDF-1.7 summary'.codeUnits;

      final progress = <TasksProgress>[];
      final root = await folderSource.downloadFolder(
        'root',
        onProgress: progress.add,
      );

      expect(root.name, 'Discovery Tasks');
      final level = p.join(root.path, 'Python', 'L1 - Basic');
      expect(
        File(p.join(level, 'Session 1 - Task.pdf')).readAsStringSync(),
        '%PDF-1.7 task',
      );
      expect(
        File(p.join(level, 'Session 1 - Summary.pdf')).existsSync(),
        isTrue,
      );
      expect(File(p.join(level, 'notes.txt')).existsSync(), isFalse);
      expect(
        progress.whereType<FolderDownloadProgress>().last,
        isA<FolderDownloadProgress>()
            .having((e) => e.filesDone, 'done', 2)
            .having((e) => e.filesTotal, 'total', 2),
      );
    });

    test('a private or missing folder is reported as not found', () {
      expect(
        folderSource.downloadFolder('nope'),
        throwsA(
          isA<DownloadException>().having(
            (e) => e.error,
            'error',
            DownloadError.notFound,
          ),
        ),
      );
    });

    test('downloads a task video next to its PDF', () async {
      serveHtml(
        '/list/sr',
        listing('Discovery Tasks', [('sc', 'Scratch', true)]),
      );
      serveHtml('/list/sc', listing('Scratch', [('sl1', 'L1 - Basic', true)]));
      serveHtml(
        '/list/sl1',
        listing('L1 - Basic', [
          ('t1', 'Task 1.pdf', false),
          ('v1', 'Task 1.mp4', false),
        ]),
      );
      served['/file/t1'] = '%PDF-1.7'.codeUnits;
      // MP4 files start with a size + "ftyp" box.
      served['/file/v1'] = [0, 0, 0, 24, ...'ftypmp42'.codeUnits];

      final root = await folderSource.downloadFolder('sr');
      final level = p.join(root.path, 'Scratch', 'L1 - Basic');
      expect(File(p.join(level, 'Task 1.pdf')).existsSync(), isTrue);
      expect(File(p.join(level, 'Task 1.mp4')).lengthSync(), 12);
    });

    test('an HTML page instead of a video fails the download', () {
      serveHtml('/list/vr', listing('R', [('vc', 'Scratch', true)]));
      serveHtml('/list/vc', listing('Scratch', [('vl', 'L1', true)]));
      serveHtml(
        '/list/vl',
        listing('L1', [
          ('vp', 'Task 1.pdf', false),
          ('vv', 'Task 1.mp4', false),
        ]),
      );
      served['/file/vp'] = '%PDF'.codeUnits;
      served['/file/vv'] = '<html>quota exceeded</html>'.codeUnits;
      expect(
        folderSource.downloadFolder('vr'),
        throwsA(isA<DownloadException>()),
      );
    });

    test('a folder without Course / Level / PDFs is rejected', () {
      serveHtml('/list/empty', listing('Empty', [('a', 'readme.txt', false)]));
      expect(
        folderSource.downloadFolder('empty'),
        throwsA(isA<TasksContentException>()),
      );
    });

    test('a file that is not a PDF fails and keeps the old copy', () async {
      served['/tasks.zip'] = _zip({'Python/L1/Task 1.pdf': '%PDF'});
      final first = await source.downloadZip('$base/tasks.zip');

      serveHtml('/list/r', listing('R', [('c', 'C++', true)]));
      serveHtml('/list/c', listing('C++', [('l', 'L1', true)]));
      serveHtml('/list/l', listing('L1', [('bad', 'Task 1.pdf', false)]));
      served['/file/bad'] = '<html>login</html>'.codeUnits;

      await expectLater(
        folderSource.downloadFolder('r'),
        throwsA(isA<DownloadException>()),
      );
      expect(
        File(p.join(first.path, 'Python', 'L1', 'Task 1.pdf')).existsSync(),
        isTrue,
      );
    });

    test('names cannot escape the tasks folder', () async {
      serveHtml('/list/r2', listing('R', [('c2', '..', true)]));
      serveHtml('/list/c2', listing('..', [('l2', '../..', true)]));
      serveHtml('/list/l2', listing('x', [('f', '../evil.pdf', false)]));
      served['/file/f'] = '%PDF'.codeUnits;
      final root = await folderSource.downloadFolder('r2');
      expect(
        Directory(root.path)
            .listSync(recursive: true)
            .every((e) => p.isWithin(root.path, e.path)),
        isTrue,
      );
      expect(File(p.join(appDir.path, 'evil.pdf')).existsSync(), isFalse);
    });
  });
}
