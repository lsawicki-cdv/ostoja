# Rejected information

Research question: see `planning/research-brief.md`. Scope: the official stack on AWS with virtual devices; not
decisions, the AURATON Box switch, or M9 to M11. Grouped and deduplicated from the seven findings files, which keep the
full rows.

## Out of scope (different module or component)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | MQTT broker settings; MQTT and SupLAN settings of supla-device | `network-tls`, `registration-move`, `ostoja-assumptions`, `virtual-devices` | Off by default, not part of the first step | MQTT is wanted |
| 2 | TimescaleDB failover issues | `operation` 1 | Not in the released stack | The design adds TimescaleDB |
| 3 | arm/v7 images; other supla-docker branches; own image builds; nightly images | `stack` 3, 4; `operation` 6 | Not the released deployment, or not an AWS architecture | A home host or an own build is chosen |
| 4 | Re-install path from MySQL 5 | `operation` 5 | No old install exists | An old instance is reused |
| 5 | Broker-only behaviour of supla-cloud; Autodiscover mock | `registration-move` 3, `ostoja-assumptions` 2 | Applies to Supla's own clouds | An own broker is considered |
| 6 | Windows, IPv6-only, multi-AZ, Aurora, NAT gateway, spot | `aws-hosting` 1, 2, 4-6 | Beyond one always-on household server | Higher availability or IPv6-only is wanted |
| 7 | Hardware firmware, narrow bridges, suplalite's server, cloud subdevices | `virtual-devices` | Not simulators | - |
| 8 | Fake cloud names, emulator cleartext rule, test CA, golden texts, Supla CA expiry in 2042 | `ostoja-assumptions` 1, 3, 4, 7-9 | Test or debug only, or not a gap today | The tests move to an own domain |

## Out of scope (solution, not evidence)

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 9 | Pushover fork for push without registration | `registration-move` 1 | Unofficial fork | Push is wanted without registering |
| 10 | Proposed outbound-only registration | `registration-move` 2 | A proposal, not a feature | The server moves behind NAT |
| 11 | Generic fail2ban, Docker and MariaDB backup guides | `network-tls`, `operation` 2 | Not Supla-specific | The design looks for a tool |

## Insufficient evidence

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 12 | Hardware requirement pages by third parties; memory threads of other products | `stack` 1, 2 | Generated or unrelated | An upstream or measured figure appears |
| 13 | "No known CVEs in v26.11"; Cloudflare remark on 2016 | `network-tls` | Forum snippets, not read | The posts can be read |
| 14 | Lightsail snapshot export to EC2 | `aws-hosting` 3 | The page had no content | A readable page confirms it |

## Summary

The seven files list 43 rejected rows or bullets; they are grouped here into 14.
