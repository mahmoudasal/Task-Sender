import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/state_views.dart';
import '../../schedule/presentation/pages/my_groups_page.dart';
import '../../settings/presentation/cubit/settings_cubit.dart';
import '../../settings/presentation/cubit/settings_state.dart';
import '../../settings/presentation/widgets/settings_dialogs.dart';
import '../../tasks/presentation/widgets/drive_tasks_flow.dart';

/// First-launch wizard: folder → sheet → instructor → number → app.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _Step {
  final IconData icon;
  final String title;
  final String description;
  final String actionLabel;
  final String? Function(SettingsLoaded s) doneLabel;
  final Future<String?> Function(BuildContext context, SettingsLoaded s) run;

  /// Optional second way to complete the step (shown as a text button).
  final String? secondaryLabel;
  final Future<String?> Function(BuildContext context, SettingsLoaded s)?
  runSecondary;

  const _Step({
    required this.icon,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.doneLabel,
    required this.run,
    this.secondaryLabel,
    this.runSecondary,
  });
}

class _OnboardingPageState extends State<OnboardingPage> {
  int _index = 0; // local wizard position (UI state)

  late final List<_Step> _steps = [
    _Step(
      icon: Icons.cloud_download_outlined,
      title: 'Get the tasks',
      description:
          'Download the tasks from Google Drive once. After that, tasks are '
          'sent from the phone, even offline.',
      actionLabel: 'Download from Google Drive',
      doneLabel: (s) => switch (s.settings.tasksFolder) {
        final f? when f.isDownloaded => '${f.name} (from Google Drive)',
        final f? => f.name,
        null => null,
      },
      run: (context, _) async {
        await downloadTasksFromDriveFlow(context);
        return null; // the download dialog already showed any error
      },
      secondaryLabel: 'Use a folder already on this phone',
      runSecondary: (context, _) =>
          context.read<SettingsCubit>().pickTasksFolder(),
    ),
    _Step(
      icon: Icons.table_chart_outlined,
      title: 'Your schedule',
      description:
          'Paste the Google Sheets link so the schedule updates the first '
          'time you open the app each day. Or import an .xlsx file.',
      actionLabel: 'Paste Google Sheets link',
      doneLabel: (s) => s.instructors.isEmpty
          ? null
          : [
              if (s.settings.scheduleUrl != null) 'Google Sheets',
              '${s.instructors.length} instructors found',
            ].join(' · '),
      run: (context, s) async {
        final cubit = context.read<SettingsCubit>();
        final link = await showScheduleLinkDialog(
          context,
          initial: AppConfig.scheduleSheetLink.isEmpty
              ? null
              : AppConfig.scheduleSheetLink,
        );
        return link == null ? null : cubit.linkOnlineSchedule(link);
      },
      secondaryLabel: 'Import .xlsx file instead',
      runSecondary: (context, _) =>
          context.read<SettingsCubit>().importSchedule(),
    ),
    _Step(
      icon: Icons.person_outline,
      title: 'Who are you?',
      description: 'Only your regular schedule is used.',
      actionLabel: 'Pick my name',
      doneLabel: (s) => s.instructors.contains(s.settings.instructorName)
          ? s.settings.instructorName
          : null,
      run: (context, s) async {
        final cubit = context.read<SettingsCubit>();
        final name = await showInstructorDialog(
          context,
          instructors: s.instructors,
          selected: s.settings.instructorName,
        );
        return name == null ? null : cubit.setInstructor(name);
      },
    ),
    _Step(
      icon: Icons.phone_outlined,
      title: 'Recipient number',
      description:
          'The class group admin who forwards the tasks. '
          'International format, e.g. 201012345678.',
      actionLabel: 'Enter number',
      doneLabel: (s) => s.settings.recipientNumber == null
          ? null
          : '+${s.settings.recipientNumber}',
      run: (context, s) async {
        final cubit = context.read<SettingsCubit>();
        final input = await showRecipientNumberDialog(
          context,
          initial: s.settings.recipientNumber,
        );
        return input == null ? null : cubit.setRecipientNumber(input);
      },
    ),
    _Step(
      icon: Icons.chat_outlined,
      title: 'WhatsApp app',
      description: 'Which app sends the PDFs.',
      actionLabel: 'Choose app',
      doneLabel: (s) => s.installedApps.contains(s.settings.whatsAppApp)
          ? s.settings.whatsAppApp!.label
          : null,
      run: (context, s) async {
        final cubit = context.read<SettingsCubit>();
        await cubit.refreshInstalledApps();
        if (!context.mounted) return null;
        final installed = (cubit.state as SettingsLoaded).installedApps;
        if (installed.isEmpty) {
          return 'Install WhatsApp or WhatsApp Business first.';
        }
        final app = await showWhatsAppAppDialog(
          context,
          installed: installed,
          selected: s.settings.whatsAppApp,
        );
        return app == null ? null : cubit.setWhatsAppApp(app);
      },
    ),
  ];

  Future<void> _runStep(SettingsLoaded state, {bool secondary = false}) async {
    final step = _steps[_index];
    final action = secondary ? step.runSecondary : step.run;
    if (action == null) return;
    final error = await action(context, state);
    if (error != null && mounted) showSnack(context, error);
  }

  Future<void> _next() async {
    if (_index < _steps.length - 1) {
      setState(() => _index++);
      return;
    }
    final error = await context.read<SettingsCubit>().completeOnboarding();
    if (!mounted) return;
    if (error != null) {
      showSnack(context, error);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MyGroupsPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, state) {
            if (state is! SettingsLoaded) return const LoadingView();
            final step = _steps[_index];
            final done = step.doneLabel(state);
            final isLast = _index == _steps.length - 1;
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(
                    value: (_index + 1) / _steps.length,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Step ${_index + 1} of ${_steps.length}',
                    style: theme.textTheme.labelMedium,
                  ),
                  const Spacer(),
                  Icon(step.icon, size: 56, color: theme.colorScheme.primary),
                  const SizedBox(height: 24),
                  Text(
                    step.title,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    step.description,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  OutlinedButton.icon(
                    onPressed: () => _runStep(state),
                    icon: Icon(done == null ? step.icon : Icons.edit_outlined),
                    label: Text(done == null ? step.actionLabel : 'Change'),
                  ),
                  if (step.secondaryLabel != null)
                    TextButton(
                      onPressed: () => _runStep(state, secondary: true),
                      child: Text(step.secondaryLabel!),
                    ),
                  if (done != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(child: Text(done)),
                      ],
                    ),
                  ],
                  const Spacer(),
                  Row(
                    children: [
                      if (_index > 0)
                        TextButton(
                          onPressed: () => setState(() => _index--),
                          child: const Text('Back'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: done == null ? null : _next,
                        child: Text(isLast ? 'Finish' : 'Next'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
