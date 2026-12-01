import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../entities/app_settings.dart';
import '../repositories/settings_repository.dart';
import '../validators/recipient_number.dart';

class GetSettings {
  final SettingsRepository _repository;
  const GetSettings(this._repository);

  AppSettings call() => _repository.current;
}

/// Applies [update] to the current settings and persists the result.
class UpdateSettings {
  final SettingsRepository _repository;
  const UpdateSettings(this._repository);

  Future<ApiResult<AppSettings>> call(
    AppSettings Function(AppSettings current) update,
  ) {
    return _repository.save(update(_repository.current));
  }
}

class SaveRecipientNumber {
  final SettingsRepository _repository;
  const SaveRecipientNumber(this._repository);

  Future<ApiResult<AppSettings>> call(String input) async {
    final normalized = normalizeRecipientNumber(input);
    final error = validateRecipientNumber(normalized);
    if (error != null) return Err(ValidationFailure(error));
    return _repository.save(
      _repository.current.copyWith(recipientNumber: normalized),
    );
  }
}
