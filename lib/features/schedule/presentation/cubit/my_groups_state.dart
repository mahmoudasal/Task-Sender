import '../../domain/usecases/schedule_usecases.dart';

sealed class MyGroupsState {
  const MyGroupsState();
}

class MyGroupsInitial extends MyGroupsState {
  const MyGroupsInitial();
}

class MyGroupsLoading extends MyGroupsState {
  const MyGroupsLoading();
}

/// Where the schedule on screen came from.
class ScheduleSyncInfo {
  /// True when the schedule comes from a Google Sheets link.
  final bool linked;

  /// Last successful download (online schedules only).
  final DateTime? updatedAt;

  /// Set when today's refresh failed and an older copy is shown.
  final String? warning;

  const ScheduleSyncInfo({required this.linked, this.updatedAt, this.warning});

  static const notLinked = ScheduleSyncInfo(linked: false);
}

class MyGroupsLoaded extends MyGroupsState {
  final MyGroups data;
  final ScheduleSyncInfo sync;
  const MyGroupsLoaded(this.data, {this.sync = ScheduleSyncInfo.notLinked});
}

class MyGroupsError extends MyGroupsState {
  final String message;
  const MyGroupsError(this.message);
}
