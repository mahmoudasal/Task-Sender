import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/utils/date_labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/app_settings.dart';
import '../../../tasks/presentation/widgets/drive_tasks_flow.dart';
import '../cubit/settings_cubit.dart';
import '../cubit/settings_state.dart';
import '../widgets/settings_dialogs.dart';
import 'caption_template_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, state) => switch (state) {
          SettingsInitial() => const LoadingView(),
          SettingsLoaded() => _SettingsList(state: state),
        },
      ),
    );
  }
}

class _SettingsList extends StatelessWidget {
  final SettingsLoaded state;
  const _SettingsList({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.settings;
    final cubit = context.read<SettingsCubit>();

    Future<void> run(Future<String?> Function() action) async {
      final error = await action();
      if (error != null && context.mounted) showSnack(context, error);
    }

    return ListView(
      children: [
        const _Header('Sending'),
        ListTile(
          leading: const Icon(Icons.phone_outlined),
          title: const Text('Recipient number'),
          subtitle: Text(s.recipientNumber ?? 'Not set'),
          onTap: () async {
            final input = await showRecipientNumberDialog(
              context,
              initial: s.recipientNumber,
            );
            if (input != null) await run(() => cubit.setRecipientNumber(input));
          },
        ),
        ListTile(
          leading: const Icon(Icons.chat_outlined),
          title: const Text('WhatsApp app'),
          subtitle: Text(s.whatsAppApp?.label ?? 'Not chosen'),
          onTap: () async {
            await cubit.refreshInstalledApps();
            if (!context.mounted) return;
            final app = await showWhatsAppAppDialog(
              context,
              installed: (cubit.state as SettingsLoaded).installedApps,
              selected: s.whatsAppApp,
            );
            if (app != null) await run(() => cubit.setWhatsAppApp(app));
          },
        ),
        ListTile(
          leading: const Icon(Icons.text_snippet_outlined),
          title: const Text('Caption template'),
          subtitle: Text(
            s.captionTemplate.replaceAll('\n', ' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const CaptionTemplatePage(),
            ),
          ),
        ),
        const Divider(),
        const _Header('Sources'),
        ListTile(
          leading: Icon(
            s.tasksFolder?.isDownloaded ?? false
                ? Icons.cloud_done_outlined
                : Icons.folder_outlined,
          ),
          title: const Text('Tasks'),
          subtitle: Text(_tasksSubtitle(s)),
          trailing: const Text('Change'),
          onTap: () async {
            final choice = await _pickTasksSource(
              context,
              fromDrive: s.tasksDriveLink != null,
            );
            if (choice == null || !context.mounted) return;
            switch (choice) {
              case _TasksSource.update:
                await updateTasksFromDriveFlow(context);
              case _TasksSource.drive:
                await downloadTasksFromDriveFlow(context);
              case _TasksSource.phone:
                await run(cubit.pickTasksFolder);
            }
          },
        ),
        ListTile(
          leading: Icon(
            s.scheduleUrl != null
                ? Icons.cloud_sync_outlined
                : Icons.table_chart_outlined,
          ),
          title: const Text('Schedule'),
          subtitle: Text(_scheduleSubtitle(state)),
          trailing: const Text('Change'),
          onTap: () async {
            final choice = await _pickScheduleSource(
              context,
              linked: s.scheduleUrl != null,
            );
            if (choice == null || !context.mounted) return;
            switch (choice) {
              case _ScheduleSource.link:
                final link = await showScheduleLinkDialog(
                  context,
                  initial: AppConfig.scheduleSheetLink.isEmpty
                      ? null
                      : AppConfig.scheduleSheetLink,
                );
                if (link == null) return;
                await run(() => cubit.linkOnlineSchedule(link));
              case _ScheduleSource.file:
                await run(cubit.importSchedule);
              case _ScheduleSource.unlink:
                await run(cubit.unlinkOnlineSchedule);
                return;
            }
            if (context.mounted) await _ensureInstructor(context, run);
          },
        ),
        ListTile(
          leading: const Icon(Icons.person_outline),
          title: const Text('Instructor'),
          subtitle: Text(s.instructorName ?? 'Not chosen'),
          enabled: state.instructors.isNotEmpty,
          onTap: () async {
            final picked = await showInstructorDialog(
              context,
              instructors: state.instructors,
              selected: s.instructorName,
            );
            if (picked != null) await run(() => cubit.setInstructor(picked));
          },
        ),
        const Divider(),
        const _Header('Appearance'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: SegmentedButton<AppThemePreference>(
            segments: const [
              ButtonSegment(
                value: AppThemePreference.system,
                label: Text('System'),
                icon: Icon(Icons.brightness_auto_outlined),
              ),
              ButtonSegment(
                value: AppThemePreference.light,
                label: Text('Light'),
                icon: Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: AppThemePreference.dark,
                label: Text('Dark'),
                icon: Icon(Icons.dark_mode_outlined),
              ),
            ],
            selected: {s.theme},
            onSelectionChanged: (v) => run(() => cubit.setTheme(v.first)),
          ),
        ),
      ],
    );
  }
}

enum _TasksSource { update, drive, phone }

String _tasksSubtitle(AppSettings s) {
  final folder = s.tasksFolder;
  if (folder == null) return 'Not set';
  if (!folder.isDownloaded) return '${folder.name} · folder on this phone';
  final at = s.tasksUpdatedAt;
  return [
    folder.name,
    'Google Drive',
    if (at != null) 'downloaded ${shortDateLabel(at)}',
  ].join(' · ');
}

Future<_TasksSource?> _pickTasksSource(
  BuildContext context, {
  required bool fromDrive,
}) {
  return showModalBottomSheet<_TasksSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (fromDrive)
            ListTile(
              leading: const Icon(Icons.sync),
              title: const Text('Update from Google Drive'),
              subtitle: const Text('Download the latest tasks .zip again'),
              onTap: () => Navigator.of(context).pop(_TasksSource.update),
            ),
          ListTile(
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(
              fromDrive
                  ? 'Use a different Drive link'
                  : 'Download from Google Drive',
            ),
            onTap: () => Navigator.of(context).pop(_TasksSource.drive),
          ),
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: const Text('Use a folder on this phone'),
            onTap: () => Navigator.of(context).pop(_TasksSource.phone),
          ),
        ],
      ),
    ),
  );
}

enum _ScheduleSource { link, file, unlink }

String _scheduleSubtitle(SettingsLoaded state) {
  final s = state.settings;
  final count = state.instructors.isEmpty
      ? null
      : '${state.instructors.length} instructors';
  if (s.scheduleUrl != null) {
    final at = s.scheduleUpdatedAt;
    final updated = at == null
        ? 'not downloaded yet'
        : 'updated ${shortDateLabel(at)}';
    return ['Google Sheets', updated, ?count].join(' · ');
  }
  return count == null ? 'Not set' : 'Imported file · $count';
}

Future<_ScheduleSource?> _pickScheduleSource(
  BuildContext context, {
  required bool linked,
}) {
  return showModalBottomSheet<_ScheduleSource>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.link),
            title: Text(
              linked ? 'Change Google Sheets link' : 'Use a Google Sheets link',
            ),
            subtitle: const Text(
              'Updates the first time you open the app each day',
            ),
            onTap: () => Navigator.of(context).pop(_ScheduleSource.link),
          ),
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Import an .xlsx file'),
            subtitle: linked
                ? const Text('Replaces the Google Sheets link')
                : null,
            onTap: () => Navigator.of(context).pop(_ScheduleSource.file),
          ),
          if (linked)
            ListTile(
              leading: const Icon(Icons.link_off),
              title: const Text('Stop updating from Google Sheets'),
              subtitle: const Text('Keeps the last downloaded copy'),
              onTap: () => Navigator.of(context).pop(_ScheduleSource.unlink),
            ),
        ],
      ),
    ),
  );
}

/// After a new schedule, ask for the instructor again if the saved name
/// is not in it.
Future<void> _ensureInstructor(
  BuildContext context,
  Future<void> Function(Future<String?> Function()) run,
) async {
  final cubit = context.read<SettingsCubit>();
  if (cubit.state case SettingsLoaded(:final instructors, :final settings)
      when instructors.isNotEmpty &&
          !instructors.contains(settings.instructorName)) {
    final picked = await showInstructorDialog(
      context,
      instructors: instructors,
    );
    if (picked != null) await run(() => cubit.setInstructor(picked));
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
