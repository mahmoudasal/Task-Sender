import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../history/presentation/pages/history_page.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../tasks/presentation/pages/task_picker_page.dart';
import '../../domain/usecases/schedule_usecases.dart';
import '../cubit/my_groups_cubit.dart';
import '../cubit/my_groups_state.dart';
import '../widgets/group_card.dart';

class MyGroupsPage extends StatelessWidget {
  const MyGroupsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<MyGroupsCubit>()..load(),
      child: const _MyGroupsView(),
    );
  }
}

class _MyGroupsView extends StatelessWidget {
  const _MyGroupsView();

  Future<void> _open(BuildContext context, Widget page) async {
    final cubit = context.read<MyGroupsCubit>();
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    await cubit.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Groups'),
        actions: [
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history),
            onPressed: () => _open(context, const HistoryPage()),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(context, const SettingsPage()),
          ),
        ],
      ),
      body: BlocBuilder<MyGroupsCubit, MyGroupsState>(
        builder: (context, state) => switch (state) {
          MyGroupsInitial() || MyGroupsLoading() => const LoadingView(),
          MyGroupsError(:final message) => MessageView.error(
            title: 'Can\'t show your groups',
            message: message,
            actionLabel: 'Open settings',
            onAction: () => _open(context, const SettingsPage()),
          ),
          MyGroupsLoaded(:final data) when data.isEmpty => MessageView(
            icon: Icons.event_busy_outlined,
            title: 'No groups found',
            message:
                'Your regular schedule has no classes. Re-import the '
                'sheet or pick another name in Settings.',
            actionLabel: 'Open settings',
            onAction: () => _open(context, const SettingsPage()),
          ),
          MyGroupsLoaded(:final data) => RefreshIndicator(
            onRefresh: () => context.read<MyGroupsCubit>().load(silent: true),
            child: _GroupsList(
              data: data,
              onTap: (g) => _open(context, TaskPickerPage(group: g.group)),
            ),
          ),
        },
      ),
    );
  }
}

class _GroupsList extends StatelessWidget {
  final MyGroups data;
  final ValueChanged<GroupOverview> onTap;
  const _GroupsList({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      _DayHeader('Today · ${data.today.label}', highlighted: true),
      if (data.todayGroups.isEmpty)
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('No classes today.'),
        ),
      for (final g in data.todayGroups)
        GroupCard(overview: g, highlighted: true, onTap: () => onTap(g)),
      for (final MapEntry(key: day, value: groups)
          in data.otherDays.entries) ...[
        _DayHeader(day.label),
        for (final g in groups) GroupCard(overview: g, onTap: () => onTap(g)),
      ],
      const SizedBox(height: 24),
    ];
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: children.length,
      itemBuilder: (_, i) => children[i],
    );
  }
}

class _DayHeader extends StatelessWidget {
  final String text;
  final bool highlighted;
  const _DayHeader(this.text, {this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: highlighted
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
