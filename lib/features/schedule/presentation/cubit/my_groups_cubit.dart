import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../../settings/domain/usecases/settings_usecases.dart';
import '../../domain/usecases/online_schedule_usecases.dart';
import '../../domain/usecases/schedule_usecases.dart';
import 'my_groups_state.dart';

class MyGroupsCubit extends Cubit<MyGroupsState> {
  final GetMyGroups _getMyGroups;
  final RefreshOnlineSchedule _refreshSchedule;
  final GetSettings _getSettings;

  MyGroupsCubit(this._getMyGroups, this._refreshSchedule, this._getSettings)
    : super(const MyGroupsInitial());

  /// Refreshes the online schedule if it was not downloaded today (or
  /// always with [forceRefresh]), then loads the groups. A failed refresh
  /// never blocks: the last saved copy is shown with a warning.
  ///
  /// [silent] keeps the current list on screen while refreshing.
  Future<void> load({bool silent = false, bool forceRefresh = false}) async {
    if (!silent || state is! MyGroupsLoaded) emit(const MyGroupsLoading());

    final refresh = await _refreshSchedule(force: forceRefresh);
    final result = await _getMyGroups();
    if (isClosed) return;

    final settings = _getSettings();
    final sync = ScheduleSyncInfo(
      linked: settings.scheduleUrl != null,
      updatedAt: settings.scheduleUpdatedAt,
      warning: switch (refresh) {
        Err(:final failure) => failureMessage(failure),
        Success() => null,
      },
    );
    result.fold(
      (failure) => emit(MyGroupsError(failureMessage(failure))),
      (data) => emit(MyGroupsLoaded(data, sync: sync)),
    );
  }
}
