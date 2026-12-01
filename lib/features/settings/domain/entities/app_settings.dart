/// The two WhatsApp flavours the app can send through.
enum WhatsAppApp {
  whatsapp('com.whatsapp', 'WhatsApp'),
  business('com.whatsapp.w4b', 'WhatsApp Business');

  final String packageName;
  final String label;
  const WhatsAppApp(this.packageName, this.label);

  static WhatsAppApp? fromPackage(String? packageName) =>
      values.where((a) => a.packageName == packageName).firstOrNull;
}

enum AppThemePreference { system, light, dark }

/// The picked tasks root folder (a persisted SAF tree URI).
class TasksFolder {
  final String uri;
  final String name;
  const TasksFolder({required this.uri, required this.name});
}

class AppSettings {
  static const defaultCaptionTemplate =
      '📘 {course}\n🗓 {day} – {time}\nTask: {session}';

  final String? recipientNumber;
  final WhatsAppApp? whatsAppApp;
  final TasksFolder? tasksFolder;
  final String? instructorName;
  final String captionTemplate;
  final AppThemePreference theme;
  final bool onboardingDone;

  const AppSettings({
    this.recipientNumber,
    this.whatsAppApp,
    this.tasksFolder,
    this.instructorName,
    this.captionTemplate = defaultCaptionTemplate,
    this.theme = AppThemePreference.system,
    this.onboardingDone = false,
  });

  AppSettings copyWith({
    String? recipientNumber,
    WhatsAppApp? whatsAppApp,
    TasksFolder? tasksFolder,
    String? instructorName,
    String? captionTemplate,
    AppThemePreference? theme,
    bool? onboardingDone,
  }) {
    return AppSettings(
      recipientNumber: recipientNumber ?? this.recipientNumber,
      whatsAppApp: whatsAppApp ?? this.whatsAppApp,
      tasksFolder: tasksFolder ?? this.tasksFolder,
      instructorName: instructorName ?? this.instructorName,
      captionTemplate: captionTemplate ?? this.captionTemplate,
      theme: theme ?? this.theme,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }
}
