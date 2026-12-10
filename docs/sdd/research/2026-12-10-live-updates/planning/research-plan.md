# Research plan: live-updates (roadmap M5)

Date: 2026-12-10 · Tier: L1 · Type: mixed (technical + literature/licence)

## Research overview

Question (brief): what does Ostoja's Flutter app need to know to receive live channel values and action results over
Supla's native client protocol (SRPC over TLS) instead of, or next to, REST polling, and may it implement that
protocol without becoming GPL-2.0? Nine sub-questions (Q1..Q9) are numbered as in `research-brief.md`:
Q1 transport/framing, Q2 login, Q3 cloud address, Q4 live data, Q5 actions, Q6 mobile lifecycle, Q7 licence,
Q8 testing, Q9 Dart/Flutter fit.

Research gathers evidence only; design choices are left to the design phase.

## Scope

### In Scope
- Client side of SRPC (client to server): transport, TLS, framing, versions, ping, REGISTER_CLIENT variants, Access ID
  and e-mail login, GUID/AuthKey, discovery of the SRPC host, live channel/extended values, channel/location/scene/
  group lists, action and set-value results, mobile lifecycle of the official apps.
- Licence facts: GPL-2.0 `proto.h`/`srpc.c` versus Apache-2.0 Ostoja, clean-room practice, third-party clients,
  published protocol specs.
- Testing: faking an SRPC server in Dart, side effects of a live registration.
- Dart `SecureSocket`, byte parsing, isolates, existing open-source SRPC clients.
- Local repos `/home/lsawicki/Projects/CDV/supla/*`, Ostoja code and docs, M1 research, public web.

### Out of Scope
- Device side of SRPC (M11), server side (M9), push notifications (M6), self-hosting (M8).
- Design decisions (what to build); research lists open design questions instead.

### Source Restrictions
- No live SRPC connection and no live call that changes the account.
- Never record token, cloud host, captions, ids, e-mail or password.
- GPL code is read for facts only: cite file:line, give identifiers and numbers, copy no code.
- Prefer official Supla docs and source; forum/third-party repos are evidence of practice, labelled as such.

## Success Criteria

### Concrete Deliverables
- [ ] Per sub-question Q1..Q9: an answer with confidence (high/medium/low) or listed as open.
- [ ] Table of SRPC messages the client sends and receives (name, call id, direction, purpose) with file:line.
- [ ] Login matrix: REGISTER_CLIENT variants, credentials, result codes, whether PAT/webapp password is reusable,
      whether approval is needed in the cloud.
- [ ] Mapping table: SRPC channel/extended value fields to Ostoja `ChannelState` kinds (ADR-0007) and REST data
      that must stay on REST.
- [ ] Licence fact sheet: what porting structures means, clean-room definition, third-party client survey (project,
      language, licence, stated approach), any separate protocol spec, interoperability guidance (GPL FAQ, EU
      Directive 2009/24/EC Art. 6).
- [ ] Test options: fake SRPC server approach, live read-only feasibility and side effects.
- [ ] List of open design questions for the design phase.

### Information Quality Requirements
- Local claims cite file:line; web claims cite URL and access date.
- Protocol facts confirmed by code (server or client side) where possible; M1 findings are verified, not trusted.
- Contradictions between sources are reported, not resolved silently.

## Actors

No actors identified: research is actor-agnostic. Reader is the engineer/designer of M5; one reader-oriented section
(open design questions, licence facts for the decision-maker) suffices.

## Information Layers

### Big Picture
- Q7 licence: what the choice means for Apache-2.0; practice of third-party clients; published spec.
- Q6 how official apps treat background/battery; whether SRPC replaces or complements REST.
- Q2 account-level effects (client registration, approval, visible client record).

### Modeling
- Q4 live data model: channel value vs extended value vs channel list vs scenes/groups; mapping to `ChannelState`.
- Q1/Q2 session state machine: connect, register, initial dump, incremental updates, ping, reconnect.
- Q5 action request/result semantics versus REST `PATCH` (202, pending tracker).

### Implementation
- Q1 ports, TLS options, wire layout (tags, version fields, sizes, flags), Q3 discovery endpoints.
- Q8/Q9 Dart `SecureSocket`, parsers, isolates, fake server design, existing clients.

## Methodology

Primary: codebase and document analysis of local Supla sources for protocol facts, cross-checked against M1 research;
web research for licence, third-party practice, public docs and Dart TLS. Fallback: where a fact is not in code,
look in forum or docs and mark confidence lower. Analysis framework: component identification, message flow tracing,
pattern comparison, trade-off facts for the licence, gap/open-question list.

Phases:
1. Broad discovery: confirm sources exist, read M1 findings, list message names in `proto.h`/`srpc.h`.
2. Targeted reading: per category below.
3. Deep dive: trace register, initial dump, value update and action flows client and server side.
4. Verification: cross-check M1 claims, Android vs iOS vs server, code vs docs; write findings and open questions.

## Gathering Strategy

### Instances: 7

| # | Category ID | Sub-questions | Sources (summary) | Local / Web | Output prefix |
| --- | --- | --- | --- | --- | --- |
| 1 | srpc-wire | Q1 | supla-common proto.h/srpc.c/srpc.h, supla-client socket and client lib, how-protocol-works.md, M1 framing finding | local-only | srpc-wire |
| 2 | srpc-login | Q2, Q3 | supla-client.c register, server client call handlers, supla-cloud autodiscover/target_url code, Ostoja ADR-0015 and sign-in code, M1 registration finding | local-only | srpc-login |
| 3 | srpc-live-data | Q4, Q5 | proto.h value/extended structs, server client channel updaters, supla-client.c callbacks, Ostoja `ChannelState` and REST client | local-only | srpc-live-data |
| 4 | official-apps | Q6, Q2 (client behaviour) | Android SuplaClient.java and service, iOS SuplaClient.m and Swift, ios-transport-auth and android-findings | local-only | official-apps |
| 5 | licence | Q7 | GPL FAQ, EU Directive Art. 6, LICENSE files, file headers, third-party clients and their licences, Supla docs on spec | web (plus local licence headers) | licence |
| 6 | third-party-clients | Q9 (existing clients), Q7 (practice), Q1-Q5 (corroboration) | GitHub, forum, wiki, public protocol docs, Home Assistant/other integrations | web | third-party-clients |
| 7 | testing-dart | Q8, Q9 | Dart SecureSocket docs, supla-server tests, supla-core test dir, fake cloud package, live suite | mixed (local + web for Dart docs) | testing-dart |

### Rationale
Wire, login, live-data are the three technical protocol areas and map to distinct code regions, keeping each local
gatherer's file list short for a small model. Official-app lifecycle is a separate code base (Java/ObjC). Licence and
third-party survey are web-heavy and kept apart so the licence fact sheet is not diluted. Testing/Dart combines local
fake-cloud inspection with Dart docs. Layers: srpc-wire Implementation+Modeling; srpc-login Modeling+Implementation;
srpc-live-data Modeling; official-apps Big Picture; licence Big Picture; third-party-clients Big Picture+Implementation;
testing-dart Implementation.

## Expected Outputs
- `analysis/findings/<prefix>-*.md` per category, then a research report answering Q1..Q9 with confidence levels,
  the licence fact sheet, and open design questions.
