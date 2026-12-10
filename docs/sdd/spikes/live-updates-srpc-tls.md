# Spike — live-updates-srpc-tls

Date: 2026-12-10
Reads: docs/sdd/design/live-updates.md (§9), docs/sdd/research/2026-12-10-live-updates/research.md (K2)

## Question

Does the hosted Supla cloud's SRPC certificate on port 2016 pass Android's system TLS verification (system CAs and
host name) for the account's cloud host, as design G5 requires? If not, what does it chain to?

## Tried

All in the scratchpad (a throwaway Flutter app, `flutter create --offline`, nothing installed beyond the project's
toolchain), on the `ostoja_api34` emulator (API 34), plus `openssl s_client` on the development host. The host was
decoded locally from the live token; the token was never sent or printed, and the host was masked in all output.
Each probe did a TLS handshake only and closed: no registration, no SRPC data. Five handshakes in total.

1. Dart on the emulator: `SecureSocket.connect(host, 2016)` with the default context.
2. Dart on the emulator, after (1) failed: the same with `onBadCertificate` accepting, to read the certificate
   (booleans only printed).
3. `openssl s_client -verify_hostname` with the host's default trust store, to see the chain.
4. `openssl s_client -verify_hostname -CAfile supla_org_cert.crt`, the CA certificate the official Android app ships
   in `supla-android/app/src/main/assets/` (used there by `EspCustomRootCaProvider`).
5. Dart on the emulator: `SecurityContext(withTrustedRoots: false)` trusting only that CA, host name check on; and
   the same context against the server's IP address (wrong name).

## Answer

**No, system verification fails; verification against Supla's own CA passes.**

- (1) Default context: `HandshakeException`, not verified.
- (2) The server certificate is not self-signed, its subject CN is the cloud host, and it has not expired.
- (3) The server sends only its leaf certificate, issued by `CN = SUPLA.ORG CA, OU = CA, O = SUPLA.ORG` (a private
  CA); `openssl`: "unable to get local issuer certificate" (return code 21). No public CA signs it, so no system
  trust store will accept it, on any phone.
- (4) With the bundled CA: `Verify return code: 0 (ok)`, host name verified, TLS 1.3 (`TLS_AES_256_GCM_SHA384`).
- (5) Dart on the emulator with only that CA trusted: verified. Against the IP address (name mismatch): refused with
  `HandshakeException`. So Dart's host name check works with a custom trusted CA.

The CA certificate is self-signed, `CA:TRUE` (critical), valid until 2042-07-31.

## Recommendation

Revise the live-updates design before the plan: G5 cannot hold as written. Replace "system CAs" with "Supla's
`SUPLA.ORG CA` only" for port 2016: ship that CA certificate as an app asset, build a `SecurityContext` with
`withTrustedRoots: false` and only that certificate, and keep the host name check and the refusal of any bad
certificate. This is stricter than system trust (only one CA can sign) and matches what the server presents. It needs
an ADR-0020 change (trust decision) and design §3, §5.3, §7, §8 and threats S1 updates; the fake cloud's test
certificate then comes from a test CA the integration tests trust in its place. A design revision is a new request
through `wizzdev-sdd:using-wizzdev-sdd`.

## Open questions

- Whether Supla rotates or replaces `SUPLA.ORG CA` before 2042, and how the official apps would learn of it; the app
  would need an update then.
- Whether self-hosted Supla instances (M8) use their own CA; out of scope for M5 (the host rule allows only
  `*.supla.org` or the typed host, and a typed self-hosted server would fail verification and stay on polling).
