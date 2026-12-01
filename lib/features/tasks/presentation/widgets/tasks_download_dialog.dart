import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../domain/entities/tasks_progress.dart';
import '../cubit/tasks_download_cubit.dart';
import '../cubit/tasks_download_state.dart';

/// Downloads the tasks .zip (from [link], or the saved link when null) and
/// shows progress. Returns true when the tasks are ready to use.
Future<bool> showTasksDownloadDialog(BuildContext context, {String? link}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BlocProvider(
      create: (_) => getIt<TasksDownloadCubit>()..start(link),
      child: const _TasksDownloadDialog(),
    ),
  ).then((ok) => ok ?? false);
}

class _TasksDownloadDialog extends StatelessWidget {
  const _TasksDownloadDialog();

  static String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  static String _statusText(TasksDownloadState state) => switch (state) {
    TasksDownloadInProgress(progress: FolderScanning(:final foldersRead)) =>
      'Reading the Drive folder… ($foldersRead folders)',
    TasksDownloadInProgress(
      progress: FolderDownloadProgress(:final filesDone, :final filesTotal),
    ) =>
      'Downloading $filesDone of $filesTotal files',
    TasksDownloadInProgress(
      progress: ZipDownloadProgress(
        :final receivedBytes,
        totalBytes: final int total,
      ),
    ) =>
      '${_mb(receivedBytes)} of ${_mb(total)} MB',
    TasksDownloadInProgress(
      progress: ZipDownloadProgress(:final receivedBytes),
    ) =>
      '${_mb(receivedBytes)} MB',
    TasksDownloadInProgress(progress: ZipExtracting()) =>
      'Unpacking on the phone…',
    _ => 'Connecting to Google Drive…',
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TasksDownloadCubit, TasksDownloadState>(
      builder: (context, state) => switch (state) {
        TasksDownloadIdle() || TasksDownloadInProgress() => AlertDialog(
          title: const Text('Downloading tasks'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: state is TasksDownloadInProgress ? state.fraction : null,
              ),
              const SizedBox(height: 12),
              Text(_statusText(state)),
              const SizedBox(height: 4),
              Text(
                'Keep the app open. This is needed only once; afterwards '
                'sending works offline.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        TasksDownloadDone(:final folderName) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline),
          title: const Text('Tasks ready'),
          content: Text('"$folderName" is saved on this phone.'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Done'),
            ),
          ],
        ),
        TasksDownloadFailed(:final message) => AlertDialog(
          icon: const Icon(Icons.error_outline),
          title: const Text('Download failed'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Close'),
            ),
          ],
        ),
      },
    );
  }
}
