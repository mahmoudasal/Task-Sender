import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../../settings/presentation/pages/settings_page.dart';
import '../../../tasks/domain/entities/task_entities.dart';
import '../cubit/send_cubit.dart';
import '../cubit/send_state.dart';

/// Preview & send. Pops with `true` once the send is saved to history.
class SendPage extends StatelessWidget {
  final Group group;
  final TaskFile task;
  const SendPage({super.key, required this.group, required this.task});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<SendCubit>()..start(group, task),
      child: const SendView(),
    );
  }
}

class SendView extends StatefulWidget {
  const SendView({super.key});

  @override
  State<SendView> createState() => _SendViewState();
}

class _SendViewState extends State<SendView> {
  late final TextEditingController _caption;
  bool _captionInitialized = false;

  @override
  void initState() {
    super.initState();
    _caption = TextEditingController();
    _initCaption(context.read<SendCubit>().state);
  }

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  void _initCaption(SendState state) {
    if (!_captionInitialized && state is SendReady) {
      _caption.text = state.info.initialCaption;
      _captionInitialized = true;
    }
  }

  Future<void> _onState(BuildContext context, SendState state) async {
    _initCaption(state);
    final cubit = context.read<SendCubit>();
    switch (state) {
      case SendAwaitingConfirmation(:final fellBack):
        if (fellBack) {
          showSnack(
            context,
            'WhatsApp could not open the chat directly, so it asked you to '
            'pick the chat.',
          );
        }
        final sent = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Did you send it?'),
            content: const Text(
              'Tap Yes if you pressed send in WhatsApp. It will be saved to '
              'history.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('No'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Yes'),
              ),
            ],
          ),
        );
        await cubit.confirm(sent: sent ?? false);
      case SendFailed(:final message, :final needsFolder):
        showSnack(
          context,
          message,
          action: needsFolder
              ? SnackBarAction(
                  label: 'Settings',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsPage(),
                    ),
                  ),
                )
              : null,
        );
      case SendSaveFailed(:final message):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              duration: const Duration(days: 1),
              action: SnackBarAction(
                label: 'Retry',
                onPressed: cubit.retrySave,
              ),
            ),
          );
      case SendSaved():
        Navigator.of(context).pop(true);
      case SendLoading() || SendSetupError() || SendReady() || SendInProgress():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Preview & send')),
      body: BlocConsumer<SendCubit, SendState>(
        listener: _onState,
        builder: (context, state) => switch (state) {
          SendLoading() || SendSaved() => const LoadingView(),
          SendSetupError(:final message) => MessageView.error(
            title: 'Not ready to send',
            message: message,
            actionLabel: 'Open settings',
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
          SendReady(:final info) ||
          SendInProgress(:final info) ||
          SendAwaitingConfirmation(:final info) ||
          SendFailed(:final info) ||
          SendSaveFailed(:final info) => _Form(
            info: info,
            caption: _caption,
            busy: state is SendInProgress,
          ),
        },
      ),
    );
  }
}

class _Form extends StatelessWidget {
  final SendInfo info;
  final TextEditingController caption;
  final bool busy;

  const _Form({required this.info, required this.caption, required this.busy});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<SendCubit>();

    // WhatsApp often drops the text of a document share, so the caption is
    // also put on the clipboard for a one-tap Paste.
    // Best effort: copying must never block or break the send.
    Future<void> send({bool forceShareSheet = false}) {
      final text = caption.text;
      unawaited(
        Clipboard.setData(ClipboardData(text: text)).catchError((Object _) {}),
      );
      return cubit.send(text, forceShareSheet: forceShareSheet);
    }

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.picture_as_pdf_outlined),
                        title: Text(info.fileName),
                        subtitle: Text(
                          'To +${info.recipientNumber} · ${info.appLabel}',
                        ),
                      ),
                      for (final name in info.attachmentNames)
                        ListTile(
                          leading: const Icon(Icons.videocam_outlined),
                          title: Text(name),
                          subtitle: const Text(
                            'WhatsApp opens again for it after the PDF',
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: caption,
                  minLines: 4,
                  maxLines: 10,
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: 'Caption'),
                ),
                const SizedBox(height: 8),
                Text(
                  'WhatsApp opens with the files attached. The caption is also '
                  'copied: if WhatsApp does not show it, long-press the message '
                  'box, tap Paste, then send.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : send,
                  icon: busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text('Send via ${info.appLabel}'),
                ),
                TextButton(
                  onPressed: busy ? null : () => send(forceShareSheet: true),
                  child: const Text('Pick the chat myself'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
