# Threats — channel-writes

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-03
Risk-accepted-by: Łukasz Sawicki · 2026-12-03
Reads: docs/sdd/design/channel-writes.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/thermostat-modes.md, docs/sdd/threats/sensor-history.md,
docs/adr/0014-token-requires-channels-rw-checked-each-session.md,
docs/sdd/research/2026-11-30-control-breadth/research.md, docs/m3-next-features.md

Tier L1 threat discussion, 2026-12-03, between the engineer (Łukasz Sawicki, Tech Lead) and Claude. The trust
boundaries (phone ↔ Supla Cloud, repository, live suite) are unchanged, and M1's T1–T9, sensor-history's H1–H11,
thermostat-modes' M1–M10 and open-close-controls' O1–O10 still hold. The feature adds the first writes to the cloud
other than actions: a channel's caption and a thermostat's weekly schedule (`PUT /channels/{id}`), and with them the
`channels_rw` scope on every token (ADR-0014). Threats named:

- (W1) A stolen token now does more. With `channels_rw` it can rename channels and change any channel's configuration
  (function, location, visibility, config), not only read and act. Covered by unchanged token handling (Keystore-backed
  secure storage, never logged; M1 threats T1), revocation in the Supla web app, and the app itself using the scope only
  for `caption` and `weeklySchedule`. The token's wider capability remains.
- (W2) A schedule that leaves the house unheated or overheated: a mis-paint, a wrong setpoint or a week painted Off.
  Covered by an explicit Save, "Discard changes?" on leaving with edits, setpoints only within the thermostat's
  constraints and the heat/cool gap, validation in `SaveSchedule` and again by the cloud, and the thermostat's state
  line showing what it does. The app cannot judge whether a valid schedule is a sensible one.
- (W3) Overwriting a schedule changed elsewhere (the Supla web app, another phone). Covered by `configBefore` holding
  the schedule as loaded, so the cloud answers 409 instead of overwriting, and the editor reloads and shows the newer
  schedule. The user's own edits are dropped on a conflict (engineer's choice, design §4).
- (W4) Personal data: the schedule shows when the household is home (thermostat-modes M4), and captions may name rooms
  or people. Covered by the schedule and captions staying in memory, sent only to the account's own cloud, never
  logged or printed, and no new recorded fixture; `PUT` changes only the fake cloud's memory in tests.
- (W5) Unusual captions: control characters, right-to-left or zero-width characters, or 100-character captions that
  make the list confusing; the cloud also renames the device's action-trigger channels. Covered by trimming, the 1–100
  limit checked in `RenameChannel` and by the cloud, and captions shown only through `Text`, never interpreted.
- (W6) A new token with more scopes than needed: every user must make one, and may tick every scope. Covered by the
  sign-in hint naming exactly the four scopes by their web-app labels. The app does not warn about extra scopes (M1
  rule), so an over-scoped token works.
- (W7) The start check cannot run (offline, 5xx): a token lacking `channels_rw`, or since revoked, stays signed in for
  that session. Covered by the cloud refusing writes and reads with 401/403, which sign the user out and clear the
  history, and by the check running again at the next start.
- (W8) The fake cloud differing from the real one: `PUT` validation, the 409 rule and its no-op case, caption length
  counting, writes to an offline or master-driven thermostat, and the heat/cool gap keys rest on the cloud's source,
  not on live tests (design §12). A mismatch shows as a save error with the edits kept.
- (W9) The live suite and the live token: the regenerated token in `~/.config/ostoja.env` can now write to the real
  account. Covered by the live suite sending no `PUT` (only the `token-info` scope check), the file staying mode 600,
  and `STOP` on the safe shutter remaining the only live action.
- (W10) A repeated save: Save is disabled while saving; an identical repeated `PUT` is a no-op in the cloud's merge.

> Superseded by email-sign-in design §11 · 2026-12-06: the live suite still sends no `PUT`; its opt-in e-mail test
> also creates and deletes `Ostoja · live-test` PATs, and `~/.config/ostoja.env` may hold the account password
> (email-sign-in design §5.7).
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: W6 — the sign-in hint names the eight scopes of
> ADR-0016; an over-scoped token still works.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: W6 — the sign-in hint names the ten scopes of ADR-0018; an
> over-scoped token still works.
>
> Superseded by management-token design §11 · 2026-12-23: W6 — the sign-in hint names the fourteen scopes of ADR-0024;
> an over-scoped token still works.

The engineer added no threats. The design does not change.

Accepted: W1 — a token taken from the phone can rename and reconfigure any channel of the account until revoked.
Accepted: W2 — the app accepts any schedule within the cloud's rules, including one that keeps the heating off.
Accepted: W3 — on a conflict the user's unsaved schedule edits are dropped.
Accepted: W6 — a token with more scopes than the four required is accepted without a warning.
Accepted: W8 — the fake cloud's `PUT` rules and the design §12 assumptions are unchecked against the real cloud; a
mismatch shows as a save error.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: W6 — a token with more scopes than the eight
> required is accepted without a warning; the acceptance stands.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: W6 — a token with more scopes than the ten required is
> accepted without a warning; the acceptance stands.
>
> Superseded by management-token design §11 · 2026-12-23: W6 — a token with more scopes than the fourteen required is
> accepted without a warning; the acceptance stands.
