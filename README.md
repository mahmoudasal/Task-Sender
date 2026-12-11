# Task Sender

Android app for instructors to send session task PDFs to class groups
through **one WhatsApp number** (the group admin/assistant who forwards
them). Everything stays on the device: no accounts, no cloud.

## How it works

1. **My Groups** lists your classes from the schedule sheet, by day
   (Fri → Thu), with today's groups on top and the last task sent to each.
2. Tap a group → pick **Course → Level → Session PDF**. The course folder
   closest to the group's course name is pre-selected. PDFs already sent to
   that group show **Sent ✓ date**.
3. **Preview & send** shows the file, recipient and an editable caption.
   *Send* opens WhatsApp on the recipient's chat with the PDF and caption
   attached; you press send in WhatsApp.
4. Back in the app, answer **Did you send it?** Yes → saved to History.

If WhatsApp ignores the direct-chat request, the app falls back to
WhatsApp's own chat picker and tells you. *Pick the chat myself* does that
on purpose.

## Setup on the phone

The first-launch wizard asks for:

| Step | What |
|---|---|
| Tasks | **Download from Google Drive** (recommended): paste the shared tasks folder link; the app downloads it once into its own storage and sends from the phone, even offline. Or pick a folder already on the phone. |
| Schedule | A **Google Sheets link** (recommended; refreshed the first time you open the app each day) or an imported `.xlsx` file. |
| Instructor | Your name as written in the sheet. |
| Recipient number | International format, digits only, e.g. `201012345678`. |
| WhatsApp app | WhatsApp or WhatsApp Business (only installed ones are shown). |

You can change all of these later in **Settings**, along with the caption
template and the theme.

### Expected folder structure

```
Tasks/                 ← pick this folder
  Python/
    L1/
      Session 1.pdf
      Session 2.pdf
      Session 10.pdf
    L2/ …
  Robotics/
    L1/ …
```

Only `.pdf` files are listed. Sessions are sorted naturally (2 before 10).
Folders are read lazily and cached; use **Rescan** (↻) in the picker after
adding files.

### Building the tasks folder from the content tree

The original `Discovery Content 2025` tree mixes slides, code and kit files.
`tool/build_tasks_folder.py` copies only the send-ready PDFs (session
summaries, task/homework sheets, parent summaries) into a clean
`Discovery Tasks` folder with consistent names, plus a `MAP.csv`
(new path → original path). The original is never modified. By default
`Programming Content/` and `AI/` are included; pass `--only ""` to add Kits
and Robot. Solution / answer-key PDFs are never copied.

From a copy of the content on the PC (recommended — the PC copy is newest):

```bash
python tool/build_tasks_folder.py local "Discovery Content 2025" out/"Discovery Tasks"
adb shell rm -rf "/sdcard/Discovery Tasks"
adb push out/"Discovery Tasks" /sdcard/
```

Then tap **Rescan** (↻) in the app's task picker. When the content changes,
rerun these steps; to map a new folder layout, add a rule to `RULES`.

**Task videos:** a video with the same name next to a PDF
(`Scratch/L1 - Basic/Task 1.pdf` + `Task 1.mp4`) is sent right after the
PDF: WhatsApp opens for the PDF, and when you come back it opens again for
the video (WhatsApp's direct-to-chat share ignores multi-file shares). The
picker shows "+ video" on those sessions.
The tool copies the Scratch task videos automatically.

Resulting layout, e.g. `Python/L4 - Problem Solving/Session 3 - Task.pdf`,
`Web/L1 - HTML/Session 2 - Summary.pdf`, `C++/L2/Task 4.pdf`.

### Tasks on Google Drive

1. Upload the `Discovery Tasks` folder (Course / Level / Session.pdf) to
   Google Drive and share it: **General access → Anyone with the link**.
2. In the app: onboarding step **Get the tasks → Download from Google Drive**
   (or **Settings → Tasks → Change**) and paste the folder link.
3. The app reads the folder through Google's public folder view (no sign-in,
   no API key) and downloads every PDF into private app storage. When the
   content on Drive changes, use **Settings → Tasks → Update from Google
   Drive**; the old copy is kept until the new one is complete.

A link to a `.zip` of the folder also works (`tool/build_tasks_folder.py
local … --zip` builds one). The Discovery tasks folder and schedule sheet
links are built in as defaults (`lib/core/config/app_config.dart`), so
instructors just tap **Continue**. If either moves, rebuild with
`--dart-define=TASKS_DRIVE_LINK=<link> --dart-define=SCHEDULE_SHEET_LINK=<link>`.

### Online schedule (Google Sheets)

Share the sheet with **Anyone with the link → Viewer** and paste its link in
onboarding or **Settings → Schedule**. The app downloads it as `.xlsx` the
first time it is opened each day (pull down on My Groups to refresh now).
If the download fails — offline, sheet no longer shared — the last saved
copy is used and a banner says so. Importing a file stops the daily update.

### Schedule sheet rules

* **One worksheet per instructor** (the real file): the instructor name is
  the sheet tab name.
* **One worksheet with several blocks**: each block starts with a row
  containing the instructor name.
* A grid header is any row with at least 4 day names (`Friday … Thursday`,
  any case, `Thurs`/`Thu` OK). Columns are detected from that row, so blocks
  can be offset.
* A row's time is the time cell to the left of the first day column
  (`10:00 AM`, `5:30 PM`, or a real Excel time).
* **Only the first grid of each block is used.** A second grid (usually
  under a `compensation` row) is ignored.
* Ignored cells: empty, `Day off` (any case), `تعويض`, and cells without
  letters.
* Level tokens (`L1`, `l 6`, `Level 3`) and `online` / `pr` / `private` are
  removed from course names. Levels in the sheet are outdated, so you
  choose the level folder yourself.

### Caption template

Placeholders: `{course} {day} {time} {date} {level} {session}`.
`{date}` is the date of the group's nearest class day: today if the class
is today, otherwise the closer of the previous or next occurrence.
`{session}` is the PDF name without `.pdf`.

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # with an Android device connected
```

To test the parser against the real sheet, put it at
`test/fixtures/schedule.xlsx`. Those tests are skipped while the file is
missing.

### Architecture

Feature-first clean architecture (`data / domain / presentation`) with
Cubits (`flutter_bloc`), `get_it` for DI (`lib/core/di/injection.dart`),
`sqflite` for history and `shared_preferences` for settings. There is no
code generation. Folder access and WhatsApp sharing use a Kotlin method
channel (`android/app/src/main/kotlin/.../NativeBridge.kt`):

* SAF `ACTION_OPEN_DOCUMENT_TREE` with a persisted read permission.
* The PDF is copied to the app cache and shared through a `FileProvider`
  with `ACTION_SEND`, `setPackage`, and the `jid` extra.

## Release APK

1. Change `applicationId` in `android/app/build.gradle.kts` (currently
   `com.example.task_sender`).
2. Create a keystore and add a release `signingConfig`. See
   <https://docs.flutter.dev/deployment/android#sign-the-app>. Don't
   commit the keystore or its passwords.
3. Build:

```bash
flutter build apk --release
# → build/app/outputs/flutter-apk/app-release.apk
```

> **Windows note:** if the project and the pub cache are on different
> drives, Kotlin incremental compilation fails. `android/gradle.properties`
> sets `kotlin.incremental=false` to avoid this.
