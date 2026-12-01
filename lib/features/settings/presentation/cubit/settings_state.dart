import '../../domain/entities/app_settings.dart';

sealed class SettingsState {
  const SettingsState();
}

class SettingsInitial extends SettingsState {
  const SettingsInitial();
}

class SettingsLoaded extends SettingsState {
  final AppSettings settings;

  /// WhatsApp apps installed on the device (only these are offered).
  final List<WhatsAppApp> installedApps;

  /// Instructor names in the current sheet (empty if none imported).
  final List<String> instructors;

  const SettingsLoaded({
    required this.settings,
    required this.installedApps,
    required this.instructors,
  });

  SettingsLoaded copyWith({
    AppSettings? settings,
    List<WhatsAppApp>? installedApps,
    List<String>? instructors,
  }) {
    return SettingsLoaded(
      settings: settings ?? this.settings,
      installedApps: installedApps ?? this.installedApps,
      instructors: instructors ?? this.instructors,
    );
  }
}
