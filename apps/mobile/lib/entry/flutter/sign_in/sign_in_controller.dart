import 'package:flutter/foundation.dart';

import '../../../domain/entities/cloud_account.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/repositories/access_token_store.dart';
import '../../../domain/repositories/password_sign_in.dart';
import '../../../use_cases/decode_cloud_account.dart';
import '../../../use_cases/register_live_updates.dart';
import '../../../use_cases/save_access_token.dart';
import '../../../use_cases/sign_in_with_password.dart';

enum SignInMode { email, token }

/// State of the sign-in screen. E-mail sign-in is the default; the token form
/// is one tap away: decode the token, let the user confirm the host
/// (threats T2), then verify and save.
class SignInController extends ChangeNotifier {
  SignInController({
    required this.decodeCloudAccount,
    required this.saveAccessToken,
    required this.store,
    required this.passwordSignInFactory,
    this.registerLiveUpdates,
    Uri? defaultSignInServer,
    required this.onSignedIn,
  }) : defaultSignInServer = defaultSignInServer ?? suplaCloud {
    _loadInstallId();
  }

  final DecodeCloudAccount decodeCloudAccount;
  final SaveAccessToken saveAccessToken;
  final AccessTokenStore store;

  /// Builds a fresh client for each e-mail sign-in attempt.
  final PasswordSignIn Function() passwordSignInFactory;
  final Uri defaultSignInServer;

  /// Builds the live-updates registration for one e-mail sign-in; null skips it.
  final RegisterLiveUpdates Function()? registerLiveUpdates;
  final void Function(CloudAccount account) onSignedIn;

  SignInMode mode = SignInMode.email;

  /// The install id for the footer; null until loaded.
  String? installId;

  /// The "Other server" field is open.
  bool otherServer = false;

  String _email = '';
  String _password = '';
  String _server = '';
  bool _disposed = false;
  String _token = '';
  String _manualUrl = '';

  /// The decoded account awaiting confirmation; null until decoded.
  CloudAccount? pending;

  /// The token has no cloud address, so the URL field is shown.
  bool needsUrl = false;

  /// A token verification or e-mail sign-in request is in flight.
  bool busy = false;

  /// User-facing failure text; never contains the token or the password.
  String? error;

  String get email => _email;

  /// The controller's copy of the password; cleared on success and dispose.
  String get password => _password;

  /// The host that receives the e-mail and password; null while the
  /// "Other server" address is empty or unparseable.
  String? get serverHost => _serverUri()?.host;

  bool get canSignIn =>
      !busy && _email.isNotEmpty && _password.isNotEmpty && serverHost != null;

  void setMode(SignInMode value) {
    mode = value;
    error = null;
    notifyListeners();
  }

  void setEmail(String value) {
    _email = value.trim();
    notifyListeners();
  }

  void setPassword(String value) {
    _password = value;
    notifyListeners();
  }

  void setServer(String value) {
    _server = value.trim();
    notifyListeners();
  }

  void showOtherServer() {
    otherServer = true;
    notifyListeners();
  }

  /// Signs in with e-mail and password, then calls [onSignedIn].
  Future<void> signInWithPassword() async {
    if (!canSignIn) return;
    busy = true;
    error = null;
    notifyListeners();
    final client = passwordSignInFactory();
    try {
      final account = await SignInWithPassword(
        client,
        store,
        decodeCloudAccount,
        saveAccessToken,
      )(_serverUri()!, _email, _password);
      try {
        await registerLiveUpdates?.call()(
          account,
          _serverUri()!,
          _email,
          _password,
        );
      } on Object {
        // Sign-in stays successful; the app polls.
      } finally {
        _password = '';
      }
      busy = false;
      notifyListeners();
      onSignedIn(account);
      return;
    } on SignInRefused catch (e) {
      error = switch (e.reason) {
        SignInRefusal.wrongCredentials => 'Wrong e-mail or password.',
        SignInRefusal.locked =>
          'Too many failed attempts. Supla Cloud blocks sign-in for this '
              'e-mail for 20 minutes.',
        SignInRefusal.notConfirmed =>
          'This Supla account is not activated yet. Open the link in the '
              'e-mail from Supla.',
      };
    } on CloudMismatch catch (e) {
      error = e.message;
    } on MissingScopes catch (e) {
      error =
          'Supla Cloud gave the new token fewer permissions than needed: '
          '${(e.missing.toList()..sort()).join(', ')}.';
    } on DomainError catch (e) {
      error = e.message;
    } catch (_) {
      // Fixed text: the raw error could carry the password (threats T1).
      error = 'Could not sign in';
    } finally {
      client.close();
    }
    busy = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _password = '';
    super.dispose();
  }

  Uri? _serverUri() {
    if (!otherServer) return defaultSignInServer;
    try {
      return parseCloudUrl(
        _server,
        allowCleartext: decodeCloudAccount.allowCleartext,
      );
    } on Exception {
      return null;
    }
  }

  Future<void> _loadInstallId() async {
    try {
      final id = await store.installId();
      if (_disposed) return;
      installId = id;
      notifyListeners();
    } on Object {
      // The footer just omits the id.
    }
  }

  void setToken(String value) {
    _token = value.trim();
    _reset();
  }

  void setManualUrl(String value) {
    _manualUrl = value.trim();
    _reset();
  }

  /// Decodes the host locally; sends no request.
  void decode() {
    if (_token.isEmpty) {
      pending = null;
      error = 'Paste your access token first.';
      notifyListeners();
      return;
    }
    final url = _manualUrl.isEmpty ? null : _manualUrl;
    try {
      pending = decodeCloudAccount(_token, manualUrl: url);
      error = null;
    } on SuspiciousAddress {
      // user@host URLs hide the real host behind a familiar name (T2).
      pending = null;
      error = "This token's address looks suspicious";
    } on UrlNeeded {
      pending = null;
      needsUrl = true;
      error = url == null
          ? 'This token carries no cloud address. Enter the cloud URL.'
          : 'Enter a valid cloud URL starting with https://';
    } on CleartextRejected {
      pending = null;
      error = 'Only https:// cloud URLs are accepted.';
    }
    notifyListeners();
  }

  /// Verifies and saves the confirmed account, then calls [onSignedIn].
  Future<void> confirm() async {
    final account = pending;
    if (account == null || busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await saveAccessToken(account);
      busy = false;
      notifyListeners();
      onSignedIn(account);
      return;
    } on MissingScopes catch (e) {
      error = missingScopesText(e);
    } on DomainError catch (e) {
      error = e.message;
    } catch (_) {
      // Fixed text: the raw error could carry the token (threats T1).
      error = 'Could not sign in';
    }
    busy = false;
    notifyListeners();
  }

  void _reset() {
    pending = null;
    error = null;
    notifyListeners();
  }
}
