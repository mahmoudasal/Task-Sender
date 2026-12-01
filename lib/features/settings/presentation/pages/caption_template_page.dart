import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/state_views.dart';
import '../../../sending/domain/caption_templater.dart';
import '../../domain/entities/app_settings.dart';
import '../cubit/settings_cubit.dart';

class CaptionTemplatePage extends StatefulWidget {
  const CaptionTemplatePage({super.key});

  @override
  State<CaptionTemplatePage> createState() => _CaptionTemplatePageState();
}

class _CaptionTemplatePageState extends State<CaptionTemplatePage> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: context.read<SettingsCubit>().settings.captionTemplate,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _insert(String placeholder) {
    final sel = _controller.selection;
    final text = _controller.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _controller.value = TextEditingValue(
      text: text.replaceRange(start, end, placeholder),
      selection: TextSelection.collapsed(offset: start + placeholder.length),
    );
  }

  Future<void> _save() async {
    final error = await context.read<SettingsCubit>().setCaptionTemplate(
      _controller.text,
    );
    if (!mounted) return;
    if (error != null) {
      showSnack(context, error);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Caption template'),
        actions: [
          TextButton(
            onPressed: () =>
                _controller.text = AppSettings.defaultCaptionTemplate,
            child: const Text('Reset'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(labelText: 'Template'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in CaptionTemplater.placeholders)
                ActionChip(label: Text(p), onPressed: () => _insert(p)),
            ],
          ),
          const SizedBox(height: 24),
          Text('Preview', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => Text(
                  context.read<SettingsCubit>().previewCaption(
                    _controller.text,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '{date} is the date of the group\'s nearest class day '
            '(today if the class is today).',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(onPressed: _save, child: const Text('Save')),
        ),
      ),
    );
  }
}
