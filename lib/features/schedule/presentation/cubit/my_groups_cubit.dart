import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/presentation/failure_message.dart';
import '../../domain/usecases/schedule_usecases.dart';
import 'my_groups_state.dart';

class MyGroupsCubit extends Cubit<MyGroupsState> {
  final GetMyGroups _getMyGroups;

  MyGroupsCubit(this._getMyGroups) : super(const MyGroupsInitial());

  /// [silent] keeps the current list on screen while refreshing.
  Future<void> load({bool silent = false}) async {
    if (!silent || state is! MyGroupsLoaded) emit(const MyGroupsLoading());
    final result = await _getMyGroups();
    if (isClosed) return;
    result.fold(
      (failure) => emit(MyGroupsError(failureMessage(failure))),
      (data) => emit(MyGroupsLoaded(data)),
    );
  }
}
