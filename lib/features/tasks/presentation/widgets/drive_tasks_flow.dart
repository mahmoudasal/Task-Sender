import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../../settings/presentation/widgets/settings_dialogs.dart';
import 'tasks_download_dialog.dart';

/// Asks for the Drive link (pre-filled from the build config), downloads
/// and unpacks the tasks, then refreshes settings. Returns true on success.
Future<bool> downloadTasksFromDriveFlow(BuildContext context) async {
  final settings = context.read<SettingsCubit>();
  final link = await showTasksLinkDialog(
    context,
    initial: AppConfig.tasksDriveLink.isEmpty ? null : AppConfig.tasksDriveLink,
  );
  if (link == null || !context.mounted) return false;
  final ok = await showTasksDownloadDialog(context, link: link);
  if (ok) await settings.load();
  return ok;
}

/// Re-downloads the tasks from the saved Drive link.
Future<bool> updateTasksFromDriveFlow(BuildContext context) async {
  final settings = context.read<SettingsCubit>();
  final ok = await showTasksDownloadDialog(context);
  if (ok) await settings.load();
  return ok;
}
