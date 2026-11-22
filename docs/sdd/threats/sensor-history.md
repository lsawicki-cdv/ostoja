# Threats — sensor-history

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-22
Risk-accepted-by: Łukasz Sawicki · 2026-11-22
Reads: docs/sdd/design/sensor-history.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/sensors-meters-icons.md, docs/adr/0009-on-device-history-store-file-per-channel.md

Tier L1 threat discussion, 2026-11-22, between the engineer (Łukasz Sawicki, Tech Lead and author of the design) and
Claude. It followed the trust boundaries the design touches: phone ↔ Supla Cloud (the new `measurement-logs` call),
the phone's app-private storage (new: history at rest), the repository (fake-cloud rows, live evidence) and the live
suite. M1's T1–T9 and sensors-meters-icons' S1–S8 still hold. This feature adds the following threats.

- (H1) 30 days of the home's temperatures and energy use at rest on the phone reveal when the home is occupied, and
  are exposed on a rooted or forensically imaged phone. Covered by app-private storage and the backup and
  device-transfer exclusions of the `file` domain (checked by `android_config_test.dart`); not encrypted by the app
  (ADR-0009).
- (H2) History outliving the account, including a sync still in flight at sign-out that writes after the store was
  cleared. Covered by `SignOut` clearing the store on sign-out and on `Unauthorized`, one store per session that
  ignores writes once cleared, and pruning to loaded channels and 30 days once per app start.
- (H3) Malformed or hostile `measurement-logs` replies (wrong types, huge bodies, odd values). Covered by defensive
  parsing into `ServerError`, the `limit=10000` bound and M1's poll backoff.
- (H4) A row timestamped in the future, from a wrong device clock or a hostile reply. It would make the 10-minute
  freshness rule skip every sync and move `afterTimestamp` past real rows, freezing history until the row ages out.
- (H5) A corrupt or partly written store file. Covered by temp-file-and-rename writes and tolerant reads (any problem
  counts as no history). File names are built from the integer channel id only, so no path can be injected.
- (H6) Rate limiting. Covered by one request per visit and none when the stored history is under 10 minutes old
  (M1 T8).
- (H7) The account's history reaching the repository. Covered by never recording history (`record-fixtures` does not
  fetch logs), synthetic fake-cloud rows, live evidence limited to keys and types, and gitleaks.
- (H8) The live suite acting on the home. Covered by read-only GETs for history; the safe shutter still receives only
  `STOP`.
- (H9) Supply chain through the new `fl_chart` (pure Dart, no native code) and the direct `path_provider`
  dependency. Covered by `pubspec.lock` and Trivy.
- (H10) History values leaking through logs or error texts.
- (H11) Misleading consumption bars after a counter reset, a change in which phases report energy, or gaps in the
  logs.

The engineer added no threats.

Changes the plan carries beyond the approved design:

- (H4) Samples timestamped more than 10 minutes after the phone's clock are dropped before they are merged or stored.
- (H10) No sample value is written to logs, `debugPrint` or error and banner texts.

Accepted: H1 — the stored history is not encrypted by the app. It relies on Android's app sandbox, file-based
encryption and the backup exclusions, and is limited to 30 days of loaded channels, deleted on sign-out.

Accepted: H11 — the consumption bars are informational, not billing data. Negative differences count as 0, and a
rise from a phase-set change counts as consumption (design A3).
