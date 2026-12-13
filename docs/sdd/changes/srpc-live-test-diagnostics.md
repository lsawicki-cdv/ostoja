# Change — srpc-live-test-diagnostics

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-13
Reads: apps/mobile/test/live/supla_srpc_live_test.dart; docs/sdd/plan/live-updates.md (the live SRPC test task);
apps/mobile/lib/entry/adapters/srpc/srpc_values.dart; apps/mobile/lib/entry/adapters/supla_cloud_rest_client.dart

## What and why

On 2026-12-13 the live test "SRPC values of covered channels agree with REST" failed for about an hour, on this
branch and at its base 487ce03. Its message said only which field differed (`thermometer.temperature`). A
temporary print showed that one online thermometer had no temperature from REST (null) while SRPC gave 18.9 °C.
The test then passed five times in a row. Both decoders were checked and are correct, so the cause is not proven;
the leading guess is a cloud-side lag for a battery sensor that had just reconnected. The engineer chose to make
the next failure explain itself: on a mismatch the test prints what each side reported.

## Change

Files: apps/mobile/test/live/supla_srpc_live_test.dart

`_differences` returns, for each differing field, the field name with the REST and SRPC values (for example
`temperature rest=null srpc=18.9`), and the test adds those to the mismatch set and to the failure message, after the
function name. Only the function name, the field and the two values appear: no channel id, caption, host, e-mail,
GUID, AuthKey or `extendedState` (IP, MAC). The comparison, its tolerance and the `expect` on an empty set are
unchanged, and the test still only reads.

## Criteria

1. Holds: it changes the existing live SRPC test.
2. Holds: one test file, one commit; the check is the live test failing with the values in its message.
3. Holds: a test-only change. It adds no input, boundary, secret or exposure; the printed values are temperatures,
   humidities, on/off, positions and brightness, none of them a secret or an identifier the safety rules forbid.
4. Holds: no interface changes; the file is a test.
5. Holds: no decision worth an ADR.
6. Holds: live-updates plan's task names the file only; no approved artifact describes the test's failure message.
7. Holds: one engineer, no claims board.

## Behaviour changes

Behaviour changes: none in the app. The live test's failure message now carries the two values of each differing
field; whoever reads a failing `just live` relies on it.

## Test

A live test cannot fail on demand, so the check is a run with a forced mismatch:

1. With `_temperatureEpsilon` set to -1 locally (never committed), run `supla_srpc_live_test.dart` once (read-only).
   Before the change the failure lists only `thermometer.temperature`; after it, each entry carries `rest=` and
   `srpc=` values and nothing else.
2. With the real tolerance restored, run it once more; it passes or fails as before.
3. `just check` is green.

- [x] Done — 272eb30

Code review: PASS — 272eb30
