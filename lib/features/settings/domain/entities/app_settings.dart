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
  /// A SAF tree URI (`content://…`) for a folder picked on the phone, or a
  /// `file://` URI for a folder the app downloaded from Google Drive.
  final String uri;
  final String name;
  const TasksFolder({required this.uri, required this.name});

  bool get isDownloaded => uri.startsWith('file://');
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

  /// Google Sheets .xlsx export URL; `null` = schedule imported as a file.
  final String? scheduleUrl;

  /// When the online schedule was last downloaded successfully.
  final DateTime? scheduleUpdatedAt;

  /// The Google Drive link (shared folder or .zip) the tasks were
  /// downloaded from; `null` when using a folder picked on the phone.
  final String? tasksDriveLink;

  /// When the tasks .zip was last downloaded successfully.
  final DateTime? tasksUpdatedAt;

  const AppSettings({
    this.recipientNumber,
    this.whatsAppApp,
    this.tasksFolder,
    this.instructorName,
    this.captionTemplate = defaultCaptionTemplate,
    this.theme = AppThemePreference.system,
    this.onboardingDone = false,
    this.scheduleUrl,
    this.scheduleUpdatedAt,
    this.tasksDriveLink,
    this.tasksUpdatedAt,
  });

  AppSettings copyWith({
    String? recipientNumber,
    WhatsAppApp? whatsAppApp,
    TasksFolder? tasksFolder,
    String? instructorName,
    String? captionTemplate,
    AppThemePreference? theme,
    bool? onboardingDone,
    String? scheduleUrl,
    DateTime? scheduleUpdatedAt,
    String? tasksDriveLink,
    DateTime? tasksUpdatedAt,
  }) {
    return AppSettings(
      recipientNumber: recipientNumber ?? this.recipientNumber,
      whatsAppApp: whatsAppApp ?? this.whatsAppApp,
      tasksFolder: tasksFolder ?? this.tasksFolder,
      instructorName: instructorName ?? this.instructorName,
      captionTemplate: captionTemplate ?? this.captionTemplate,
      theme: theme ?? this.theme,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      scheduleUrl: scheduleUrl ?? this.scheduleUrl,
      scheduleUpdatedAt: scheduleUpdatedAt ?? this.scheduleUpdatedAt,
      tasksDriveLink: tasksDriveLink ?? this.tasksDriveLink,
      tasksUpdatedAt: tasksUpdatedAt ?? this.tasksUpdatedAt,
    );
  }

  /// A folder picked on the phone replaces a Drive-downloaded one.
  AppSettings withPickedTasksFolder(TasksFolder folder) => AppSettings(
    recipientNumber: recipientNumber,
    whatsAppApp: whatsAppApp,
    tasksFolder: folder,
    instructorName: instructorName,
    captionTemplate: captionTemplate,
    theme: theme,
    onboardingDone: onboardingDone,
    scheduleUrl: scheduleUrl,
    scheduleUpdatedAt: scheduleUpdatedAt,
  );

  /// Back to a file-imported schedule (no online link).
  AppSettings withoutScheduleLink() => AppSettings(
    recipientNumber: recipientNumber,
    whatsAppApp: whatsAppApp,
    tasksFolder: tasksFolder,
    instructorName: instructorName,
    captionTemplate: captionTemplate,
    theme: theme,
    onboardingDone: onboardingDone,
    tasksDriveLink: tasksDriveLink,
    tasksUpdatedAt: tasksUpdatedAt,
  );
}
