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
  static const _scheduleUrl = 'schedule_url';
  static const _scheduleUpdatedAt = 'schedule_updated_at';
  static const _tasksDriveLink = 'tasks_drive_link';
  static const _tasksUpdatedAt = 'tasks_updated_at';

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
      scheduleUrl: _prefs.getString(_scheduleUrl),
      tasksDriveLink: _prefs.getString(_tasksDriveLink),
      tasksUpdatedAt: _readTime(_tasksUpdatedAt),
      scheduleUpdatedAt: switch (_prefs.getInt(_scheduleUpdatedAt)) {
        final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
        null => null,
      },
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
      _setOrRemove(_scheduleUrl, s.scheduleUrl),
      _setOrRemove(_tasksDriveLink, s.tasksDriveLink),
      _writeTime(_tasksUpdatedAt, s.tasksUpdatedAt),
      switch (s.scheduleUpdatedAt) {
        final DateTime at => _prefs.setInt(
          _scheduleUpdatedAt,
          at.millisecondsSinceEpoch,
        ),
        null => _prefs.remove(_scheduleUpdatedAt),
      },
    ]);
  }

  DateTime? _readTime(String key) => switch (_prefs.getInt(key)) {
    final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
    null => null,
  };

  Future<bool> _writeTime(String key, DateTime? value) => value == null
      ? _prefs.remove(key)
      : _prefs.setInt(key, value.millisecondsSinceEpoch);

  Future<bool> _setOrRemove(String key, String? value) =>
      value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}
