# Cross-source verification

Done inline by the orchestrator on 2026-12-06 against the Ostoja repo at `304853a` and the seven findings files.

## Local checks (run by the orchestrator)

| # | Claim | Check | Result |
| --- | --- | --- | --- |
| V1 | `requiredScopes` is the four names (reuse; scopes-versions §6) | read `save_access_token.dart:5-10` | Confirmed |
| V2 | The fake's `_scopeNames` has no scene, group or schedule scope; only `PUT` checks a scope (test-safety 2.2) | grep `server.dart` | Confirmed: lines 57–62 list channels/locations names; the only check is `channels_rw` at line 330 |
| V3 | `_send` maps 401/403 to `Unauthorized`; 409 to `Conflict` only for `PUT`; any other 4xx to `ActionRejected` only with `isAction` (reuse) | read `supla_cloud_rest_client.dart:615-634` | Confirmed. Consequence not stated by the gatherer: a scene `EXECUTE` refused with 409 ("being executed" or "inactive") arrives as `ActionRejected` if sent with `isAction`, never as `Conflict` |
| V4 | `PendingTracker` documented app-wide, created per signed-in session (reuse contradiction 1) | grep | Confirmed: comment at `pending_tracker.dart:12`, construction at `app.dart:285`. Minor: within a session it is shared by every screen, so "app-wide" is loose wording, not a behaviour error |
| V5 | No scene, group or schedule code or fixture in the app or the fake (reuse; test-safety 2.5) | case-insensitive grep for `scene`, `channel-group`, `channelGroup` in `apps/mobile/lib`, the fake's `lib` and `fixtures` | Confirmed, no hits |
| V6 | No host, e-mail, token, caption or id in the findings | grep for numbered Supla hosts and e-mail addresses in the task directory | Confirmed, no hits |

## Agreements across independent sources

| # | Fact | Sources that agree |
| --- | --- | --- |
| G1 | Scene actions are `EXECUTE` / `INTERRUPT` (+ `INTERRUPT_AND_EXECUTE`) via `PATCH /scenes/{id}`, 202 | cloud-scenes §4; cloud-scopes-versions §2; official apps use the same execute/interrupt pair (official-apps §1) |
| G2 | Scenes 404 below API 2.4; `/api/3/` passes | cloud-scenes §1; cloud-scopes-versions §5; M1 research K3 (lines still match) |
| G3 | No bulk state call for scenes or groups; `/channels/states` covers channels only | cloud-scenes §5; cloud-channel-groups §1; cloud-scopes-versions (route list) |
| G4 | Group state is per member, so a client must fold it | cloud-channel-groups §3; official-apps §2 (apps compute online and active shares themselves) |
| G5 | Group actions use the same names, params and 202 as channels | cloud-channel-groups §4–5; official-apps §2 (same base action use case as channels) |
| G6 | Scopes: `scenes_r`/`scenes_ea`, `channelgroups_r`/`channelgroups_ea`, `schedules_r`/`schedules_rw`; no `schedules_ea` | cloud-scenes §8; cloud-channel-groups §6; cloud-schedules §7; cloud-scopes-versions §1–2 |
| G7 | Disabling a schedule needs a full `PUT`; bulk `PATCH /schedules` only enables | cloud-schedules §4–5; cloud-scopes-versions §2 (flagged independently from the same controller) |
| G8 | A PAT's scopes are fixed at creation; adding scopes means a new token | cloud-scopes-versions §3; ADR-0014 (`docs/adr/0014-…md:12-15`); ostoja-reuse (Scopes) |
| G9 | Extending `requiredScopes` signs out every existing user at next start and widens the e-mail PAT | cloud-scopes-versions §6; ostoja-reuse (Scopes); V1 |
| G10 | Scenes and groups are created and edited only in the cloud web UI | official-apps §1–2, §4; cloud findings reject editing as out of M4; M1 research K7 |
| G11 | Hidden scenes and groups are returned by the list; filtering is the client's job | cloud-scenes §6; cloud-channel-groups §2 |

## Contradictions

| # | Statement | Where | Finding | Resolution |
| --- | --- | --- | --- | --- |
| C1 | Brief RQ3: a schedule "cannot be enabled because its subject is gone" | `planning/research-brief.md` | Subjects cascade-delete their schedules; the real blockers are a disabled device (400) and no computable run (silent `enabled:false`) | cloud-schedules §4.3 holds (code) |
| C2 | Brief RQ1: errors for "operation on an offline device" | brief | Not an API error of the scene call; happens after the 202 | cloud-scenes §7 holds; offline effect unknown (supla-server) |
| C3 | Brief RQ8 / test-safety 2.7: a hand-made "schedule with a missing subject" error case | ostoja-test-safety §2.7 | Cannot exist in the real cloud (cascade) | Use a disabled-device schedule and a no-future-run schedule instead (cloud-schedules §4.3) |
| C4 | Roadmap M4 "schedules list and enable/disable" implies a parity feature | `docs/roadmap.md:20` | Neither official app has cloud schedules | Not a contradiction in facts; the design decides whether M4 keeps schedules (official-apps §3) |
| C5 | ADR-0015 / CLAUDE.md: "exactly the four scopes" | `docs/adr/0015-…md`; `CLAUDE.md` | Code checks a subset (`difference`); "exactly" holds for the minted PAT only | ostoja-reuse (Scopes); wording fix when scopes change |
| C6 | ADR-0003: the fake rejects what the cloud rejects | `docs/adr/0003-…md:18-19` | The fake does not check `channels_ea` on `PATCH channels/{id}` | ostoja-test-safety §6 #5; V2 |
| C7 | Control-breadth `safety-and-split.md`: three scopes, six live tests, 64/45 fixtures | `docs/sdd/research/2026-11-30-control-breadth/analysis/findings/safety-and-split.md:6,12,110` | Now four scopes, ten live tests, 85/43 | ostoja-test-safety §6 #1–#4. Research findings are history, not specs; noted only so the design does not copy them |
| C8 | Fake-cloud README: the recorder sanitises "captions, e-mails, GUIDs and tokens" | `packages/supla_fake_cloud/README.md:52-55` | The sanitiser is an allow-list with no e-mail or GUID logic | ostoja-test-safety §6 #6 |
| C9 | `PendingTracker` "one app-wide instance" | `pending_tracker.dart:12`; CLAUDE.md | One per signed-in session | V4; minor wording |

## Unverified or low confidence

| # | Claim | Confidence | Why |
| --- | --- | --- | --- |
| U1 | supla-server refuses (or runs) a disabled scene | Unknown | No check in supla-cloud; supla-server not read |
| U2 | What supla-server does with offline group members | Unknown | C server not read |
| U3 | Status code of `ApiExceptionWithDetails` ("unable to execute") | Low (assumed 500) | Constructor default not read |
| U4 | Foreign or unknown id gives 403 or 404 | Medium | Framework default, not traced |
| U5 | `millisecondsToEnd` semantics (may be 0 while running) | Medium | Comes from supla-server's summary reply |
| U6 | No v3-only behaviour in the three controllers | Medium | Serialization groups reading `version` not checked |
| U7 | Exact JSON of `possibleActions` entries and the group/scene `function` object | Medium | Annotations only, no recorded response |
| U8 | Deployed production equals the pinned master SHA | Unknown | No live request by rule |
| U9 | Some official-app line references marked `~` | Medium | Approximate in official-apps.md |
| U10 | Neither official app hides a schedules feature behind a flag | Medium | Flags not searched |

## Declarative Conclusions

None. All sources are code, tests and project documents; no speaker claims were gathered.
