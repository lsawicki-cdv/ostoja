# Threats — sensors-meters-icons

Status: approved
Approved-by: Łukasz Sawicki · 2026-11-17
Risk-accepted-by: Łukasz Sawicki · 2026-11-17
Reads: docs/sdd/design/sensors-meters-icons.md, docs/sdd/psp.md, docs/sdd/threats/mobile-app-foundation.md

Tier L1 threat discussion, 2026-11-17, between the engineer (Łukasz Sawicki, Tech Lead and author of the design) and
Claude, along the trust boundaries the design touches: phone ↔ Supla Cloud (more state fields and the new
`/user-icons` call), the fixtures recorded from the engineer's account into the repository, and the live suite. M1's
threats T1–T9 still hold; this feature adds: (S1) hostile or malformed icon images from the cloud, such as a
decompression bomb or an image that targets the decoder, covered by the design's checks (at most 4 images of 256 KiB,
PNG signature, IHDR at most 1024 × 1024, decoding at tile size with `ResizeImage`, memory only, never written to
disk); (S2) malformed or oversized state replies (odd `phases`, wrong types, junk in `extendedState`), covered by
per-kind parsing that turns a wrong type into `ServerError` and M1's poll backoff, while `batteryLevel` is read
tolerantly; (S3) personal data reaching the repository through the extended fixtures, covered by the allow-lists, the
fixed patterns for `unit` and `currency`, cleared `userIconId`, never recording real icons, review of the diff and
gitleaks; (S4) rate limiting from icon requests, bounded to two rounds per session on top of M1's 360 polling requests
an hour; (S5) a misleading safety reading, because the cloud reports an unknown binary value as `hi: false`, so a
flood or no-liquid sensor whose value is unknown reads "OK" while its device is online; (S6) the live suite, whose new
tests are read-only GETs, with only M1's `STOP` to the safe roller shutter; (S7) supply chain, unchanged, as no
dependency is added; (S8) the icon cache, held in memory only and dropped on sign-out. The engineer added no threats.
Change the plan carries beyond the approved design (S3): the sanitiser keeps the keys and structure of electricity
meter and impulse counter states (phases, `support` bits, which fields are present) but replaces every recorded
number in them (energy, power, voltage, current, counter, calculated value, price, cost) with a fixed synthetic value,
so no consumption data from the engineer's home is committed.

> Superseded by scenes-groups-schedules plan T23 · 2026-12-08: icon requests are now at most two rounds per tab, up to
> six per session; an id shared between tabs may be fetched twice.

Accepted: S5 — the app shows a binary sensor's reported value and is not an alarm system; an unknown value reported
as `hi: false` reads "OK", and only the device's offline state is shown separately.
