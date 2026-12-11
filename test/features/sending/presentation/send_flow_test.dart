import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:task_sender/core/error/api_result.dart';
import 'package:task_sender/core/error/failure.dart';
import 'package:task_sender/core/utils/clock_time.dart';
import 'package:task_sender/core/utils/schedule_day.dart';
import 'package:task_sender/features/history/domain/entities/history_entry.dart';
import 'package:task_sender/features/schedule/domain/entities/group.dart';
import 'package:task_sender/features/sending/domain/entities/send_mode.dart';
import 'package:task_sender/features/sending/domain/usecases/sending_usecases.dart';
import 'package:task_sender/features/sending/presentation/cubit/send_cubit.dart';
import 'package:task_sender/features/sending/presentation/pages/send_page.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/tasks/domain/entities/task_entities.dart';

class _MockBuildCaption extends Mock implements BuildCaption {}

class _MockGetSendTarget extends Mock implements GetSendTarget {}

class _MockSendTask extends Mock implements SendTask {}

class _MockRecordSentTask extends Mock implements RecordSentTask {}

const _group = Group(
  day: ScheduleDay.friday,
  time: ClockTime(10, 0),
  course: 'Python',
  rawCell: 'Python L1',
);
const _task = TaskFile(
  course: FolderItem(id: 'c', name: 'Python'),
  level: FolderItem(id: 'l', name: 'L1'),
  session: FolderItem(id: 's', name: 'Session 3.pdf'),
);

void main() {
  late _MockBuildCaption buildCaption;
  late _MockGetSendTarget getTarget;
  late _MockSendTask sendTask;
  late _MockRecordSentTask recordSent;

  setUpAll(() {
    registerFallbackValue(_group);
    registerFallbackValue(_task);
  });

  setUp(() {
    buildCaption = _MockBuildCaption();
    getTarget = _MockGetSendTarget();
    sendTask = _MockSendTask();
    recordSent = _MockRecordSentTask();
    when(() => buildCaption(any(), any())).thenReturn('Task: Session 3');
    when(() => getTarget()).thenReturn(
      const Success(SendTarget('201012345678', WhatsAppApp.whatsapp)),
    );
    when(
      () => sendTask(
        any(),
        any(),
        forceShareSheet: any(named: 'forceShareSheet'),
      ),
    ).thenAnswer((_) async => const Success(SendMode.directChat));
    when(() => recordSent(any(), any(), any())).thenAnswer(
      (_) async => Success(
        HistoryEntry(
          id: 1,
          groupKey: _group.key,
          course: 'Python',
          level: 'L1',
          sessionFile: 'Session 3.pdf',
          relativePath: _task.relativePath,
          caption: 'x',
          sentAt: DateTime(2026),
        ),
      ),
    );
  });

  /// Pumps the send view inside a route so we can observe the pop result.
  Future<List<bool?>> pumpSendView(WidgetTester tester) async {
    final popped = <bool?>[];
    final cubit = SendCubit(buildCaption, getTarget, sendTask, recordSent)
      ..start(_group, _task);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  popped.add(
                    await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => BlocProvider.value(
                          value: cubit,
                          child: const SendView(),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return popped;
  }

  testWidgets('shows file, recipient and pre-filled caption', (tester) async {
    await pumpSendView(tester);
    expect(find.text('Session 3.pdf'), findsOneWidget);
    expect(find.text('To +201012345678 · WhatsApp'), findsOneWidget);
    expect(find.text('Task: Session 3'), findsOneWidget);
  });

  testWidgets('send → Yes saves history with edited caption and closes', (
    tester,
  ) async {
    final popped = await pumpSendView(tester);

    await tester.enterText(find.byType(TextField), 'Edited caption');
    await tester.tap(find.text('Send via WhatsApp'));
    await tester.pumpAndSettle();

    expect(find.text('Did you send it?'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();

    verify(() => sendTask(_task, 'Edited caption', forceShareSheet: false))
        .called(1);
    verify(() => recordSent(_group, _task, 'Edited caption')).called(1);
    expect(popped, [true]);
  });

  testWidgets('send → No does not save and stays on screen', (tester) async {
    final popped = await pumpSendView(tester);

    await tester.tap(find.text('Send via WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();

    verifyNever(() => recordSent(any(), any(), any()));
    expect(popped, isEmpty);
    expect(find.text('Send via WhatsApp'), findsOneWidget);
  });

  testWidgets('shows the error when WhatsApp is not installed', (tester) async {
    when(
      () => sendTask(
        any(),
        any(),
        forceShareSheet: any(named: 'forceShareSheet'),
      ),
    ).thenAnswer(
      (_) async =>
          const Err(AppNotInstalledFailure('WhatsApp is not installed.')),
    );
    await pumpSendView(tester);

    await tester.tap(find.text('Send via WhatsApp'));
    await tester.pumpAndSettle();

    expect(find.text('WhatsApp is not installed.'), findsOneWidget);
    expect(find.text('Did you send it?'), findsNothing);
  });

  testWidgets('history save failure offers Retry without re-sending', (
    tester,
  ) async {
    var attempts = 0;
    when(() => recordSent(any(), any(), any())).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) {
        return const Err(StorageFailure('Could not save to history.'));
      }
      return Success(
        HistoryEntry(
          id: 1,
          groupKey: _group.key,
          course: 'Python',
          level: 'L1',
          sessionFile: 'Session 3.pdf',
          relativePath: _task.relativePath,
          caption: 'x',
          sentAt: DateTime(2026),
        ),
      );
    });
    final popped = await pumpSendView(tester);

    await tester.tap(find.text('Send via WhatsApp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save to history. Please try again.'),
      findsOneWidget,
    );
    expect(popped, isEmpty);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(
      () => sendTask(
        any(),
        any(),
        forceShareSheet: any(named: 'forceShareSheet'),
      ),
    ).called(1);
    expect(attempts, 2);
    expect(popped, [true]);
  });

  testWidgets('lists the task video that is sent with the PDF', (tester) async {
    const withVideo = TaskFile(
      course: FolderItem(id: 'c', name: 'Scratch'),
      level: FolderItem(id: 'l', name: 'L1 - Basic'),
      session: FolderItem(
        id: 's',
        name: 'Task 1.pdf',
        attachments: [FolderItem(id: 'v', name: 'Task 1.mp4')],
      ),
    );
    final cubit = SendCubit(buildCaption, getTarget, sendTask, recordSent)
      ..start(_group, withVideo);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(value: cubit, child: const SendView()),
      ),
    );
    expect(find.text('Task 1.pdf'), findsOneWidget);
    expect(find.text('Task 1.mp4'), findsOneWidget);
    expect(find.text('WhatsApp opens again for it after the PDF'), findsOneWidget);
  });

  testWidgets('copies the edited caption to the clipboard when sending', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pumpSendView(tester);

    await tester.enterText(find.byType(TextField), 'Python · Task 3');
    await tester.tap(find.text('Send via WhatsApp'));
    await tester.pumpAndSettle();

    expect(copied, 'Python · Task 3');
    verify(() => sendTask(_task, 'Python · Task 3', forceShareSheet: false))
        .called(1);
  });

  testWidgets('missing number shows setup error', (tester) async {
    when(() => getTarget()).thenReturn(
      const Err(ValidationFailure('Set a valid WhatsApp number in Settings.')),
    );
    await pumpSendView(tester);
    expect(
      find.text('Set a valid WhatsApp number in Settings.'),
      findsOneWidget,
    );
  });
}
