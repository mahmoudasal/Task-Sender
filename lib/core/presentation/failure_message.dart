import '../error/failure.dart';

/// Maps a failure to text shown to the user.
String failureMessage(Failure failure) => switch (failure) {
  ValidationFailure(:final message) ||
  ParseFailure(:final message) ||
  FolderPermissionFailure(:final message) ||
  FileNotFoundFailure(:final message) ||
  AppNotInstalledFailure(:final message) ||
  NetworkFailure(:final message) => message,
  StorageFailure(:final message) => '$message Please try again.',
  UnexpectedFailure() => 'Something went wrong. Please try again.',
};
