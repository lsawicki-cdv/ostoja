# 0019. GPL-3.0-or-later licence and a ported Supla protocol codec

Date: 2026-12-10
Status: proposed
Feature: live-updates

## Context

Ostoja has been Apache-2.0 and copied no Supla code. Live updates (roadmap M5) need a client for Supla's native
protocol (SRPC). The only description of that protocol is Supla's code: `supla-core` `supla-common/proto.h` and
`srpc.c`, licensed GPL-2.0-or-later by AC SOFTWARE SP. Z O.O. with no linking exception; `how-protocol-works.md`
refers to `proto.h` for every structure (research 2026-12-10 K11). Apache-2.0 is not compatible with GPL-2.0, and is
one-way compatible with GPLv3. Whether struct layouts and numeric ids are protected expression is unsettled, and the
engineer has read `proto.h`, so a clean-room implementation would need a second person. The engineer chose to port
the protocol structures and relicense (2026-12-10).

## Decision

- The whole repository is licensed GPL-3.0-or-later from the commit that adds the ported code. `LICENSE` holds the
  GPL-3.0 text; the README states the licence.
- The SRPC codec in the app (`apps/mobile/lib/entry/adapters/srpc/`) is a close port of the parts of `proto.h` it
  needs: constants, call ids, struct layouts. Ported files carry a header naming the source (`supla-core`
  `supla-common/proto.h`, copyright AC SOFTWARE SP. Z O.O., GPL-2.0-or-later) and its use under GPL-3.0-or-later.
- Every dependency's licence must be compatible with GPL-3.0; adding one that is not needs a new ADR.

## Consequences

- Anyone who distributes Ostoja or a derived work must do so under GPL-3.0-or-later and offer the source.
- Supla code can be ported where it helps (later milestones M9 and M11), with the same attribution.
- Earlier designs' statements that Ostoja copies no Supla code stay true for those features; the repository-wide
  Apache-2.0 statement is superseded (live-updates design §11).
- The licence change cannot be undone for code already released under GPL-3.0-or-later.
- Not legal advice was obtained; the decision rests on the research's facts.
