import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../history/domain/entities/history_entry.dart';
import '../../../history/domain/repositories/history_repository.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../../../settings/domain/validators/recipient_number.dart';
import '../../../tasks/domain/entities/task_entities.dart';
import '../caption_templater.dart';
import '../entities/send_mode.dart';
import '../repositories/sending_repository.dart';

class GetInstalledWhatsAppApps {
  final SendingRepository _repository;
  const GetInstalledWhatsAppApps(this._repository);

  Future<ApiResult<List<WhatsAppApp>>> call() => _repository.installedApps();
}

/// Renders the caption template from Settings for a group + task.
class BuildCaption {
  final SettingsRepository _settings;
  final DateTime Function() _now;
  const BuildCaption(this._settings, {this._now = DateTime.now});

  String call(Group group, TaskFile task) => CaptionTemplater.render(
    _settings.current.captionTemplate,
    CaptionValues.from(group, task, _now()),
  );
}

/// Recipient + app that will be used for sending.
class SendTarget {
  final String recipientNumber;
  final WhatsAppApp app;
  const SendTarget(this.recipientNumber, this.app);
}

class GetSendTarget {
  final SettingsRepository _settings;
  const GetSendTarget(this._settings);

  ApiResult<SendTarget> call() {
    final s = _settings.current;
    final number = s.recipientNumber;
    if (number == null || validateRecipientNumber(number) != null) {
      return const Err(
        ValidationFailure('Set a valid WhatsApp number in Settings.'),
      );
    }
    final app = s.whatsAppApp;
    if (app == null) {
      return const Err(ValidationFailure('Choose a WhatsApp app in Settings.'));
    }
    return Success(SendTarget(number, app));
  }
}

class SendTask {
  final SendingRepository _repository;
  final SettingsRepository _settings;
  final GetSendTarget _target;

  const SendTask(this._repository, this._settings, this._target);

  Future<ApiResult<SendMode>> call(
    TaskFile task,
    String caption, {
    bool forceShareSheet = false,
  }) async {
    final root = _settings.current.tasksFolder;
    if (root == null) {
      return const Err(
        FolderPermissionFailure('Pick your tasks folder in Settings first.'),
      );
    }
    return switch (_target()) {
      Err(:final failure) => Err(failure),
      Success(:final data) => _repository.sendPdf(
        root: root,
        task: task,
        caption: caption,
        recipientNumber: data.recipientNumber,
        app: data.app,
        forceShareSheet: forceShareSheet,
      ),
    };
  }
}

/// Saves a send the user confirmed ("Did you send it?" → Yes).
class RecordSentTask {
  final HistoryRepository _history;
  final DateTime Function() _now;
  const RecordSentTask(this._history, {this._now = DateTime.now});

  Future<ApiResult<HistoryEntry>> call(
    Group group,
    TaskFile task,
    String caption,
  ) {
    return _history.add(
      HistoryEntry(
        groupKey: group.key,
        course: group.course,
        level: task.level.name,
        sessionFile: task.fileName,
        relativePath: task.relativePath,
        caption: caption,
        sentAt: _now(),
      ),
    );
  }
}
