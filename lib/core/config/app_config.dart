/// Default links pre-filled in onboarding and Settings, so instructors only
/// tap Continue. They are public share links, not secrets.
///
/// Override at build time if the Drive folder or sheet moves:
///
///   flutter build apk --release \
///     --dart-define=TASKS_DRIVE_LINK=https://drive.google.com/drive/folders/… \
///     --dart-define=SCHEDULE_SHEET_LINK=https://docs.google.com/spreadsheets/d/…
abstract final class AppConfig {
  static const tasksDriveLink = String.fromEnvironment(
    'TASKS_DRIVE_LINK',
    defaultValue:
        'https://drive.google.com/drive/folders/10w1LhhdliNXI91gTLOET9oN4o3X2Y24X?usp=sharing',
  );

  static const scheduleSheetLink = String.fromEnvironment(
    'SCHEDULE_SHEET_LINK',
    defaultValue:
        'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/edit?usp=drivesdk&ouid=105009200843605304589&rtpof=true&sd=true',
  );
}
