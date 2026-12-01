import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/app_settings.dart';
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
          leading: const Icon(Icons.folder_outlined),
          title: const Text('Tasks folder'),
          subtitle: Text(s.tasksFolder?.name ?? 'Not picked'),
          trailing: const Text('Change'),
          onTap: () => run(cubit.pickTasksFolder),
        ),
        ListTile(
          leading: const Icon(Icons.table_chart_outlined),
          title: const Text('Schedule sheet'),
          subtitle: Text(
            state.instructors.isEmpty
                ? 'Not imported'
                : '${state.instructors.length} instructors found',
          ),
          trailing: const Text('Import'),
          onTap: () async {
            await run(cubit.importSchedule);
            if (!context.mounted) return;
            final loaded = cubit.state as SettingsLoaded;
            final name = loaded.settings.instructorName;
            if (loaded.instructors.isNotEmpty &&
                (name == null || !loaded.instructors.contains(name))) {
              final picked = await showInstructorDialog(
                context,
                instructors: loaded.instructors,
              );
              if (picked != null) await run(() => cubit.setInstructor(picked));
            }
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
