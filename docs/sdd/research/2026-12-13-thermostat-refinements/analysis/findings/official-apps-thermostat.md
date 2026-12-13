# Official apps: "heating now" / "cooling now" and set-temperature step (category official-apps)

Scope: `supla-android` and `supla-ios` checkouts at `/home/lsawicki/Projects/CDV/supla/` (read-only). Facts only,
file:line cited, no code copied beyond identifiers and numbers. Ids, hosts and account data are not recorded.
Sub-questions: #25 (Q1, heating/cooling now) and #26 (Q2, target step).

Paths below are relative to the checkout root `S = /home/lsawicki/Projects/CDV/supla`.

---

## 1. Flag-level facts (shared by both apps)

| Item | Android | iOS |
| --- | --- | --- |
| HEATING bit | `shared-core/.../thermostat/SuplaThermostatFlag.kt:23` = `1 shl 2` | `SuplaThermostatFlag` enum, `.heating` (used at `SUPLA/Features/Details/ThermostatDetail/ThermostatGeneral/ThermostatGeneralVM.swift:428`) |
| COOLING bit | `SuplaThermostatFlag.kt:24` = `1 shl 3` | `.cooling` (`ThermostatGeneralVM.swift:432`) |
| HEAT_OR_COOL bit | `SuplaThermostatFlag.kt:31` = `1 shl 10`, comment "If set cool else heat" | not referenced in the files read |
| SETPOINT_TEMP_MIN_SET / MAX_SET | `SuplaThermostatFlag.kt:19-20` (bits 0 and 1) | `ThermostatGeneralVM.swift:375`, `:385` |

Both apps read the flag from the channel's `value.flags`, which the apps decode from the device/cloud value (the value
decoding itself is covered by the core-proto and cloud-rest gatherers).

Both apps apply the same two gates before a flag counts as "active":

- **Channel online**: Android `ThermostatGeneralViewModel.kt:796-799` (`ChannelDataEntity.isActive`): `status.online && value.state.isOn() && value.flags.contains(flag)`. iOS `ThermostatGeneralVM.swift:754-757` (`func isActive`): `status().online && value.state.isOn() && value.flags.contains(flag)`. Same logic.
- **`state.isOn()`**: Android `shared-core/.../thermostat/ThermostatValue.kt:63`: `fun isOn() = value.toInt() == 1 || value > 2`. The iOS equivalent was not opened (the `isOn()` definition was not found by grep in the iOS tree; the call is at `ThermostatGeneralVM.swift:756`). Confidence on iOS `isOn` semantics: medium, inferred from the same call shape.

Master/slave children: both apps OR the flag over the channel and over its `MASTER_THERMOSTAT` child channels.
- Android: `ThermostatGeneralViewModel.kt:401-411` (`isFlagActive`), filter at `:402`.
- iOS: `ThermostatGeneralVM.swift:436-447` (`isActive(channelWithChildren, flag)`), filter at `:437`.

---

## 2. How the apps decide "heating now" / "cooling now" (#25)

### 2a. Detail (general) screen

**Android**
- `ThermostatGeneralViewModel.kt:376-377`: `showHeatingIndicator = isFlagActive(..., HEATING)`, `showCoolingIndicator = isFlagActive(..., COOLING)`.
- The view consumes them: `features/details/thermostatdetail/general/ui/ThermostatDetail.kt:227` (`isHeating = viewState.showHeatingIndicator`), `:244` (`if (viewState.showHeatingIndicator)`), `Constraints.kt:95`.
- `SensorIssue.kt:43`: HEATING together with `ANTIFREEZE_OVERHEAT_ACTIVE` is treated as a sensor issue (`general/data/SensorIssue.kt:43`). iOS: `SensorIssue.swift:25` and `:32` do the same for heating and cooling.
- The Android detail VM does NOT derive "heating now" from the mode. The mode-based button is separate: `ThermostatGeneralViewModel.kt:467-473` (`isHeatingModeActive`): `function == HVAC_THERMOSTAT_HEAT_COOL && (mode == HEAT_COOL || mode == HEAT)`; `isCoolingModeActive` at `:471-473` (mode HEAT_COOL or COOL). Used for `HeatingIcon(active = ...)` at `ThermostatDetail.kt:190` and `:198`. This is a **mode** indicator (what the user selected), not "heating now". Only for function 422 (HVAC_THERMOSTAT_HEAT_COOL).

**iOS**
- `ThermostatGeneralVM.swift:426-433` (`handleFlags`): `heatingIndicatorActive = isActive(..., .heating)`, `coolingIndicatorActive = isActive(..., .cooling)`.
- The state's computed `operationalMode` (`ThermostatGeneralVM.swift:566-580`) orders the result as:
  1. `offline` if the channel is offline (`:568`);
  2. `.off(heating:cooling:)` if `mode == .off || mode == .notSet` (`:570-573`), carrying the two flags;
  3. `.heating` if `heatingIndicatorActive == true` (`:574-575`);
  4. `.cooling` if `coolingIndicatorActive == true` (`:576-577`);
  5. otherwise `.standby`.
- So on iOS a heating flag shows "heating" only when the mode is not off, but it still wins over cooling when both are set.

### 2b. Channel list item (the list card icon)

**Android** (the list shows an icon, not a text state)
- The list item is built in `usecases/channel/ChannelToListItemMapper.kt:192`: `indicatorIcon = thermostatValue.getIndicatorIcon() mergeWith children.indicatorIcon`.
- `data/source/remote/thermostat/ThermostatValue+Android.kt:26-33` (`getIndicatorIcon`), in order:
  1. `status.online && FORCED_OFF_BY_SENSOR` gives FORCED_OFF_BY_SENSOR;
  2. `status.online && COOLING` gives COOLING;
  3. `status.online && HEATING` gives HEATING;
  4. `status.online && mode != OFF` gives STANDBY;
  5. `status.online` gives OFF; otherwise OFFLINE.
- **Difference**: the list checks only `status.online`. It does not call `state.isOn()` and does not check the mode for the HEATING/COOLING bits. The detail screen (2a) does check `isOn()`. So a list card can show the heating icon when the state is "off" and the detail screen does not, if the device keeps the flag set. Confidence: high for the code as read; the runtime effect depends on what the device sends (not verified).
- Children: `data/source/local/entity/complex/ChannelChildEntity.kt:56-59` maps each `MASTER_THERMOSTAT` child with `getIndicatorIcon()` and keeps the one with the highest priority (`moreImportantThan`, not opened).
- Slaves list: `features/details/thermostatdetail/slaves/ThermostatSlavesListViewModel.kt:135`, `:158` use the same `getIndicatorIcon()`.

**iOS**
- `Model/Thermostat/ThermostatValue+iOS.swift:22-37` (`indicatorIcon`), in order: `status.offline` gives offline; `mode == .off` gives off; `forcedOffBySensor` gives forcedOffBySensor; `cooling` gives cooling; `heating` gives heating; otherwise standby.
- Same shape as Android, with the same gap: no `isOn()` check and the check is `offline`, not `online`. Consistent with Android's list logic.
- Priority of icons: `Model/SuplaClient/Thermostat/ThermostatIndicatorIcon.swift:20-28`: cooling and heating share priority 0, then forcedOffBySensor 1, standby 2, off 3, offline 4. Note: **cooling and heating have equal priority**, so with children the first one wins (`ThermostatIndicatorIcon.swift:53-54`).
- Used by `Model/ChannelChild.swift`, `Features/Details/ThermostatDetail/SlavesDetail/ThermostatSlavesViewState.swift`, `Core/UI/Lists/MainListItem.swift`.
- Android priority: `ThermostatValue+Android.kt` order puts COOLING before HEATING (lines 28-29) when both are set on one channel.

### 2c. Summary for #25 (apps only)

- Both official apps show "heating now" and "cooling now" from the **HEATING (bit 2) and COOLING (bit 3) flags of the thermostat value**, not from the mode and not from a separate state key. The apps do not read a REST JSON key here; they use the decoded flags.
- Both suppress the flags when the channel is offline. The detail screen also suppresses them when `state.isOn()` is false (Android `:796-799`, iOS `:754-757`). The list icon does not (Android `ThermostatValue+Android.kt:26-33`, iOS `ThermostatValue+iOS.swift:22-37`).
- When both flags are set, the detail screen (iOS) shows heating first (`ThermostatGeneralVM.swift:574`); Android list shows cooling first (`ThermostatValue+Android.kt:28`). Inconsistent between apps, low importance for the design.
- The mode-based "heating/cooling mode" buttons (Android `:467-473`) use the mode, only for function 422, and are not a "now" indicator.
- Not verified: whether 420 or 422 devices always send the flags (the per-device-type presence is a cloud/fixture question for other gatherers).

---

## 3. Target step and rounding (#26)

### 3a. Step used by the apps for +/- buttons

**Android**
- `data/model/temperature/TemperatureCorrection.kt:20-33`: enum `UP`/`DOWN`, each with `Step.STANDARD` (value `0.1f`, line 30) or `Step.FAST` (`0.5f`, line 31). `step()` returns `+/-` the step value.
- Used with `UP`/`DOWN` (i.e. `STANDARD`, 0.1) in:
  - the thermostat detail: `features/details/thermostatdetail/general/ui/ThermostatDetail.kt:331`, `:338`; VM `ThermostatGeneralViewModel.kt:206-213` (`correction.step()`);
  - the timer dialog: `features/details/thermostatdetail/timer/ui/ThermostatTimerConfiguration.kt:239`, `:246`; `timer/TimerDetailViewModel.kt:241` (`step.step()`);
  - the schedule program dialog: `features/details/thermostatdetail/schedule/ui/dialogs/ProgramSettingsDialog.kt:102-103`, `:113-114`, `:131-132`.
- `Step.FAST` (0.5) is defined but a grep for `Step.FAST` over `app/src/main` found no use. Confidence: medium-high (one grep).

**iOS**
- `Model/Thermostat/TemperatureChangeStep.swift:19-22`: `smallUp = 0.1`, `smallDown = -0.1`. No larger step case in this enum.
- Used by the detail: `ThermostatGeneralVC.swift:205` (`.smallDown`), `:208` (`.smallUp`).
- Used by the timer: `TimerDetail/ui/ThermostatTimerDetailConfiguration.swift:150` and `:179`.
- Schedule detail uses literal `+0.1` / `-0.1`: `ScheduleDetail/ScheduleDetailVM.swift:171`, `:188`.

**Conclusion for #26 (apps)**: both apps offer **0.1 °C steps** on every +/- control (detail, timer, schedule). The step is a literal constant in each app (Android `TemperatureCorrection.Step.STANDARD`, iOS `TemperatureChangeStep`), not read from the device config. No 0.5 step is used by either app's UI. Android defines a 0.5 "FAST" step with no use found.

### 3b. Rounding and wire conversion

**Android**
- `FloatExtensions.kt:30`: `toSuplaTemperature() = times(10).roundToInt().times(10).toShort()`: rounds to 0.1 °C, then expresses as hundredths in a multiple of 10 (so the wire value is always a multiple of 10 hundredths).
- `ShortExtensions.kt:20` (shared-core): `fromSuplaTemperature() = times(0.01f)`.
- Set-temperature action: `usecases/client/ExecuteThermostatActionUseCase.kt:52-53` sends `setpointTemperatureHeat/Cool?.toSuplaTemperature()`. Schedule program: `features/details/thermostatdetail/schedule/ScheduleDetailViewState.kt:115-116`.
- The general VM clamps to config min/max after adding the step (`ThermostatGeneralViewModel.kt:552-562`, cool at `:591-601`), without rounding.

**iOS**
- `Core/Extensions/Float+Ext.swift:48-50`: `roundToTenths() = (self * 10).rounded() / 10`.
- `Core/Extensions/Float+Ext.swift:40-42`: `toSuplaTemperature() = Int16((self * 10).rounded()) * 10`: same wire form as Android.
- `Core/Extensions/Int16+Ext.swift:20-22`: `fromSuplaTemperature() = (Float(self) / 100).roundToTenths()`: reads round to 0.1 as well.
- Set-temperature step: `ThermostatGeneralVM.swift:346-362` (`getNewTemperature`): `(temperature + step).roundToTenths()`, then clamps to `configMin`/`configMax` (`:354-361`).
- Read-back also rounds to 0.1: `ThermostatGeneralVM.swift:380` and `:389` (`setpointTemperatureHeat/Cool.roundToTenths()`), dial position `:242`, timer `ThermostatTimerDetailVM.swift:114` and `:122`.
- Action path: `UseCase/Client/ExecuteThermostatActionUseCase.swift:23-40` passes `Float?` to the client; the conversion to wire units is done by the core (not opened here, see section 5).

### 3c. Config constraints the apps read

- Android `data/source/remote/hvac/SuplaChannelHvacConfig.kt:101-106`: `minTemperature` = `temperatures.roomMin` (or `auxMinSetpoint ?: auxMin` for aux heater/cooler), then `fromSuplaTemperature()`. `maxTemperature` at `:108-` similarly.
- iOS `Model/SuplaClient/ChannelConfig/SuplaChannelHvacConfig.swift:36-42` (`minTemperature`) and `:44-50` (`maxTemperature`): same selection.
- **No step, resolution or precision field** is read from the HVAC config in either app: grep for `step|resolution|precision` over both `SuplaChannelHvacConfig` files returned nothing. Config only supplies the min and max.
- The **display** precision is a user preference, not the step: Android `shared-core/.../formatters/ThermometerValueFormatter.kt:46` uses `preferences.temperaturePrecision` (`ApplicationPreferences.kt:24`; default 1 in `SuplaConfigExport.kt:34`). iOS display format was not examined.

### 3d. What the apps imply for the target step

- Config does not advertise a step to either app. Both apps hard-code 0.1 °C for user input and round to 0.1 °C before sending (both `toSuplaTemperature` implementations yield multiples of 10 hundredths).
- A finer than 0.5 step is therefore already the apps' default (0.1), so the apps have no 0.5-only behaviour to reconcile.
- The apps do not show any refusal path for a step, because they never send a value finer than 0.1 °C.
- Whether the device or cloud accepts or rounds 0.1 steps (and what it does with a non-multiple of 10 hundredths) is for the cloud-rest and core-proto gatherers. The apps send only multiples of 10 hundredths, so they do not show that case.

---

## 4. Gaps and open questions (from the official apps)

1. Which HVAC functions carry the HEATING/COOLING flags for 420 vs 422: not answered by the apps (they apply the flags to all thermostat functions, `ThermostatGeneralViewModel.kt:376-377`, `ChannelToListItemMapper.kt:192`).
2. HEAT_OR_COOL (bit 10) is imported by `shared-core/.../ThermostatValue.kt:23` but its use was not traced. Confidence on "not used for heating now": medium.
3. iOS `isOn()` definition was not found in the iOS tree; the Android definition (`ThermostatValue.kt:63`) was used. Confidence on iOS semantics: medium.
4. Iteration over list items on iOS (`Core/UI/Lists/MainListItem.swift`) and the iOS `moreImportantThan`-equivalent for children (`ThermostatIndicatorIcon.swift:53-54`, read) were partly checked; the iOS list path was not traced end to end.
5. Whether a device-side step (e.g. the device's own rounding) exists: the apps do not show it. Device rounding is out of this category.
6. Live presence of flags, and whether `isOn()` is false while heating: a runtime question, not answered by code.

## 5. Not opened (other categories or not needed)

- `supla-core` / `supla-common` and the native client SDK that performs the hundredths conversion and the action frame: not opened (core-proto category).
- `supla-cloud` executors for `HVAC_SET_TEMPERATURE(S)`: not opened (cloud-rest category).

---

## Confidence

| Answer | Confidence | Basis |
| --- | --- | --- |
| Apps use HEATING/COOLING flags for "now" (not mode) | High | Android `ThermostatGeneralViewModel.kt:376-377`, iOS `ThermostatGeneralVM.swift:426-433`, list mappers |
| Detail screen gates flags by online + `isOn()` | High (Android), medium (iOS `isOn` body not read) | `ThermostatGeneralViewModel.kt:796-799`, `ThermostatGeneralVM.swift:754-757` |
| List icon gates by online only (Android) / offline (iOS), not `isOn()` | High | `ThermostatValue+Android.kt:26-33`, `ThermostatValue+iOS.swift:22-37` |
| Both apps offer 0.1 °C steps, constant in code, not from config | High | `TemperatureCorrection.kt:20-33`, `TemperatureChangeStep.swift:19-22` |
| Both apps round to 0.1 °C before wire conversion | High | `FloatExtensions.kt:30`, `Float+Ext.swift:40-42` |
| Config has no step/precision field read by the apps | High (grep, two files) | Section 3c |
| 0.5 step is not used by the UI | Medium-high | One grep for `Step.FAST`; iOS has no 0.5 case |

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Android general VM heating/cooling *mode* buttons (mode HEAT / HEAT_COOL / COOL for function 422) | `ThermostatGeneralViewModel.kt:467-473`, `ThermostatDetail.kt:190,198` | Shows the selected mode, not heating now | Scope includes the mode selector or the 422 mode UI |
| 2 | Android timer and schedule program dialogs use the same 0.1 step | `timer/TimerDetailViewModel.kt:241`, `schedule/ui/dialogs/ProgramSettingsDialog.kt:102-132` | Input UI for timers and programs, outside "heating now" and the general detail step | Scope includes timers or weekly programs |
| 3 | Android display precision preference (`temperaturePrecision`) | `ThermometerValueFormatter.kt:46`, `ApplicationPreferences.kt:24` | Display setting, not the target step | Scope includes how temperatures are displayed (decimals) |
| 4 | iOS and Android conversion helpers for measured temperatures (hundredths to Float) | `Int16+Ext.swift:20-22`, `ShortExtensions.kt:20` | Read conversion; relevant to wire units only | Scope includes the conversion layer (core-proto) |
| 5 | Android `ThermostatSlavesListViewModel` icon use and iOS slaves view state | `slaves/ThermostatSlavesListViewModel.kt:135,158`, `SlavesDetail/ThermostatSlavesViewState.swift` | Child/slave lists; same logic as the list icon | Scope includes slave/aux thermostats |
| 6 | Android `SensorIssue` (heating + antifreeze overheat) and iOS equivalent | `SensorIssue.kt:43`, `SensorIssue.swift:25,32` | Issue banner, not the heating-now flag | Scope includes sensor issues or antifreeze |
| 7 | iOS icon priority: cooling and heating share priority 0 | `ThermostatIndicatorIcon.swift:24-25` | Ranking of children icons; not the decision itself | Scope includes multi-child (master/slave) display rules |
| 8 | Android `FORCED_OFF_BY_SENSOR` icon precedence | `ThermostatValue+Android.kt:27` | Sensor-forced off, not heating | Scope includes forced-off behaviour |
