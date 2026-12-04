import 'package:flutter/material.dart';

import '../../../domain/errors/errors.dart';
import '../../../use_cases/rename_channel.dart';

/// Asks for a new caption and calls [onSave] with the trimmed text. Errors
/// show under the field and keep the dialog open; `Unauthorized` closes it.
class RenameDialog extends StatefulWidget {
  const RenameDialog({super.key, required this.caption, required this.onSave});

  final String caption;
  final Future<void> Function(String caption) onSave;

  @override
  State<RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<RenameDialog> {
  late final _text = TextEditingController(text: widget.caption);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid {
    final trimmed = _text.text.trim();
    return trimmed.isNotEmpty &&
        trimmed.runes.length <= RenameChannel.maxLength &&
        trimmed != widget.caption;
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_text.text.trim());
      if (mounted) Navigator.of(context).pop();
    } on Unauthorized {
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = switch (e) {
          Conflict() => 'The cloud rejected the change.',
          InvalidCaption() => 'Use 1 to 100 characters.',
          DomainError(:final message) => message,
          _ => throw e,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _text,
          autofocus: true,
          enabled: !_saving,
          maxLength: RenameChannel.maxLength,
          decoration: InputDecoration(errorText: _error),
          onChanged: (_) => setState(() {}),
        ),
        if (_saving) const LinearProgressIndicator(),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: _saving || !_valid ? null : _save,
        child: const Text('Save'),
      ),
    ],
  );
}
