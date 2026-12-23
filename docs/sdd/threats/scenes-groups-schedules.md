# Threats — scenes-groups-schedules

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-06
Risk-accepted-by: Łukasz Sawicki · 2026-12-06
Reads: docs/sdd/design/scenes-groups-schedules.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md,
docs/sdd/threats/channel-writes.md, docs/sdd/threats/open-close-controls.md, docs/sdd/threats/email-sign-in.md,
docs/adr/0016-token-requires-scene-and-group-scopes.md, docs/adr/0017-confirm-scene-runs-and-group-actions.md,
docs/sdd/research/2026-12-06-scenes-groups-schedules/research.md

This is the tier L1 threat discussion of 2026-12-06, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.
M1's T1–T9 and the later features' threats still hold. The engineer added no threats.

The feature adds:

- two new kinds of subject the phone can act on: scenes, which run a stored sequence of actions on any device, and
  channel groups, which send one command to several channels;
- the token scopes that allow it (`scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, ADR-0016);
- two new lists read from the cloud.

There is no new trust boundary. The app still talks only to the account's cloud over HTTPS.

> Superseded by live-updates design §11 · 2026-12-10: live-updates adds TLS to the account's cloud on port 2016.

Threats named:

- **(G1) A leaked token can do more.** A token taken from the phone, or from `~/.config/ostoja.env`, can now run any
  scene and act on any group until it is revoked, and so move gates, locks, valves and heating. Covered:
  - the token is stored, never logged and revocable as before (M1 T1);
  - the new scopes are only `_r` and `_ea`, so the token cannot create, change or delete scenes, groups or schedules.

  > Superseded by cloud-schedules design §11 · 2026-12-08: the token also holds `schedules_rw`, so it can create,
  > change and delete schedules (cloud-schedules threats).

- **(G2) A stray tap runs a scene.** A scene may open a gate or start heating, and the app cannot see its operations.
  Covered:
  - every Run is confirmed with a dialog naming the scene (ADR-0017);
  - the repeat guard allows one dialog and one action per tap;
  - Stop is never confirmed, so a running scene can be halted at once.
- **(G3) A group Open floods a room.** The cloud does not refuse a group `OPEN` on a flooded or hand-closed valve
  (research K5). Covered:
  - the group card disables Open while any online member cannot open, as a valve card does;
  - the action is confirmed (ADR-0017).

  An offline member's flags are unknown, and a member's flags can change between the last poll and the confirm.
- **(G4) A partly failed group action goes unnoticed.** The cloud's 202 carries no per-member result. Covered:
  - the card stays "pending" until every online member matches, and shows "Not confirmed by the device" after 30 s;
  - the summary line shows how many members are offline.
- **(G5) A double run, or a run in the wrong state.** Covered:
  - the repeat guard;
  - Run is hidden while a scene runs, and on a disabled scene;
  - the cloud refuses a second run with 409, which the card shows as "The scene is running or cannot run now."
- **(G6) Untrusted list data.** Scene and group lists come from the cloud. Covered:
  - captions are shown only through `Text`;
  - the time left is clamped to 0–24 h;
  - unknown action names are ignored;
  - malformed entries are dropped, and an unreadable body is `ServerError`.

  The lists are not paginated, so a very large account gives a large response; the cloud is trusted over TLS (M1).
- **(G7) The one-time sign-out.** Every user must sign in again, or make a new token, and may tick every scope in the
  web UI. Covered:
  - the hint names exactly the eight scopes;
  - the message names the missing ones;
  - e-mail sign-in mints exactly the eight.

  An over-scoped pasted token still works, as channel-writes W6 accepted.

  > Superseded by cloud-schedules design §11 · 2026-12-08: the hint names, and e-mail sign-in mints, the ten scopes
  > of ADR-0018.
  >
  > Superseded by management-token design §11 · 2026-12-23: the hint names, and e-mail sign-in mints, the fourteen
  > scopes of ADR-0024.
- **(G8) Load on the cloud.** Each scene and each group member costs the cloud one supla-server query per poll.
  Covered:
  - only the visible tab polls, every 10 s;
  - the 60 s back-off after three errors still applies.
- **(G9) The live suite or the recorder harms the real account.** Covered:
  - the live tests only read the scene and group lists; they never run or stop a scene or act on a group, so the safe
    shutter is never moved indirectly;
  - they print no caption, id or host;
  - the recorder makes only GETs, and the sanitiser replaces captions and drops operations, initiators, activity
    windows and icons.
- **(G10) The fake cloud differs from the real one.** The scene 202 and 409 answers and how a group applies an action
  rest on reading the cloud's code, not on live tests. A mismatch shows as an error message in the app.

The design does not change.

Accepted: G1 — a leaked token can run any scene and act on any channel group of the account until revoked.
Accepted: G3 — a group Open is not guarded for offline valve members, nor for a flag that changes after the last poll.
Accepted: G8 — polling scenes and groups adds load on the cloud while their tab is visible.
Accepted: G10 — the scene and group action answers in the fake cloud are not checked against the real cloud.
