import '../../../../core/error/api_result.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../tasks/domain/entities/task_entities.dart';
import '../entities/send_mode.dart';

abstract interface class SendingRepository {
  Future<ApiResult<List<WhatsAppApp>>> installedApps();

  /// Opens WhatsApp with the PDF and caption. Completes when the user
  /// returns to the app.
  Future<ApiResult<SendMode>> sendPdf({
    required TasksFolder root,
    required TaskFile task,
    required String caption,
    required String recipientNumber,
    required WhatsAppApp app,
    bool forceShareSheet = false,
  });
}
