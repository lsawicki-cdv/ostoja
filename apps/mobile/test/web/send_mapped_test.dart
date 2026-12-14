@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/http_errors.dart';

void main() {
  test('a refused browser request becomes NotReachable', () async {
    final client = BrowserClient();
    addTearDown(client.close);
    await expectLater(
      sendMapped(
        client,
        http.Request('GET', Uri.parse('http://127.0.0.1:1/')),
        const Duration(seconds: 5),
      ),
      throwsA(isA<NotReachable>()),
    );
  });
}
