import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:task_sender/core/error/api_result.dart';
import 'package:task_sender/core/platform/native_bridge.dart';
import 'package:task_sender/features/sending/data/sending_repository_impl.dart';
import 'package:task_sender/features/sending/domain/entities/send_mode.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/tasks/domain/entities/task_entities.dart';

class _MockBridge extends Mock implements NativeBridge {}

typedef _Share = ({
  List<NativeShareFile> files,
  String caption,
  bool forceShareSheet,
});

void main() {
  late _MockBridge bridge;
  late List<_Share> shares;
  late List<NativeShareMode> modes;

  const scratchTask = FolderItem(
    id: 'pdf-id',
    name: 'Task 1.pdf',
    attachments: [FolderItem(id: 'mp4-id', name: 'Task 1.mp4')],
  );

  setUp(() {
    bridge = _MockBridge();
    shares = [];
    modes = [];
    when(
      () => bridge.shareFiles(
        treeUri: any(named: 'treeUri'),
        files: any(named: 'files'),
        caption: any(named: 'caption'),
        packageName: 'com.whatsapp',
        jid: '201012345678@s.whatsapp.net',
        forceShareSheet: any(named: 'forceShareSheet'),
      ),
    ).thenAnswer((inv) async {
      shares.add((
        files: inv.namedArguments[#files] as List<NativeShareFile>,
        caption: inv.namedArguments[#caption] as String,
        forceShareSheet: inv.namedArguments[#forceShareSheet] as bool,
      ));
      return modes.isEmpty ? NativeShareMode.direct : modes.removeAt(0);
    });
  });

  Future<ApiResult<SendMode>> send(
    FolderItem session, {
    bool forceShareSheet = false,
  }) => SendingRepositoryImpl(bridge).sendPdf(
    root: const TasksFolder(uri: 'file:///tasks', name: 'Tasks'),
    task: TaskFile(
      course: const FolderItem(id: 'c', name: 'Scratch'),
      level: const FolderItem(id: 'l', name: 'L1 - Basic'),
      session: session,
    ),
    caption: 'Task 1',
    recipientNumber: '201012345678',
    app: WhatsAppApp.whatsapp,
    forceShareSheet: forceShareSheet,
  );

  test(
    'shares the PDF and its video one file at a time, PDF first',
    () async {
      // WhatsApp's direct-to-chat share drops the files of a multi-file
      // share and keeps only the text.
      await send(scratchTask);

      expect(shares.map((s) => s.files.length), [1, 1]);
      expect(
        shares.map(
          (s) => (s.files.single.documentId, s.files.single.mime),
        ),
        [('pdf-id', 'application/pdf'), ('mp4-id', 'video/mp4')],
      );
    },
  );

  test('puts the caption on the PDF share only', () async {
    await send(scratchTask);

    expect(shares.map((s) => s.caption), ['Task 1', '']);
  });

  test('shares only the PDF when there is no video', () async {
    await send(const FolderItem(id: 'pdf-id', name: 'Session 1 - Task.pdf'));

    expect(shares.single.files.single.mime, 'application/pdf');
  });

  test('uses the share sheet for the video when the PDF needed it', () async {
    modes = [NativeShareMode.shareSheet];

    final result = await send(scratchTask);

    expect(shares.map((s) => s.forceShareSheet), [false, true]);
    expect(result, isA<Success<SendMode>>());
    expect((result as Success<SendMode>).data, SendMode.shareSheet);
  });
}
