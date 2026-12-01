import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../../schedule/domain/usecases/online_schedule_usecases.dart';
import '../../../schedule/domain/usecases/schedule_usecases.dart';
import '../../../sending/domain/caption_templater.dart';
import '../../../sending/domain/usecases/sending_usecases.dart';
import '../../../tasks/domain/usecases/tasks_usecases.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/usecases/settings_usecases.dart';
import 'settings_state.dart';

/// App-wide settings. Action methods return an error message to show,
/// or `null` on success / cancel.
class SettingsCubit extends Cubit<SettingsState> {
  final GetSettings _getSettings;
  final UpdateSettings _updateSettings;
  final SaveRecipientNumber _saveRecipient;
  final PickTasksFolder _pickFolder;
  final ImportSchedule _importSchedule;
  final GetInstructors _getInstructors;
  final GetInstalledWhatsAppApps _getInstalledApps;
  final LinkOnlineSchedule _linkSchedule;
  final UnlinkOnlineSchedule _unlinkSchedule;

  SettingsCubit(
    this._getSettings,
    this._updateSettings,
    this._saveRecipient,
    this._pickFolder,
    this._importSchedule,
    this._getInstructors,
    this._getInstalledApps,
    this._linkSchedule,
    this._unlinkSchedule,
  ) : super(const SettingsInitial());

  /// Settings are available synchronously even before [load] finishes.
  AppSettings get settings => switch (state) {
    SettingsLoaded(:final settings) => settings,
    SettingsInitial() => _getSettings(),
  };

  Future<void> load() async {
    final settings = _getSettings();
    emit(
      SettingsLoaded(
        settings: settings,
        installedApps: const [],
        instructors: const [],
      ),
    );
    await Future.wait([refreshInstalledApps(), _refreshInstructors()]);
  }

  Future<void> refreshInstalledApps() async {
    final apps = (await _getInstalledApps()).dataOrNull ?? const [];
    _emitLoaded((s) => s.copyWith(installedApps: apps));
  }

  Future<void> _refreshInstructors() async {
    final names = (await _getInstructors()).dataOrNull ?? const <String>[];
    _emitLoaded((s) => s.copyWith(instructors: names));
  }

  Future<String?> setRecipientNumber(String input) async {
    final result = await _saveRecipient(input);
    return _apply(result);
  }

  Future<String?> setWhatsAppApp(WhatsAppApp app) =>
      _update((s) => s.copyWith(whatsAppApp: app));

  Future<String?> setInstructor(String name) =>
      _update((s) => s.copyWith(instructorName: name));

  Future<String?> setCaptionTemplate(String template) =>
      _update((s) => s.copyWith(captionTemplate: template));

  Future<String?> setTheme(AppThemePreference theme) =>
      _update((s) => s.copyWith(theme: theme));

  Future<String?> completeOnboarding() =>
      _update((s) => s.copyWith(onboardingDone: true));

  Future<String?> pickTasksFolder() async {
    final result = await _pickFolder();
    if (result case Err(:final failure)) return failureMessage(failure);
    _emitLoaded((s) => s.copyWith(settings: _getSettings()));
    return null;
  }

  /// Returns an error message, or `null` on success/cancel.
  Future<String?> importSchedule() async {
    final result = await _importSchedule();
    switch (result) {
      case Err(:final failure):
        return failureMessage(failure);
      case Success(:final data):
        if (data != null) {
          _emitLoaded(
            (s) => s.copyWith(settings: _getSettings(), instructors: data),
          );
        }
        return null;
    }
  }

  /// Links the schedule to a Google Sheet and downloads it right away.
  /// Returns an error message, or `null` on success.
  Future<String?> linkOnlineSchedule(String link) async {
    final result = await _linkSchedule(link);
    switch (result) {
      case Err(:final failure):
        return failureMessage(failure);
      case Success(:final data):
        _emitLoaded(
          (s) => s.copyWith(settings: _getSettings(), instructors: data),
        );
        return null;
    }
  }

  /// Stops refreshing from the Google Sheet; keeps the last copy.
  Future<String?> unlinkOnlineSchedule() async {
    final result = await _unlinkSchedule();
    if (result case Err(:final failure)) return failureMessage(failure);
    _emitLoaded((s) => s.copyWith(settings: _getSettings()));
    return null;
  }

  String previewCaption(String template) =>
      CaptionTemplater.render(template, CaptionValues.sample);

  Future<String?> _update(AppSettings Function(AppSettings) change) async =>
      _apply(await _updateSettings(change));

  String? _apply(ApiResult<AppSettings> result) {
    switch (result) {
      case Err(:final failure):
        return failureMessage(failure);
      case Success(:final data):
        _emitLoaded((s) => s.copyWith(settings: data));
        return null;
    }
  }

  void _emitLoaded(SettingsLoaded Function(SettingsLoaded) change) {
    final current = state;
    final base = current is SettingsLoaded
        ? current
        : SettingsLoaded(
            settings: _getSettings(),
            installedApps: const [],
            instructors: const [],
          );
    if (!isClosed) emit(change(base));
  }
}
