import 'dart:io';

import 'package:flutter/services.dart';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../../../core/network/http_downloader.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/utils/file_names.dart';
import '../../../core/utils/natural_sort.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../domain/drive_link.dart';
import '../domain/entities/task_entities.dart';
import '../domain/entities/tasks_progress.dart';
import '../domain/repositories/tasks_repository.dart';
import 'tasks_download_data_source.dart';

/// Lazily lists the tasks tree through the Storage Access Framework and
/// caches each directory listing until [clearCache] (Rescan).
class TasksRepositoryImpl implements TasksRepository {
  final NativeBridge _bridge;
  final TasksDownloadDataSource _download;
  final Map<String, List<NativeDocument>> _cache = {};

  TasksRepositoryImpl(this._bridge, this._download);

  @override
  Future<ApiResult<TasksFolder>> downloadTasks(
    DriveLink link, {
    TasksProgressCallback? onProgress,
  }) async {
    final isFolder = link is DriveFolderLink;
    try {
      final root = switch (link) {
        DriveFolderLink(:final folderId) => await _download.downloadFolder(
          folderId,
          onProgress: onProgress,
        ),
        DriveFileLink(:final downloadUrl) => await _download.downloadZip(
          downloadUrl,
          onProgress: onProgress,
        ),
        NotDriveLink() => throw const TasksContentException(
          'Paste a Google Drive folder or file link.',
        ),
      };
      clearCache();
      return Success(
        TasksFolder(uri: Uri.file(root.path).toString(), name: root.name),
      );
    } on DownloadException catch (e) {
      return Err(switch (e.error) {
        DownloadError.offline => const NetworkFailure(
          'Could not download the tasks. Check the internet connection.',
        ),
        DownloadError.notShared || DownloadError.notFound => ValidationFailure(
          isFolder
              ? 'The Drive folder was not found or is not public. In Drive: '
                    'Share → General access → "Anyone with the link".'
              : 'The Drive file was not found or is not public. In Drive: '
                    'Share → General access → "Anyone with the link".',
        ),
        DownloadError.invalidContent => ParseFailure(
          isFolder
              ? 'A file in the Drive folder could not be downloaded as a PDF.'
              : 'The Drive link is not a .zip file.',
        ),
      });
    } on TasksContentException catch (e) {
      return Err(ParseFailure(e.message));
    } on FileSystemException {
      return const Err(
        StorageFailure('Not enough space to save the tasks on this phone.'),
      );
    } catch (e) {
      return const Err(ParseFailure('The tasks could not be downloaded.'));
    }
  }

  @override
  Future<ApiResult<TasksFolder?>> pickRootFolder() async {
    try {
      final picked = await _bridge.pickTree();
      if (picked == null) return const Success(null);
      clearCache();
      return Success(TasksFolder(uri: picked.uri, name: picked.name));
    } on PlatformException catch (e) {
      return Err(_map(e));
    }
  }

  @override
  Future<ApiResult<List<FolderItem>>> listCourses(TasksFolder root) =>
      _list(root, null, directories: true);

  @override
  Future<ApiResult<List<FolderItem>>> listLevels(
    TasksFolder root,
    FolderItem course,
  ) => _list(root, course.id, directories: true);

  @override
  Future<ApiResult<List<FolderItem>>> listSessions(
    TasksFolder root,
    FolderItem level,
  ) => _list(root, level.id, directories: false);

  @override
  void clearCache() => _cache.clear();

  Future<ApiResult<List<FolderItem>>> _list(
    TasksFolder root,
    String? documentId, {
    required bool directories,
  }) async {
    try {
      final cacheKey = '${root.uri}::${documentId ?? ''}';
      final docs = _cache[cacheKey] ??= await _bridge.listChildren(
        root.uri,
        documentId: documentId,
      );
      final visible = docs.where(
        (d) => d.name.isNotEmpty && !d.name.startsWith('.'),
      );
      final List<FolderItem> items;
      if (directories) {
        items = [
          for (final d in visible)
            if (d.isDirectory) FolderItem(id: d.id, name: d.name),
        ];
      } else {
        // A video with the same name as a PDF ("Task 1.mp4" next to
        // "Task 1.pdf") is sent together with it.
        final videosByStem = <String, List<FolderItem>>{};
        for (final d in visible) {
          if (!d.isDirectory && isVideoFileName(d.name)) {
            videosByStem
                .putIfAbsent(fileStem(d.name).toLowerCase(), () => [])
                .add(FolderItem(id: d.id, name: d.name));
          }
        }
        items = [
          for (final d in visible)
            if (!d.isDirectory && isPdfFileName(d.name))
              FolderItem(
                id: d.id,
                name: d.name,
                attachments:
                    videosByStem[fileStem(d.name).toLowerCase()] ?? const [],
              ),
        ];
      }
      items.sort((a, b) => naturalCompare(a.name, b.name));
      return Success(items);
    } on PlatformException catch (e) {
      return Err(_map(e));
    } catch (e) {
      return const Err(StorageFailure('Could not read the tasks folder.'));
    }
  }

  Failure _map(PlatformException e) => switch (e.code) {
    NativeErrorCodes.permissionLost => const FolderPermissionFailure(
      'Access to the tasks folder was lost. Pick the folder again.',
    ),
    NativeErrorCodes.notFound => const FileNotFoundFailure(
      'The folder was moved or deleted. Rescan or pick it again.',
    ),
    _ => UnexpectedFailure(e.message ?? 'Folder access failed.'),
  };
}
