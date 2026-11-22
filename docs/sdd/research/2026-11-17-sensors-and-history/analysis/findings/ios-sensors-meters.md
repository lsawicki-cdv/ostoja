# iOS findings: sensors and meters (RQ1, RQ2, app behaviour)

Source root: `/home/lsawicki/Projects/CDV/supla/supla-ios` (paths below are relative to this root, `SUPLA/...`).
Category: `ios-app` (prefix `ios-`). Research type: mixed. Scope: how the official iOS app renders M2 sensors and
meters. Contract facts (cloud state fields, function ids) belong to categories `cloud-state` and `core-values`.
Only behaviour and data shapes are described here; no code is copied.

Method: Grep for function constants and value providers, then bounded reads of the detail routing, value providers,
state derivation and icon producers. Repository was not built or run. Numeric function ids are not resolved here
(the constants live in `LibSuplaClient.xcframework/.../Headers/proto.h`, which belongs to `core-values`).

## Key finding 1: iOS renders sensors from the device-protocol channel record, not from REST JSON

The iOS app does not read REST `state` objects for channel rendering. It reads the channel record that arrives over
the device protocol (SRPC via `LibSuplaClient`/`SharedCore`), specifically:

- the raw 8-byte channel `value` (`SAChannelValue`, read through `channel.value?.dataValue()`), parsed by byte offset
  and type (see `UseCase/Channel/ValueProvider/DefaultDoubleValueProvider.swift:29`, `HumidityValueProvider.swift:29`,
  `ImpulseCounterValueProvider.swift:34`, `ElectricityMeterValueProvider.swift:82-84`);
- the extended value `channel.ev` (`ElectricityMeterValueProvider.swift:31`, `ElectricityMeterGeneralStateHandler.swift:47-55`);
- `altIcon` and `userIconId` (`UseCase/Channel/UpdateChannelUseCase.swift:117,126`, `SAChannelBase+CoreDataClass.m:85-127`).

Confidence: High (the call paths are visible in the code). Implication for the design question: the iOS byte layout is
not the REST `state` shape, so iOS evidence explains behaviour and sentinels but not the REST field contract.

## Key finding 2: unknown-value sentinels differ per function

| Function (iOS symbol) | Value read | Unknown sentinel | Evidence |
| --- | --- | --- | --- |
| THERMOMETER | double value | -273.0 | `UseCase/Channel/ValueProvider/ThermometerValueProvider.swift:32` |
| HUMIDITY | int32 at byte offset 4, divided by 1000 | -1.0 | `HumidityValueProvider.swift:29-36` |
| PRESSURESENSOR | double | -1.0 | `PressureValueProvider.swift:30` (via `DefaultDoubleValueProvider.swift`) |
| WINDSENSOR | double | -1.0 | `WindValueProvider.swift:30` |
| RAINSENSOR | double | -1.0 | `RainValueProvider.swift:30` |
| GENERAL_PURPOSE_METER | double | NaN | `GpmValueProvider.swift:30` |
| IC_* (impulse counters) | int64 divided by 1000 | 0.0 | `ImpulseCounterValueProvider.swift:34,40` |
| ELECTRICITY_METER (simple) | int at byte offset 1, divided by 100 | 0.0 | `ElectricityMeterValueProvider.swift:82-84` |

Confidence: High for the values in the table; the meaning of the byte offsets is code-derived and not checked
against `proto.h` here (`core-values` category).

## Key finding 3: per-function rendering map (iOS)

Detail routing: `UseCase/Detail/BaseDetailTypeProviderUseCase.swift` (function switch from line 23) and
`UseCase/Detail/ProvideChannelDetailTypeUseCase.swift` (channel-level overrides, default falls through to the base
provider at line 48). A function with no case returns no detail type.

| Function (iOS symbol) | Detail page / history on iOS | Value and state | Default icon | Evidence |
| --- | --- | --- | --- | --- |
| THERMOMETER | thermometer history page | value provider above; history via `measurement-logs` | "thermometer" (altIcon 1-7 map to named icons) | `BaseDetailTypeProviderUseCase.swift:71`; `GetDefaultIconNameUseCase.swift:103`; `IconNameProducers/HumidityAndThermometerIconNameProducer.swift` |
| HUMIDITYANDTEMPERATURE | thermometer history page (same as THERMOMETER) | temperature and humidity value providers (two value strings) | thermometer producer for type first/single, humidity for type second | `BaseDetailTypeProviderUseCase.swift:71`; `ThermometerAndHumidityValueStringProvider` (file present under `UseCase/Channel/ValueStringProvider/`) |
| HUMIDITY | humidity history page | humidity value (byte offset 4 / 1000) | "humidity" (no altIcon) | `BaseDetailTypeProviderUseCase.swift:74`; `GetDefaultIconNameUseCase.swift:104` (static producer) |
| PRESSURESENSOR | none found | double value, sentinel -1.0; value string via `PressureValueStringProvider` | "pressure" | `SAChannelBase+CoreDataClass.m:161,235,466`; `GetDefaultIconNameUseCase.swift:121` |
| WINDSENSOR | none found | double value, sentinel -1.0 | "wind" | `GetDefaultIconNameUseCase.swift:120`; `WindValueProvider.swift:27` |
| RAINSENSOR | none found | double value, sentinel -1.0 | "rain" | `GetDefaultIconNameUseCase.swift:123`; `RainValueProvider.swift:27` |
| FLOOD sensor | none found | binary state (see Key finding 4) | flood producer, state suffix | `UseCase/Icon/IconNameProducers/FloodSensorIconProducer.swift:20-25`; `GetChannelBaseStateUseCase.swift:167` |
| MOTION sensor | none found | binary state | motion producer with altIcon 1-4 and default | `IconNameProducers/MotionSensorIconNameProducer.swift`; `GetChannelBaseStateUseCase.swift:167` |
| SMOKE, CARBON_MONOXIDE, GAS sensors | none found | binary state | static icons (smoke, CO, gas) | `GetDefaultIconNameUseCase.swift:144-146`; `GetChannelBaseStateUseCase.swift:167` |
| ALARM_ARMAMENT sensor | none found | binary state | alarm armament producer | `IconNameProducers/AlarmArmamentIconNameProducer.swift:21`; `GetChannelBaseStateUseCase.swift:167` |
| BINARY_SENSOR | none found | binary state | 9 altIcon variants plus default | `IconNameProducers/BinarySensorIconNameProducer.swift` |
| OPENINGSENSOR_* (door, window, gate, gateway, roller, roof window) | none found on the detail routes checked | open/closed state from `getOpenClose` | door, window, gateway, roller, roof-window static names | `GetDefaultIconNameUseCase.swift:84,88`; `GetChannelBaseStateUseCase.swift:218` |
| CONTAINER | container general page (`containerGeneral`) | `ContainerValueProvider`; state default `.empty` | container producer, altIcon 1-3 | `ProvideChannelDetailTypeUseCase.swift:42`; `GetChannelBaseStateUseCase.swift:87` |
| WATER_TANK | container general page | container value provider | water tank producer, altIcon 1-3 | `IconNameProducers/WaterTankIconNameProducer.swift:25-29` |
| SEPTIC_TANK | container general page | container value provider (`ContainerValueProvider.swift:29`) | septic producer | `ProvideChannelDetailTypeUseCase.swift:42`; `IconNameProducers/SepticTankIconNameProducer.swift` |
| CONTAINER_LEVEL_SENSOR | none found | level state, via `addStateSuffix` | container level producer | `IconNameProducers/ContainerLevelSensorIconNameProducer.swift:21-25` |
| ELECTRICITY_METER (simple) | electricity meter detail: general, history, settings | see Key finding 5 | altIcon 1 = "powerstation", otherwise electricity meter | `BaseDetailTypeProviderUseCase.swift:58-62`; `IconNameProducers/ElelectricityMeterIconNameProducer.swift:26` |
| IC_ELECTRICITY, IC_GAS, IC_WATER, IC_HEAT (impulse counters) | impulse counter detail: general, history, settings (plus OCR page when the OCR flag is set) | see Key finding 5 | gas, water, heat, electricity static names | `BaseDetailTypeProviderUseCase.swift:65-69`; `ProvideChannelDetailTypeUseCase.swift:35-37,84`; `GetDefaultIconNameUseCase.swift:114` |
| GENERAL_PURPOSE_MEASUREMENT | GPM history page | avg/min/max/open/close per interval; icon depends on altIcon (1-46) | GPM measurement producer | `BaseDetailTypeProviderUseCase.swift:85`; `IconNameProducers/GeneralPurposeMeasurementIconNameProducer.swift` |
| GENERAL_PURPOSE_METER | GPM history page | counter increments; altIcon 1-14 | GPM meter producer | `BaseDetailTypeProviderUseCase.swift:85`; `IconNameProducers/GeneralPurposeMeterIconNameProducer.swift` |
| VALVE_OPENCLOSE | valve general page | not M2 | valve | `ProvideChannelDetailTypeUseCase.swift:40`; `GetDefaultIconNameUseCase.swift:124` |
| Battery-powered devices (any function) | state dialog item "battery level" and "battery health" (SharedCore strings) | channel-state extended value; battery icon when `BatteryPowered` and the default icon field is battery | n/a | `SUPLA/SAChannel+CoreDataClass.m:245-262`; `Features/StateDialog/StateDialogItem.swift:26,35,50,72,81` |

Confidence: High for the routing and icon names (read from the switch statements and producers). Medium for
"none found" rows: a route could exist in a file not searched; the absence is stated for the files checked.

Observation on dual-type rendering: for HUMIDITYANDTEMPERATURE, the thermometer producer and the slot selection use
different type-to-slot mappings (see the icons findings file).

## Key finding 4: binary sensors (flood, motion, smoke, CO, gas, alarm, binary) are on/off

For the on/off family the state is `on` when the high byte of the channel value is greater than zero, `off`
otherwise. The helper is named `isClosed` but for these sensors it means "active":

- `SAChannelValue+CoreDataClass.m:114-116` (`isClosed` returns `hiValue > 0`);
- `UseCase/ChannelBase/GetChannelBaseStateUseCase.swift:167` maps the family to `.on` or `.off`.

Offline devices get `getOfflineState(function)` (`GetChannelBaseStateUseCase.swift:119`, with a per-function table
starting at line 39). Opening/closing sensors use `getOpenClose`, where value bit 0x2 without bit 0x1 is
"partially opened", any value above zero is "closed", and zero is "opened"
(`GetChannelBaseStateUseCase.swift:218-226`).

Confidence: High (code-derived). The "active" reading of `isClosed` for sensors is an inference from the on/off
mapping; no UI string was checked.

## Key finding 5: electricity meter and impulse counter rendering

Electricity meter (`SUPLA_CHANNELFNC_ELECTRICITY_METER`, and IC electricity meter for the summary cards):

- Totals (forward and reverse active energy) come from the extended value (`ElectricityMeterGeneralStateHandler.swift:55-56`).
- The set of rows shown is the device's measured-types list from the extended value, sorted by an ordering
  (`ElectricityMeterGeneralStateHandler.swift:48`). Measured types are an enum of 23 values including frequency,
  voltage, current, power active/reactive/apparent, power factor, phase angle, four energy counters, balanced
  energies, phase sequences, and `powerActiveKw` / `powerReactiveKvar` / `powerApparentKva`
  (`Model/SuplaClient/Channel/SuplaElectricityMeasurementType.swift`).
- Phases are shown only when the channel flags do not disable them (`ElectricityMeterGeneralStateHandler.swift:49-51`,
  `ElectricityMeterValueProvider.swift:47-50`).
- The list value depends on a per-user setting (`metricOnList`, switch at `ElectricityMeterValueProvider.swift:30`):
  forward/reverse active energy, reactive energy, power active, voltage, or current (cases through line 70). For power
  active the sum over enabled phases is multiplied by 1000 when the device reports kW (`ElectricityMeterValueProvider.swift:56-58`).
- Current-month figures are computed locally from the history database from the first day of the month
  (`Features/Details/ElectricityMeterDetail/General/ElectricityMeterGeneralVM.swift:69`).
- With no extended value the screen falls back to the plain value (`ElectricityMeterGeneralStateHandler.swift`, function
  `handleNoExtendedValue`).
- Online status is taken from the channel status (`ElectricityMeterGeneralStateHandler.swift:54`).

Impulse counter (IC_* functions):

- The list value is the channel value as a 64-bit integer divided by 1000 (`ImpulseCounterValueProvider.swift:34`).
- Price per unit and currency come from the impulse-counter extended value and are attached to the history marker
  (`UseCase/Channel/MeasurementsProvider/ImpulseCounterMeasurementsProvider.swift` `provide`, customData).
- The detail screen has a counter-photo (OCR) sub-feature when the OCR channel flag is set
  (`UseCase/Detail/ProvideChannelDetailTypeUseCase.swift`, `getImpulseCounterDetailPages`). Not in M2 scope; listed in
  Rejected Information.

Confidence: High for routing and value formulas. Medium for the exact mapping of `metricOnList` cases, which was read
from the switch but not run.

## Key finding 6: general purpose meter configuration changes increment logic

The GPM meter counter type comes from the channel configuration (`SuplaChannelGeneralPurposeMeterConfig`) with three
cases: always-increment, always-decrement, increment-and-decrement
(`Repositories/Measurements/GeneralPurposeMeterItemRepository.swift:183-200`). The stored per-interval value is the
difference between samples, clipped to zero for the wrong direction, unless the type is increment-and-decrement.
A reset is flagged for always-increment when the drop is larger than 10% of the previous value. Details of the
history path are in `ios-history.md`.

Confidence: High (code-derived).

## Differences from Android

Not verified in this pass. The Android counterpart is owned by the `android-app` category; no comparison is made here.

## Gaps and no-evidence statements

- No iOS route was found for PRESSURE, WIND, RAIN, flood, motion, smoke, CO, gas, alarm and binary sensors. Search
  used: detail routing switches, `ProvideChannelDetailTypeUseCase`, `BaseDetailTypeProviderUseCase`, grep for the
  function constants across `SUPLA` and `SUPLAWidgets`. Not searched: `SharedCore` source (only the xcframework
  header was seen for `batteryLevelString`), storyboard/xib files.
- The chart screen for sensors that have no history (pressure, wind, rain, binary) was not found; the download path
  raises an "unsupported function" error for them (`UseCase/Channel/DownloadChannelMeasurementsUseCase.swift:99`).
- The `SharedCore` value formatters (for example `PressureValueFormatter`, used in
  `UseCase/Channel/ValueStringProvider/PressureValueStringProvider.swift`) were not read; units and decimal places of
  the displayed strings are therefore not established by this category.

## Actor Relevance

Not applicable: the research plan is actor-agnostic (no per-actor presentation).

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Counter-photo (OCR) pages for impulse counters | `UseCase/Detail/ProvideChannelDetailTypeUseCase.swift` (getImpulseCounterDetailPages), `Features/Details/ImpulseCounter/CounterPhoto` | OCR photo features are not among the M2 functions in the brief | Scope adds OCR or photo-based counter capture |
| Switch detail pages that carry electricity or impulse-counter history (light switch, power switch, staircase timer with meters) | `UseCase/Detail/ProvideChannelDetailTypeUseCase.swift` (getSwitchDetailPages) | Control functions belong to M3; the meter history is shown on a switch | Scope adds control functions (M3) |
| Valve, gate, garage door, roller shutter, roof window, digiglass, RGBW, recuperator detail pages | `BaseDetailTypeProviderUseCase.swift` | Control functions (M3), not read-only sensors | Scope adds control functions |
| HVAC thermostat and heat/cool history pages | `Features/Details/ThermostatDetail/HistoryDetail` | Thermostat is outside the M2 function list in the brief | Scope adds thermostat history |
| Group and scene icon paths (groups and scenes use the same icon store) | `UseCase/Icon/GetAllIconsToDownloadUseCase.swift`, `UseCase/Scene/GetSceneIconUseCase.swift` | Groups and scenes are M4 | Scope adds groups and scenes |
| Protocol-level channel update and live state event flow | `UseCase/Channel/UpdateChannelUseCase.swift`, `Core/Events` | SRPC live updates are M5 | Scope adds live updates |
| Chart marker views and chart presentation details | `Core/UI/Charts/Marker/*` | Chart UX is a design decision, excluded from the research | Design phase asks for chart UX evidence |
| Swift widget extensions that read user icons | `SUPLAWidgets/Extensions/UserIcon+Widget.swift` | Widgets are not M2 | Scope adds widgets |
| Battery state dialog strings (SharedCore formatter output) | `SUPLA/Features/StateDialog/StateDialogItem.swift` | Battery state is not an M2 function unless the brief adds it | Brief adds battery state as a field |
| Vendor patch of the chart library (`ChartDataSet.patch`) | `ChartDataSet.patch` | Library-maintenance detail, relevant to the charts category | Charts comparison needs maintenance evidence |
