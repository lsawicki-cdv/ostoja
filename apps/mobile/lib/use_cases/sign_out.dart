import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/history_store.dart';

class SignOut {
  const SignOut(this._store, this._history);

  final AccessTokenStore _store;
  final HistoryStore _history;

  /// Clears the token and the history; one failing never stops the other.
  Future<void> call() async {
    Object? tokenError;
    StackTrace? tokenTrace;
    try {
      await _store.clear();
    } on Object catch (e, st) {
      tokenError = e;
      tokenTrace = st;
    }
    try {
      await _history.clear();
    } on Object {
      // History is best effort; the token must still be cleared.
    }
    if (tokenError != null) Error.throwWithStackTrace(tokenError, tokenTrace!);
  }
}
