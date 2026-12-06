# 0017. Confirm every scene run, and group actions as for channels

Date: 2026-12-06
Status: proposed
Feature: scenes-groups-schedules

## Context

ADR-0013 makes the app ask before it sends any action other than `STOP` to gateway locks (10), gates (20), garage
doors (30), door locks (90), valves (500) and roller garage doors (950). Feature scenes-groups-schedules (roadmap M4)
adds scenes and channel groups. Research `docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md` found:

- **Scenes.** A scene can move any of those devices, and heating as well. The app cannot see a scene's operations in
  the list, and a scene has no channel function the ADR-0013 rule could test (K1).
- **Groups.** A group has the one function its members share and the same action names as a channel. The cloud's
  flooding and manual-close guard, which refuses `OPEN` on a single valve, does not run for a group `OPEN` (K5).

The engineer chose (2026-12-06) to confirm groups by their function and every scene run.

## Decision

- **Groups.** An action on a channel group is confirmed exactly when ADR-0013 would confirm it on a channel of the
  group's function: `ChannelFunction.needsConfirmation` is the rule for both.
- **Scenes.** Running a scene (`EXECUTE`) is always confirmed, with a dialog naming the scene. Stopping a running
  scene (`INTERRUPT`) is never confirmed, as `STOP` is not.
- **One helper.** Channels, groups and scenes go through the same confirmation helper in the UI kit. While a dialog
  is open for one channel, group or scene, further requests for that same subject are ignored, as ADR-0013 decided
  for channels.

## Consequences

- **Taps.** A scene run takes two taps. A group of gates, doors, locks or valves takes two taps for every action
  except `STOP`. Other groups are unchanged.
- **The valve guard.** The cloud does not refuse a group `OPEN` on a flooded valve. The group card disables Open while
  an online member is flooded or closed by hand, as a valve card does. An offline member's flags are unknown, so for
  it the confirmation is the only guard.
- **New entry points.** A new screen, widget or entry point that runs scenes or acts on groups must call the helper;
  a widget test per screen checks it.
- **What it guards against.** As in ADR-0013, the confirmation guards against mistakes. It is not an authorisation.
