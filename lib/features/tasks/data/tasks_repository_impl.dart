import 'package:flutter/services.dart';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/utils/natural_sort.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../domain/entities/task_entities.dart';
import '../domain/repositories/tasks_repository.dart';

/// Lazily lists the tasks tree through the Storage Access Framework and
/// caches each directory listing until [clearCache] (Rescan).
class TasksRepositoryImpl implements TasksRepository {
  final NativeBridge _bridge;
  final Map<String, List<NativeDocument>> _cache = {};

  TasksRepositoryImpl(this._bridge);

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
      final items =
          docs
              .where(
                (d) => directories
                    ? d.isDirectory
                    : !d.isDirectory && d.name.toLowerCase().endsWith('.pdf'),
              )
              .where((d) => d.name.isNotEmpty && !d.name.startsWith('.'))
              .map((d) => FolderItem(id: d.id, name: d.name))
              .toList()
            ..sort((a, b) => naturalCompare(a.name, b.name));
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
