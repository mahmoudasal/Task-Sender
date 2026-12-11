import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/utils/date_labels.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../../sending/presentation/pages/send_page.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../domain/entities/task_entities.dart';
import '../cubit/task_picker_cubit.dart';
import '../cubit/task_picker_state.dart';

class TaskPickerPage extends StatelessWidget {
  final Group group;
  const TaskPickerPage({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<TaskPickerCubit>()..start(group),
      child: _TaskPickerView(group: group),
    );
  }
}

class _TaskPickerView extends StatelessWidget {
  final Group group;
  const _TaskPickerView({required this.group});

  Future<void> _repickFolder(BuildContext context) async {
    final cubit = context.read<TaskPickerCubit>();
    final error = await context.read<SettingsCubit>().pickTasksFolder();
    if (!context.mounted) return;
    if (error != null) {
      showSnack(context, error);
    } else {
      await cubit.rescan();
    }
  }

  Future<void> _openSend(BuildContext context, TaskFile task) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SendPage(group: group, task: task),
      ),
    );
    if (sent == true && context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(group.course),
            Text(
              '${group.day.label} · ${group.time.label}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Rescan folder',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<TaskPickerCubit>().rescan(),
          ),
        ],
      ),
      body: BlocBuilder<TaskPickerCubit, TaskPickerState>(
        builder: (context, state) => switch (state) {
          TaskPickerLoading() => const LoadingView(),
          TaskPickerError(:final message, :final needsFolder) =>
            MessageView.error(
              title: 'Can\'t open the tasks folder',
              message: message,
              actionLabel: needsFolder ? 'Pick folder' : 'Retry',
              onAction: needsFolder
                  ? () => _repickFolder(context)
                  : () => context.read<TaskPickerCubit>().rescan(),
            ),
          TaskPickerReady() when state.courses.isEmpty => MessageView(
            icon: Icons.folder_off_outlined,
            title: 'No course folders',
            message: 'Expected: Tasks / <Course> / <Level> / <session>.pdf',
            actionLabel: 'Pick another folder',
            onAction: () => _repickFolder(context),
          ),
          TaskPickerReady() => _Picker(
            state: state,
            onSessionTap: (s) => _openSend(context, state.taskFor(s)),
            onRepickFolder: () => _repickFolder(context),
          ),
        },
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  final TaskPickerReady state;
  final ValueChanged<FolderItem> onSessionTap;
  final VoidCallback onRepickFolder;
  const _Picker({
    required this.state,
    required this.onSessionTap,
    required this.onRepickFolder,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<TaskPickerCubit>();
    final theme = Theme.of(context);
    final sessions = state.sessions;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _ChipSection(
            label: 'Course',
            items: state.courses,
            selected: state.course,
            onSelected: cubit.selectCourse,
          ),
        ),
        if (state.course != null)
          SliverToBoxAdapter(
            child: state.loadingLevels
                ? const _InlineLoading()
                : (state.levels?.isEmpty ?? false)
                ? const _InlineNote('No level folders in this course.')
                : _ChipSection(
                    label: 'Level',
                    items: state.levels ?? const [],
                    selected: state.level,
                    onSelected: cubit.selectLevel,
                  ),
          ),
        if (state.listError != null)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _InlineNote(state.listError!, error: true),
                if (state.listErrorNeedsFolder)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextButton(
                      onPressed: onRepickFolder,
                      child: const Text('Pick folder again'),
                    ),
                  ),
              ],
            ),
          ),
        if (state.level != null) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text('Session', style: theme.textTheme.labelLarge),
            ),
          ),
          if (state.loadingSessions)
            const SliverToBoxAdapter(child: _InlineLoading())
          else if (sessions != null && sessions.isEmpty)
            const SliverToBoxAdapter(
              child: _InlineNote('No PDF files in this level.'),
            )
          else if (sessions != null)
            SliverList.builder(
              itemCount: sessions.length,
              itemBuilder: (context, i) {
                final session = sessions[i];
                final sentAt =
                    state.sentFiles[state.taskFor(session).relativePath];
                return ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(session.name),
                  subtitle: session.hasVideo
                      ? const Row(
                          children: [
                            Icon(Icons.videocam_outlined, size: 16),
                            SizedBox(width: 4),
                            Text('+ video, sent together'),
                          ],
                        )
                      : null,
                  trailing: sentAt == null
                      ? const Icon(Icons.chevron_right)
                      : _SentBadge(sentAt),
                  onTap: () => onSessionTap(session),
                );
              },
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _ChipSection extends StatelessWidget {
  final String label;
  final List<FolderItem> items;
  final FolderItem? selected;
  final ValueChanged<FolderItem> onSelected;

  const _ChipSection({
    required this.label,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in items)
                ChoiceChip(
                  label: Text(item.name),
                  selected: item == selected,
                  onSelected: (_) => onSelected(item),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SentBadge extends StatelessWidget {
  final DateTime sentAt;
  const _SentBadge(this.sentAt);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Sent ✓ ${shortDateLabel(sentAt)}',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: scheme.onTertiaryContainer),
      ),
    );
  }
}

class _InlineLoading extends StatelessWidget {
  const _InlineLoading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _InlineNote extends StatelessWidget {
  final String text;
  final bool error;
  const _InlineNote(this.text, {this.error = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Text(
        text,
        style: TextStyle(color: error ? scheme.error : scheme.onSurfaceVariant),
      ),
    );
  }
}
