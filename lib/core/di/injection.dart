import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/history/data/history_local_data_source.dart';
import '../../features/history/data/history_repository_impl.dart';
import '../../features/history/domain/repositories/history_repository.dart';
import '../../features/history/domain/usecases/history_usecases.dart';
import '../../features/history/presentation/cubit/history_cubit.dart';
import '../../features/schedule/data/parser/schedule_parser.dart';
import '../../features/schedule/data/schedule_local_data_source.dart';
import '../../features/schedule/data/schedule_remote_data_source.dart';
import '../../features/schedule/data/schedule_repository_impl.dart';
import '../../features/schedule/domain/repositories/schedule_repository.dart';
import '../../features/schedule/domain/usecases/online_schedule_usecases.dart';
import '../../features/schedule/domain/usecases/schedule_usecases.dart';
import '../../features/schedule/presentation/cubit/my_groups_cubit.dart';
import '../../features/sending/data/sending_repository_impl.dart';
import '../../features/sending/domain/repositories/sending_repository.dart';
import '../../features/sending/domain/usecases/sending_usecases.dart';
import '../../features/sending/presentation/cubit/send_cubit.dart';
import '../../features/settings/data/settings_local_data_source.dart';
import '../../features/settings/data/settings_repository_impl.dart';
import '../../features/settings/domain/repositories/settings_repository.dart';
import '../../features/settings/domain/usecases/settings_usecases.dart';
import '../../features/settings/presentation/cubit/settings_cubit.dart';
import '../../features/tasks/data/tasks_download_data_source.dart';
import '../../features/tasks/data/tasks_repository_impl.dart';
import '../../features/tasks/domain/repositories/tasks_repository.dart';
import '../../features/tasks/domain/usecases/drive_tasks_usecases.dart';
import '../../features/tasks/domain/usecases/tasks_usecases.dart';
import '../../features/tasks/presentation/cubit/task_picker_cubit.dart';
import '../../features/tasks/presentation/cubit/tasks_download_cubit.dart';
import '../db/app_database.dart';
import '../platform/native_bridge.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open();

  // Core / data sources
  getIt
    ..registerSingleton<NativeBridge>(const NativeBridge())
    ..registerSingleton(SettingsLocalDataSource(prefs))
    ..registerSingleton(ScheduleLocalDataSource())
    ..registerSingleton(ScheduleRemoteDataSource())
    ..registerSingleton(HistoryLocalDataSource(db))
    // Repositories
    ..registerSingleton<SettingsRepository>(SettingsRepositoryImpl(getIt()))
    ..registerLazySingleton<ScheduleRepository>(
      () => ScheduleRepositoryImpl(getIt(), getIt(), const ScheduleParser()),
    )
    ..registerLazySingleton<HistoryRepository>(
      () => HistoryRepositoryImpl(getIt()),
    )
    ..registerLazySingleton<TasksRepository>(
      () => TasksRepositoryImpl(getIt(), TasksDownloadDataSource()),
    )
    ..registerLazySingleton<SendingRepository>(
      () => SendingRepositoryImpl(getIt()),
    )
    // Use cases
    ..registerFactory(() => GetSettings(getIt()))
    ..registerFactory(() => UpdateSettings(getIt()))
    ..registerFactory(() => SaveRecipientNumber(getIt()))
    ..registerFactory(() => ImportSchedule(getIt(), getIt()))
    ..registerFactory(() => LinkOnlineSchedule(getIt(), getIt()))
    ..registerFactory(() => UnlinkOnlineSchedule(getIt()))
    ..registerFactory(() => RefreshOnlineSchedule(getIt(), getIt()))
    ..registerFactory(() => GetInstructors(getIt()))
    ..registerFactory(() => GetMyGroups(getIt(), getIt(), getIt()))
    ..registerFactory(() => PickTasksFolder(getIt(), getIt()))
    ..registerFactory(() => GetCourseChoices(getIt(), getIt()))
    ..registerFactory(() => GetLevels(getIt(), getIt()))
    ..registerFactory(() => GetSessions(getIt(), getIt()))
    ..registerFactory(() => RescanTasks(getIt()))
    ..registerFactory(() => DownloadTasksFromDrive(getIt(), getIt()))
    ..registerFactory(() => UpdateTasksFromDrive(getIt(), getIt()))
    ..registerFactory(() => GetInstalledWhatsAppApps(getIt()))
    ..registerFactory(() => BuildCaption(getIt()))
    ..registerFactory(() => GetSendTarget(getIt()))
    ..registerFactory(() => SendTask(getIt(), getIt(), getIt()))
    ..registerFactory(() => RecordSentTask(getIt()))
    ..registerFactory(() => GetHistory(getIt()))
    ..registerFactory(() => DeleteHistoryEntry(getIt()))
    ..registerFactory(() => RestoreHistoryEntry(getIt()))
    ..registerFactory(() => ExportHistoryCsv(getIt()))
    ..registerFactory(() => GetSentFilesForGroup(getIt()))
    // Cubits
    ..registerLazySingleton(
      () => SettingsCubit(
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
      ),
    )
    ..registerFactory(() => MyGroupsCubit(getIt(), getIt(), getIt()))
    ..registerFactory(
      () => TaskPickerCubit(getIt(), getIt(), getIt(), getIt(), getIt()),
    )
    ..registerFactory(() => SendCubit(getIt(), getIt(), getIt(), getIt()))
    ..registerFactory(() => TasksDownloadCubit(getIt(), getIt()))
    ..registerFactory(() => HistoryCubit(getIt(), getIt(), getIt(), getIt()));
}
