# Review — management-token

Status: open
Reads: docs/sdd/plan/management-token.md

## Departures

- T1
  - Planned: "Files:" as listed in T1; the list wraps over four lines.
  - Done: the same files, none added. The five below are in T1's list, after its first line.
  - Why: plan-sync reads only the first line of a wrapped `Files:` list and denied the commit.
  - Files: `apps/proxy/test/integration/fake_cloud_flow_test.dart`, `packages/supla_fake_cloud/README.md`, `packages/supla_fake_cloud/fixtures/token_info.json`, `packages/supla_fake_cloud/test/sanitiser_test.dart`, `packages/supla_fake_cloud/test/server_test.dart`

## Findings

- T1 code review 1 · Minor 1 — the `logout` row of the fake cloud's README says other routes give a webapp token 401 and does not name `token-info` as an exception (packages/supla_fake_cloud/README.md:34) — noted, not fixed: the row above states the exception

## Summary

—
