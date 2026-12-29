# Threats — ostoja-branding

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-29
Reads: docs/sdd/design/ostoja-branding.md, docs/sdd/psp.md, docs/sdd/threats/web-build.md

Tier L1 threat discussion, 2026-12-29, between the engineer (Łukasz Sawicki) and Claude.

The trust boundaries are unchanged: no new input, credential, network request, permission or stored data. What is new
are third-party font files in the app and another way of showing a device's state.

Threats named:

- (B1) **A tampered font file.** The engines of the app and the browser parse the fonts. Covered: they are taken only
  from the projects' official releases, unchanged, after the engineer's yes, with version and SHA-256 recorded beside
  them (design §5.3, §7).
- (B2) **A device's state is misread because of the new colours**, such as an offline device taken for one that is on.
  Covered: colour never carries the meaning alone, the switch's thumb and the words stay, a switch that cannot be used
  is grey, and tests check the contrast (design §5.2, §8, §10).
- (B3) **The web app contacts another server for a font**, which would tell a third party that it is used. Covered: all
  fonts are bundled, the CSP is unchanged, and the requests are checked in Chrome (design §5.3, §7, §8).
- (B4) **The fonts' licence is broken** by shipping them without its text. Covered: the licence page lists all three
  fonts and a test checks the texts (design §5.3, §8).

No risk is accepted. The engineer added no threats. No design change came from this discussion.
