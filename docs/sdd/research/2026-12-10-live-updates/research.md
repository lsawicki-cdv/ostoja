# Research: live-updates (roadmap M5)

Date: 2026-12-10 · Tier: L1 · Type: mixed · Status: complete

## Question

What does Ostoja's Flutter app need to know to receive live channel values and action results over Supla's native
client protocol (SRPC over TLS) instead of, or next to, REST polling, and may it implement that protocol without
becoming GPL-2.0? Nine sub-questions (Q1–Q9) are in `planning/research-brief.md`.

## Scope

Included: client-side SRPC; local Supla repositories (`supla-core` commit 8cd3bbff3, `supla-android`, `supla-ios`,
`supla-cloud`) read for facts only; Ostoja code and docs; the M1 research; public web sources. Excluded: device side
(M11), server side (M9), push (M6), self-hosting (M8) and all design decisions. No connection to a Supla server; no
token, host, caption, id, e-mail or password recorded; no GPL code copied.

## Sources consulted

Seven categories, 12 findings files (plan: `planning/research-plan.md`, sources: `planning/sources.md`):
srpc-wire, srpc-login, srpc-live-data, official-apps (local code); licence (local headers and gnu.org, EU Directive
2009/24/EC, CJEU C-406/10 commentary, apache.org); third-party-clients (GitHub, supla.org, Home Assistant); testing-dart
(local code, dart.dev, developer.android.com, pub.dev, one loopback TLS probe). Merged in
[`analysis/findings/00-summary.md`](analysis/findings/00-summary.md), checked in
[`99-verification.md`](analysis/findings/99-verification.md), exclusions in
[`98-rejected.md`](analysis/findings/98-rejected.md).

## Key findings

| # | Finding | Confidence | Evidence |
| --- | --- | --- | --- |
| K1 | **Transport.** TLS on port 2016 (plain 2015). Frame: `SUPLA` tag, version byte, `rr_id`, `call_id`, `data_size` (u32 little-endian), data, `SUPLA` trailer; max data 10240 bytes. Protocol version 28, minimum 1, calls gated by version. A framing error ends the session. | High | [srpc-wire-core](analysis/findings/srpc-wire-core.md), V1–V3 |
| K2 | **TLS trust.** The server allows TLS 1.0–1.3 at security level 0; Supla's C client sets no certificate, CA or hostname verification. Dart speaks TLS 1.2/1.3 and can inspect the certificate in `onBadCertificate` (pinning works in a loopback probe). Whether the hosted cloud's certificate is CA-signed and matches the host is unknown. | High (code), unknown (hosted cert) | srpc-wire-core, [testing-dart-tls-and-runtime](analysis/findings/testing-dart-tls-and-runtime.md), V4, V18 |
| K3 | **Session timing.** Registered clients ping (40/50) before the server's activity timeout (default 120 s, client may ask 10–240 s); an unregistered connection is dropped after 10 s. After registration the server pushes locations, channels, groups, scenes, relations and (v26+) channel states, driven by `GET_NEXT`. | High (order), Medium (GET_NEXT) | srpc-wire-core, V5, V9 |
| K4 | **Login cannot reuse the PAT.** SRPC registers with Access ID (+ password) or e-mail + per-install GUID and AuthKey (16 random bytes each). No registration struct carries a token; call 340 issues a REST token from an SRPC session, not the reverse. | High | [srpc-login-registration](analysis/findings/srpc-login-registration.md), V6, V7 |
| K5 | **Registering a new client** by e-mail needs the account's client-registration window (7 days after account creation, 24 h when enabled by hand) unless the request carries the account password. There is no approval queue; the client needs an enabled, active Access ID and counts towards the client limit. Each new GUID adds a `supla_client` row (kept even when the Access ID check fails) and queues a "new client app" e-mail; later logins update name, IP and versions. | High (flow), Medium-high (side effects, code reading) | srpc-login-registration, [testing-dart-live-side-effects](analysis/findings/testing-dart-live-side-effects.md), V8 |
| K6 | **Server address.** The official apps get the SRPC host from Supla's autodiscover service by e-mail; the cloud talks to its own supla-server on its own host at 2016. PATs carry the cloud address, SRPC-issued tokens carry the server's OAuth URL, which may differ. | Medium | [srpc-login-cloud-address](analysis/findings/srpc-login-cloud-address.md) |
| K7 | **Live data coverage.** Value packs (400/401), extended values (405) and channel states (408, battery) cover switches, lights (RGB bytes), covers and facade blinds, valves, HVAC (mode, setpoints), climate sensors, binary and scalar sensors, electricity meters and impulse counters. Not in the client protocol: schedules, measurement history, icon images, `possibleActions`. No confirmed SRPC source for a thermostat's measured temperature or a light's hue. SRPC scene lists omit hidden and disabled scenes (REST includes them). | High (messages), Medium (gaps) | [srpc-live-data-protocol](analysis/findings/srpc-live-data-protocol.md), [srpc-live-data-mapping](analysis/findings/srpc-live-data-mapping.md), V12 |
| K8 | **Actions over SRPC.** `EXECUTE_ACTION` (1000) answers when dispatched, not when the device confirms; set-value (410) has no reply. Code reading suggests HVAC set-temperature actions 233/234 are dropped without parameters while the server answers TRUE; only 230 (set parameters) carries values. | Medium | srpc-live-data-protocol, V13, V14 |
| K9 | **Official apps' lifecycle.** One SRPC session in the foreground only (Android: closed 120 s after the app stops; iOS: at once). Retry every ~2 s, 5 s connect timeout, no back-off. Widgets and similar use one-shot calls. GUID/AuthKey stored encrypted per profile; Android generates them with a non-cryptographic RNG. No background session, wake lock or Doze handling. | High | [official-apps-lifecycle](analysis/findings/official-apps-lifecycle.md), V10, V11 |
| K10 | **Android background.** Doze suspends network access; a foreground service cannot be started from the background on Android 12+ outside listed cases; Android recommends FCM over persistent connections. Socket I/O in Dart needs no separate isolate. | Medium | testing-dart-tls-and-runtime |
| K11 | **Licence facts.** Supla's repositories are GPL-2.0-or-later, copyright AC SOFTWARE, no linking exception; the only protocol prose (`how-protocol-works.md`) is in the GPL repo and refers to `proto.h` for all structures. GPL-2.0 §0 covers translations into another language; the GPL FAQ treats programs talking over sockets as normally separate. EU law protects expression, not functionality or data formats (Directive 2009/24/EC Art. 1(2); SAS v WPL); no source settles whether struct layouts and numeric ids are expression. Apache-2.0 is incompatible with GPL-2.0, one-way compatible with GPLv3. Clean-room practice separates a spec writer from an implementer who has not read the code; Ostoja's authors have read `proto.h`. Not legal advice. | High (licence texts), Medium (EU law, clean-room), Low (copyrightability of layouts) | [licence-local](analysis/findings/licence-local.md), [licence-external](analysis/findings/licence-external.md), V15, V16 |
| K12 | **Prior art.** No SRPC client in Dart, Go, Rust or Node; no Supla package on pub.dev. suplalite (Python, GPL-3.0-or-later) ports `proto.h`; jSupla (Java, MIT) is a server with generated codecs; Home Assistant uses REST polling at 10 s. Supla's integration page lists REST, OAuth and MQTT, not the native client protocol. | Medium-high | [third-party-clients-survey](analysis/findings/third-party-clients-survey.md), V17 |
| K13 | **Testing.** A Dart `SecureServerSocket` (committed test certificate) or a plain socket can host a fake SRPC server next to the fake cloud; a codec shared by fake and client hides offset bugs (supla-core tests with injected I/O and independent size checks). A live SRPC test that registers is not read-only for the account. | High (code), Medium (Android emulator reach) | [testing-dart-fake-srpc-and-tests](analysis/findings/testing-dart-fake-srpc-and-tests.md), testing-dart-live-side-effects |

## Contradictions

- **iOS RNG** (C1): resolved; `UInt8.random` in `AuthProfileItemKeychainHelper.swift` is current, an `arc4random`
  citation pointed to a file that no longer exists. Both are secure.
- **Version-error reply** (C2): M1 and this research disagree on whether the client sees call 30; unresolved without a
  probe.
- **Access ID creation** (C3): M1 said the server creates one on e-mail registration; the code shows the cloud creates it
  at account confirmation. M1 is superseded on this point.
- **ADR header chain** (C4): ADR-0015 names ADR-0016 as its successor, which is itself superseded by ADR-0018; note for
  the design phase.

## Open questions for the design

1. **Login.** With no PAT path, which SRPC login does Ostoja use: e-mail + AuthKey (needs the registration window and an
   Access ID), the account password once (variant D, not stored), or Access ID + password? How does it fit ADR-0015's
   "password used once, keep only the PAT"?
2. **Account side effects.** Is one new client record and one "new client app" e-mail per install acceptable? How is the
   client named, and is it removed on sign-out?
3. **TLS trust.** Verify against system CAs, pin the hosted certificate, or accept any (as Supla's C client does)? Needs
   the hosted certificate facts first (a read-only probe is a spike, not research).
4. **Server address.** Autodiscover, the PAT's cloud host, or a typed host?
5. **What moves to SRPC.** Values only, or also channel, scene and group lists? REST stays for captions, icons,
   `possibleActions`, history, schedules and hidden scenes. Are actions sent over SRPC or kept on REST (given K8)?
6. **Lifecycle.** Foreground only (like both official apps), a grace period, or none; reconnect with a capped back-off
   like `PollController`; fall back to polling when SRPC fails.
7. **Pending state.** How `PendingTracker` matches pushed values, given that SRPC results mean "dispatched".
8. **Credentials.** GUID and AuthKey from a CSPRNG, kept in `flutter_secure_storage`, excluded from backup
   (`allowBackup="false"` already).
9. **Testing.** Fake SRPC server inside `supla_fake_cloud` (TLS or plain), independent size checks, and whether any live
   SRPC test is acceptable given K5.
10. **Licence (roadmap decision).** Port `proto.h` structures (that code becomes GPL-2.0-or-later, or GPLv3 together
    with Apache-2.0 parts), write a spec from observed behaviour and implement from it (clean-room needs authors who have
    not read the code), or keep REST only. The facts are in K11; the engineer decides, ideally with legal advice.

## Gaps

Hosted certificate and SRPC host topology; native library TLS behaviour in the official apps; thermostat measured
temperature and light hue sources; `GET_NEXT` semantics; primary EU legal texts and Oracle v Google; Supla's own
statement on third-party clients; runtime battery, Doze and reconnect behaviour.
