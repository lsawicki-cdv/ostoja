# Cross-source verification

Each finding is checked against a second category or a second kind of source. "Coordinator" marks code re-read during
the merge, in the local checkouts (supla-core `8cd3bbff3`, supla-cloud `099f50f73`). Nothing was run.

## Verified findings

| # | Finding | Sources that agree | Confidence |
| --- | --- | --- | --- |
| V1 | Three services; scheduler and cron are inside the images; no TimescaleDB | `stack` §1, `operation` §1 and §5 | High |
| V2 | Cloud and server must run on one host, because they share a Unix socket | `stack` §4, `network-tls` N1; `aws-hosting` §2 judges options by it | High for the mechanism, inferred for the conclusion |
| V3 | Cloud and server versions must match by exact schema version; the images are not pinned by default | `stack` §3, `operation` §3 and §4 | High |
| V4 | arm64 and amd64 images exist, so both kinds of AWS host are possible | `stack` §4, `operation` §4; answers the open question in `aws-hosting` | High that they exist; not run |
| V5 | Meter history works without TimescaleDB | `stack` §2; coordinator read `cyclictasks/agent.cpp` and `impulse_logger_dao.cpp` | High in code |
| V6 | Ostoja does not need Autodiscover registration | `registration-move` §5, `ostoja-assumptions` §3; coordinator read `SuplaAutodiscover::getAuthServerForUser`: an instance that is not a broker (the default) signs in locally | High in code |
| V7 | The server's code accepts the app's protocol version 23 (range 1 to 28) | `ostoja-assumptions` S11; coordinator read `proto.h:122-123` and `proto.c:297,336` | High for the range check; each call at 23 is not tested |
| V8 | sd4linux and devices with default settings expect Supla's private-cloud root on 2016 for names outside `*.supla.org` | `network-tls` N3 and N4, `virtual-devices` R4 (separate readings of supla-device) | High in code |
| V9 | Ostoja trusts only the root of Supla's public service on 2016, so it gets no live values from a private server | `ostoja-assumptions` A5 and A8, `network-tls` N4, ADR-0021 | High |
| V10 | The generated certificates last 365 days and are never renewed | `stack` §1, `network-tls` N2, `operation` §5 | High |
| V11 | 443 needs a publicly trusted certificate for Ostoja on Android, and most likely for registration | `ostoja-assumptions` A19, `network-tls` N4, `registration-move` Q5 | Medium |
| V12 | Without mail, an account can still be created from the console | `stack` §2, `operation` §6, `network-tls` §4 | High |
| V13 | New devices and apps can register for 7 days after account creation, then 24 h per manual opening | `network-tls` §4, `registration-move` M1, `virtual-devices` R8 | High |
| V14 | Cloud virtual channels do not replace a virtual device: weather and price data only, fed through Autodiscover | `virtual-devices` V10 and V11, `stack` §2, `registration-move` R5 | High for the kinds, medium for the dependency |

## Contradictions

| # | Claim | Contradicting source | Resolution |
| --- | --- | --- | --- |
| C1 | `virtual-devices`: meter history may depend on TimescaleDB | `stack` §2 | Closed by V5. The logger prefers TimescaleDB but uses MariaDB when it is not configured |
| C2 | The brief: registration gives app sign-in by e-mail | `registration-move` R6 | The code does not support it: only a broker writes users to Autodiscover. Inferred, not run |
| C3 | `ostoja-assumptions` B4: a public CA on 2016 is one option for live values | `network-tls` N4 | It would suit Ostoja only. One port has one certificate, and default devices refuse a public CA there |
| C4 | The planner did not find `supla-virtual-device` | `virtual-devices` V2 | It exists, but is old and covers less than sd4linux |
| C5 | supla-docker's wiki: default database `mariadb:12.2.2` | `master`: `12.3.3` | The code wins. Issue #1103 reports that a fresh install fails on 12.3.3; one report, not reproduced |
| C6 | `registration-move`: the local checkout has no `isProhibitedIp()`, issue #1109 names it | Coordinator found none in the checkout either | The released code differs from the checkout; recheck details at the released tag |

Contradictions C6 and C11 of the 2026-11-11 research are closed by `stack` ("Status of earlier contradictions").

## Missing information

| # | Missing | How to get it |
| --- | --- | --- |
| G1 | Memory, CPU and disk use | Run the stack locally and measure |
| G2 | Whether a fresh install works with `mariadb:12.3.3` or `12.2.2` | The same local run |
| G3 | How to get a certificate from Supla's private-cloud authority, its name rules and lifetime | Ask Supla (the engineer) |
| G4 | sd4linux against a private server: build, certificate check, functions end to end | The same local run |
| G5 | Restore, rollback, and whether cron sees the retention settings | The same local run |
| G6 | Whether the AWS account qualifies for the `t4g.small` trial | The engineer checks the account |
| G7 | Sign-in lock behind a reverse proxy | Local run, if a proxy is designed |
| G8 | Whether the AURATON Box is locked to its manufacturer | Later, before the switch |

## Declarative conclusions

None were tagged. The one claim by a person that shapes a finding is the Supla maintainer's comment that devices do not
trust public CAs (supla-core PR 641). The device code agrees with it (V8): supported.
