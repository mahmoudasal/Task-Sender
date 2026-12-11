import '../../domain/entities/send_mode.dart';

/// What the preview screen shows.
class SendInfo {
  final String fileName;

  /// Files sent along with the PDF, e.g. "Task 1.mp4".
  final List<String> attachmentNames;
  final String recipientNumber;
  final String appLabel;
  final String initialCaption;

  const SendInfo({
    required this.fileName,
    this.attachmentNames = const [],
    required this.recipientNumber,
    required this.appLabel,
    required this.initialCaption,
  });
}

sealed class SendState {
  const SendState();
}

class SendLoading extends SendState {
  const SendLoading();
}

/// Number or app not configured; cannot send.
class SendSetupError extends SendState {
  final String message;
  const SendSetupError(this.message);
}

class SendReady extends SendState {
  final SendInfo info;
  const SendReady(this.info);
}

class SendInProgress extends SendState {
  final SendInfo info;
  const SendInProgress(this.info);
}

/// Back from WhatsApp: ask "Did you send it?".
class SendAwaitingConfirmation extends SendState {
  final SendInfo info;
  final String caption;
  final SendMode mode;

  /// True when a direct-chat send fell back to WhatsApp's chat picker.
  final bool fellBack;
  const SendAwaitingConfirmation(
    this.info,
    this.caption,
    this.mode, {
    this.fellBack = false,
  });
}

class SendFailed extends SendState {
  final SendInfo info;
  final String message;
  final bool needsFolder;
  const SendFailed(this.info, this.message, {this.needsFolder = false});
}

/// The user confirmed the send but saving to history failed. Retrying
/// saves again without re-sending the PDF.
class SendSaveFailed extends SendState {
  final SendInfo info;
  final String caption;
  final String message;
  const SendSaveFailed(this.info, this.caption, this.message);
}

/// Saved to history; the screen closes.
class SendSaved extends SendState {
  const SendSaved();
}
