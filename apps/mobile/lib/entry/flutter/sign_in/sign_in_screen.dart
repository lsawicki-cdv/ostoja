import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'sign_in_controller.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.controller});

  final SignInController controller;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _token = TextEditingController();
  final _url = TextEditingController();

  SignInController get _c => widget.controller;

  @override
  void dispose() {
    _token.dispose();
    _url.dispose();
    super.dispose();
  }

  /// Fills the field and clears the clipboard so the token does not linger
  /// (threats T1). Typing or keyboard paste leaves the clipboard alone.
  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.isEmpty) return;
    if (mounted) _token.text = text.trim();
    await Clipboard.setData(const ClipboardData(text: ''));
    if (!mounted) return;
    _c
      ..setToken(text)
      ..decode();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final pending = _c.pending;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Ostoja',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Paste a personal access token from your Supla Cloud account.',
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Make a token with Channels: Read, Modification, '
                              'Action execution and Locations: Read',
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _token,
                              obscureText: true,
                              enableSuggestions: false,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                labelText: 'Access token',
                              ),
                              onChanged: _c.setToken,
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton(
                                onPressed: _paste,
                                child: const Text('Paste token'),
                              ),
                            ),
                            if (_c.needsUrl) ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: _url,
                                keyboardType: TextInputType.url,
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'Cloud URL',
                                ),
                                onChanged: _c.setManualUrl,
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (pending == null)
                              FilledButton(
                                onPressed: _c.decode,
                                child: const Text('Continue'),
                              )
                            else ...[
                              Text(
                                'Sign in to ${pending.baseUrl.host}?',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const Text('The token will be sent to:'),
                              Text(pending.baseUrl.toString()),
                              const SizedBox(height: 8),
                              FilledButton(
                                onPressed: _c.busy ? null : _c.confirm,
                                child: const Text('Confirm and sign in'),
                              ),
                            ],
                            if (_c.error != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _c.error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            const Text(
                              'To revoke a token, open the Supla Cloud web UI under '
                              'Security → Personal access tokens.',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
