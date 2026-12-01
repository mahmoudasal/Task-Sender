/// Typed failures produced by the data layer and passed up through the
/// domain layer inside an `ApiResult`.
sealed class Failure {
  final String message;
  const Failure(this.message);

  @override
  String toString() => '$runtimeType($message)';
}

/// Reading or writing local storage (database, files, preferences) failed.
class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

/// The schedule sheet could not be read or contains no usable data.
class ParseFailure extends Failure {
  const ParseFailure(super.message);
}

/// Access to the tasks root folder was revoked or never granted.
class FolderPermissionFailure extends Failure {
  const FolderPermissionFailure(super.message);
}

/// A file or folder that used to exist is missing or was moved.
class FileNotFoundFailure extends Failure {
  const FileNotFoundFailure(super.message);
}

/// The selected WhatsApp app is not installed on the device.
class AppNotInstalledFailure extends Failure {
  const AppNotInstalledFailure(super.message);
}

/// Required configuration is missing or invalid (e.g. no recipient number).
class ValidationFailure extends Failure {
  const ValidationFailure(super.message);
}

/// No connection, timeout, or the server could not be reached.
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Anything not covered above.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}
