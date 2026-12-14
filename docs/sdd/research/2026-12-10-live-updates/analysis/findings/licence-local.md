# Licence findings: local sources (Q7)

Not legal advice. These are facts for the engineer to decide on; no recommendation is made.

## L1. Supla repositories are GPL-2.0, headers say "version 2 or later"
- Evidence: `supla/supla-core/LICENSE`, `supla-android/LICENSE`, `supla-ios/LICENSE`, `supla-cloud/LICENSE` each start with "GNU GENERAL PUBLIC LICENSE Version 2, June 1991".
- `supla-core/supla-common/proto.h:1-17` and `srpc.c:1-17` carry the header: "Copyright (C) AC SOFTWARE SP. Z O.O. ... either version 2 of the License, or (at your option) any later version." (the phrase wraps across two lines.) The same header is in supla-android Kotlin and supla-ios Swift files sampled. `supla-cloud/composer.json:3` has `"license": "GPL-2.0+"`. `supla-core/README.md:67-69`: "licensed under the **GPL-2.0** license".
- All `.h` files in `supla-common/` carry the GPL header except `ini.h` (not examined further).
- Consequence as a fact: the grant is GPL-2.0-or-later, not GPL-2.0-only, so a GPL-3.0 combination is a permitted option for a downstream recipient (see E6).
- Confidence: High (direct file reads).

## L2. Copyright holder and contribution terms
- Copyright line: "AC SOFTWARE SP. Z O.O." (single named holder). `supla-core/CONTRIBUTING.md:19-27` requires a Contributor License Agreement; line 111-116: contributions "licensed under the same license as the project".
- Fact: a single holder with a CLA means that holder could in principle grant other terms; nothing in the repository says it does. No exception text was found in the LICENSE files or headers (no "linking exception").
- Confidence: High for what is in the repo; no information on any separate agreement.

## L3. The only protocol description in the repo is `how-protocol-works.md`, inside the GPL repo
- `supla-core/how-protocol-works.md` exists. It says "The SUPLA protocol is based on exchanging C structures" and "All protocol structures are defined in `proto.h`". It describes the `SUPLA` tag, packet struct `TSuplaDataPacket`, little-endian, ports 2015 (plain) and 2016 (TLS), and an example register-device exchange. It carries no licence of its own; as part of `supla-core` it falls under the repo's GPL-2.0 statement (README). 
- Fact: the prose spec points to `proto.h` as the normative definition; it is not a spec independent of the code. Its structures and field list are given only as a pointer, plus the packet struct and a few examples.
- Confidence: High on content; Medium on "no separate licence" (inferred from absence of a notice in the file's first 40 lines and the repo README).

## L4. Ostoja side
- `ostoja/LICENSE` is Apache License 2.0.
- `docs/roadmap.md:35-36`: "GPL-2.0: will M5, M9 or M11 port Supla protocol code (e.g. `proto.h` structures)? Porting makes that code GPL-2.0; a clean-room implementation from the protocol behaviour keeps Apache-2.0. Decide before M5."
- No ADR in `docs/adr/` (0001-0018) mentions GPL or clean-room (grep for GPL returned nothing).
- Confidence: High.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | `supla-core` CLA mechanics | CONTRIBUTING.md | Only relevant to contributing upstream | Ostoja plans to contribute code back to Supla |
| 2 | Licence of third-party Supla clients | not gathered here | Belongs to the third-party-clients category | Survey needed in this category |

## Actor Relevance

| Actor | Relevance | Key Takeaway |
| --- | --- | --- |
| Tech lead / decision maker | High | Headers grant "2 or later"; the only prose protocol spec lives in the GPL repo and points to `proto.h` |
