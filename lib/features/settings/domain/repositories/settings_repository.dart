import '../../../../core/error/api_result.dart';
import '../entities/app_settings.dart';

abstract interface class SettingsRepository {
  AppSettings get current;
  Future<ApiResult<AppSettings>> save(AppSettings settings);
}
