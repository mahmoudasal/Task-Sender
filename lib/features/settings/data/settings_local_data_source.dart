import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/app_settings.dart';

class SettingsLocalDataSource {
  static const _recipient = 'recipient_number';
  static const _app = 'whatsapp_package';
  static const _folderUri = 'tasks_folder_uri';
  static const _folderName = 'tasks_folder_name';
  static const _instructor = 'instructor_name';
  static const _template = 'caption_template';
  static const _theme = 'theme';
  static const _onboarding = 'onboarding_done';

  final SharedPreferences _prefs;
  const SettingsLocalDataSource(this._prefs);

  AppSettings read() {
    final folderUri = _prefs.getString(_folderUri);
    return AppSettings(
      recipientNumber: _prefs.getString(_recipient),
      whatsAppApp: WhatsAppApp.fromPackage(_prefs.getString(_app)),
      tasksFolder: folderUri == null
          ? null
          : TasksFolder(
              uri: folderUri,
              name: _prefs.getString(_folderName) ?? 'Tasks',
            ),
      instructorName: _prefs.getString(_instructor),
      captionTemplate:
          _prefs.getString(_template) ?? AppSettings.defaultCaptionTemplate,
      theme:
          AppThemePreference.values
              .where((t) => t.name == _prefs.getString(_theme))
              .firstOrNull ??
          AppThemePreference.system,
      onboardingDone: _prefs.getBool(_onboarding) ?? false,
    );
  }

  Future<void> write(AppSettings s) async {
    await Future.wait([
      _setOrRemove(_recipient, s.recipientNumber),
      _setOrRemove(_app, s.whatsAppApp?.packageName),
      _setOrRemove(_folderUri, s.tasksFolder?.uri),
      _setOrRemove(_folderName, s.tasksFolder?.name),
      _setOrRemove(_instructor, s.instructorName),
      _prefs.setString(_template, s.captionTemplate),
      _prefs.setString(_theme, s.theme.name),
      _prefs.setBool(_onboarding, s.onboardingDone),
    ]);
  }

  Future<bool> _setOrRemove(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
