import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/history_store.dart';
import '../domain/repositories/live_identity_store.dart';

class SignOut {
  const SignOut(this._store, this._identity, this._history);

  final AccessTokenStore _store;
  final LiveIdentityStore _identity;
  final HistoryStore _history;

  /// Clears the token, the live identity and the history, in that order; one
  /// failing never stops the others. The first token or identity failure is
  /// rethrown.
  Future<void> call() async {
    Object? error;
    StackTrace? trace;
    try {
      await _store.clear();
    } on Object catch (e, st) {
      error = e;
      trace = st;
    }
    try {
      await _identity.clearIdentity();
    } on Object catch (e, st) {
      error ??= e;
      trace ??= st;
    }
    try {
      await _history.clear();
    } on Object {
      // History is best effort; the token and identity must still be cleared.
    }
    if (error != null) Error.throwWithStackTrace(error, trace!);
  }
}
