# Design — lighting-controls

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-30
Reads: docs/sdd/psp.md, docs/sdd/research/2026-11-30-control-breadth/research.md, docs/roadmap.md,
docs/sdd/design/cover-controls.md, docs/sdd/design/mobile-app-foundation.md, docs/sdd/design/sensors-meters-icons.md,
docs/sdd/design/ux-refresh.md, docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md,
docs/adr/0005-flutter-app-structure-and-rest-client.md, docs/adr/0007-channel-state-sealed-per-kind.md,
docs/adr/0010-ostoja-ui-kit-and-theme.md, docs/adr/0011-golden-tests-with-alchemist.md,
docs/adr/0012-controls-offered-from-possible-actions.md

## 1. Problem

The app switches lights only through the light switch (140), on or off. Dimmers, CCT dimmers, RGB controllers and
their combinations (180, 185, 190, 200, 205) and the staircase timer (300) are "unsupported in this version":
brightness, white temperature and colour cannot be seen or set. Roadmap M3 ("Control breadth") closes these gaps;
this is the second of the five M3 features (research "Recommended split", row 2; engineer, 2026-11-30).

## 2. Goals and non-goals

Goals:

- G1 Show and switch on or off the five light functions: dimmer (180), CCT dimmer (185), RGB lighting (190), dimmer
  and RGB (200), CCT dimmer and RGB (205).
- G2 Set brightness (180, 185, 200, 205), white temperature (185, 205), and colour as hue plus colour brightness (190,
  200, 205) on a light screen opened from the card.
- G3 Show and switch the staircase timer (300) as a switch.
- G4 "Pending" after a light change clears only when the light reports the requested values.
- G5 Fake cloud, fixtures, Patrol and goldens cover the new functions and the light screen.

Non-goals:

- Saturation, `hsv`, `rgb`, colour presets, random colour, `rgbw_command` and the "without turn on" commands.
- Separate on/off of the dimmer and RGB parts of 200 and 205 (`turnOnOff` masks); one Switch covers the channel.
- `TOGGLE`, `TURN_ON_WITH_DURATION`, `COPY`; the staircase timer's run time or remaining time.
- Light configuration and history.
- Any live action: the account has no light or staircase timer (research K13).

## 3. Constraints

- Supla Cloud REST API v3 only (ADR-0002). A light change is `PATCH /channels/{id}` with `SET_RGBW_PARAMETERS` and its
  parameters at the top level, scope `channels_ea` (research K1, K2). `brightness`, `white_temperature` (0 warm,
  100 cold) and `color_brightness` are 0–100, `hue` 0–359; one colour form per request; 1 to 6 keys. `TURN_ON` and
  `TURN_OFF` take no parameters. Token scopes stay `channels_r`, `channels_ea`, `locations_r`.
- State (research supla-source-control §4.3): `on` is true when `brightness` or `color_brightness` is above 0;
  `brightness` for 180, 185, 200, 205; `white_temperature` for 185, 205; `color`, `color_brightness`, `hue`, `hsv`,
  `rgb` for 190, 200, 205. The v3 spec omits `hue` (research supla-api-spec §3 note 3).
- Staircase timer (300): `TURN_ON`, `TURN_OFF`, `TOGGLE`; state `on` (research K5).
- Controls come from `possibleActions` (ADR-0012): each new action adds an `ActionKind`, a `supports` case and an
  adapter name.
- Clean Architecture approach B (ADR-0005); sealed state per kind (ADR-0007); controls extend `ChannelCard`, colours and
  text styles from the theme, the colour slider's hue gradient from `ui/` as the temperature tint is (ADR-0010); goldens
  from in-memory fakes only (ADR-0011); the fake rejects what the cloud would reject (ADR-0003).
- Fixtures and the live account have no light or staircase timer (research K12, K13): the new functions are covered
  by hand-made fake-cloud entries only.
- Live tests send only `STOP` to the safe roller shutter (CLAUDE.md "Safety rules").
- Supla code is GPL-2.0; nothing is copied. Tier L1.

> Superseded by channel-writes design §11 · 2026-12-03: the token also needs `channels_rw` since channel-writes
> (ADR-0014).
>
> Superseded by scenes-groups-schedules plan T19 · 2026-12-08: the token needs the eight scopes of ADR-0016:
> `channels_r`, `channels_rw`, `channels_ea`, `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`,
> `channelgroups_ea`.
>
> Superseded by cloud-schedules design §11 · 2026-12-08: the token needs the ten scopes of ADR-0018.
>
> Superseded by management-token design §11 · 2026-12-23: the token needs the fourteen scopes of ADR-0024.

## 4. Options considered

**Colour control (engineer, 2026-11-30).** (a) Hue slider and colour-brightness slider, sent as `hue` and
`color_brightness` (chosen); (b) hue, saturation and value sent as `hsv`; (c) a row of colour presets. (a) is the
smallest that sets any colour; white comes from the dimmer part of 200 and 205. (b) adds pastels and a third slider;
(c) limits the colours.

**Light card (engineer, 2026-11-30).** (a) The card keeps the on/off `Switch` and opens the light screen on tap
(chosen); (b) the card opens the screen only. (a) keeps switching a light one tap, as for the light switch today.

**When to send (engineer, 2026-11-30).** (a) On slider release, one action per finished drag with only the moved
value (chosen); (b) a Set button, as on the cover screen; (c) while dragging, throttled, as the official app does
(research gaps-core-android §2.2). Lights are the low risk class (research K14), so (a) gives direct feedback without
a confirming step; (c) floods requests and makes pending matching ambiguous.

**Staircase timer (engineer, 2026-11-30).** (a) A switch (chosen); (b) a switch with the configured run time; (c) left
out. (a) needs only a function mapping; (b) needs config parsing for a value the user cannot change here.

**State model (engineer, 2026-11-30).**

| Option | For | Against |
| --- | --- | --- |
| **A. One `LightState` kind for the five functions, parts by function (chosen)** | One adapter branch, one card case, one screen showing only the function's sliders | Fields are null for parts a function lacks |
| B. One state and action per light family | The type says which parts exist | Five subtypes, five card and screen branches for the same sliders |
| C. Dimmers now, colour later | Smaller feature | The light screen is built twice |

ADR-0007 holds with A: the five functions report one shape (`on` plus levels and colour, research K2), so they are one
new kind and one new subtype; a part a function lacks is null, as a missing reading is elsewhere. The staircase timer
reports the switch shape, so it joins the switch kind.

## 5. Chosen design

![Set a light's brightness](../diagrams/lighting-controls/set-light.svg)

Diagram source: [set-light.puml](../diagrams/lighting-controls/set-light.puml).
ADRs: none (ADR-0007 and ADR-0012 cover the decisions).

### 5.1 Domain

```text
StateKind       + light
ActionKind      + setLight
ChannelAction   + SetLight(brightness: int?, whiteTemperature: int?, hue: int?, colorBrightness: int?)
                  // at least one value; brightness, whiteTemperature, colorBrightness 0–100, hue 0–359;
                  // hue and colorBrightness both set or both null
ChannelFunction + dimmer(180), dimmerCct(185), rgbLighting(190), dimmerAndRgb(200), dimmerCctAndRgb(205):
                  kind = light; supports turnOn, turnOff, setLight
                + staircaseTimer(300): kind = switchKind; supports turnOn, turnOff
                + hasDimmer (180, 185, 200, 205), hasCct (185, 205), hasRgb (190, 200, 205)
LightState      on: bool?, brightness: int?, whiteTemperature: int?, hue: int?, colorBrightness: int?,
                batteryLevel: int?
```

- `SetLight` throws `ArgumentError` when every value is null, a value is out of range, or only one of `hue` and
  `colorBrightness` is set. The pair keeps every colour request in the form the cloud documents for
  `color_brightness` (combined with a colour, research supla-source-control §4.1).
- `LightState` fields a function lacks are null (`hasDimmer`, `hasCct`, `hasRgb` say which apply).

### 5.2 Adapter and use cases

- `possibleActions` name `SET_RGBW_PARAMETERS` maps to `setLight`; `TOGGLE` and `COPY` stay ignored.
- `_state` for the light kind reads `on`, and, by the function's parts, `brightness`, `white_temperature`, `hue` and
  `color_brightness`, under the existing rules: a missing key gives null, a key that is not a number (or, for `on`,
  not a bool) makes the reply a `ServerError`, and a number is read as `num` and truncated to `int`, as `shut` and
  `fillLevel` are; a value outside its range (0–100, `hue` 0–359) becomes null. Keys of parts the function lacks are
  not read; `color`, `hsv` and `rgb` are not read. The staircase timer is parsed as a switch.
- `execute` sends `SetLight` as `{"action": "SET_RGBW_PARAMETERS", "brightness": b, "white_temperature": w, "hue": h,
  "color_brightness": c}`, leaving out null values. Failures map as today.
- `RefreshChannelStates` and `ExecuteChannelAction` are unchanged.

### 5.3 Card and list

- A light card shows the `Switch` (when the channel offers `turnOn` and `turnOff`, as switches do) and the value line
  "off", or "on" followed by the levels the function has: "on, 60 %" (`brightness`, 180 and 185), "on, colour 80 %"
  (`colorBrightness`, 190), "on, 60 %, colour 80 %" (200 and 205, so a light lit only by its RGB part reads "on, 0 %,
  colour 80 %"); a null level is left out, and "unknown" shows when `on` is null. A light card that offers `setLight`
  opens the light screen on tap and shows the chevron.
- The staircase timer card is a switch card ("on", "off", "unknown").
- `ChannelCard` and `ChannelListScreen` gain an optional `onOpenLight`, as `onOpenCover`; `app.dart` wires it to push
  `LightScreen`.
- Built-in icon: `Icons.lightbulb` for the light kind; the staircase timer keeps the switch icon. User icon image:
  1 when `on` is true, else 0, as for a switch.

### 5.4 Light screen

`LightScreen` (`entry/flutter/lights/light_screen.dart`), with the `ChannelScreenState` mixin, shares the list's
controller as the cover screen does:

- An on/off `Switch` as on the card.
- Sliders by the function's parts, each in steps of 1 and labelled with the chosen value: "Brightness" (`hasDimmer`,
  0–100, "60 %"), "White temperature" (`hasCct`, 0–100, "30 %", with "warm" at 0 and "cold" at 100), "Colour" (`hasRgb`,
  hue 0–359, "120°", its track the hue gradient from `ui/hue_track.dart`) and "Colour brightness" (`hasRgb`, 0–100, "80
  %"). The semantics value text is the same as the label. Each starts at the reported value; a null value disables the
  slider and shows "unknown". The two colour sliders are disabled unless both `hue` and `colorBrightness` are known.
- Releasing a slider (`onChangeEnd`) sends one `SetLight` with that value only; a colour slider sends `hue` and
  `colorBrightness` together, the other taken from the screen. Nothing is sent while dragging, nor when the released
  value equals the reported one.
- Each slider drops the user's value when its reported value changes, as on the cover screen.
- All controls are disabled while the channel is offline. Pending, "Not confirmed by the device", the action error and
  `ErrorBanner` show as on the cover screen. The sliders have semantics labels and value texts.

### 5.5 Pending

`PendingTracker._confirms` gains `SetLight`: confirmed by a refresh whose `LightState` has every sent value within
2 points (hue within 2 degrees, around 359–0). `TurnOn`/`TurnOff` on a light match `LightState.on`, as they match
`SwitchState.on`. Timings are unchanged (30 s, then "Not confirmed by the device").

### 5.6 Fake cloud and fixtures

- `addHandmade` appends one channel each for 180, 185, 190, 200, 205 with `possibleActions` `SET_RGBW_PARAMETERS`,
  `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY`, and one for 300 with `TURN_ON`, `TURN_OFF`, `TOGGLE`, `COPY` (research
  supla-source-control §3), after the cover entries, so earlier ids do not change. Light states start on, with
  `brightness` 60, `white_temperature` 50, `hue` 120 and `color_brightness` 80 for the parts each function has (no
  `color`, `hsv` or `rgb`: the app does not read them); the staircase timer starts off. The sanitiser keeps the number
  keys `brightness`, `white_temperature`, `hue` and `color_brightness`.
- The committed fixture files get the same entries by hand, marked `"_handmade": true`, as cover-controls did; the
  sanitiser test that compares `addHandmade` with the files covers them.
- `CloudState.apply` accepts `SET_RGBW_PARAMETERS` with 1 to 4 keys from `brightness`, `white_temperature`, `hue`,
  `color_brightness`, each an integer in range (`hue` 0–359, others 0–100); an out-of-range value gets 400, as in the
  cloud. A key outside these four also gets 400: stricter than the cloud, which accepts other keys the app never sends
  (§12). Pairing `hue` with `color_brightness` is an app rule (`SetLight`), not checked by the fake; a key of a part the
  function lacks is accepted and not stored, as nothing shows the cloud rejecting it. It stores the values and sets `on`
  as the cloud reports it (a level above 0). `TURN_OFF` on a light sets `on` false and the reported levels 0, keeping
  the last ones; `TURN_ON` sets `on` true and restores them (100 for a level that was never above 0).

### 5.7 Errors

No new error type. A 400 shows as the action error on the card and the screen, as today.

## 6. Architecture

Approach B (Clean Architecture), as in ADR-0005:

| Layer | Directory | Elements |
| --- | --- | --- |
| Domain | `lib/domain/entities/` | `state_kind.dart` (`light`), `action_kind.dart` (`setLight`), `channel_action.dart` (`SetLight`), `channel_function.dart` (six functions, `supports`, `hasDimmer`, `hasCct`, `hasRgb`), `channel_state.dart` (`LightState`) |
| Use cases | `lib/use_cases/` | none changed |
| Entry / Adapter | `lib/entry/adapters/supla_cloud_rest_client.dart` | `SET_RGBW_PARAMETERS` name, light state keys, `SetLight` body |
| Entry / Framework | `lib/entry/flutter/` | `lights/light_screen.dart` (new), `ui/hue_track.dart` (new: the hue gradient for the colour slider's track, the only colours not from the theme, as `temperature_tint.dart` holds its scale), `ui/channel_card.dart` (`onOpenLight`, light value and Switch), `channels/channel_list_screen.dart` (`onOpenLight`), `pending_tracker.dart`, `channel_texts.dart` (value line, icon), `icons/channel_icon.dart` (image index) |
| Entry / Config | `lib/entry/config/app.dart` | `onOpenLight` pushes `LightScreen` |
| Fake cloud | `packages/supla_fake_cloud/` | `lib/src/sanitiser.dart`, `lib/src/state.dart`, `fixtures/channels.json`, `fixtures/states.json` |
| Docs | `CLAUDE.md` | lights line in "Supla Cloud facts" |

`architecture_test.dart` still applies.

## 7. Security-relevant surface

- Inputs: the light state keys and `SET_RGBW_PARAMETERS` in `possibleActions`, parsed by the existing adapter rules;
  out-of-range values become null. Slider values are in range by construction and `SetLight` refuses anything else.
- Physical effect: lights and the staircase timer change light output only (research K14: low risk). One finished
  drag sends one action.
- No new endpoint, scope, secret, storage or network exposure. PSP §3 data and the §2 security context are unchanged.

## 8. Testing approach

| Level | What | Where |
| --- | --- | --- |
| Unit | `fromId`, `kind`, `supports`, `hasDimmer`/`hasCct`/`hasRgb` for the six functions; `SetLight` refuses no values, out-of-range values and a lone `hue` or `colorBrightness`; `PendingTracker` confirms `SetLight` within 2 points (hue across 359–0) and not outside, and `TurnOn`/`TurnOff` on `LightState.on`; value line per function, including "on, 0 %, colour 80 %" for 200, and icon index | `test/unit/` |
| Integration | Adapter against the fake: the five lights load as the light kind with `setLight` offered and only their parts set; the staircase timer as a switch; a `SetLight` on 180 is answered 202. `MockClient`: the `SET_RGBW_PARAMETERS` body leaves out null values; a string `brightness` gives `ServerError`; `hue` 360 gives null; `brightness` 60.0 reads as 60 | `test/integration/` |
| Widget | Card: Switch, value line, chevron and tap for a light offering `setLight`; staircase card as a switch. Light screen: sliders by function, a null value disables its slider, release sends one `SetLight` with the moved value (colour as a pair), no send while dragging or for an unchanged value, the screen's `Switch` sends `TurnOn`/`TurnOff`, pending, "Not confirmed by the device" and the action error show, disabled offline, a new reported value resets the slider, value texts and semantics | `test/widget/` |
| Golden | Light screen for 180 and 205, light and dark; list with a light card | `test/goldens/` |
| Fake cloud | `apply`: `SET_RGBW_PARAMETERS` with `brightness` on 180 → 202 and stored; `hue` alone on 190 → 202; `white_temperature` on 180 → 202, not stored; `brightness: 101`, `hue: 360` and an extra key → 400; `TURN_OFF` then `TURN_ON` on a light restores its levels; hand-made entries match the fixture files | `packages/supla_fake_cloud/test/` |
| Live | Unchanged (no light on the account) | `test/live/` |
| UX | Patrol: open the CCT and RGB light (205), move brightness, see one `SET_RGBW_PARAMETERS` and pending clear; switch a light off from its card; "toggle a switch" finds the power switch by function | `patrol_test/` |

## 9. Open questions

None.

## 10. Behaviour changes and consequences

- Dimmer, CCT dimmer, RGB lighting, dimmer and RGB, CCT dimmer and RGB, staircase timer: were "unsupported in this
  version"; now light cards (and a switch card for 300) with controls. No test relies on these being unsupported (the
  unsupported-label tests use function 290); consequence: the list shows six more cards with the fake cloud; their
  leading icon changes from the unsupported icon to `Icons.lightbulb` (lights) or the switch icon (300), and a user
  icon shows image 1 when the light is on; the new `LightState` adds a case to every exhaustive switch over
  `ChannelState` (adapter, card, texts, icon, pending) and the function id-count test changes.
- Switch card `Switch`: shown for switches (130, 140); now also for the five lights and the staircase timer when they
  offer `turnOn` and `turnOff`. Relied on by the card tests, the goldens and Patrol "sign in, see list, toggle a
  switch", which taps the first `Switch` on the list and expects it off; consequence: card tests added, existing
  goldens unchanged (no light in them), and that Patrol test finds the power switch's card by function through
  `/api/3/channels`, as "stop a shutter" does since cover-controls, because a hand-made light (on) may come first.
- `PendingTracker` on/off matching: matched `SwitchState.on` only; now also `LightState.on`. Relied on by the card
  Switch; consequence: a light's Switch shows pending until the light reports the state.
- Hand-made fixture entries and the sanitiser: six more appended after the cover entries, added by hand and
  regenerated by the next `just record-fixtures`, as in cover-controls; consequence: the existing hand-made ids are
  unchanged, the sanitiser test keeps the files equal to `addHandmade`, and the sanitiser's state allow-list also
  keeps `brightness`, `white_temperature`, `hue` and `color_brightness`. ADR-0003's check of the fake against the
  real cloud (the live suite) does not reach the six new functions, which the account lacks; the fake's light rules
  rest on the research only (§12).
- Replies that fail: the six functions were unsupported, so none of their keys was checked; now a wrongly typed `on`,
  `brightness`, `white_temperature`, `hue` or `color_brightness` of a function's parts makes the reply a
  `ServerError`, as for any key of a channel's own kind. Relied on by the first load and the poll backoff;
  consequence: such a reply shows the banner and backs off.
- CLAUDE.md "Supla Cloud facts": gains a line for lights (`SET_RGBW_PARAMETERS` keys and ranges) and the staircase
  timer; updated in this feature (not an approved artifact).

## 11. Effect on existing specs

| Artifact | Section | Statement | Kind | What holds now |
| --- | --- | --- | --- | --- |
| docs/sdd/design/mobile-app-foundation.md | §5.2 Ports and domain types | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius)" (code block, alignment spaces collapsed) | stale | `ChannelAction` also has `SetLight(brightness, whiteTemperature, hue, colorBrightness)` (lighting-controls design §5.1), besides `ShutPartially` from cover-controls |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Act | "`REVEAL` / `SHUT` / `STOP` for roller shutters" | stale | Lights also take `SET_RGBW_PARAMETERS` with `brightness`, `white_temperature`, `hue` and `color_brightness`, and the staircase timer takes `TURN_ON`/`TURN_OFF` (lighting-controls design §5.2) |
| docs/sdd/design/mobile-app-foundation.md | §5.4 Fake Supla Cloud | "Fixtures are recorded from the engineer's account by `just record-fixtures` (reads `OSTOJA_LIVE_TOKEN`), which replaces captions, e-mails, GUIDs, auth keys and any token with placeholders; the engineer reviews the diff before committing." | stale | The lighting-controls hand-made entries are also added to the fixture files by hand, marked `"_handmade": true`, and regenerated by the next recording (lighting-controls design §5.6) |
| docs/sdd/design/sensors-meters-icons.md | §5.1 State kinds | "`SwitchState` \| 130, 140, 960, 970 \| `on` (`on`)" | stale | `SwitchState` also serves the staircase timer 300, and a new `LightState` serves 180, 185, 190, 200, 205 with `on`, `brightness`, `whiteTemperature`, `hue`, `colorBrightness` (lighting-controls design §5.1) |
| docs/sdd/design/sensors-meters-icons.md | §5.4 Pending, polling and actions | "`PendingTracker` matches on the state kind (`SwitchState.on`, `ThermostatState.targetTemperature`); its rules and timings are M1's." | stale | It also matches `LightState.on` for `TurnOn`/`TurnOff`, and every value of a `SetLight` within 2 points (hue within 2 degrees across 359–0); timings stay M1's (lighting-controls design §5.5) |
| docs/sdd/design/sensors-meters-icons.md | §5.5 Fixtures, fake cloud and live checks | "Fixtures are re-recorded with `just record-fixtures` and the diff reviewed before commit, as in M1." | stale | The lighting-controls light entries are added to the fixture files by hand, marked `"_handmade": true`, then regenerated by recording (lighting-controls design §5.6) |
| docs/adr/0003-test-strategy-fake-cloud-live-suite-patrol.md | Decision | "Fixtures are refreshed by a recording command that strips identifiers and secrets; changes are reviewed before commit." | stale | Recording stays the way fixtures are refreshed; lighting-controls adds its hand-made entries by hand once, and recording regenerates them (lighting-controls design §5.6) (ADR, not annotated) |
| docs/adr/0007-channel-state-sealed-per-kind.md | Decision | "`ChannelState` (in `apps/mobile/lib/domain/entities/`) is a sealed class with one subtype per state kind: `SwitchState`, `ShutterState`, `ThermostatState`, `ClimateState`, `ScalarState`, `BinaryState`, `TankState`, `ElectricityMeterState`, `ImpulseCounterState` and `UnsupportedState`." | stale | The decision stands; `LightState` is a new subtype for the new light kind (lighting-controls design §4, §5.1) (ADR, not annotated) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ChannelAction TurnOn \| TurnOff \| Reveal \| Shut \| Stop \| SetTemperature(celsius) \| ShutPartially(percent: int?, tilt: int?)" (code block, line break, comment and alignment spaces collapsed) | stale | `ChannelAction` also has `SetLight` (lighting-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "ActionKind turnOn \| turnOff \| reveal \| shut \| stop \| shutPartially \| setTemperature" (code block, alignment spaces collapsed) | stale | `ActionKind` also has `setLight` (lighting-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §5.1 Domain | "`ChannelFunction.supports` lists what the app can draw per function: switches 130 and 140 `turnOn`/`turnOff`; the seven covers `reveal`, `shut`, `stop`, `shutPartially`; thermostat 420 `setTemperature`; nothing for every other function." | stale | Also the five lights `turnOn`, `turnOff`, `setLight`, and the staircase timer 300 `turnOn`, `turnOff` (lighting-controls design §5.1) |
| docs/sdd/design/cover-controls.md | §5.2 Adapter and use cases | "maps `possibleActions[].name` to `ActionKind`: `TURN_ON`, `TURN_OFF`, `REVEAL`, `SHUT`, `STOP`, `SHUT_PARTIALLY`, `HVAC_SET_TEMPERATURE`; every other name is ignored." | stale | `SET_RGBW_PARAMETERS` also maps, to `setLight` (lighting-controls design §5.2) |
| docs/sdd/design/mobile-app-foundation.md | §5.3 Flows, Supported functions | "Controllable: `POWERSWITCH` (130), `LIGHTSWITCH` (140), `CONTROLLINGTHEROLLERSHUTTER` (110), `HVAC_THERMOSTAT` (420)" | stale | Also 180, 185, 190, 200, 205 and 300 (lighting-controls design §5.1), besides the covers cover-controls added |
| docs/sdd/design/sensors-meters-icons.md | §5.3 User icons | "The index follows the cloud's visual-state order (research `cloudhist-user-icons.md` F2a): 1 when a `SwitchState` is on, a `BinaryState` is hi, or a `ShutterState` is fully shut" | stale | Also 1 when a `LightState` is on; the four visual states of 200 and 205 are not distinguished (lighting-controls design §5.3) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "Controls: a `Switch` at the card's top right for switches" | stale | Also for lights and the staircase timer when they offer `turnOn` and `turnOff` (lighting-controls design §5.3) |
| docs/sdd/design/ux-refresh.md | §5.3 Home screen, Controls | "every card that opens a screen on tap (thermostat, meter, and climate when `onOpenHistory` is set) shows a chevron" | stale | A light card that offers `setLight` also opens a screen (the light screen) and shows the chevron, besides the cover cards from cover-controls (lighting-controls design §5.3) |

## 12. Assumptions

- The cloud returns `hue` in the state of 190, 200 and 205 (research supla-source-control §4.3, from code; the v3 spec
  omits it).
- The cloud accepts `color_brightness` with `hue` despite the spec marking it deprecated, and `brightness` and
  `white_temperature` in `SET_RGBW_PARAMETERS` though the spec does not list them (research supla-api-spec §3).
- A light reports a value within 2 points of the requested one once it has applied it.
- The cloud sends the light levels, `hue` included, as numbers (integers or whole floats); `hue` is computed by the
  cloud from the colour and its type is not documented.
- The fake's 400 for a key other than the four the app sends does not hide a case the app needs: the app sends only
  those four.
- The hand-made `possibleActions` for the six functions match the real cloud's (research supla-source-control §3; no
  such channel on the account to check).
- A staircase timer whose run time is shorter than the time to the next refresh may never report "on"; its `TurnOn`
  then shows "pending" and, after 30 s, "Not confirmed by the device" (accepted, research K5: no remaining-time key).
