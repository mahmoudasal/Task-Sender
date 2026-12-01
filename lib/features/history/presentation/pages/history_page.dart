import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../domain/entities/history_entry.dart';
import '../cubit/history_cubit.dart';
import '../cubit/history_state.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<HistoryCubit>()..load(),
      child: const _HistoryView(),
    );
  }
}

class _HistoryView extends StatelessWidget {
  const _HistoryView();

  Future<void> _export(BuildContext context) async {
    final error = await context.read<HistoryCubit>().exportCsv();
    if (error != null && context.mounted) showSnack(context, error);
  }

  Future<void> _delete(BuildContext context, HistoryEntry entry) async {
    final cubit = context.read<HistoryCubit>();
    final error = await cubit.delete(entry);
    if (!context.mounted) return;
    if (error != null) {
      showSnack(context, error);
      return;
    }
    showSnack(
      context,
      'Deleted ${entry.sessionFile}',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => cubit.undoDelete(entry),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Export CSV',
            icon: const Icon(Icons.ios_share),
            onPressed: () => _export(context),
          ),
        ],
      ),
      body: BlocBuilder<HistoryCubit, HistoryState>(
        builder: (context, state) => switch (state) {
          HistoryLoading() => const LoadingView(),
          HistoryError(:final message) => MessageView.error(
            title: 'Can\'t load history',
            message: message,
            actionLabel: 'Retry',
            onAction: () => context.read<HistoryCubit>().load(),
          ),
          HistoryLoaded() => Column(
            children: [
              if (state.groupKeys.isNotEmpty) _Filters(state: state),
              Expanded(
                child: state.entries.isEmpty
                    ? MessageView(
                        icon: Icons.history,
                        title: state.filter.isEmpty
                            ? 'Nothing sent yet'
                            : 'No entries for this filter',
                      )
                    : ListView.separated(
                        itemCount: state.entries.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final entry = state.entries[i];
                          return Dismissible(
                            key: ValueKey(entry.id),
                            direction: DismissDirection.endToStart,
                            background: const _DeleteBackground(),
                            onDismissed: (_) => _delete(context, entry),
                            child: _EntryTile(entry: entry),
                          );
                        },
                      ),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  final HistoryLoaded state;
  const _Filters({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HistoryCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String?>(
              initialValue: state.filter.groupKey,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Group',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem(child: Text('All groups')),
                for (final key in state.groupKeys)
                  DropdownMenuItem(
                    value: key,
                    child: Text(
                      GroupKey.describe(key),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) => cubit.setFilter(
                HistoryFilter(groupKey: v, course: state.filter.course),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonFormField<String?>(
              initialValue: state.filter.course,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Course',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem(child: Text('All courses')),
                for (final c in state.courses)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (v) => cubit.setFilter(
                HistoryFilter(groupKey: state.filter.groupKey, course: v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final HistoryEntry entry;
  const _EntryTile({required this.entry});

  static final DateFormat _format = DateFormat(
    'EEE d MMM yyyy · h:mm a',
    'en_US',
  );

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.picture_as_pdf_outlined),
      title: Text(entry.sessionFile),
      subtitle: Text(
        '${GroupKey.describe(entry.groupKey)} · ${entry.level}\n'
        '${_format.format(entry.sentAt)}',
      ),
      isThreeLine: true,
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.errorContainer,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
    );
  }
}
