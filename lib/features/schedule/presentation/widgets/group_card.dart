import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/date_labels.dart';
import '../../../../core/utils/file_names.dart';
import '../../domain/usecases/schedule_usecases.dart';

class GroupCard extends StatelessWidget {
  final GroupOverview overview;
  final bool highlighted;
  final VoidCallback onTap;

  const GroupCard({
    super.key,
    required this.overview,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final group = overview.group;
    final last = overview.lastSent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Card(
        color: highlighted ? scheme.primaryContainer : null,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  child: Text(
                    group.time.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.course, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        last == null
                            ? 'Nothing sent yet'
                            : 'Last: ${withoutPdfExtension(last.sessionFile)}'
                                  ' · ${shortDateLabel(last.sentAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
