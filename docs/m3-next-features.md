# M3 — next features

Status: handoff note, 2026-12-01. Not an SDD artifact: each feature below still goes through design, threats, plan
and execution at tier L1 (`docs/sdd/psp.md`). Evidence: `docs/sdd/research/2026-11-30-control-breadth/research.md`
(K1–K16, "Recommended split", "Open questions for the design").

## Where M3 stands

| # | Feature | Status |
| --- | --- | --- |
| 1 | cover-controls | Done (merged, PR #16) |
| 2 | lighting-controls | Done (merged, PR #17) |
| 3 | thermostat-modes | Done (merged, PR #18) |
| 4 | open-close-controls | Done (branch `m3-next-features`, awaiting merge) |
| 5 | channel-writes | Done (branch `m3-next-features`, awaiting merge) |

Already decided, do not reopen:

- Controls come from `possibleActions` (ADR-0012), so research open question 2 is closed.
- Tier stays L1 for gates, locks and the valve: the engineer's answer of 2026-11-30 to research open question 4
  ("Stays L1"). Record it in the open-close-controls design (§ on tier and safety), not as a PSP edit.

## 4. open-close-controls

Scope (research K3, K6, K14): gateway lock 10, gate 20, garage door 30, door lock 90 (`OPEN`, `CLOSE`, `OPEN_CLOSE`;
locks `OPEN` only) and valve 500 (`OPEN`, `CLOSE`). Valve 510 stays read-only. Roller garage door 950 belongs here too:
cover-controls moved it to this feature (its design §2 non-goals, engineer, 2026-11-30); it uses the cover actions
(`REVEAL`, `SHUT`, `STOP`, `SHUT_PARTIALLY`) and `ShutterState`, so it can reuse the cover screen once the
garage-door confirmation rule is decided.

What the code has today:

- `ChannelFunction` has the paired sensors (50, 60, 70) but none of 10, 20, 30, 90, 500; valve 500 shows as
  unsupported.
- Fixtures: one recorded `VALVEOPENCLOSE` (a real valve on real water); no gate, garage door or lock. Those need
  hand-made entries (`addHandmade`, then added to `channels.json` and `states.json` by hand), as lights and the 422
  were.

Questions for the design (research open questions 3, 5, 6, 8):

1. Confirmation before sending gate, garage door and lock actions? The official app sends without one (K14). Suggest:
   a confirm dialog for gate, garage door and locks; valve as the app's switch pattern plus the cloud's guard.
2. State and pending: gates and garage doors report only the paired sensor's `hi` (and `partial_hi`), locks and
   unpaired gates nothing. Pending needs a rule for "no own state" (e.g. confirm on 202 and show "sent", or time out
   to "Not confirmed").
3. Valve state: `closed`, `manuallyClosed`, `flooding`, `motorProblem`; a new sealed `ChannelState` subtype
   (ADR-0007). The cloud refuses `OPEN` while flooded or manually closed: which status code (probably 409, unverified)
   and what text the app shows.
4. `OPEN_CLOSE`: one impulse whose effect the device decides. Offer it as a single "Open/close" button, or only `OPEN`
   and `CLOSE`?

Threat focus (K14: high risk): unintended opening of a gate or door (stray tap, wrong channel, repeat), the app
showing "closed" without a sensor, the valve opened during a flood. Live suite: no action on the valve, ever, and the
account has no gate or lock; keep `STOP` on the safe shutter as the only live action. A read-only live check of the
valve's state keys is fine.

Likely tasks (to be confirmed by the plan): domain (functions, `ValveState`, actions `Open`, `Close`, `OpenClose`),
adapter parsing and bodies, pending rules, fake cloud (hand-made gate, garage door with sensor, locks; valve guard
rules), card controls and confirmation, goldens, Patrol, read-only live check, CLAUDE.md "Supla Cloud facts".

## 5. channel-writes

Scope (research K8, K9, K10): rename a channel and edit a thermostat's weekly schedule. Both are `PUT /channels/{id}`
and need the `channels_rw` scope. Depends on thermostat-modes (done: `WeeklySchedule`, `Program`, `ScheduleRange`, the
read-only schedule screen).

What the code has today:

- `save_access_token.dart` requires exactly `channels_r`, `channels_ea`, `locations_r` and accepts broader tokens
  (it checks only missing scopes).
- The adapter sends only `PATCH /channels/{id}`; the fake has no `PUT`, no caption write and no config write.

Questions for the design (research open question 7):

1. Require `channels_rw` for everyone (every user must make a new token; personal-token scopes cannot be edited), or
   enable rename and schedule editing only when the token has it, with a hint how to get one? Suggest the second.
2. Schedule editing UI: edit per-day ranges and the four programs, then one Save that sends a partial `config` with
   `configBefore`; a 409 (changed meanwhile) reloads and shows a message.
3. Rename: caption at most 100 characters, answer 200 with the channel; it also renames the device's action-trigger
   channels. Where in the UI (channel screen menu, long press on the card).
4. Whether `altWeeklySchedule` (cooling) is in scope; suggest not, unless a 422 schedule needs it.

Threat focus: a broader token (`channels_rw`) stored on the phone, a schedule write that leaves the house unheated,
lost edits on 409, the schedule as personal data (M4 of thermostat-modes still holds). Live suite: no `PUT` against
the live account; rename and schedule writes are tested on the fake cloud only. ADR-0002 (PAT and scopes) may need a
new ADR for the optional scope.

Likely tasks: domain write port (`ChannelWriter` or methods on `ChannelRepository`), `RenameChannel` and
`SaveSchedule` use cases, adapter `PUT` with 200/400/409 mapping, fake cloud `PUT` with `configBefore` check, scope
detection after sign-in, rename UI, schedule editor, goldens, Patrol, CLAUDE.md.

## Small follow-ups (each fits `wizzdev-small-change` or rides along a feature)

- The 422 thermostat screen shows no measured temperature (only its card does); add a "Current" line.
- Light and cover screens each have their own slider widget; extract one into `ui/`.
- Patrol: the shutter tests still use `scrollTo` and could time out as the list grows; switch them to `_reveal`.
- Patrol "set both heat and cool targets" does not check the targets reached the fake.
- Minor findings left open are listed in `docs/sdd/review/lighting-controls.md` and
  `docs/sdd/review/thermostat-modes.md`.
- `docs/sdd/pipeline-review.md` recommends adding `"attribution": {"commit": "", "pr": ""}` to
  `.claude/settings.json`, so commits stop needing the trailer removed by hand.

## How to start

Run `/wizzdev-sdd:using-wizzdev-sdd` and ask for open-close-controls; the router goes to brainstorming, which reads
this note and the research. M3 is done when both features are merged; then set M3 to Done in `docs/roadmap.md`.
