import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/app_settings.dart';
import '../../domain/validators/recipient_number.dart';

/// Asks for the recipient number. Returns the typed text, or null.
Future<String?> showRecipientNumberDialog(
  BuildContext context, {
  String? initial,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RecipientDialog(initial: initial),
  );
}

class _RecipientDialog extends StatefulWidget {
  final String? initial;
  const _RecipientDialog({this.initial});

  @override
  State<_RecipientDialog> createState() => _RecipientDialogState();
}

class _RecipientDialogState extends State<_RecipientDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = validateRecipientNumber(
      normalizeRecipientNumber(_controller.text),
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('WhatsApp number'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s\-]')),
        ],
        decoration: InputDecoration(
          hintText: '201012345678',
          helperText: 'Country code first, digits only',
          errorText: _error,
          prefixIcon: const Icon(Icons.phone_outlined),
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

/// Lets the user choose among installed WhatsApp apps.
Future<WhatsAppApp?> showWhatsAppAppDialog(
  BuildContext context, {
  required List<WhatsAppApp> installed,
  WhatsAppApp? selected,
}) {
  return showDialog<WhatsAppApp>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Send with'),
      children: installed.isEmpty
          ? const [
              Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Text(
                  'Neither WhatsApp nor WhatsApp Business is installed.',
                ),
              ),
            ]
          : [
              for (final app in installed)
                ListTile(
                  leading: Icon(
                    app == selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(app.label),
                  onTap: () => Navigator.of(context).pop(app),
                ),
            ],
    ),
  );
}

/// Lets the user pick their name from the sheet.
Future<String?> showInstructorDialog(
  BuildContext context, {
  required List<String> instructors,
  String? selected,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Who are you?'),
      children: [
        for (final name in instructors)
          ListTile(
            leading: Icon(
              name == selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
            ),
            title: Text(name),
            onTap: () => Navigator.of(context).pop(name),
          ),
      ],
    ),
  );
}
