import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../use_cases/decode_cloud_account.dart';
import 'sign_in_controller.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.controller,
    this.allowOtherServer = true,
  });

  final SignInController controller;

  /// False hides the "Other server" button.
  final bool allowOtherServer;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _token = TextEditingController();
  final _url = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _server = TextEditingController();

  SignInController get _c => widget.controller;

  @override
  void dispose() {
    _token.dispose();
    _url.dispose();
    _email.dispose();
    _password.dispose();
    _server.dispose();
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

  String _footerSignIn() {
    final id = _c.installId;
    return 'Signing in with e-mail adds an access token named '
        '${id == null ? 'Ostoja' : 'Ostoja · $id'} to your Supla Cloud '
        'account (Security > Personal access tokens). Signing out keeps it '
        'there until you sign in with e-mail again on this phone, or revoke '
        'it.';
  }

  /// The §5.5 text for the "Other server" field, or null when it is valid
  /// or still empty.
  String? _serverError() {
    final text = _server.text.trim();
    if (text.isEmpty) return null;
    try {
      parseCloudUrl(text, allowCleartext: _c.decodeCloudAccount.allowCleartext);
      return null;
    } on SuspiciousAddress {
      return 'This server address looks suspicious';
    } on CleartextRejected {
      return 'Only https:// server URLs are accepted.';
    } on UrlNeeded {
      return 'Enter a valid server URL starting with https://';
    }
  }

  Future<void> _signInWithPassword() async {
    await _c.signInWithPassword();
    if (mounted && _c.password.isEmpty) _password.clear();
  }

  List<Widget> _emailForm(BuildContext context) {
    final host = _c.serverHost;
    return [
      AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'E-mail'),
              onChanged: _c.setEmail,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              autofillHints: const [AutofillHints.password],
              decoration: const InputDecoration(labelText: 'Password'),
              onChanged: _c.setPassword,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (!_c.otherServer) ...[
        Text('Server: ${_c.defaultSignInServer.host}'),
        if (widget.allowOtherServer)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _c.showOtherServer,
              child: const Text('Other server'),
            ),
          ),
      ] else
        TextField(
          controller: _server,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: InputDecoration(
            labelText: 'Server URL',
            errorText: _serverError(),
          ),
          onChanged: _c.setServer,
        ),
      const SizedBox(height: 12),
      if (host != null)
        Text(
          'Your e-mail and password will be sent to $host. For live updates, '
          "your password is also sent once to your account's Supla server.",
        ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _c.canSignIn ? _signInWithPassword : null,
        child: const Text('Sign in'),
      ),
      TextButton(
        onPressed: () => _c.setMode(SignInMode.token),
        child: const Text('Sign in with an access token instead'),
      ),
      ..._error(context),
    ];
  }

  List<Widget> _error(BuildContext context) => [
    if (_c.error != null) ...[
      const SizedBox(height: 12),
      Text(
        _c.error!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ],
  ];

  List<Widget> _tokenForm(BuildContext context) {
    final pending = _c.pending;
    return [
      const Text(
        'Paste a personal access token from your Supla Cloud account.',
      ),
      const SizedBox(height: 4),
      const Text(
        'Make a token with Channels: Read, Modification, Action execution; '
        'Locations: Read; Scenes: Read, Action execution; '
        'Channel groups: Read, Action execution; '
        'Schedules: Read, Modification; I/O Devices: Read; '
        'Client’s Apps: Read; Access Identifiers: Read; Account: Read',
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _token,
        obscureText: true,
        enableSuggestions: false,
        autocorrect: false,
        decoration: const InputDecoration(labelText: 'Access token'),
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
          decoration: const InputDecoration(labelText: 'Cloud URL'),
          onChanged: _c.setManualUrl,
        ),
      ],
      const SizedBox(height: 12),
      if (pending == null)
        FilledButton(onPressed: _c.decode, child: const Text('Continue'))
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
      TextButton(
        onPressed: () => _c.setMode(SignInMode.email),
        child: const Text('Sign in with e-mail instead'),
      ),
      ..._error(context),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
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
                            if (_c.mode == SignInMode.email)
                              ..._emailForm(context)
                            else
                              ..._tokenForm(context),
                            const SizedBox(height: 24),
                            Text(_footerSignIn()),
                            const SizedBox(height: 8),
                            const Text(
                              'To revoke a token, open the Supla Cloud web UI under '
                              'Security > Personal access tokens.',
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
