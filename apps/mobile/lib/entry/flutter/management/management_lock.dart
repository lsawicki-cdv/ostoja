import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/cloud_account.dart';
import '../../../domain/entities/personal_token.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/repositories/password_sign_in.dart';
import '../../../use_cases/unlock_management.dart';

/// Holds the signed-in session's short-lived management session, if any.
class ManagementLock extends ChangeNotifier {
  ManagementLock({
    required this.account,
    required this.signInFactory,
    required this.onUnauthorized,
    this.now = DateTime.now,
  });

  /// So that a request made with the session does not outlive it.
  static const _margin = Duration(seconds: 60);

  final CloudAccount account;
  final PasswordSignIn Function() signInFactory;
  final void Function(String reason) onUnauthorized;
  final DateTime Function() now;

  WebappSession? _session;
  DateTime? _deadline;
  Timer? _timer;
  bool _disposed = false;

  String get host => account.baseUrl.host;

  /// Compares the time too: a timer can run late after the phone sleeps.
  WebappSession? get session =>
      _session != null && now().isBefore(_deadline!) ? _session : null;

  /// Null when the lock was disposed while the request ran.
  Future<WebappSession?> unlock(String email, String password) async {
    final started = now();
    final client = signInFactory();
    final WebappSession session;
    try {
      session = await UnlockManagement(client, account)(email, password);
    } on Unauthorized catch (e) {
      if (!_disposed) onUnauthorized(e.message);
      rethrow;
    } finally {
      client.close();
    }
    if (_disposed) {
      unawaited(_revoke(session));
      return null;
    }
    // A stale session, or one from an overlapping unlock.
    final previous = _drop();
    if (previous != null) unawaited(_revoke(previous));
    _session = session;
    // UnlockManagement refuses a session without a lifetime.
    _deadline = started.add(session.expiresIn! - _margin);
    _timer = Timer(_deadline!.difference(now()), lock);
    notifyListeners();
    return session;
  }

  void lock() {
    final session = _drop();
    if (session == null) return;
    notifyListeners();
    unawaited(_revoke(session));
  }

  @override
  void dispose() {
    _disposed = true;
    final session = _drop();
    if (session != null) unawaited(_revoke(session));
    super.dispose();
  }

  WebappSession? _drop() {
    final session = _session;
    _timer?.cancel();
    _timer = null;
    _session = null;
    _deadline = null;
    return session;
  }

  // Best effort: an unrevoked token still expires at the cloud.
  Future<void> _revoke(WebappSession session) async {
    final client = signInFactory();
    try {
      await client.revoke(session);
    } catch (_) {
    } finally {
      client.close();
    }
  }
}
