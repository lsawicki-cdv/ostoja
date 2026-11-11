# Review — mobile-app-foundation

Status: open
Reads: docs/sdd/plan/mobile-app-foundation.md

## Departures

- Prerequisites
  - Planned: "Tokens never go into files or commits."
  - Done: the token and the safe-channel ID are kept in `~/.config/ostoja.env`, mode 600, outside the repository,
    and sourced into the shell; they never go into the repository, commits, chats or shared dotfiles. Documented in
    `docs/development-setup.md` §8 (small change document-development-setup).
  - Why: engineer's decision on 2026-11-11, so the token survives new shells without retyping.
  - Commit: c8b0e9c

- T2 — 486a960
  - Planned: Files list without `apps/mobile/lib/main.dart` ("delete the counter sample and its test").
  - Done: a minimal `apps/mobile/lib/main.dart` (`runApp(const SizedBox.shrink())`) stays so the app compiles; T15
    replaces it with the composition root.
  - Why: `flutter analyze` and `flutter build` need an entry point.
  - Files: `apps/mobile/lib/main.dart`

- T3 — baff6c2
  - Planned: "`just ci` calls it with `--file-reporter json:build/test-results/<suite>.json`"
  - Done: one shared argument `--file-reporter json:build/test-results/results.json`; each package writes its own
    `build/test-results/results.json`, converted to `junit.xml` there.
  - Why: `check` passes the same `*test_args` to both test commands, so a per-suite name cannot differ per package.
- T3 — 7ac1e6d
  - Planned: the implementer writes `.pre-commit-config.yaml`.
  - Done: the engineer created and committed it; the WizzDev bypass-guard hook lets only the engineer change gate
    configuration.
  - Why: hook rule, not a design choice.

- T4
  - Planned: Files list without `apps/mobile/lib/domain/.gitkeep`; the entity, port and test files are listed with
    shortened names (`channel.dart`, ...).
  - Done: the placeholder `.gitkeep` is deleted now that `lib/domain/` holds code; every file is at its full path under
    the directories the plan names.
  - Why: the directory no longer needs a placeholder; the plan sync hook reads only full paths.
  - Files: `apps/mobile/lib/domain/.gitkeep`, `apps/mobile/lib/domain/entities/cloud_account.dart`, `apps/mobile/lib/domain/entities/channel.dart`, `apps/mobile/lib/domain/entities/location.dart`, `apps/mobile/lib/domain/entities/channel_state.dart`, `apps/mobile/lib/domain/entities/channel_function.dart`, `apps/mobile/lib/domain/entities/channel_action.dart`, `apps/mobile/lib/domain/errors/errors.dart`, `apps/mobile/lib/domain/repositories/channel_repository.dart`, `apps/mobile/lib/domain/repositories/cloud_account_verifier.dart`, `apps/mobile/lib/domain/repositories/access_token_store.dart`, `apps/mobile/test/unit/domain/cloud_account_test.dart`, `apps/mobile/test/unit/domain/channel_function_test.dart`

## Findings

- T1 code review 1 · Important 1 — design change: thermostat target is `state.temperatureHeat` (measured `state.temperatureMain`), design §5.2/§5.3 say `targetTemperature`; null on 2 of 20 thermostats (live-api-check.md:54-58) — accepted, design revision 2
- T1 code review 1 · Important 2 — design change: cloud reports `X-RateLimit-Limit: 2000`, design §3/§5.3 say 1000/h (live-api-check.md:71-77) — accepted, design revision 2
- T1 code review 1 · Minor 1 — all 20 thermostats report heating and cooling modes available, A2 assumes heating only (live-api-check.md:68-69) — accepted, design revision 2
- T1 code review 1 · Minor 2 — `temperatureHeat` null case not stated as a mapping rule (live-api-check.md:54-55) — accepted, design revision 2
- T2 code review 1 · Minor 1 — `apps/mobile/pubspec.yaml` keeps the `flutter create` template comments — noted, not fixed: cosmetic, trimmed when dependencies are added
- T2 code review 1 · Minor 2 — architecture test matches `/entry/` and `/use_cases/` by substring and single-line imports only (architecture_test.dart:29-37) — noted, not fixed: acceptable for current code, revisit if a false hit appears
- T2 code review 1 · Minor 3 — package smoke test is an empty body with an ignored unused import (package_smoke_test.dart:1) — noted, not fixed: placeholder until T7/T8 add real tests
- T2 code review 1 · Minor 4 — `apps/mobile/lib/main.dart` not in the task's Files list — noted, not fixed: recorded as a T2 departure
- T3 code review 1 · Minor 1 — JSON reporter file is `results.json`, not `<suite>.json` (justfile `ci`) — noted, not fixed: recorded as a T3 departure
- T3 code review 1 · Minor 2 — gitleaks-action v3 needs `GITLEAKS_LICENSE` for organization-owned repos (ci.yml:31-34) — noted, not fixed: repo is personal; revisit if the GitHub run fails
- T3 code review 1 · Minor 3 — `[ -f ... ] && tojunit` inside the `ci` loop is not `set -e` guarded (justfile `ci`) — noted, not fixed: behaviour is correct
- T3 code review 1 · Minor 4 — commit 7ac1e6d does not name T3 — noted, not fixed: recorded in the T3 departure

## Summary

—
