import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/entry/adapters/web/no_live_identity_store.dart';

void main() {
  test('it never holds an identity', () async {
    final store = NoLiveIdentityStore();
    expect(await store.loadIdentity(), isNull);
    await store.saveIdentity(
      LiveIdentity(
        host: 'h.example',
        email: 'a@example.test',
        guid: Uint8List(16),
        authKey: Uint8List(16),
      ),
    );
    await store.clearIdentity();
    expect(await store.loadIdentity(), isNull);
  });
}
