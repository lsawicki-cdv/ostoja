# Change — document-development-setup

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-11
Reads: docs/sdd/design/mobile-app-foundation.md §3, §5.5; docs/sdd/plan/mobile-app-foundation.md (prerequisites);
docs/sdd/review/mobile-app-foundation.md (Departures)

## What and why

The engineer asked to document the environment setup. The machine was set up on 2026-11-11 for the
mobile-app-foundation plan, and several steps were not obvious: emulator GPU mode on hybrid graphics, an invalid
GPU option in emulator 37, PATH in `~/.profile` for non-interactive shells, extra SDK packages `flutter doctor`
asked for, and where the Supla personal access token is created. A setup guide in the repository makes this
repeatable on another machine.

## Change

Files: docs/development-setup.md

One new Markdown guide for Ubuntu 24.04 x86_64, in order: KVM access; base packages including a JDK and pipx;
PATH and `ANDROID_HOME` in `~/.profile` before the SDK step; Flutter SDK (git clone of stable); Android
SDK command-line tools, packages, licences and the `ostoja_api34` AVD (with the harmless `devices.xml` message);
starting the emulator (`adb start-server`, `-gpu swiftshader` or `swangle`, optional NVIDIA PRIME offload, `host`
crashes on hybrid graphics, `swiftshader_indirect` invalid in emulator 37); `just`, gitleaks and Trivy as
checksum-verified release binaries in `~/.local/bin`, `pre-commit` via pipx, `patrol_cli` later via
`just setup-patrol`, with `just` recipes marked as arriving with plan tasks T2, T3 and T17; the Supla personal
access token (web UI path, the three scopes, shown once, revocable) and the safe channel; `~/.config/ostoja.env`
with mode 600 outside the repository, sourced, never committed; the STOP-only rule for the safe channel; a final
verification list. Versions are those verified on 2026-11-11. No token, host other than the public cloud web UI,
channel ID or caption appears.

## Criteria

1. Existing flow: holds — it documents the setup already performed and the plan's prerequisites; no new module.
2. One test cycle: holds — one new file, one check, one commit.
3. Security surface: holds — it adds no input, boundary, secret or exposure; it tells the reader to keep the token
   out of the repository and contains none. No threats added.
4. Interfaces: holds — no API, protocol, file format, CLI option or configuration key changes.
5. ADR: holds — no decision; the tool choices are already in ADR-0001, ADR-0003 and ADR-0004.
6. Approved artifacts: holds with a recorded departure — the plan's prerequisite "Tokens never go into files or
   commits" no longer holds for files: the engineer keeps the token in a mode-600 file outside the repository. The
   approved plan text is not edited; the departure is recorded in the feature's review.md Departures, which is the
   record for plan departures during execution. Nothing in the design or threats becomes untrue (threats T1 and T4
   cover the phone and the repository, not the developer's home directory).
7. Not split, not on a claims board: holds — one engineer; the project has no claims board.

## Behaviour changes

- Developer secret handling: the plan said the token is only exported, never in files; now it is kept in
  `~/.config/ostoja.env` (mode 600, outside the repository) and sourced. Relied on by `just live` and
  `just record-fixtures`, which read only the environment variables, so they are unaffected. Consequence: anyone with
  access to the engineer's home directory can read the token; it stays revocable in the cloud web UI.

## Test

Non-code check: `gitleaks detect --no-git --source docs/development-setup.md` finds nothing, and a grep of the file
for the live token's suffix, `OSTOJA_LIVE_TOKEN=` followed by a value, and any numeric channel ID after
`OSTOJA_LIVE_SAFE_CHANNEL_ID=` finds only placeholders. Run before the file exists, the check fails (no such file).

- [x] Done — 1ec1bef

Code review: PASS — dc83d99
