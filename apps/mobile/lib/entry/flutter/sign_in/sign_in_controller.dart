import 'package:flutter/foundation.dart';

import '../../../domain/entities/cloud_account.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/decode_cloud_account.dart';
import '../../../use_cases/save_access_token.dart';

/// State of the sign-in screen: decode the token, let the user confirm the
/// host (threats T2), then verify and save.
class SignInController extends ChangeNotifier {
  SignInController({
    required this.decodeCloudAccount,
    required this.saveAccessToken,
    required this.onSignedIn,
  });

  final DecodeCloudAccount decodeCloudAccount;
  final SaveAccessToken saveAccessToken;
  final void Function(CloudAccount account) onSignedIn;

  String _token = '';
  String _manualUrl = '';

  /// The decoded account awaiting confirmation; null until decoded.
  CloudAccount? pending;

  /// The token has no cloud address, so the URL field is shown.
  bool needsUrl = false;

  /// A verification request is in flight.
  bool busy = false;

  /// User-facing failure text; never contains the token.
  String? error;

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
    final url = _manualUrl.isEmpty ? null : _manualUrl;
    try {
      final account = decodeCloudAccount(_token, manualUrl: url);
      if (account.baseUrl.userInfo.isNotEmpty) {
        // user@host URLs hide the real host behind a familiar name (T2).
        pending = null;
        error = "This token's address looks suspicious";
      } else {
        pending = account;
        error = null;
      }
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
      error =
          'The token lacks required scopes: '
          '${(e.missing.toList()..sort()).join(', ')}';
    } on Unauthorized catch (e) {
      error = 'The cloud refused the token: ${e.message}';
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
