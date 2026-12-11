import 'package:flutter/services.dart';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../../../core/platform/native_bridge.dart';
import '../../../core/utils/file_names.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../tasks/domain/entities/task_entities.dart';
import '../domain/entities/send_mode.dart';
import '../domain/repositories/sending_repository.dart';

class SendingRepositoryImpl implements SendingRepository {
  final NativeBridge _bridge;
  const SendingRepositoryImpl(this._bridge);

  @override
  Future<ApiResult<List<WhatsAppApp>>> installedApps() async {
    try {
      final installed = await _bridge.installedPackages(
        WhatsAppApp.values.map((a) => a.packageName).toList(),
      );
      return Success(
        WhatsAppApp.values
            .where((a) => installed.contains(a.packageName))
            .toList(),
      );
    } on PlatformException {
      return const Err(UnexpectedFailure('Could not check installed apps.'));
    }
  }

  @override
  Future<ApiResult<SendMode>> sendPdf({
    required TasksFolder root,
    required TaskFile task,
    required String caption,
    required String recipientNumber,
    required WhatsAppApp app,
    bool forceShareSheet = false,
  }) async {
    try {
      // WhatsApp's direct-to-chat share drops every file of a multi-file
      // (SEND_MULTIPLE) intent and keeps only the text, so each file is
      // shared on its own: the PDF with the caption first, then its video.
      // Each share completes when the user comes back to the app.
      NativeShareMode? firstMode;
      for (final f in task.filesToSend) {
        final mode = await _bridge.shareFiles(
          treeUri: root.uri,
          files: [
            NativeShareFile(
              documentId: f.id,
              fileName: f.name,
              mime: mimeTypeForFileName(f.name),
            ),
          ],
          caption: firstMode == null ? caption : '',
          packageName: app.packageName,
          jid: '$recipientNumber@s.whatsapp.net',
          // Once the chat had to be picked by hand, keep doing so.
          forceShareSheet:
              forceShareSheet || firstMode == NativeShareMode.shareSheet,
        );
        firstMode ??= mode;
      }
      return Success(
        firstMode == NativeShareMode.shareSheet
            ? SendMode.shareSheet
            : SendMode.directChat,
      );
    } on PlatformException catch (e) {
      return Err(switch (e.code) {
        NativeErrorCodes.notInstalled => AppNotInstalledFailure(
          '${app.label} is not installed.',
        ),
        NativeErrorCodes.notFound => FileNotFoundFailure(
          '"${task.fileName}" was moved or deleted. Rescan the folder.',
        ),
        NativeErrorCodes.permissionLost => const FolderPermissionFailure(
          'Access to the tasks folder was lost. Pick the folder again.',
        ),
        _ => UnexpectedFailure(e.message ?? 'Could not open WhatsApp.'),
      });
    }
  }
}
