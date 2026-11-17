# 0007. Channel state as a sealed type per state kind

Date: 2026-11-17
Status: proposed
Feature: sensors-meters-icons

## Context

In M1 the app's `ChannelState` is one class with nullable fields (`on`, `shutPercent`, `temperature`, `humidity`,
`targetTemperature`) shared by every function. Milestone M2 adds sensors, tanks and meters with different state
shapes (a binary `hi`, a scalar value, a fill level with alarm flags, three electricity phases, an impulse counter),
and later milestones add controls (M3) and live values over SRPC (M5). The options were to keep one flat class and add
nullable fields, to make the state a sealed type with one subtype per kind, or to keep the flat class and fetch meter
detail separately.

## Decision

- `ChannelState` (in `apps/mobile/lib/domain/entities/`) is a sealed class with one subtype per state kind:
  `SwitchState`, `ShutterState`, `ThermostatState`, `ClimateState`, `ScalarState`, `BinaryState`, `TankState`,
  `ElectricityMeterState`, `ImpulseCounterState` and `UnsupportedState`. Fields common to all kinds (today
  `batteryLevel`) live on the base class.
- `ChannelFunction.kind` maps each function to exactly one kind. Adapters choose the subtype from the channel's
  function, never from the keys a reply happens to contain.
- A new state shape is a new subtype; code that handles states uses exhaustive `switch` over the sealed type.

## Consequences

- The compiler checks that tiles, screens, pending matching and parsing handle every kind; a function cannot show
  fields of another kind.
- Every source of state (REST list, REST state poll, and later SRPC) must know the channel's function to build a
  state; the poll port therefore takes the loaded channels' functions.
- M1 code that read the flat fields is rewritten once to use the subtypes.
- More types than a flat class; adding a kind touches every exhaustive `switch`, which is the intended check.
