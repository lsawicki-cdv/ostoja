# Research plan: email-sign-in

Status: draft. Research type: **mixed** (internal: Ostoja sign-in flow, token store, fake cloud, ADRs, M1 research;
external: Supla Cloud auth endpoints, supla-cloud / supla-core / supla-android / supla-ios source, Supla docs and
forum, Flutter OAuth packages). Tier L1 (`docs/sdd/psp.md`). Branch `email-sign-in` (from `main` at bdb3d45).
Roadmap milestone M3b (`docs/roadmap.md`).

## Research overview

Gather evidence to choose between three routes for sign-in with the Supla account's e-mail and password, with the
PAT kept as an option: (a) OAuth password grant, (b) OAuth authorization code with a registered client, (c) SRPC
e-mail registration that yields a REST bearer token (pulls part of M5 forward). The five research questions (RQ1-RQ5)
are in `research-brief.md`:

- RQ1 password grant. RQ2 authorization code. RQ3 SRPC registration. RQ4 current app and per-route change.
- RQ5 testing, safety, threat-relevant facts.

Findings are evidence only. No design decision is taken here. The M1 research (K2, K4, K16) is a starting point:
each reused fact is re-verified at a commit SHA or marked "carried over, not re-verified".

## Scope

### In Scope
- `apps/mobile` (sign-in, use cases, adapters, `app.dart`, tests), `packages/supla_fake_cloud`, `docs/` (ADR-0002,
  ADR-0014, roadmap, PSP, designs/threats that touch sign-in, M1 research and findings files).
- Public SUPLA/supla-cloud, SUPLA/supla-core, SUPLA/supla-android, SUPLA/supla-ios (read for behaviour), Supla docs
  and forum, Flutter packages `flutter_appauth`, `flutter_web_auth_2` (docs only).
- Multi-server handling (autodiscover / target cloud lookup by e-mail), 2FA, rate limits, captcha, terms of use.

### Out of Scope
- Design decisions, code, commits.
- Any live request that signs in with a password, any account change, any SRPC connection that registers a client.
  Live reads only with the existing PAT, and only if needed (probably not).
- Copying or quoting GPL-2.0 Supla code: describe behaviour in own words; short identifiers (endpoint paths, field
  and message names, constants) are fine.
- M8/M9 broker and Rust-cloud design (note only where route (b) behaviour depends on them), M4, other milestones.

### Source Restrictions
- Every finding cites `file:line`, or a URL with access date (2026-12-06 or later) and, for source code, a commit
  SHA. Memory is not a finding.
- Order: official docs/OpenAPI, then source code, then forum (low confidence).
- GitHub source is read as raw files through `mcp__github__get_file_contents` and `mcp__github__search_code`, pinned
  to a commit SHA (record the SHA of the default branch HEAD at the start, then use it for all reads). WebFetch digests
  of GitHub pages are not used as evidence for source code (last time they gave medium confidence); fallback only
  for docs pages and forum, marked as digest.
- No token, password, e-mail, cloud host, captions or ids in any file. Use placeholders (`<email>`, `<cloud-host>`).
- Skip `build/`, `.dart_tool/`, `vendor/`, `patrol_test/test_bundle.dart`.

## Success Criteria

### Concrete Deliverables
- [ ] RQ1: password grant: endpoint, request fields, client id/secret source (public webapp client? can a third party
      use it?), lifetime, scopes granted vs the four required (`channels_r`, `channels_rw`, `channels_ea`,
      `locations_r`), refresh (yes/no), 2FA / lock / captcha / rate limit behaviour, multi-server lookup by e-mail,
      terms that forbid third-party use.
- [ ] RQ2: authorization code: client registration (per user vs public), redirect URI rules (custom scheme, app link,
      loopback), PKCE today, refresh rotation and lifetimes, scopes and consent screen, revocation, behaviour on
      `cloud.supla.org` vs self-hosted vs broker/target, usability with `flutter_appauth` / `flutter_web_auth_2`.
- [ ] RQ3: SRPC: message sequence (registration by e-mail, authorisation by password, `oauth_token` request),
      protocol version, TLS and port 2016, token lifetime and scopes, whether registration must be enabled in the web
      app first, M5 parts needed (framing, SHA-1/TLS, call ids, structs), GPL-2.0 clean-room note.
- [ ] RQ4: map of current sign-in classes and files with `file:line`; per route: what changes (domain, use cases,
      adapter, store, screens, token expiry handling: re-login, refresh during polling, history sync).
- [ ] RQ5: per route: fake-cloud needs (token endpoint, refresh, SRPC server?), what a live test can cover without a
      password, password handling rules, phishing surface (in-app form vs browser), token storage facts.
- [ ] Per route a fact table: endpoints/messages, lifetimes, refresh, scopes, client registration, multi-server,
      third-party usability, confidence per fact. Contradictions list. Open questions for the design.
- [ ] List of app files, tests and fake-cloud parts each route touches.

### Information Quality Requirements
- API/protocol claims: two sources (docs + source, or two source files) else marked single-source.
- Confidence: high (two agreeing sources at a SHA), medium (one authoritative source), low (forum, inference).
- Reused M1 facts: re-checked at a SHA, or flagged "carried over".
- Gaps are stated as "no evidence found" with the queries tried.

## Actors

No actors identified: research is actor-agnostic. (Household user signing in is the only role; no per-actor output.)

## Information Layers

### Big Picture
- Which route is available to a third-party app at all (terms, client registration, policy); effect on UX
  (in-app form vs browser); M5 pull-forward cost; 2FA and multi-server realities.

### Modeling
- Token model per route (lifetime, refresh, scopes, revocation) and how it maps onto the app's `CloudAccount` /
  stored token / scope check; sign-in state machine for expiring tokens; ports and use cases affected.

### Implementation
- Endpoints, fields, messages, ports, redirect URI config on Android, Flutter packages, fake-cloud routes, tests.

## Methodology

Primary: parallel evidence gathering with two local gatherers (app; fake cloud/tests/safety/prior research) and four
web gatherers, one per route plus one for the shared cloud-side facts (multi-server lookup, scopes, 2FA, terms).
Fallback: if `get_file_contents` cannot reach a path, use `search_code` to locate it, then `gh api` read-only; for
docs use WebFetch (marked digest). Forum only for gaps, low confidence. Analysis phase builds a per-route fact table,
an app/test/fake-cloud change map, a contradiction list and open design questions, consolidated into `research.md`.

## Gathering Strategy

### Instances: 6

| # | Category ID | Local/Web | Focus Area | Brief questions | Output (under `analysis/findings/`) |
| --- | --- | --- | --- | --- | --- |
| 1 | ostoja-signin | local | Current sign-in, use cases, adapter, store, app wiring, ADRs | RQ4 | `ostoja-signin-*.md` |
| 2 | ostoja-test-safety | local | Fake cloud, tests, live suite, threats, M1 research K2/K4/K16 re-read | RQ5 (and RQ4 tests) | `ostoja-test-safety-*.md` |
| 3 | cloud-password-grant | web | supla-cloud OAuth password grant, clients, scopes, 2FA, limits | RQ1 | `cloud-password-grant-*.md` |
| 4 | cloud-auth-code | web | supla-cloud authorization code, client registration, redirect, refresh, PKCE, Flutter packages | RQ2 | `cloud-auth-code-*.md` |
| 5 | srpc-registration | web | supla-core/android/ios SRPC e-mail registration and `oauth_token` request | RQ3 | `srpc-registration-*.md` |
| 6 | cloud-multiserver-terms | web | autodiscover / target cloud lookup by e-mail, scope tables, terms/policy, forum | RQ1, RQ2 (shared) | `cloud-multiserver-terms-*.md` |

### Per-gatherer scope

1. **ostoja-signin (local)**. Layers: Modeling, Implementation. Sources: `apps/mobile/lib/entry/flutter/sign_in/`,
   `lib/use_cases/{decode_cloud_account,save_access_token,check_saved_token,sign_out}.dart`,
   `lib/entry/adapters/{supla_cloud_rest_client,secure_access_token_store}.dart`, `lib/entry/config/app.dart`,
   `lib/domain/**` (CloudAccount, errors, ports), `lib/entry/flutter/channels/poll_controller.dart`,
   `lib/use_cases/sync_channel_history.dart`, `docs/adr/0002-*.md`, `0005`, `0014`, `docs/roadmap.md`, CLAUDE.md.
   Questions: how sign-in works step by step; where the token is validated, stored, injected into requests; where
   `Unauthorized` is handled; what depends on "token never expires"; what each route changes (file list with
   `file:line`); which ADRs would need a new ADR or superseding note.
2. **ostoja-test-safety (local)**. Layers: Implementation, Big Picture. Sources: `packages/supla_fake_cloud/lib/src/
   server.dart`, `state.dart`, its tests, `apps/mobile/test/**` (sign-in, app, integration), `patrol_test/`,
   `test/live/supla_cloud_live_test.dart`, `justfile`, `docs/sdd/threats/*.md`, `docs/sdd/psp.md`,
   `docs/sdd/research/2026-11-11-mobile-app-foundation/{research.md,analysis/findings/{cloudrest-auth,android-findings,
   core-client-registration,ios-transport-auth,suplaext-public-docs}.md}`. Questions: what the fake cloud serves for
   auth (`/token-info`, `revoke-token`), what each route would add; tests touching sign-in; live suite limits (no
   password); password-handling and logging rules from PSP/threats; the M1 claims K2, K4, K16 with their cited lines,
   listed as claims for the web gatherers to re-verify. No external access.
3. **cloud-password-grant (web)**. Layers: Modeling, Implementation. Sources: SUPLA/supla-cloud (OAuth server
   config, `OAuthClient` entities, token endpoint `/oauth/v2/token`, webapp client creation, scope handling, 2FA and
   login throttling), API docs (`https://cloud.supla.org/api-docs/`), Supla docs. Questions: RQ1 in full. Record
   whether the password-grant client id/secret is public in the web front end and whether the use is intended or
   merely possible (do not test live).
4. **cloud-auth-code (web)**. Layers: Modeling, Implementation. Sources: SUPLA/supla-cloud (authorize endpoint,
   client management UI/API, redirect URI validation, refresh token rotation, PKCE), Supla docs, pub.dev pages and
   repos of `flutter_appauth` and `flutter_web_auth_2` (Android redirect setup, loopback support). Questions: RQ2 in
   full; re-verify the "no PKCE" claim (K4) at a SHA and check the changelog/issues for later changes.
5. **srpc-registration (web)**. Layers: Modeling, Implementation. Sources: SUPLA/supla-core (SRPC protocol, `srpc.h`
   call ids and structs for client registration and `oauth_token`, server-side handler in supla-server, version
   constants), SUPLA/supla-android and SUPLA/supla-ios (when the apps call it, how they use the token, TLS/port,
   cert handling, e-mail registration flow), protocol docs. Questions: RQ3 in full; M5 parts needed; token lifetime
   and scope as set by supla-cloud when issuing it. Describe behaviour only (GPL-2.0).
6. **cloud-multiserver-terms (web)**. Layers: Big Picture, Implementation. Sources: supla-cloud (autodiscover /
   broker / target cloud lookup by e-mail, e.g. `AutodiscoverService`, `/api/...` routes), supla-android and
   supla-ios (how they find the server from the e-mail), Supla docs, terms of use / privacy policy / API terms,
   forum threads on third-party apps, 2FA and rate limits. Questions: multi-server handling, terms that forbid or
   allow third-party use, rate limits and captcha, scope tables per token kind. Output feeds RQ1 and RQ2.

### Rationale
Two source families (internal, external) and three routes with partly separate code (cloud OAuth vs SRPC in core).
Routes (a) and (b) share the OAuth server, so they are split by flow while shared cloud facts (multi-server, terms)
form their own gatherer to avoid duplicate reading. Local work is two gatherers: app structure, and tests/safety
with the M1 claims list. Web gatherers use raw GitHub file reads pinned to one SHA per repo, noted in each findings
file header. Maximum 6 of 8; none overlaps by source or question.

## Expected Outputs
- `analysis/findings/<prefix>-*.md` x 6 categories, each finding with source, access date, SHA and confidence.
- Analysis phase: per-route fact table, app/test/fake-cloud change map, contradictions, open design questions,
  consolidated into `research.md`.
