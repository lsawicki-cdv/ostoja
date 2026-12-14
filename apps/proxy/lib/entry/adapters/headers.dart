import 'dart:io';

const _requestHeaders = ['authorization', 'content-type', 'accept'];

const _responseHeaders = [
  'content-type',
  'x-total-count',
  'x-count',
  'x-min-timestamp',
  'x-max-timestamp',
  'supla-mqtt-password',
];

/// Copies only the headers the cloud needs from the browser's request.
void copyRequestHeaders(HttpHeaders from, HttpHeaders to) =>
    _copy(_requestHeaders, from, to);

/// The headers of the cloud's response that the app reads.
Iterable<(String, String)> responseHeaders(HttpHeaders from) => [
  for (final name in _responseHeaders)
    for (final value in from[name] ?? const <String>[]) (name, value),
];

/// Headers on every response the proxy sends.
const securityHeaders = {
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
  'x-frame-options': 'DENY',
};

void setSecurityHeaders(HttpHeaders to) => securityHeaders.forEach(to.set);

void _copy(List<String> names, HttpHeaders from, HttpHeaders to) {
  for (final name in names) {
    final values = from[name];
    if (values == null) continue;
    to.removeAll(name);
    for (final value in values) {
      to.add(name, value);
    }
  }
}
