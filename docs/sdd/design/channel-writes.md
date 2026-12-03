# Design — channel-writes

Status: draft
Approved-by: `<name>` · `<YYYY-MM-DD>`
Reads: docs/sdd/psp.md, docs/m3-next-features.md, docs/sdd/research/2026-11-30-control-breadth/research.md,
docs/sdd/research/2026-11-30-control-breadth/analysis/findings/gaps-hvac-rename.md,
docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/thermostat-modes.md, docs/sdd/threats/thermostat-modes.md,
docs/adr/0002-mobile-app-uses-supla-cloud-rest-with-pat.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0010-ostoja-ui-kit-and-theme.md,
docs/adr/0011-golden-tests-with-alchemist.md, docs/adr/0012-controls-offered-from-possible-actions.md

## 1. Problem

The app can act on channels but cannot change them. A user who wants a clearer channel name, or a different heating
schedule, has to open the Supla web app; Ostoja shows the schedule read-only (thermostat-modes G5). Both changes are
`PUT /channels/{id}` and need the `channels_rw` scope, which the app's tokens do not have (research K8–K10). This is
feature 5 of the M3 split (`docs/m3-next-features.md`), the last one of M3.

## 2. Goals and non-goals

Goals:

- G1 Rename any channel from its card: long press, "Rename", a caption of 1 to 100 characters.
- G2 Edit a thermostat's weekly schedule (`weeklySchedule`) on a week grid: pick Off or a program, tap or drag over
  quarters to paint them, then one Save.
- G3 Change each program's setpoints (heat, cool or both, by the program's mode) within the thermostat's constraints;
  the programs themselves and their modes stay as loaded.
- G4 Never overwrite a schedule changed elsewhere: a Save sends the schedule as it was loaded (`configBefore`); a
  conflict (409) reloads the schedule, drops the edits and says so.
- G5 Require `channels_rw` from every token, checked at sign-in and at every session start, so a token without it is
  caught before the user edits anything (ADR-0014, superseding ADR-0002).
- G6 Fake cloud, goldens, Patrol and the live suite (scope check only, no `PUT`) cover the above.

Non-goals:

- `altWeeklySchedule` (cooling schedule): never shown, never sent (engineer, 2026-12-03).
- Adding or deleting programs, or changing a program's mode.
- Any other `PUT` field: location, function, visibility, icons, other config keys.
- Thermostats driven by a master thermostat (`masterThermostatChannelId`): no special handling; if the cloud refuses
  the save, it shows as the save error (§12).
- Undo inside the editor; Cancel (or back) discards all edits.
- Writes from the live suite. The live suite stays `STOP` on the safe shutter only.
- Renaming the device or its location; the cloud's own renaming of the device's action-trigger channels is a side
  effect, not a feature.

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002, superseded by ADR-0014 for the scopes). Rename is
  `PUT /channels/{id}` with `{"caption": "..."}`: a string of at most 100 characters, answer 200 with the channel; the
  cloud also renames the device's action-trigger channels to `<caption> AT#<n>` (research K9).
- A schedule write is `PUT /channels/{id}` with a partial `config` (`{"weeklySchedule": {...}}`), the way the Supla
  web app sends it. With `configBefore` the cloud compares each top-level key it receives against what it holds now
  and answers 409 when the key changed since it was fetched (deep equality of decoded JSON, no version number)
  (research K8, gaps-hvac-rename §1.3).
- The cloud validates `weeklySchedule`: 672 quarters, each 0 or a key of `programSettings`; each program has `mode`,
  `setpointTemperatureHeat`, `setpointTemperatureCool`; setpoints within the default temperature constraint; HEAT_COOL
  heat at most cool minus `autoOffsetMin` (gaps-hvac-rename §1.2). Assertion failures answer 4xx (400 or 422,
  unverified).
- Both writes need `channels_rw`; without it the cloud answers 403. `channels_rw` does not imply `channels_ea`. A
  personal token's scopes cannot be edited; the user generates a new token and revokes the old one (research K10,
  gaps-hvac-rename §4).
- The app treats every 401/403 as a lost sign-in (mobile-app-foundation §5.3), and loads the channel list, captions
  and schedules included, once per session (cover-controls §3, thermostat-modes §5.1).
- Touch targets: a quarter is 15 minutes; 96 per day.

## 4. Options considered

Scope (engineer, 2026-12-03):

- **Optional `channels_rw`.** Rename and editing only when the token has it; otherwise a hint. Existing users keep
  their token; two app modes to test. Not chosen.
- **Required `channels_rw` (chosen).** One mode; every user makes a new token once. A saved token is checked at each
  session start, so the user hears about it before an edit fails (engineer, 2026-12-03).

Schedule editor (engineer, 2026-12-03):

- **Day ranges.** A list of ranges per day with time pickers. Builds on the read-only screen; no painting. Not chosen.
- **Week grid painter (chosen).** A 7-day by 96-quarter grid like the Supla web app; pick a program, tap or drag to
  paint. Closer to the official UI; a custom gesture widget.

Write path (engineer, 2026-12-03):

- **A: two methods on `ChannelRepository` and a reload (chosen).** `rename` and `saveSchedule` on the existing port,
  implemented by the one REST adapter; after a save or a conflict the list reloads all channels with one GET. The
  schedule keeps the JSON it was parsed from, so `configBefore` is byte-for-byte what the cloud sent and a re-encoded
  number (`21` against `21.0`) cannot cause a false 409. Fewest new types; one extra GET per save.
- **B: a separate `ChannelWriter` port, update from the 200 body.** Keeps reads and writes apart and saves the GET,
  but the `PUT` reply's shape (config, state) is unverified and the code is larger. Not chosen.

Conflict (engineer, 2026-12-03): reload and drop the edits (chosen) rather than offer to overwrite, which could undo
another person's change without them seeing it.

Rename entry point (engineer, 2026-12-03): long press on any card (chosen), not a menu on the channel screens, which
sensors, switches and gates do not have.

## 5. Chosen design

ADRs: ADR-0014 (`docs/adr/0014-token-requires-channels-rw-checked-each-session.md`, proposed, supersedes ADR-0002).
Diagram: `docs/sdd/diagrams/channel-writes/save-schedule.puml` (Save with a conflict).

### 5.1 Scopes and session start

- `requiredScopes` becomes `channels_r`, `channels_rw`, `channels_ea`, `locations_r`. `SaveAccessToken` is unchanged
  otherwise: it fails with `MissingScopes` naming what is missing.
- New use case `CheckSavedToken(verifier, store)`: calls `verify` on the saved account; returns normally when no
  scope is missing; throws `MissingScopes` when one is, after clearing the store; lets `Unauthorized` through after
  clearing the store; lets `NotReachable` and `ServerError` through without clearing.
- `OstojaApp._start`: after a saved account loads, it runs `CheckSavedToken` with the client it builds for that
  account (the same client then serves the list, as the sign-in path does today). `MissingScopes` opens the sign-in
  screen with the missing-scope message (§5.6); `Unauthorized` opens it with its message; `NotReachable` or
  `ServerError` opens the list as today (the list shows its own banner, and the next start checks again).
- The sign-in screen's hint text names the four scopes as the Supla web app labels them: Channels "Read",
  "Modification", "Action execution", and Locations "Read".

### 5.2 Domain

- `ChannelRepository` gains `Future<void> rename(int channelId, String caption)` and
  `Future<void> saveSchedule(int channelId, WeeklySchedule schedule)`.
- `WeeklySchedule` gains `final Object? source`: the `weeklySchedule` JSON exactly as the adapter decoded it, opaque
  to the domain and use cases, null for a schedule built in tests. `copyWith({quarters, programs})` keeps `source`.
  An edited schedule therefore carries the loaded schedule's `source`, which the adapter sends as `configBefore`.
- New `DomainError` subtype `Conflict` ("changed elsewhere"): a 409 answer to a write.
- New use case `RenameChannel(repository)`: trims the caption; throws `InvalidCaption` (use-case exception, like
  `MissingScopes`) when it is empty or longer than 100 characters (counted in Unicode code points; §12); calls
  `rename`.
- New use case `SaveSchedule(repository)`: checks the edited schedule before any request, throwing `InvalidSchedule`
  when: `quarters` is not 672 long; a quarter is neither 0 nor a program key; a setpoint is outside the channel's
  `temperatureRange`; a HEAT_COOL program's heat is above cool minus `heatCoolOffset`; the programs' keys or modes
  differ from the loaded ones. Then calls `saveSchedule`.

### 5.3 Adapter (`SuplaCloudRestClient`)

- `_send` gains `PUT` bodies with the existing JSON encoding. Answers: 200 (any 2xx) is success, the body is not read;
  401/403 `Unauthorized` (as every request); 409 `Conflict`; any other 4xx `ActionRejected('The cloud rejected the
  change.')`; 5xx `ServerError`; network errors `NotReachable`.
- `rename`: `PUT channels/{id}` with exactly `{"caption": <trimmed caption>}`.
- `saveSchedule`: `PUT channels/{id}` with exactly
  `{"config": {"weeklySchedule": W}, "configBefore": {"weeklySchedule": schedule.source}}`. W is `source` with
  `quarters` replaced by the edited quarters and, for each program key, `setpointTemperatureHeat` and
  `setpointTemperatureCool` replaced by the edited values (null stays null); every other key of `source` and of each
  program (the mode string included) is copied unchanged. A schedule with a null `source` throws `StateError`: the app
  only saves schedules it loaded.
- `_schedule` keeps the decoded map as `source` when it parses the schedule.

### 5.4 List controller

- `ChannelListController.rename(channel, caption)` and `saveSchedule(channel, edited)` call the use cases and then
  `reload()`; both rethrow every error to the caller after `_handle` has run for `Unauthorized` (which signs out as
  today). Neither sets the list banner or `actionError`: the dialog or editor shows the error.
- `reload()`: one `listChannels` call replacing `_channels`, then `tracker.onRefresh` as `_refresh` does; on error the
  old list stays and the error is handled as a refresh error. A `Conflict` from `saveSchedule` also runs `reload()`
  before it is rethrown, so the editor can show the newer schedule.

### 5.5 Rename UI

- `ChannelCard` gains `onLongPress`; `ChannelListScreen` passes it for every card. A long press opens a bottom sheet
  with one item, "Rename", which opens `RenameDialog` (`entry/flutter/ui/rename_dialog.dart`, new).
- `RenameDialog`: title "Rename", a text field prefilled with the caption (`maxLength` 100, the counter shown), Cancel
  and Save. Save is enabled when the trimmed text is 1 to 100 characters and differs from the caption. While saving,
  both buttons are disabled and a progress indicator shows. On success the dialog closes and the list shows the new
  caption from the reload. `ActionRejected`, `NotReachable` and `ServerError` show their message under the field and
  keep the dialog open; `Unauthorized` closes it and signs out as today.
- Renaming does not need the device online; the card's offline state does not disable it.

### 5.6 Schedule editor

- The thermostat screen's "Schedule" button opens `ScheduleScreen` (`entry/flutter/thermostat/schedule_screen.dart`)
  as today; it now edits. It is opened with the list controller and the channel id, and reads
  `channel.schedule`, `temperatureRange` and `heatCoolOffset` from the controller's current channel.
- Layout, top to bottom: the program palette, the week grid, the program list.
  - Palette: one chip per program key as loaded plus "Off", each in its program colour (from the theme, ADR-0010);
    the selected chip is the brush; "Off" is selected first.
  - Grid (`entry/flutter/thermostat/schedule_grid.dart`, new): seven columns Monday to Sunday, 96 rows of quarters,
    hour labels every 3 hours; the row height divides the available height, at least 4 logical pixels, and the grid
    scrolls only if the screen is shorter than that. A tap paints one quarter; a drag paints every quarter the finger
    passes over, across days too. The grid scrolls with two fingers only, so one-finger drags always paint.
  - Program list: one row per program, "Program 1 · Heat 21.0 °C" (as `scheduleRangeText` names them); tapping a
    row opens a dialog with a stepper per setpoint the mode uses (heat for HEAT, cool for COOL, both for HEAT_COOL;
    none for NOT_SET, whose row is not tappable), in `temperatureStep` (0.5 °C) inside `temperatureRange`, and for
    HEAT_COOL heat at most cool minus `heatCoolOffset`.
- App bar: "Schedule" title, Save (enabled when the grid or a program differs from the loaded schedule and the screen
  is not saving). Back or the system back with edits asks "Discard changes?" with Keep editing / Discard.
- Save: disables the screen, calls `saveSchedule`. Success closes the screen with a snack bar "Schedule saved".
  `Conflict`: the editor replaces its state with the reloaded `channel.schedule` and shows "The schedule was changed
  elsewhere. It has been reloaded; make your changes again." (if the reload has no schedule, the screen closes with
  that message). `ActionRejected`, `NotReachable`, `ServerError`, `InvalidSchedule`: a message under the app bar, the
  edits kept. `Unauthorized`: signs out as today.
- A thermostat whose schedule is null (none, or not parsable) shows no Schedule button, as today.

### 5.7 Fake cloud

- `token-info` scope (the sanitiser's `_scope` constant) gains `channels_rw`.
- `PUT /channels/{id}`: 404 for an unknown channel; the body must be an object whose keys are exactly `caption`, or
  `config` with optional `configBefore`; anything else 400. When the server was started with test scopes lacking
  `channels_rw`, every `PUT` answers 403.
  - `caption`: a string of at most 100 characters, else 400; sets the channel's caption; 200 with the channel.
  - `config`: must hold only `weeklySchedule`, on a channel that already has one, else 400. It is validated as the
    cloud does (§3, with `room` constraints and the offset the fixture holds), else 400. With `configBefore`, if its
    `weeklySchedule` differs from the stored one (deep equality) and the new one differs from the stored one, 409;
    otherwise the stored one is replaced; 200 with the channel.
- `CloudState` gains `setSchedule(id, schedule)` for tests, which changes the stored schedule as another client
  would.

### 5.8 Live check

The `token-info` test checks that the token grants all four required scopes. No `PUT` is sent; the safe-channel
`STOP` test is unchanged. The engineer's live token in `~/.config/ostoja.env` must be regenerated with `channels_rw`
before the next `just live`.

### 5.9 Docs

CLAUDE.md: the Architecture section's "four domain errors" becomes five with `Conflict`. "Supla Cloud facts": required scopes are `channels_r`, `channels_rw`, `channels_ea`, `locations_r`; rename
and schedule writes are `PUT /channels/{id}` (200; 409 with `configBefore` when changed meanwhile); and the endpoint
list gains the `PUT`.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/` | `repositories/channel_repository.dart` (`rename`, `saveSchedule`), `entities/weekly_schedule.dart` (`source`, `copyWith`), `errors/errors.dart` (`Conflict`) |
| Use cases | `lib/use_cases/` | `save_access_token.dart` (`requiredScopes`), `check_saved_token.dart` (`CheckSavedToken`, new), `rename_channel.dart` (`RenameChannel`, `InvalidCaption`, new), `save_schedule.dart` (`SaveSchedule`, `InvalidSchedule`, new) |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | `rename`, `saveSchedule`, `PUT` status mapping, `source` |
| Entry / Framework | `lib/entry/flutter/`, `lib/entry/config/app.dart` | `ui/rename_dialog.dart` (new), `ui/channel_card.dart` (`onLongPress`), `channels/channel_list_screen.dart` (sheet), `channels/channel_list_controller.dart` (`rename`, `saveSchedule`, `reload`), `thermostat/schedule_screen.dart` (editor), `thermostat/schedule_grid.dart` (new), `thermostat/thermostat_screen.dart` (opens the editor with the controller), `sign_in/sign_in_screen.dart` and `sign_in_controller.dart` (hint and message), `app.dart` (`CheckSavedToken` at start) |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/server.dart` (`PUT`), `lib/src/state.dart` (caption, schedule, `setSchedule`), `lib/src/sanitiser.dart` (`_scope`), `fixtures/token_info.json` (scope) |
| Docs | `CLAUDE.md`, `docs/adr/0014-…` | Supla Cloud facts; scope decision |

`architecture_test.dart` still applies: the use cases import no Flutter, `package:http` or `entry/`.

## 7. Security-relevant surface

- **Secret and least privilege:** the saved token now also carries `channels_rw`, so a stolen token can rename
  channels and change any channel's configuration, not only read and act. Storage is unchanged (Keystore-backed
  secure storage, never logged; mobile-app-foundation threats T1). The app uses `channels_rw` only for caption and
  `weeklySchedule`.
- **Authorisation:** scopes are checked at sign-in and at every session start (ADR-0014); a token that loses a scope
  is dropped before use.
- **Inputs from the user:** the caption (trimmed, 1–100 characters, sent as a JSON string, shown with `Text`, never
  interpreted) and the schedule (672 quarters from a fixed palette, setpoints from steppers within the cloud's
  constraints), checked in the use cases before any request and again by the cloud.
- **Inputs from the cloud:** the `PUT` reply body is not parsed; the reload goes through the existing tolerant
  parsing. `source` is only echoed back to the cloud that sent it.
- **Physical effect:** a schedule decides when the heating runs; a wrong save can leave the house unheated or
  overheated until corrected. Safeguards: explicit Save, "Discard changes?" on leaving, a conflict never overwrites,
  setpoints only within the thermostat's constraints, and the thermostat's state line still shows what it does.
- **Personal data:** the schedule reveals when the household is home (thermostat-modes threats M4); it stays in memory
  only and is sent only to the account's cloud. Captions are personal data already shown and are now also sent.
- **Fixtures:** no new recorded data; `PUT` changes only the fake's memory.
- No new endpoint host, storage or network exposure. PSP §3 data and the §2 security context are unchanged; the PAT's
  capability grows as above.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `requiredScopes`; `CheckSavedToken` (pass; missing scope clears and throws; `Unauthorized` clears and throws; `NotReachable`/`ServerError` keep the store); `RenameChannel` (trim, empty, 100 and 101 code points, emoji); `SaveSchedule` (each `InvalidSchedule` rule, valid save calls the port with the edited schedule and the loaded `source`); `WeeklySchedule.copyWith` keeps `source` | `test/unit/` |
| Adapter | `MockClient`: rename body exactly `{"caption": ...}`; schedule body exactly `config` + `configBefore`, `configBefore` byte-equal to the loaded JSON (incl. `21` stays `21`), unknown keys copied, modes unchanged; status mapping 200/400/403/409/500/timeout; null `source` throws | `test/integration/` |
| Integration | Rest client against the fake: rename then list shows the caption; save then list shows the schedule; `setSchedule` then save gives `Conflict`; invalid schedule 400 → `ActionRejected`; scopes without `channels_rw` → `Unauthorized` on `PUT` | `test/integration/` |
| Fake cloud | `PUT` body rules, caption length, schedule validation, `configBefore` 409 rule, 403 without `channels_rw` | `packages/supla_fake_cloud/test/` |
| Widget | App start with a saved token: missing scope → sign-in with the message, `NotReachable` → list; sign-in hint; long press → sheet → dialog, Save enabled rules, errors kept in the dialog; editor: tap and drag paint, palette, program dialog limits, Save enabled only after a change, discard prompt, conflict message and reload, success snack bar | `test/widget/` |
| Golden | Rename dialog; schedule editor (made-up schedule, light and dark), program dialog | `test/goldens/` |
| UX (Patrol) | On the fake: rename a channel, see the new caption; paint a range in a thermostat's schedule, save, reopen and see it | `patrol_test/` |
| Live | `token-info` grants the four scopes; no `PUT`; `STOP` test unchanged | `test/live/` |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Sign-in: a token with `channels_r`, `channels_ea`, `locations_r` was accepted; now `channels_rw` is also required
  (ADR-0014). Relied on by every user's saved token, the fake's `token-info` fixture, the sign-in tests and Patrol;
  consequence: users make a new token once; the fixture's scope gains `channels_rw`; tests that set scopes list four.
- App start with a saved token: opened the list with no request first; now calls `token-info` once and drops a token
  missing a scope or refused with 401/403. Relied on by `app_test.dart` and Patrol's restart paths; consequence: their
  fakes answer `verify`, and one more request per start.
- Live suite: the `token-info` test checked three scopes; now four. Relied on by `just live`; consequence: the
  engineer regenerates the live token with `channels_rw` (§5.8).
- Schedule screen: was read-only with no refresh; now an editor that saves and reloads. Relied on by the schedule
  widget tests and goldens and thermostat-modes G5; consequence: those tests and goldens change.
- Channel list loading: loaded once per session; now also reloaded after each successful rename or schedule save and
  after a schedule conflict. Relied on by `possibleActions` (ADR-0012), `temperatureRange` and captions, which update
  then too; consequence: none breaks, they only refresh sooner.
- Card long press: did nothing; now opens the rename sheet. Relied on by no test; consequence: none.
- Fake cloud: answered `PUT` with 404 (no route); now serves rename and schedule writes. Relied on by no test.
- `DomainError`: gains `Conflict`. Relied on by exhaustive switches over it, if any; consequence: they gain a case.
- CLAUDE.md "Supla Cloud facts", "Required token scopes" and "the four domain errors" (not an approved artifact):
  updated.

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | 3 Constraints | "PAT scopes needed: `channels_r` (channel list and `/channels/states`), `channels_ea` (execute actions), `locations_r` (location captions)" | stale | `channels_rw` is also needed, for rename and schedule writes (ADR-0014; channel-writes §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Sign in | "if any of `channels_r`, `channels_ea`, `locations_r` is missing from the returned scope, sign-in fails and names the missing scopes" | stale | The four scopes including `channels_rw` are checked, at sign-in and at every session start (ADR-0014; channel-writes §5.1) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Errors | "The REST adapter maps failures to four domain errors" … "`ActionRejected` (4xx on an action → message on the control)" | stale | Five: `Conflict` (409 on a write) is added, and `ActionRejected` also covers any other 4xx on a write (channel-writes §5.2, §5.3) |
| docs/sdd/design/mobile-app-foundation.md | 5.4 Fake Supla Cloud | "It serves `/token-info`, `/channels`, `/channels/states` and `PATCH /channels/{id}` from JSON fixtures" | stale | It also serves `PUT /channels/{id}` for caption and `weeklySchedule` (channel-writes §5.7) |
| docs/sdd/design/mobile-app-foundation.md | 7 Security-relevant surface | "the app requests and checks only `channels_r`, `channels_ea`, `locations_r`" | stale | It requests and checks `channels_r`, `channels_rw`, `channels_ea`, `locations_r` (ADR-0014) |
| docs/sdd/design/sensors-meters-icons.md | 3 Constraints | "The token scopes stay `channels_r`, `channels_ea`, `locations_r`" | stale | The token also needs `channels_rw` since channel-writes (ADR-0014) |
| docs/sdd/design/cover-controls.md | 3 Constraints | "Token scopes stay `channels_r`, `channels_ea`, `locations_r`." | stale | The token also needs `channels_rw` since channel-writes (ADR-0014) |
| docs/sdd/design/cover-controls.md | 3 Constraints | "loads the channel list once per session (sign-in or app start), so it reads `possibleActions` then" | stale | The list also reloads after each rename, schedule save and schedule conflict (channel-writes §5.4) |
| docs/sdd/design/lighting-controls.md | 3 Constraints | "Token scopes stay `channels_r`, `channels_ea`, `locations_r`." | stale | The token also needs `channels_rw` since channel-writes (ADR-0014) |
| docs/sdd/design/open-close-controls.md | 3 Constraints | "Token scopes stay `channels_r`, `channels_ea`, `locations_r`." | stale | The token also needs `channels_rw` since channel-writes (ADR-0014) |
| docs/sdd/threats/open-close-controls.md | O10 | "Token handling is unchanged (secure storage, exactly `channels_r`, `channels_ea`, `locations_r`, M1 threats T1–T9)" | stale | The token also holds `channels_rw` (ADR-0014; channel-writes threats) |
| docs/sdd/design/thermostat-modes.md | 2 Goals | "G5 Show the weekly schedule, read-only, as time ranges per day." | stale | The schedule is edited on a week grid and saved (channel-writes G2–G4) |
| docs/sdd/design/thermostat-modes.md | 5.1 | "loaded with the channel list once per session as `temperatureRange` is" | stale | The list also reloads after each rename, schedule save and schedule conflict (channel-writes §5.4) |
| docs/sdd/design/thermostat-modes.md | 5.5 Schedule screen | "`ScheduleScreen` …, read-only, from `channel.schedule` … It shows no controls and does not refresh" | stale | `ScheduleScreen` is the editor of channel-writes §5.6; the ranges text stays in the program list |
| docs/sdd/threats/thermostat-modes.md | M7 | "it is loaded once per session, so a change made in the Supla web app shows after the next sign-in or app start" | stale | It also reloads after each save and on a conflict, which shows a change made elsewhere (channel-writes §5.4, §5.6) |
| docs/adr/0012-controls-offered-from-possible-actions.md | Consequences | "`possibleActions` is read only with the channel list, once per session" | stale | Also after each rename, schedule save and schedule conflict (channel-writes §5.4) (ADR, not annotated) |

ADR-0002's decision on scopes changes: ADR-0014 supersedes it (§5).

## 12. Assumptions

- The cloud accepts a schedule `PUT` while the thermostat is offline and delivers it when the device reconnects, as
  for other config; if it refuses, the error shows and the edits stay.
- A schedule `PUT` to a thermostat driven by a master thermostat is either applied or refused with a 4xx; it does not
  corrupt the master's schedule (gaps-hvac-rename §1.2, not verified).
- The cloud's caption limit of 100 counts characters as PHP's length assertion does; a caption the app accepts but
  the cloud refuses (multi-byte text near 100) shows the rejection in the dialog.
- The cloud's validation errors answer 400 or 422, never 409, so a 409 always means a `configBefore` conflict.
- `configBefore` sent byte-for-byte as received compares equal in the cloud's deep equality.
