import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';

void main() {
  final guid = Uint8List.fromList(List.generate(16, (i) => 0xa0 + i));
  final key = Uint8List.fromList(List.generate(16, (i) => 0x10 + i));

  test('toString shows none of its data', () {
    final text = LiveIdentity(
      host: 'cloud.example.org',
      email: 'me@example.org',
      guid: guid,
      authKey: key,
    ).toString();
    final hidden = [
      'cloud.example.org',
      'me@example.org',
      for (final b in [guid, key]) ...[
        b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(),
        base64.encode(b),
        b.toString(),
      ],
    ];
    for (final secret in hidden) {
      expect(text, isNot(contains(secret)));
    }
  });

  test('a GUID or AuthKey that is not 16 bytes throws', () {
    LiveIdentity make(Uint8List g, Uint8List k) =>
        LiveIdentity(host: 'h', email: 'e', guid: g, authKey: k);
    expect(() => make(Uint8List(15), key), throwsArgumentError);
    expect(() => make(guid, Uint8List(17)), throwsArgumentError);
    expect(make(guid, key).guid, guid);
  });

  test('copies the bytes in', () {
    final g = Uint8List.fromList(guid);
    final id = LiveIdentity(host: 'h', email: 'e', guid: g, authKey: key);
    g[0] = 0;
    expect(id.guid[0], guid[0]);
  });
}
