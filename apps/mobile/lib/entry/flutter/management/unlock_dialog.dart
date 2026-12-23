import 'package:flutter/material.dart';

import '../../../domain/entities/personal_token.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/repositories/password_sign_in.dart';
import '../sign_in/sign_in_texts.dart';
import 'management_lock.dart';

/// The current management session, or the one the user unlocks now; null when
/// they cancel or the signed-in session ends.
Future<WebappSession?> ensureUnlocked(
  BuildContext context,
  ManagementLock lock,
) async =>
    lock.session ??
    await showDialog<WebappSession>(
      context: context,
      builder: (_) => UnlockDialog(lock: lock),
    );

/// Asks for e-mail and password and pops the unlocked session. It cannot be
/// dismissed while a request runs, so a cancelled attempt can never unlock.
class UnlockDialog extends StatefulWidget {
  const UnlockDialog({super.key, required this.lock});

  final ManagementLock lock;

  @override
  State<UnlockDialog> createState() => _UnlockDialogState();
}

class _UnlockDialogState extends State<UnlockDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    // Runs however the dialog closes, also when its route is removed.
    _password.clear();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _filled =>
      _email.text.trim().isNotEmpty && _password.text.isNotEmpty;

  Future<void> _unlock() async {
    // A second tap can arrive before the button is rebuilt as disabled.
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _close(await widget.lock.unlock(_email.text.trim(), _password.text));
    } on Unauthorized {
      _close(null);
    } on SignInRefused catch (e) {
      _show(signInRefusedText(e));
    } on WrongAccount catch (e) {
      _show(e.message);
    } on DomainError catch (e) {
      _show(e.message);
    } catch (_) {
      // Fixed text: the raw error could carry the password (threats T1).
      _show('Could not unlock');
    }
  }

  /// Pops nothing when the session's end has already replaced the stack.
  void _close(WebappSession? session) {
    if (mounted && ModalRoute.of(context)!.isCurrent) {
      Navigator.of(context).pop(session);
    }
  }

  void _show(String error) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      scrollable: true,
      title: const Text('Unlock management'),
      content: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your e-mail and password will be sent to ${widget.lock.host}. '
              'Changes stay unlocked for about 20 minutes.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'E-mail'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              enabled: !_busy,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Password'),
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _busy || !_filled ? null : _unlock,
          child: const Text('Unlock'),
        ),
      ],
    ),
  );
}
