# Design — channel-writes

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-03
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

> Superseded by email-sign-in design §11 · 2026-12-06: the live suite still writes nothing to channels and sends only
> `STOP` to the safe shutter; its opt-in e-mail test writes to the account's PAT list, creating and deleting
> `Ostoja · live-test` PATs (email-sign-in design §5.7).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002, superseded by ADR-0014 for the scopes). Rename is
  `PUT /channels/{id}` with `{"caption": "..."}`: a string of at most 100 characters, answer 200 with the channel; the
  cloud also renames the device's action-trigger channels to `<caption> AT#<n>` (research K9).
- A schedule write is `PUT /channels/{id}` with a partial `config` (`{"weeklySchedule": {...}}`), the way the Supla
  web app sends it. With `configBefore` the cloud compares each top-level key it receives against what it holds now
  and answers 409 when the key changed since it was fetched (deep equality of decoded JSON, no version number)
  (research K8, gaps-hvac-rename §1.3).
- The cloud validates `weeklySchedule`: 672 quarters, each 0 or a key of `programSettings`; each program has `mode`,
  `setpointTemperatureHeat`, `setpointTemperatureCool`; the setpoints the mode uses within the default temperature
  constraint; HEAT_COOL heat at most cool minus `autoOffsetMin` and, if set, no more than `autoOffsetMax` apart
  (gaps-hvac-rename §1.2). The API reports the minimum gap as `config.temperatureConstraints.heatCoolOffsetMin`, which
  the app already reads as `heatCoolOffset` (§12). Assertion failures answer 4xx (400 or 422, unverified).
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
  schedule keeps the JSON it was parsed from, so `configBefore` has the values and JSON types the cloud sent and a
  re-encoded number (`21` against `21.0`) cannot cause a false 409. Fewest new types; one extra GET per save.
- **B: a separate `ChannelWriter` port, update from the 200 body.** Keeps reads and writes apart and saves the GET,
  but the `PUT` reply's shape (config, state) is unverified and the code is larger. Not chosen.

Conflict (engineer, 2026-12-03): reload and drop the edits (chosen) rather than offer to overwrite, which could undo
another person's change without them seeing it.

Rename entry point (engineer, 2026-12-03): long press on any card (chosen), not a menu on the channel screens, which
sensors, switches and gates do not have.

## 5. Chosen design

![Session start with a saved token](../diagrams/channel-writes/session-start.svg)

![Rename a channel](../diagrams/channel-writes/rename.svg)

![Save an edited weekly schedule](../diagrams/channel-writes/save-schedule.svg)

Diagram sources: [session-start.puml](../diagrams/channel-writes/session-start.puml),
[rename.puml](../diagrams/channel-writes/rename.puml),
[save-schedule.puml](../diagrams/channel-writes/save-schedule.puml).
ADRs:
[0014. The app's token also needs channels_rw, checked at every session start][adr-0014] (accepted, supersedes
ADR-0002).

[adr-0014]: ../../adr/0014-token-requires-channels-rw-checked-each-session.md

### 5.1 Scopes and session start

- `requiredScopes` becomes `channels_r`, `channels_rw`, `channels_ea`, `locations_r`. `SaveAccessToken` is unchanged
  otherwise: it fails with `MissingScopes` naming what is missing.
- New use case `CheckSavedToken(verifier)`: calls `verify` on the saved account; returns normally when no required
  scope is missing; throws `MissingScopes` when one is; lets every `DomainError` through. It clears nothing.
- `OstojaApp._start`: when a saved account loads, the list opens as today (`_showList`), and the signed-in part
  (`_SignedInState.initState`) runs `CheckSavedToken` once with the session's client, alongside the first list load,
  so an offline start is not delayed by the check's timeout. `_showList` gains a `checkToken` flag, true from
  `_start` and false from the sign-in path (a fresh sign-in has just checked the scopes), passed to `_SignedIn`. The
  check's result is ignored once `_SignedInState` is unmounted, so a slow check cannot sign out a later session.
  - `MissingScopes` or `Unauthorized`: it calls `onUnauthorized(reason)`, which is `OstojaApp._leave`: `SignOut`
    clears the token and the session's history store (as every other loss of access does; sensor-history §5.3), the
    client is closed and the sign-in screen opens with the reason, the missing-scope message below or the
    `Unauthorized` message. A write sent before the check ends is refused by the cloud with 403 and ends the same way.
  - `NotReachable` or `ServerError`: ignored; the list shows its own errors, and the next start checks again.
- Sign-in screen: the hint names the four scopes as the Supla web app labels them, "Make a token with Channels: Read,
  Modification, Action execution and Locations: Read". The missing-scope message becomes
  `missingScopesText(MissingScopes)` in `use_cases/save_access_token.dart`, next to `MissingScopes`, used by the
  sign-in controller and the start check: "The token lacks required scopes: <names>. Make a new token in Supla Cloud
  and sign in with it."

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: `requiredScopes` is the eight scopes of ADR-0016.
> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the sign-in hint names the eight scopes
> (scenes-groups-schedules design §5.7).
>
> Superseded by cloud-schedules design §11 · 2026-12-08: `requiredScopes` is the ten scopes of ADR-0018.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the hint names the ten scopes (cloud-schedules design
> §5.5).
>
> Superseded by management-token design §11 · 2026-12-23: `requiredScopes` is, and the hint names, the fourteen scopes
> of ADR-0024.

### 5.2 Domain

- `ChannelRepository` gains `Future<void> rename(int channelId, String caption)` and
  `Future<void> saveSchedule(int channelId, WeeklySchedule schedule)`.
- `WeeklySchedule` gains `final Object? source`: the `weeklySchedule` JSON as the adapter decoded it, opaque to the
  domain and use cases, null for a schedule built in tests. `copyWith({quarters, programs})` keeps `source`. An edited
  schedule therefore carries the loaded schedule's `source`, which the adapter sends back as `configBefore`.
- New `DomainError` subtype `Conflict` ("changed elsewhere"): a 409 answer to a `PUT`.
- New use case `RenameChannel(repository)`: trims the caption; throws `InvalidCaption` (use-case exception, like
  `MissingScopes`) when it is empty or longer than 100 characters (counted in Unicode code points; §12); calls
  `rename`.
- New use case `SaveSchedule(repository)`, called with the channel and the edited schedule. Before any request it
  throws `InvalidSchedule` when:
  - `quarters` is not 672 long, or a quarter is neither 0 nor a program key;
  - the programs' keys or modes differ from the loaded ones;
  - a program whose setpoints differ from the loaded ones has a setpoint its mode uses (heat for HEAT, cool for COOL,
    both for HEAT_COOL; none for NOT_SET or OFF) that is null or outside the range, or, for HEAT_COOL, heat above
    cool minus the offset. The range is the channel's `temperatureRange`, or 5–30 °C when it is null (the thermostat
    screen's default); the offset is `heatCoolOffset`, or 0 when null. Setpoints a mode does not use, and programs
    left as loaded, are not checked: the cloud accepted them.

  Then it calls `saveSchedule`. "Loaded" means the channel the caller passes, which the editor keeps from when it
  opened or was last reset (§5.6), not the controller's current channel.

### 5.3 Adapter (`SuplaCloudRestClient`)

- `_send` gains `PUT` with the existing JSON encoding. For `PUT` only: any 2xx is success and the body is not read;
  401/403 `Unauthorized` (as every request); 409 `Conflict`; any other 4xx `ActionRejected('The cloud rejected the
  change.')`; 5xx `ServerError`; network errors `NotReachable`. `PATCH` and `GET` keep their mapping (a 409 to a
  `PATCH`, such as the valve guard, stays `ActionRejected`).
- `rename`: `PUT channels/{id}` with exactly `{"caption": <trimmed caption>}`.
- `saveSchedule`: `PUT channels/{id}` with exactly
  `{"config": {"weeklySchedule": W}, "configBefore": {"weeklySchedule": schedule.source}}`. W is `source` with
  `quarters` replaced by the edited quarters and, for each program key, `setpointTemperatureHeat` and
  `setpointTemperatureCool` replaced by the edited values (null stays null); every other key of `source` and of each
  program (the mode string included) is copied unchanged. `source` is re-encoded from the decoded JSON, so values and
  their JSON types are kept (an integer `21` stays `21`, never `21.0`); that is what the cloud's comparison needs. A
  schedule with a null `source` throws `StateError`: the app only saves schedules it loaded.
- `_schedule` keeps the decoded map as `source` when it parses the schedule.

> Superseded by cloud-schedules plan T19 · 2026-12-09: true for the channel `PUT`s; the schedule `PUT`
> (`PUT schedules/{id}`) gives `ActionRejected('The cloud refused to change this schedule. Turn it off in Supla
> Cloud.')` for every other 4xx (401 and 403 stay `Unauthorized`), 409 included (never `Conflict`), and
> `ActionRejected('This schedule no longer exists.')` for a 404. The schedule `GET schedules/{id}` also maps a 404 to
> that message, and the enable `PATCH schedules` gives `ActionRejected('The cloud refused to turn it on.')` for every
> 4xx except 401 and 403 (`Unauthorized`), 404 and 409 included.

### 5.4 List controller

- `reload()`: takes a new generation (`++_generation`) and a reload number (`++_reloads`, a counter only reloads
  use) and calls `listChannels`; on success, unless `_reloads` has moved on (a later `reload()` started meanwhile), it
  replaces `_channels`, calls `tracker.onRefresh(channels, startedAt: <its
  generation>)` and clears a pending reload; on error it keeps the old list, handles the error as a refresh error
  (banner, or sign-out for `Unauthorized`) and marks a reload pending.
- `_refresh` (the poll) changes in two ways. While a reload is pending it runs `listChannels` instead of
  `RefreshChannelStates`. And it keeps its result only if `_channels` is still the very list (identity) it read when
  it started; otherwise it drops the result and leaves the tracker alone. So a poll that started before or during a
  `reload()` and ends after it can never put the old captions or schedule back; a poll that ends first is replaced by
  the reload anyway. A dropped poll result changes nothing else: no banner change, no notify. A poll that ran
  `listChannels` because a reload was pending, and keeps its result, clears the pending flag; its errors are handled
  as a refresh error, as today.

> Superseded by live-updates design §11 · 2026-12-10: a poll dropped because a pushed live value replaced the list
> still does not overwrite `_channels`, but passes its fetched channels to `tracker.onRefresh` with its own
> generation and handles its error as any failed poll. A poll dropped by a `reload()` is unchanged.

- `rename(channel, caption)` and `saveSchedule(channel, edited)` call their use case, then `reload()`. A write that
  succeeded returns normally even if the reload fails (the write is done; the banner shows the reload error and the
  next poll loads the list). Errors from the use case are rethrown to the caller after `_handle` has run for
  `Unauthorized` (sign-out as today); neither sets the banner or `actionError` for them: the dialog or editor shows
  them. A `Conflict` runs `reload()` and is then rethrown; the caller tells from the channel's schedule whether the
  reload brought a newer one.

### 5.5 Rename UI

- `ChannelCard` gains `onLongPress`, passed to its `InkWell` and to its `Semantics` (`onLongPress`, hint "Rename"),
  so screen readers offer it too. `ChannelListScreen` passes it for every card. A long press opens a bottom sheet
  with one item, "Rename", which opens `RenameDialog` (`entry/flutter/ui/rename_dialog.dart`, new).
- `RenameDialog`: title "Rename", a text field prefilled with the caption (`maxLength` 100, the counter shown), Cancel
  and Save. Save is enabled when the trimmed text passes `RenameChannel`'s rule (1 to 100 code points) and differs
  from the caption. The field's counter counts characters as shown, so text with multi-code-point emoji can show fewer
  than 100 and still disable Save; this is accepted. While saving, both buttons are disabled and a progress indicator
  shows. On success the dialog closes and the list shows the new caption once the reload is done. Every error except
  `Unauthorized` shows its message under the field and keeps the dialog open: `ActionRejected`, `NotReachable`,
  `ServerError`, `Conflict` (shown as "The cloud rejected the change.") and `InvalidCaption` ("Use 1 to 100
  characters."). `Unauthorized` closes it and signs out as today.
- Renaming does not need the device online; the card's offline state does not disable it.

### 5.6 Schedule editor

- The thermostat screen's "Schedule" button opens `ScheduleScreen` (`entry/flutter/thermostat/schedule_screen.dart`)
  as today; it now edits. It is opened with the list controller and the channel id. On opening it keeps a copy of
  the controller's current channel (its `schedule`, `temperatureRange` and `heatCoolOffset`) as "the loaded
  channel"; edits start from it and `SaveSchedule` compares against it. The per-day list of range texts is replaced
  by the grid; `scheduleRangeText` stays and now gives the day columns' semantics values.
- Layout, top to bottom: the program palette, the week grid, a "Set hours…" button, the program list. The layout is
  meant for widths from 360 dp (ux-refresh A3).
  - Colours: `programColour(ColorScheme, int program)` in `ui/theme.dart` (ADR-0010): 0 (Off)
    `surfaceContainerHighest` with text `onSurface`, 1 `primary`/`onPrimary`, 2 `tertiary`/`onTertiary`, 3
    `secondary`/`onSecondary`, 4 `primaryContainer`/`onPrimaryContainer`; a key above 4 reuses the pairs from 1 in
    turn. Each pair is a Material fill and its own text colour, so numbers keep 4.5:1. Each chip shows its program
    number. In the grid, a run of equal quarters in one day shows its program number in the pair's text colour when
    the run is at least 16 logical pixels tall; shorter runs show colour only, and their program is named in the day
    column's semantics value and in the program list. Accepted (§11, ux-refresh §3): grid cells under 48 dp and left
    out of semantics, short runs without a number, and the fills not checked for 3:1 contrast against each other.
  - Palette: one chip per program key as loaded plus "Off", in its colour; the selected chip is the brush; "Off" is
    selected first.
  - Grid (`entry/flutter/thermostat/schedule_grid.dart`, new): seven columns Monday to Sunday, 96 rows of quarters,
    hour labels every 3 hours; the row height divides the available height, at least 4 logical pixels, and the grid
    scrolls only if the screen is shorter than that. A tap paints one quarter; a drag paints every quarter the finger
    passes over, across days too. The grid scrolls with two fingers only, so one-finger drags always paint. The
    cells are far below the 48 dp touch target of ux-refresh §3, so they are excluded from semantics
    (`ExcludeSemantics`): each day column is one semantics node, label "<day> schedule", value its ranges as
    `scheduleRangeText` gives them joined by "; " (e.g. "00:00–06:00  off; 06:00–08:00  Program 2 · 21.0 °C"), with
    a custom semantics action "Set hours" that opens the dialog below with that day selected. The "Set hours…"
    button and the dialog are the accessible path.
  - "Set hours…" (ux-refresh §3 accessibility: 48 dp targets, every gesture also a semantics action): one full-width
    button (48 dp tall, text "Set hours…", key `schedule-set-hours`) under the grid. It opens `SetHoursDialog`
    (`entry/flutter/thermostat/set_hours_dialog.dart`, new): day chips Mon–Sun in a `Wrap`, so they take two rows at
    360 dp (one or more; none selected from the button, the column's day from a column's semantics action), From and
    To times in 15-minute steps (00:00–24:00; `+`/`−` buttons and a dropdown each, 48 dp; first 00:00 and 01:00),
    the program (Off or a loaded key, as chips; first the palette's selected brush), Cancel and Apply. Apply is
    enabled when at least one day is selected and To is after From; it paints those quarters of each selected day as
    a drag would. Every edit the grid allows is thus also possible with 48 dp controls and a screen reader.
  - Program list: one row per program, `programText` (`channel_texts.dart`, new): "Program 1 · 21.0 °C" for HEAT or
    COOL (the setpoint the mode uses), "Program 1 · heat 20.0 °C, cool 24.0 °C" for HEAT_COOL, "Program 1" for
    NOT_SET or OFF, as the read-only screen named them. Tapping a row opens a dialog with a stepper per setpoint the
    mode uses (none for NOT_SET or OFF, whose rows are not tappable), in `temperatureStep` (0.5 °C) inside the range
    of §5.2, and for HEAT_COOL heat at most cool minus the offset. A setpoint loaded outside the range is shown as
    loaded; its first step moves it inside.
- App bar: "Schedule" title, Save (enabled when the grid or a program differs from the loaded schedule and the screen
  is not saving). Back or the system back with edits asks "Discard changes?" with Keep editing / Discard.
- Save: disables the screen, calls `saveSchedule`.
  - Success: the screen closes with a snack bar "Schedule saved".
  - `Conflict` with a reloaded schedule (the controller's channel's schedule `source` is not the same object, by
    identity, as the loaded channel's; a failed reload keeps the old object): the editor makes that channel the
    loaded channel, resets its state to it and shows "The schedule was changed elsewhere. It has been reloaded; make
    your changes again." (If an earlier poll had already reloaded the list while the editor was open and this reload
    fails, the editor resets to that earlier list's schedule; the next Save conflicts again if it is stale.)
  - `Conflict` without one (the reload failed or brought no schedule): the screen closes with "The schedule was
    changed elsewhere. Open it again to see the current one."
  - `ActionRejected`, `NotReachable`, `ServerError`, `InvalidSchedule`: a message under the app bar, the edits kept.
  - `Unauthorized`: signs out as today.
- A thermostat whose schedule is null (none, or not parsable) shows no Schedule button, as today.

> Superseded by thermostat-refinements design §11 · 2026-12-13: `temperatureStep` is 0.1 °C; a step rounds to the
> 0.1 °C grid, then clamps (thermostat-refinements design §5.5).

### 5.7 Fake cloud

- `token-info` scope (the sanitiser's `_scope` constant and `fixtures/token_info.json`) gains `channels_rw`.
- `PUT /channels/{id}`: 404 for an unknown channel; the body must be an object whose keys are exactly `caption`, or
  `config` with optional `configBefore`; anything else 400. When the server was started with test scopes lacking
  `channels_rw`, every `PUT` answers 403.
  - `caption`: a string of at most 100 characters, else 400; sets the channel's caption; 200 with the channel.
  - `config`: must hold only `weeklySchedule`, on a channel that already has one, else 400. It is validated as the
    cloud does (§3), with the constraint named by `defaultTemperatureConstraintName` (`room` when absent) and
    `heatCoolOffsetMin`, else 400. Then, as the cloud's merge does: when the new value equals the stored one or
    `configBefore`'s, nothing changes (200); when `configBefore` is given and its `weeklySchedule` differs from the
    stored one, 409; otherwise the stored one is replaced (200 with the channel).
- `FakeSuplaCloud.setSchedule(channelId, schedule)` (public, for in-process tests) changes the stored schedule as
  another client would, through `CloudState`.

### 5.8 Live check

The `token-info` test checks that the token grants all four required scopes. No `PUT` is sent; the safe-channel
`STOP` test is unchanged. The engineer's live token in `~/.config/ostoja.env` must be regenerated with `channels_rw`
before the next `just live`.

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the `token-info` test checks the eight scopes; the
> live suite also reads scenes and groups, read-only (scenes-groups-schedules design §5.10).
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the `token-info` test checks the ten scopes; the live suite
> also reads the schedules list, read-only (cloud-schedules design §5.7).
>
> Superseded by management-token design §11 · 2026-12-23: the `token-info` test checks the fourteen scopes of ADR-0024.

### 5.9 Docs

CLAUDE.md: the Architecture section's "four domain errors" becomes five with `Conflict`. "Supla Cloud facts":
required scopes are `channels_r`, `channels_rw`, `channels_ea`, `locations_r`; rename and schedule writes are
`PUT /channels/{id}` (200; 409 with `configBefore` when changed meanwhile); the endpoint list gains the `PUT`.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/` | `repositories/channel_repository.dart` (`rename`, `saveSchedule`), `entities/weekly_schedule.dart` (`source`, `copyWith`), `errors/errors.dart` (`Conflict`) |
| Use cases | `lib/use_cases/` | `save_access_token.dart` (`requiredScopes`), `check_saved_token.dart` (`CheckSavedToken`, new), `sign_out.dart` (unchanged, now also run at start), `rename_channel.dart` (`RenameChannel`, `InvalidCaption`, new), `save_schedule.dart` (`SaveSchedule`, `InvalidSchedule`, new) |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | `rename`, `saveSchedule`, `PUT` status mapping, `source` |
| Entry / Framework | `lib/entry/flutter/`, `lib/entry/config/app.dart` | `ui/rename_dialog.dart` (new), `ui/channel_card.dart` (`onLongPress`), `channels/channel_list_screen.dart` (sheet), `channels/channel_list_controller.dart` (`rename`, `saveSchedule`, `reload`), `thermostat/schedule_screen.dart` (editor), `thermostat/schedule_grid.dart` (new), `thermostat/set_hours_dialog.dart` (new), `ui/theme.dart` (`programColour`), `channel_texts.dart` (`programText`), `thermostat/thermostat_screen.dart` (opens the editor with the controller), `sign_in/sign_in_screen.dart` and `sign_in_controller.dart` (hint and message), `app.dart` (`CheckSavedToken` and `SignOut` at start) |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/server.dart` (`PUT`, `FakeSuplaCloud.setSchedule`), `lib/src/state.dart` (caption, schedule, `setSchedule`), `lib/src/sanitiser.dart` (`_scope`), `fixtures/token_info.json` (scope) |
| Docs | `CLAUDE.md`, `docs/adr/0014-…` | Supla Cloud facts; scope decision |

`architecture_test.dart` still applies: the use cases import no Flutter, `package:http` or `entry/`.

## 7. Security-relevant surface

- **Secret and least privilege:** the saved token now also carries `channels_rw`, so a stolen token can rename
  channels and change any channel's configuration, not only read and act. Storage is unchanged (Keystore-backed
  secure storage, never logged; mobile-app-foundation threats T1). The app uses `channels_rw` only for caption and
  `weeklySchedule`.
- **Authorisation:** scopes are checked at sign-in and at every session start (ADR-0014); a token that lacks a scope
  or is refused at start goes through `SignOut`, which clears the token and the on-device history (sensor-history
  threats H2), before the sign-in screen opens.
- **Inputs from the user:** the caption (trimmed, 1–100 characters, sent as a JSON string, shown with `Text`, never
  interpreted) and the schedule (672 quarters from a fixed palette, setpoints from steppers within the cloud's
  constraints), checked in the use cases before any request and again by the cloud.
- **Inputs from the cloud:** the `PUT` reply body is not parsed; a 409 is a conflict only for `PUT`; the reload goes
  through the existing tolerant parsing. `source` is only echoed back to the cloud that sent it.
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
| Unit | `requiredScopes`; `CheckSavedToken` (pass; missing scope throws `MissingScopes`; domain errors pass through; nothing cleared); `RenameChannel` (trim, empty, 100 and 101 code points, emoji); `SaveSchedule` (each `InvalidSchedule` rule; NOT_SET and unused null setpoints pass; an unchanged program loaded out of range passes; null range and offset use 5–30 °C and 0; a valid save calls the port with the edited schedule and the loaded `source`); `programText`; `scheduleRangeText` (kept) for the semantics values; `programColour` for 0–5; `WeeklySchedule.copyWith` keeps `source` | `test/unit/` |
| Adapter | `MockClient`: rename body exactly `{"caption": ...}`; schedule body exactly `config` + `configBefore`, `configBefore` equal in values and JSON types to the loaded JSON (`21` stays `21`), unknown keys copied, modes unchanged; `PUT` status mapping 200/400/403/409/500/timeout; a 409 to a `PATCH` stays `ActionRejected`; null `source` throws | `test/integration/` |
| Integration | Rest client against the fake: rename then list shows the caption; save then list shows the schedule; `FakeSuplaCloud.setSchedule` then save gives `Conflict`; invalid schedule 400 → `ActionRejected`; scopes without `channels_rw` → `Unauthorized` on `PUT` | `test/integration/` |
| Fake cloud | `PUT` body rules, caption length, schedule validation (named constraint, offset), `configBefore` 409 rule and no-op case, 403 without `channels_rw` | `packages/supla_fake_cloud/test/` |
| Widget | App start with a saved token: missing scope or `Unauthorized` → `SignOut` ran (token and history cleared) and sign-in with the message, `NotReachable` or `ServerError` → list stays, nothing cleared; the check does not delay the first load; sign-in hint; list controller: a poll started before or during `reload()` and ending after it cannot overwrite it, a failed reload is retried by the next poll as a full load; long press (and the semantics action) → sheet → dialog, Save enabled rules, errors kept in the dialog; editor: tap and drag paint, "Set hours…" button and a day column's "Set hours" semantics action open the dialog (day preselected or not), Apply rules (no day, To not after From) and painting of the selected days; the screen passes the accessibility guideline checks (tap target, labels, text contrast) with the grid cells excluded from semantics; the day columns' semantics values; palette, program dialog limits, Save enabled only after a change, discard prompt, conflict with and without a reloaded schedule, success snack bar | `test/widget/` |
| Golden | Rename dialog; schedule editor (made-up schedule, light and dark), program dialog, set-hours dialog; they replace the read-only schedule goldens | `test/goldens/` |
| UX (Patrol) | On the fake: rename a channel, see the new caption; paint a range in a thermostat's schedule (drag, then "Set hours…"), save, reopen and see it | `patrol_test/` |
| Live | `token-info` grants the four scopes; no `PUT`; `STOP` test unchanged | `test/live/` |

> Superseded by scenes-groups-schedules design §11 · 2026-12-06: the Live row's `token-info` test grants the eight
> scopes.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the Live row's `token-info` test grants the ten scopes.
>
> Superseded by management-token design §11 · 2026-12-23: the Live row's `token-info` test grants the fourteen scopes of
> ADR-0024.

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Sign-in: a token with `channels_r`, `channels_ea`, `locations_r` was accepted; now `channels_rw` is also required
  (ADR-0014). Relied on by every user's saved token, the fake's `token-info` fixture, the sign-in tests and Patrol;
  consequence: users make a new token once; the fixture's scope gains `channels_rw`; tests that set scopes list four.
  The sign-in hint names the four scopes by their web-app labels and the missing-scope message says to make a new
  token; the sign-in widget tests that check those texts change.
- App start with a saved token: opened the list with no request first; now also calls `token-info` once, alongside
  the first list load, and for a token missing a scope or refused with 401/403 signs out through `_leave` (token and
  history cleared, as on every other loss of access). Relied on by `app_test.dart`, Patrol's restart paths and
  sensor-history's rule that losing access deletes history; consequence: their fakes answer `verify`, one more
  request per start (not delaying the list), and the rule holds at start too.
- Live suite: the `token-info` test checked three scopes; now four. Relied on by `just live`; consequence: the
  engineer regenerates the live token with `channels_rw` (§5.8).
- Schedule screen: was read-only with no refresh; now an editor that saves and reloads. Relied on by the schedule
  widget tests and goldens, the `scheduleRangeText` unit tests in `channel_texts_test.dart` and thermostat-modes G5;
  consequence: those tests and goldens change; the `scheduleRangeText` tests stay (it now feeds the day columns'
  semantics values) and `programText` gets its own. The grid is an accepted exception to ux-refresh §3:
  quarter cells under 48 dp and left out of semantics, runs under 16 logical pixels without a number, and program
  fills not checked for 3:1 against each other; the "Set hours…" button and the day columns' semantics action are
  the accessible path (§11).
- Channel list loading: loaded once per session; now also reloaded after each successful rename or schedule save and
  after a schedule conflict, and retried as a full load by the next poll when that reload fails; a poll whose list
  was replaced while it ran drops its result. Relied on by `possibleActions` (ADR-0012), `temperatureRange` and
  captions, which update then too; consequence: none breaks, they only refresh sooner.
  > Superseded by live-updates plan T24 · 2026-12-10: a poll whose list `applyLive` replaced while it ran keeps the
  > pushed list but still passes its fetched channels to `tracker.onRefresh` and handles its error as any failed poll;
  > a poll dropped by `reload()` still drops its result.
- Card long press: did nothing; now opens the rename sheet. Relied on by no test; consequence: none.
- Fake cloud: answered `PUT` with 404 (no route); now serves rename and schedule writes. Relied on by no test.
- `DomainError`: gains `Conflict`. Relied on by the exhaustive switches in `ChannelListController._handle` and
  `HistoryController` (history_controller.dart); consequence: both gain a case, handled like `ActionRejected` (no
  banner from them; only writes raise it).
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
| docs/sdd/design/thermostat-modes.md | 4 Options considered | "On/off and schedule/manual, the heat/cool thermostat 422, and a read-only schedule view are all in." | stale | The schedule is edited since channel-writes (G2–G4) |
| docs/sdd/design/thermostat-modes.md | 4 Options considered | "(a) Per-day time ranges as text (chosen); (b) a coloured 7×96 grid. (a) is readable on a phone, accessible and needs no colours outside the theme." | stale | The schedule screen is a 7×96 week grid editor, coloured by `programColour` in `ui/theme.dart`; chips are numbered, grid runs only from 16 logical pixels tall, and each day's ranges are named in its column's semantics value and in the program list (channel-writes §4, §5.6) |
| docs/sdd/design/thermostat-modes.md | 6 Architecture | "`channel_texts.dart` (secondary line, state line, schedule ranges)" | stale | `channel_texts.dart` also gives `programText`; `scheduleRangeText` now feeds the day columns' semantics values, and `ScheduleScreen` uses `schedule_grid.dart` and `set_hours_dialog.dart` (channel-writes §5.6, §6) |
| docs/sdd/design/ux-refresh.md | 3 Constraints | "Accessibility targets from the research (K16): text contrast at least 4.5:1, non-text 3:1, touch targets at least 48 dp, every gesture also available as a semantics action." | contradiction | The schedule grid's quarter cells are touch targets below 48 dp and excluded from semantics, runs under 16 logical pixels show no program number, and the program fills are not checked for 3:1 non-text contrast against each other (a program is identified by its number, the day column's semantics value and the program list, not by fill contrast); every grid edit is also offered by the 48 dp "Set hours…" button and each day column's "Set hours" semantics action, through `SetHoursDialog` (channel-writes §5.6). Accepted by the engineer, 2026-12-03 |
| docs/sdd/design/thermostat-modes.md | 8 Testing approach | "schedule screen sections and lines" (Widget row), "schedule screen" (Golden row) | stale | Those tests and the golden are replaced by the editor's tests and goldens; the "schedule range text" unit tests stay (channel-writes §8) |
| docs/sdd/design/mobile-app-foundation.md | 5.3 Flows, Poll | "`RefreshChannelStates` calls `GET /api/3/channels/states` and merges each channel's state and its device's `connected` flag into the loaded channels. A `PollController` runs it every 10 s" | stale | While a reload is pending the poll runs `listChannels` instead, and a poll whose list was replaced while it ran drops its result (channel-writes §5.4) |
| docs/sdd/design/thermostat-modes.md | 4 Options considered | "loaded with the channel list once per session as `temperatureRange` is" | stale | The list also reloads after each rename, schedule save and schedule conflict (channel-writes §5.4) |
| docs/sdd/design/thermostat-modes.md | 5.5 Schedule screen | "It shows no controls and does not refresh: it is the schedule as loaded at sign-in or app start." | stale | `ScheduleScreen` is the editor of channel-writes §5.6: a week grid and a program list, no per-day range texts; it shows the schedule as last loaded, which includes reloads after saves and conflicts |
| docs/sdd/threats/thermostat-modes.md | Accepted (after the threat list) | "Accepted: M7 — the schedule shown is the one loaded at sign-in or app start." | stale | The schedule shown is the one last loaded: at sign-in or app start, or by the reload after a save or a conflict (channel-writes §5.4) |
| docs/sdd/threats/cover-controls.md | C8 | "the next sign-in or app start reads the new list" | stale | The list is also read again after each rename, schedule save and schedule conflict (channel-writes §5.4) |
| docs/sdd/threats/thermostat-modes.md | M7 | "it is loaded once per session, so a change made in the Supla web app shows after the next sign-in or app start" | stale | It also reloads after each save and on a conflict, which shows a change made elsewhere (channel-writes §5.4, §5.6) |
| docs/adr/0005-flutter-app-structure-and-rest-client.md | Decision | "each new endpoint is added with a fake-cloud fixture and a contract test" | stale | `PUT /channels/{id}` has no live contract test (no write against the live account); the fake cloud's validation and `MockClient` tests of the exact bodies stand in for it (channel-writes §5.7, §8) (ADR, not annotated) |
| docs/sdd/design/mobile-app-foundation.md | 5.2 Ports and domain types | "ChannelRepository   listChannels() -> List<Channel>" (with `channelStates`, `execute`) | stale | `ChannelRepository` also has `rename(channelId, caption)` and `saveSchedule(channelId, WeeklySchedule)` (channel-writes §5.2) |
| docs/sdd/design/mobile-app-foundation.md | 6 Architecture | "`Unauthorized`, `NotReachable`, `ActionRejected`, `ServerError`" (Domain / Errors row); "`DecodeCloudAccount`, `SaveAccessToken`, `SignOut`, `ListChannels`, `RefreshChannelStates`, `ExecuteChannelAction`, `SetThermostatTemperature`" (UseCases row) | stale | `Conflict` is a fifth domain error; the use cases also include `CheckSavedToken`, `RenameChannel` and `SaveSchedule` (channel-writes §6) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "The same contract tests, tagged `live`, run on demand against the real cloud" | stale | No live test sends `PUT /channels/{id}` (no write against the live account); the fake's `PUT` validation and 409 rule follow the cloud's source, unchecked live (channel-writes §5.7, §5.8) (ADR, not annotated) |
| docs/adr/0012-controls-offered-from-possible-actions.md | Consequences | "`possibleActions` is read only with the channel list, once per session" | stale | Also after each rename, schedule save and schedule conflict (channel-writes §5.4) (ADR, not annotated) |

ADR-0002's decision on scopes changes: ADR-0014 supersedes it (§5).

## 12. Assumptions

- The cloud accepts a schedule `PUT` while the thermostat is offline and delivers it when the device reconnects, as
  for other config; if it refuses, the error shows and the edits stay.
- A schedule `PUT` to a thermostat driven by a master thermostat is either applied or refused with a 4xx; it does not
  corrupt the master's schedule (gaps-hvac-rename §1.2, not verified).
- The cloud's caption limit of 100 counts characters as PHP's length assertion does; a caption the app accepts but
  the cloud refuses (multi-byte text near 100) shows the rejection in the dialog.
- The cloud's validation errors answer 400 or 422, never 409, so a 409 to a `PUT` always means a `configBefore`
  conflict.
- HEAT_COOL programs edited within `heatCoolOffsetMin` do not exceed the cloud's `autoOffsetMax`, which the app does
  not read or check; if one does, the save is refused and the error shows with the edits kept.
- The cloud's `autoOffsetMin` for HEAT_COOL programs is the value the API reports as
  `temperatureConstraints.heatCoolOffsetMin`; if not, a save the app allows is refused and the error shows.
- `configBefore` re-encoded from the decoded JSON, with its values and JSON types kept, compares equal in the cloud's
  deep equality (`!==` on decoded arrays).
