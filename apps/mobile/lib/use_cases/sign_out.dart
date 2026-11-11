import '../domain/repositories/access_token_store.dart';

class SignOut {
  const SignOut(this._store);

  final AccessTokenStore _store;

  Future<void> call() => _store.clear();
}
