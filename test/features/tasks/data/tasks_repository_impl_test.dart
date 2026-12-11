import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:task_sender/core/platform/native_bridge.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/tasks/data/tasks_download_data_source.dart';
import 'package:task_sender/features/tasks/data/tasks_repository_impl.dart';
import 'package:task_sender/features/tasks/domain/entities/task_entities.dart';

class _MockBridge extends Mock implements NativeBridge {}

const _root = TasksFolder(uri: 'file:///tasks', name: 'Tasks');
const _level = FolderItem(id: 'level', name: 'L1 - Basic');

NativeDocument _file(String name) =>
    NativeDocument(id: 'id:$name', name: name, isDirectory: false);

void main() {
  late _MockBridge bridge;
  late TasksRepositoryImpl repo;

  setUp(() {
    bridge = _MockBridge();
    repo = TasksRepositoryImpl(bridge, TasksDownloadDataSource());
  });

  void folderContains(List<NativeDocument> docs) {
    when(() => bridge.listChildren(_root.uri, documentId: 'level'))
        .thenAnswer((_) async => docs);
  }

  test('a same-named video is attached to its PDF, not listed alone', () async {
    folderContains([
      _file('Task 1.pdf'),
      _file('Task 1.mp4'),
      _file('Summary S3.pdf'),
    ]);

    final sessions = (await repo.listSessions(_root, _level)).dataOrNull!;

    expect(sessions.map((s) => s.name), ['Summary S3.pdf', 'Task 1.pdf']);
    final task = sessions.last;
    expect(task.attachments.map((a) => a.name), ['Task 1.mp4']);
    expect(task.hasVideo, isTrue);
    expect(sessions.first.attachments, isEmpty);
  });

  test('matching ignores letter case ("task 2.mp4" + "Task 2.pdf")', () async {
    folderContains([_file('Task 2.pdf'), _file('task 2.mp4')]);
    final sessions = (await repo.listSessions(_root, _level)).dataOrNull!;
    expect(sessions.single.attachments.single.name, 'task 2.mp4');
  });

  test('a video without a matching PDF is ignored', () async {
    folderContains([_file('Task 1.pdf'), _file('Intro.mp4')]);
    final sessions = (await repo.listSessions(_root, _level)).dataOrNull!;
    expect(sessions.single.attachments, isEmpty);
  });

  test('the task sends the PDF first, then its video', () async {
    folderContains([_file('Task 1.mp4'), _file('Task 1.pdf')]);
    final session = (await repo.listSessions(_root, _level)).dataOrNull!.single;
    final task = TaskFile(
      course: const FolderItem(id: 'c', name: 'Scratch'),
      level: _level,
      session: session,
    );
    expect(task.filesToSend.map((f) => f.name), ['Task 1.pdf', 'Task 1.mp4']);
    expect(task.relativePath, 'Scratch/L1 - Basic/Task 1.pdf');
  });
}
