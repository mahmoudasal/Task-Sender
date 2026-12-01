import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:task_sender/core/error/api_result.dart';
import 'package:task_sender/core/error/failure.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/settings/domain/repositories/settings_repository.dart';
import 'package:task_sender/features/tasks/domain/drive_link.dart';
import 'package:task_sender/features/tasks/domain/repositories/tasks_repository.dart';
import 'package:task_sender/features/tasks/domain/usecases/drive_tasks_usecases.dart';

class _MockTasksRepository extends Mock implements TasksRepository {}

class _FakeSettings implements SettingsRepository {
  @override
  AppSettings current;
  _FakeSettings(this.current);

  @override
  Future<ApiResult<AppSettings>> save(AppSettings settings) async {
    current = settings;
    return Success(settings);
  }
}

const _folderLink =
    'https://drive.google.com/drive/folders/10w1LhhdliNXI91gTLOET9oN4o3X2Y24X?usp=sharing';
const _zipLink =
    'https://drive.google.com/file/d/1AbCdEfGhIjKlMnOpQrStUvWxYz/view?usp=sharing';
const _folder = TasksFolder(
  uri: 'file:///data/user/0/app/files/tasks',
  name: 'Discovery Tasks',
);

void main() {
  late _MockTasksRepository tasks;
  final now = DateTime(2026, 12, 1, 9);

  setUpAll(() => registerFallbackValue(const DriveFolderLink('x')));

  setUp(() {
    tasks = _MockTasksRepository();
    when(() => tasks.downloadTasks(any(), onProgress: any(named: 'onProgress')))
        .thenAnswer((_) async => const Success(_folder));
  });

  DriveLink capturedLink() =>
      verify(
            () => tasks.downloadTasks(
              captureAny(),
              onProgress: any(named: 'onProgress'),
            ),
          ).captured.single
          as DriveLink;

  test('a folder link downloads the folder and saves link and time', () async {
    final settings = _FakeSettings(const AppSettings());
    final result = await DownloadTasksFromDrive(
      tasks,
      settings,
      now: () => now,
    )(_folderLink);

    expect(result.dataOrNull, _folder);
    expect(
      capturedLink(),
      isA<DriveFolderLink>().having(
        (l) => l.folderId,
        'folderId',
        '10w1LhhdliNXI91gTLOET9oN4o3X2Y24X',
      ),
    );
    expect(settings.current.tasksFolder?.uri, _folder.uri);
    expect(settings.current.tasksDriveLink, _folderLink);
    expect(settings.current.tasksUpdatedAt, now);
  });

  test('a .zip file link is passed on as a file link', () async {
    final settings = _FakeSettings(const AppSettings());
    await DownloadTasksFromDrive(tasks, settings)(_zipLink);
    expect(capturedLink(), isA<DriveFileLink>());
  });

  test('a non-Drive link is rejected without downloading', () async {
    final settings = _FakeSettings(const AppSettings());
    final result = await DownloadTasksFromDrive(tasks, settings)(
      'https://example.com/tasks',
    );
    expect(result, isA<Err<TasksFolder>>());
    verifyNever(
      () => tasks.downloadTasks(any(), onProgress: any(named: 'onProgress')),
    );
  });

  test('a failed download leaves the current folder unchanged', () async {
    when(() => tasks.downloadTasks(any(), onProgress: any(named: 'onProgress')))
        .thenAnswer((_) async => const Err(NetworkFailure('offline')));
    const phoneFolder = TasksFolder(uri: 'content://x', name: 'Phone');
    final settings = _FakeSettings(const AppSettings(tasksFolder: phoneFolder));

    await DownloadTasksFromDrive(tasks, settings)(_folderLink);

    expect(settings.current.tasksFolder?.uri, 'content://x');
    expect(settings.current.tasksDriveLink, isNull);
  });

  test('update downloads again from the saved link', () async {
    final settings = _FakeSettings(
      const AppSettings(tasksDriveLink: _folderLink),
    );
    final download = DownloadTasksFromDrive(tasks, settings, now: () => now);

    await UpdateTasksFromDrive(download, settings)();

    expect(capturedLink(), isA<DriveFolderLink>());
    expect(settings.current.tasksUpdatedAt, now);
  });

  test('update without a saved link fails clearly', () async {
    final settings = _FakeSettings(const AppSettings());
    final download = DownloadTasksFromDrive(tasks, settings);
    final result = await UpdateTasksFromDrive(download, settings)();
    expect(result, isA<Err<TasksFolder>>());
  });

  test('picking a phone folder drops the Drive link', () {
    const s = AppSettings(tasksFolder: _folder, tasksDriveLink: _folderLink);
    final picked = s.withPickedTasksFolder(
      const TasksFolder(uri: 'content://tree', name: 'Phone'),
    );
    expect(picked.tasksDriveLink, isNull);
    expect(picked.tasksFolder?.isDownloaded, isFalse);
  });
}
