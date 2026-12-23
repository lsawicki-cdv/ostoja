import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/client_app.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/managed_location.dart';

/// [first] wins over [second]; blank counts as missing.
void _expectFallback(String? Function(String? first, String? second) shown) {
  expect(shown('First', 'Second'), 'First');
  expect(shown(null, 'Second'), 'Second');
  expect(shown('  ', 'Second'), 'Second');
  expect(shown(null, null), isNull);
  expect(shown('', '  '), isNull);
}

void _expectOwn(String? Function(String? value) shown) {
  expect(shown('Name'), 'Name');
  expect(shown(null), isNull);
  expect(shown('  '), isNull);
}

void main() {
  group('shownName', () {
    test("is a device's comment, else its name", () {
      _expectFallback(
        (comment, name) => Device(
          id: 1,
          comment: comment,
          name: name,
          enabled: true,
        ).shownName,
      );
    });

    test("is a client app's caption, else its name", () {
      _expectFallback(
        (caption, name) => ClientApp(
          id: 1,
          caption: caption,
          name: name,
          enabled: true,
        ).shownName,
      );
    });

    test("is a notification's title, else its body", () {
      _expectFallback(
        (title, body) =>
            CloudNotification(id: 1, title: title, body: body).shownName,
      );
    });

    test("is a location's caption", () {
      _expectOwn(
        (caption) =>
            ManagedLocation(id: 1, caption: caption, enabled: true).shownName,
      );
    });

    test("is an access identifier's caption", () {
      _expectOwn(
        (caption) => AccessId(id: 1, caption: caption, enabled: true).shownName,
      );
    });
  });
}
