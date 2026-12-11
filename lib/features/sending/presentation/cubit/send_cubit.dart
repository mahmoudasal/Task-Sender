import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../../tasks/domain/entities/task_entities.dart';
import '../../domain/entities/send_mode.dart';
import '../../domain/usecases/sending_usecases.dart';
import 'send_state.dart';

class SendCubit extends Cubit<SendState> {
  final BuildCaption _buildCaption;
  final GetSendTarget _getTarget;
  final SendTask _sendTask;
  final RecordSentTask _recordSent;

  late Group _group;
  late TaskFile _task;

  SendCubit(
    this._buildCaption,
    this._getTarget,
    this._sendTask,
    this._recordSent,
  ) : super(const SendLoading());

  void start(Group group, TaskFile task) {
    _group = group;
    _task = task;
    switch (_getTarget()) {
      case Err(:final failure):
        emit(SendSetupError(failureMessage(failure)));
      case Success(:final data):
        emit(
          SendReady(
            SendInfo(
              fileName: task.fileName,
              attachmentNames: [
                for (final a in task.session.attachments) a.name,
              ],
              recipientNumber: data.recipientNumber,
              appLabel: data.app.label,
              initialCaption: _buildCaption(group, task),
            ),
          ),
        );
    }
  }

  Future<void> send(String caption, {bool forceShareSheet = false}) async {
    final info = _info;
    if (info == null || state is SendInProgress) return;
    emit(SendInProgress(info));
    final result = await _sendTask(
      _task,
      caption,
      forceShareSheet: forceShareSheet,
    );
    if (isClosed) return;
    switch (result) {
      case Success(:final data):
        emit(
          SendAwaitingConfirmation(
            info,
            caption,
            data,
            fellBack: !forceShareSheet && data == SendMode.shareSheet,
          ),
        );
      case Err(:final failure):
        emit(
          SendFailed(
            info,
            failureMessage(failure),
            needsFolder: failure is FolderPermissionFailure,
          ),
        );
    }
  }

  /// Answer to "Did you send it?".
  Future<void> confirm({required bool sent}) async {
    final current = state;
    if (current is! SendAwaitingConfirmation) return;
    if (!sent) {
      emit(SendReady(current.info));
      return;
    }
    await _save(current.info, current.caption);
  }

  /// Retries saving a confirmed send to history.
  Future<void> retrySave() async {
    if (state case SendSaveFailed(:final info, :final caption)) {
      await _save(info, caption);
    }
  }

  Future<void> _save(SendInfo info, String caption) async {
    final result = await _recordSent(_group, _task, caption);
    if (isClosed) return;
    result.fold(
      (failure) => emit(SendSaveFailed(info, caption, failureMessage(failure))),
      (_) => emit(const SendSaved()),
    );
  }

  SendInfo? get _info => switch (state) {
    SendReady(:final info) ||
    SendInProgress(:final info) ||
    SendAwaitingConfirmation(:final info) ||
    SendFailed(:final info) ||
    SendSaveFailed(:final info) => info,
    SendLoading() || SendSetupError() || SendSaved() => null,
  };
}
