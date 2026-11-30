# Review — cover-controls

Status: done
Reads: docs/sdd/plan/cover-controls.md

## Departures

- T1
  - Planned: Files: the seven files of T1, listed over several lines
  - Done: the same seven files, no others; logged only because plan-sync denied the commit for six of them
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/lib/domain/entities/action_kind.dart`, `apps/mobile/lib/domain/entities/channel_action.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/pending_tracker.dart`, `apps/mobile/test/unit/domain/channel_action_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`
- T2
  - Planned: Files: the 25 files of T2, listed over several lines; test helpers per file
  - Done: the same files, plus one new shared test helper `apps/mobile/test/support/channel_actions.dart` (`actionsFor`, the actions a function supports) that the in-memory channels use; the rest is not a real change, the files are listed because plan-sync reads only the first path of a wrapped `Files:` list
  - Why: the plan allows "a shared test helper"; 18 channel builders would otherwise each spell out their actions
  - Files: `apps/mobile/lib/domain/entities/channel.dart`, `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/use_cases/refresh_channel_states.dart`, `apps/mobile/lib/entry/flutter/ui/channel_card.dart`, `apps/mobile/test/unit/domain/channel_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/entry/channel_icon_test.dart`, `apps/mobile/test/unit/entry/channel_list_controller_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/entry/pending_tracker_test.dart`, `apps/mobile/test/unit/use_cases/list_channels_test.dart`, `apps/mobile/test/unit/use_cases/load_user_icons_test.dart`, `apps/mobile/test/unit/use_cases/prune_history_test.dart`, `apps/mobile/test/unit/use_cases/refresh_channel_states_test.dart`, `apps/mobile/test/widget/accessibility_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/channel_screen_test.dart`, `apps/mobile/test/widget/history_screen_test.dart`, `apps/mobile/test/widget/meter_screen_test.dart`, `apps/mobile/test/widget/thermostat_screen_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/support/channel_actions.dart`
- T4
  - Planned: Files: the six files of T4, listed over several lines
  - Done: the same six files, no others; logged only because plan-sync denied the commit for two of them
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart`, `apps/mobile/lib/entry/flutter/channel_texts.dart`, `apps/mobile/test/integration/supla_cloud_rest_client_test.dart`, `apps/mobile/test/unit/entry/channel_texts_test.dart`, `apps/mobile/test/unit/domain/channel_state_test.dart`
- T5
  - Planned: Patrol change only in "stop a shutter"
  - Done: also the two Patrol tests "toggle a switch" and "hand-made user icon" reach their widget with a new `_reveal` helper (jumps the list) instead of `scrollTo`; the rest is the plan's wrapped `Files:` list, which plan-sync reads only up to its first path
  - Why: with the taller cover cards from T3 and the seven new covers, `scrollTo` times out after 5 s before it reaches the switches and the icon
  - Files: `apps/mobile/patrol_test/app_test.dart`, `packages/supla_fake_cloud/fixtures/channels.json`, `packages/supla_fake_cloud/fixtures/states.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`
- T6
  - Planned: Files: the two files of T6, listed over two lines
  - Done: the same two files, no others; logged only because plan-sync denied the commit for the second one
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/lib/entry/flutter/covers/cover_screen.dart`, `apps/mobile/test/widget/cover_screen_test.dart`
- T6 (sliders offline)
  - Planned: design §5.4 names only Set as disabled while the cover is offline
  - Done: the position and tilt sliders are disabled too while offline, not calibrated, or when `shutPartially` is not offered
  - Why: same as the thermostat dial, which is disabled while offline; a slider that cannot be sent is misleading
- T7
  - Planned: Files: the eight entries of T7, listed over several lines
  - Done: the same files, no others, plus the rename of `_shutterButtons` to `_coverButtons` (a T2 Minor); logged only because plan-sync may deny the commit for the later paths
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/lib/entry/flutter/channels/channel_list_screen.dart`, `apps/mobile/lib/entry/config/app.dart`, `apps/mobile/test/widget/channel_card_test.dart`, `apps/mobile/test/widget/channel_list_screen_test.dart`, `apps/mobile/test/widget/app_test.dart`, `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/list.png`
- T8
  - Planned: Files: the six entries of T8, listed over several lines
  - Done: the same files, no others, plus the `cover.png` golden and a taller canvas (1800) for the list golden; logged only because plan-sync denied the commit for two of them
  - Why: the plan-sync hook seems to read only the first file of a wrapped `Files:` list
  - Files: `apps/mobile/test/goldens/screens_golden_test.dart`, `apps/mobile/test/goldens/goldens/ci/list.png`, `apps/mobile/test/goldens/goldens/ci/cover.png`, `apps/mobile/patrol_test/app_test.dart`, `apps/mobile/test/live/supla_cloud_live_test.dart`, `CLAUDE.md`, `docs/sdd/evidence/cover-controls/ux-live.md`

## Findings

- T1 code review 1 · Minor 1 — the T1 departure's Files line left out `action_kind.dart` — fixed in T1
- T1 code review 1 · Minor 2 — the tilt-only pending test uses a roller shutter, which has no tilt — noted, not fixed: `_confirms` does not look at the function
- T2 code review 1 · Minor 1 — `_shutterButtons` name is now slightly off: the row shows for any of reveal, shut, stop (`channel_card.dart`) — fixed in T7
- T2 code review 1 · Minor 2 — import order of `../../support/channel_actions.dart` in `refresh_channel_states_test.dart` — noted, not fixed: analyzer passes
- T3 code review 1 · Minor 1 — the seven cover functions are listed twice, in `kind` and `supports` (`channel_function.dart`) — noted, not fixed: small, matches the file's switch style
- T4 code review 1 · Important 1 — the `_battery` doc comment ended up on the new `_shutter` (`supla_cloud_rest_client.dart`) — fixed in T4
- T4 code review 1 · Minor 1 — no test pinned that a fractional `shut` (40.5) is truncated — fixed in T4
- T4 code review 1 · Minor 2 — `_percent` and `_battery` repeat the 0–100 check — noted, not fixed: optional, kept separate
- T4 code review 1 · Minor 3 — no tests for a wrongly typed tilt on a roller shutter or `notCalibrated` with a tilt — noted, not fixed: not required by the design
- T4 code review 2 · Minor 1 — the 0–100 check is still repeated (round 1 Minor 2) — noted, not fixed: as round 1
- T4 code review 2 · Minor 2 — no tests for tilt 0, 100 or above 100 (round 1 Minor 3) — noted, not fixed: as round 1
- T5 code review 1 · Minor 1 — a re-wrapped doc comment at `sanitiser.dart:105` is 114 characters — noted, not fixed: format check passes; tidy in a later task touching the file
- T6 code review 1 · Important 1 — sliders wrapped in `ExcludeSemantics` lost their increase and decrease actions and labels were read twice (`cover_screen.dart`) — fixed in T6
- T6 code review 1 · Minor 1 — Set stayed enabled after a slider was moved back to the reported value — fixed in T6
- T6 code review 1 · Minor 2 — sliders stayed enabled when `shutPartially` is not offered — fixed in T6
- T6 code review 1 · Minor 3 — a null value shows the disabled slider at 0 beside "unknown" — noted, not fixed: accepted by design §5.4
- T6 code review 1 · Minor 4 — per-slider reset runs in `build`, as the thermostat does — noted, not fixed: correct as is
- T6 code review 1 · Minor 5 — theme-only styling and changed-values-only Set confirmed — noted, not fixed: no issue
- T6 code review 1 · Minor 6 — the commit carries the plan-sync departure entry — noted, not fixed: acceptable
- T6 code review 2 · Minor 1 — a disabled slider with no reported value sits at 0 while the text says "unknown" — noted, not fixed: cosmetic, accepted by design §5.4
- T7 code review 1 · Minor 1 — the T7 departure entry logs the `_coverButtons` rename and the plan-sync workaround — noted, not fixed: bookkeeping only
- T8 code review 1 · Minor 1 — the edited shutter line in `CLAUDE.md:112` is about 125 characters — noted, not fixed: CLAUDE.md is not an SDD artifact; rewrap with the next CLAUDE.md edit
- feature review 1 · Important 1 — the card shows the `Switch` when the channel offers `turnOn` alone, so a switch without `TURN_OFF` sends a `TurnOff` the cloud rejects (`channel_card.dart:206`) — fixed in T9
- feature review 1 · Minor 1 — the Reveal/Shut/Stop row is built twice, in the card and the cover screen — noted, not fixed: two small builders; a shared widget can come with the next cover change
- feature review 1 · Minor 2 — `ChannelAction.kind` is read only in tests; the card and screen pair actions and kinds by hand — noted, not fixed: the getter is part of the ADR-0012 model for later features
- feature review 1 · Minor 3 — the `addHandmade` doc line in `sanitiser.dart:105` is still 114 characters — noted, not fixed: format check passes
- feature review 1 · Minor 4 — the `CLAUDE.md:112` shutter line is about 125 characters — noted, not fixed: as T8 Minor 1
- feature review 1 · Minor 5 — `isShutter` and its doc comment now mean "a cover that offers STOP" (`channel_card.dart:14`) — noted, not fixed: name kept to limit churn
- feature review 1 · Minor 6 — CLAUDE.md's Architecture section does not mention `CoverScreen` or `Channel.actions` — noted, not fixed: design §6 scoped only the shutter line
- feature review 1 · Minor 7 — `_percent` repeats `_battery`'s 0–100 check — noted, not fixed: as T4
- branch check 1 · Important 1 — ux-refresh design §5.7 "Patrol never uses ids" no longer holds: Patrol finds cards by `Key('channel-card-<id>')` with the id read at runtime from the fake cloud by function — fixed in T10
- branch check 1 · Minor 1 — the fake now checks and applies `SHUT_PARTIALLY` on recorded roller shutters, not listed in design §10 — noted, not fixed: covered by §5.6; no approved statement becomes untrue
- branch check 1 · Minor 2 — the other logged departures (sliders disabled, subset fixture test, golden canvas, `_reveal`) need no annotation — noted, not fixed: no spec affected

## Summary

Built the first M3 feature: roof window (115), facade blind (900), terrace awning (910), projector screen (920),
curtain (930) and vertical blind (940) join the roller shutter on the shutter kind, with tilt for 900/940 and a "Not
calibrated" state. A new cover screen (`entry/flutter/covers/`) sets position and tilt with one `SHUT_PARTIALLY` per
Set; pending clears when the position is within 2 points. Every control now needs the action in the channel's
`possibleActions` (ADR-0012), including the switch, which needs both `TURN_ON` and `TURN_OFF`. The fake cloud has seven
hand-made covers and the cloud's `SHUT_PARTIALLY` rules; Patrol, goldens and a read-only live check cover the rest.

A pull request reviewer should look first at `Channel.offers` and the adapter's tolerant `possibleActions` parsing
(`supla_cloud_rest_client.dart`), the cover screen's slider state and semantics (`cover_screen.dart`), the fake's
`_shutPartially` (`packages/supla_fake_cloud/lib/src/state.dart`), and the hand-edited fixtures. Superseded notes were
added to the mobile-app-foundation, sensors-meters-icons and ux-refresh designs.
