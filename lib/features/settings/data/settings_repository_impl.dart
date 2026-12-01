import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../domain/entities/app_settings.dart';
import '../domain/repositories/settings_repository.dart';
import 'settings_local_data_source.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final SettingsLocalDataSource _local;
  AppSettings _current;

  SettingsRepositoryImpl(this._local) : _current = _local.read();

  @override
  AppSettings get current => _current;

  @override
  Future<ApiResult<AppSettings>> save(AppSettings settings) async {
    try {
      await _local.write(settings);
      _current = settings;
      return Success(settings);
    } catch (e) {
      return const Err(StorageFailure('Could not save settings.'));
    }
  }
}
