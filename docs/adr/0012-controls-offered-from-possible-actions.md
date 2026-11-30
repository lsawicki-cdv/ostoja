# 0012. Controls offered from the cloud's possibleActions

Date: 2026-11-30
Status: proposed
Feature: cover-controls

## Context

Since M1 the app decides in code which controls a channel shows (`ChannelFunction.offers`, `isControllable`) and
ignores the `possibleActions` list that `GET /channels` returns for every channel. Milestone M3 adds about twenty
controllable functions over five features (research `docs/sdd/research/2026-11-30-control-breadth/research.md`). A
device may not perform every action its function allows; the cloud then answers 400, which the app shows only after
the user pressed a button. The options were to keep the hard-coded map, or to read `possibleActions` as well.

## Decision

- The domain has an `ActionKind` enum, one value per action the app can send; each `ChannelAction` has a `kind`.
- `ChannelFunction.supports(ActionKind)` states what the app can draw for a function.
- The REST adapter maps `possibleActions[].name` to `ActionKind` (unknown names ignored, a missing or malformed list
  gives none) and stores the set on `Channel`.
- `Channel.offers(kind)` is true only when the function supports the kind and the cloud lists it. Every control in
  the UI asks `Channel.offers`.

## Consequences

- A control appears only for actions the cloud accepts for that channel, so a device without, for example,
  `SHUT_PARTIALLY` gets no Set button.
- Every M3 feature adds its actions in three places: `ActionKind`, `supports` and the adapter's name map.
- Channels built in memory (widget tests, goldens) must carry their actions.
- `possibleActions` is read only with the channel list, once per session; a change in the cloud shows after the next
  sign-in or app start.
- If the cloud ever omitted `possibleActions`, the app would show no controls rather than guessed ones.
