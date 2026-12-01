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

class MyGroupsLoaded extends MyGroupsState {
  final MyGroups data;
  const MyGroupsLoaded(this.data);
}

class MyGroupsError extends MyGroupsState {
  final String message;
  const MyGroupsError(this.message);
}
