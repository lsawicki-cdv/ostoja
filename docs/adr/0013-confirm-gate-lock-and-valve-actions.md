# 0013. Confirm gate, door, lock and valve actions before sending

Date: 2026-12-03
Status: proposed
Feature: open-close-controls

## Context

Until M3 every control in the app sent its action on one tap: switches, lights, covers and thermostats. Feature
open-close-controls adds gateway locks (10), gates (20), garage doors (30), door locks (90), the open-close valve (500)
and the roller garage door (950). Research `docs/sdd/research/2026-11-30-control-breadth/research.md` (K14) rates
gates, doors and locks high risk (motion, security) and the valve medium-high (water); the official Supla app sends
them without confirmation. A stray tap, a tap on the wrong card or a repeated tap can open a gate or a door, or flood
a room. Any later screen, widget or entry point that sends these actions must apply the same rule, so it is decided
once, outside a single screen.

## Decision

- The domain rule `ChannelFunction.needsConfirmation(ActionKind)` is true for every action on 10, 20, 30, 90, 500 and
  950 except `stop`, and false for every other function.
- Every place in the app that sends a `ChannelAction` goes through one UI helper, `confirmAction`, which asks the rule
  and, when it is true, shows a dialog naming the action and the channel's caption; only an explicit confirm sends the
  action. Cancel, back and a tap outside send nothing.
- While a confirmation for a channel is open, further requests for that channel are ignored, so one confirmed tap
  sends exactly one action.
- `STOP` is never confirmed, so a moving door can be halted at once.

## Consequences

- Each of these actions takes two taps. The other functions are unchanged.
- A new screen or entry point that sends actions must call `confirmAction`; a widget test per screen checks it.
- A new high-risk function joins the rule by being added to `needsConfirmation`, with its unit test.
- The confirmation is a guard against mistakes, not an authorisation: anyone holding the unlocked phone can still
  confirm.
