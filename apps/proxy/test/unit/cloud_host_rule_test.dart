import 'package:ostoja_proxy/domain/cloud_host_rule.dart';
import 'package:test/test.dart';

void main() {
  for (final host in ['cloud.supla.org', 'svr1.supla.org', 'a-b.c.supla.org']) {
    test('allows $host', () => expect(CloudHostRule.allows(host), isTrue));
  }

  for (final host in [
    'supla.org',
    'Svr1.supla.org',
    'svr1.supla.org:443',
    'user@svr1.supla.org',
    'supla.org.evil.com',
    'xsupla.org',
    '-a.supla.org',
    'a-.supla.org',
    'a..supla.org',
    '127.0.0.1',
    '[::1]',
    '',
  ]) {
    test('refuses "$host"', () => expect(CloudHostRule.allows(host), isFalse));
  }
}
