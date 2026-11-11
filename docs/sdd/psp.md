# Project Security Plan — Ostoja

**WZD-PSP-[NNN]** | Version [0.3] | Template: SSDLC handbook Appendix C, v1.0

**How to use this template:**

- filled in by the Tech Lead at project kickoff
- reviewed by the Security Lead
- updated at every release milestone
- Target effort: under 2 hours for a typical L2 project
- Text in *[brackets/italics]* is guidance — delete it as you fill
- Every unresolved item stays visible as ☐
- a plan with open ☐ boxes can be signed, but each open box must carry an owner and a date
- This document lives in the project repository and is part of the Client Deliverables Package.

## 1\. Project and client

| | |
| :--- | :--- |
| Product | *[name + one-line description]* |
| Client (manufacturer under CRA) | *[legal entity; if WizzDev is the manufacturer, state so — obligations shift to us]* |
| WizzDev role | *[development partner / manufacturer / component supplier — determines who holds conformity and Art. 14 reporting duties]* |
| Platform / stack | *[SoC/board, OS/distro + version, app languages, update framework, key services]* |
| Tech Lead | |
| Company Security Lead | |
| Support contract | *[reference + end date, or "none — see §7” (Update strategy and support period)]* |

## 2\. Tier and classification

**Tier: L1** —

[

- *L1: PoC/internal, never placed on market*
- *L2 (default): any code shipping in a product on the EU/UK market*
- *L3: MedTech, Important/Critical CRA class, safety-relevant, or large critical fleet.*

]

Justification:

- CRA scope: *[is it a product with digital elements, placed on the market, with a data connection?
  If out of scope, say why and stop at §3 (Data and risk classification).]*
- CRA class: *[default "other" / Important class I / Important class II / Critical — check Annex
  III/IV; drives the conformity route]* → Conformity route: *[Module A / B+C / H — the client's
  choice, record it]*
- Profiles triggered:
  - ☐ IEC 81001-5-1 *[health software / medical context]*
  - ☐ ETSI EN 303 645 *[consumer IoT]*
  - ☐ client-mandated scheme: *[name]*
  - ☐ none
- Escalation triggers to a higher tier: *[what change would move this project up — e.g. product
  enters clinical use, fleet becomes critical infrastructure]*
- **Product security context (62443-4-1 SR-1):**

[
*intended deployment environment and what it provides/assumes*

- *network location (management LAN / internet-exposed)*
- *physical security of the site*
- *expected external protections such as a customer firewall, isolation*

*These assumptions shape the threat model and the applicability of §5 rows (Security requirements).*

]

Reminder: **Art. 14 reporting duties apply from 11 Sep 2026 even to products already in the field**
— §8 (CVD interface and client emergency contact) must be completed regardless of the product's
placement date.

## 3\. Data and risk classification

*[List what the product stores, processes, or transmits. Typical embedded rows: sensor/media
streams, customer network credentials, device credentials/certs, logs, configuration, personal data.
If personal data appears, flag the GDPR touchpoint to the client.]*

| Data | Sensitivity *[public / internal / confidential / secret]* | Protection + notes |
| :--- | :--- | :--- |
| | | |
| | | |

## 4\. Threat model

[

- *L1: 30-minute discussion, notes linked here*
- *L2: STRIDE-lite — one data-flow diagram with trust boundaries, threats per boundary, mitigations
  mapped to §5 (Security requirements)*
- *L3: formal model with scoring and client-signed residual risk. List the trust boundaries first:
  physical ports, radio interfaces, network services, cloud links, update path, factory/provisioning
  line.*

]

- Link to threat model: ☐ *[repo path]* — owner: \_\_\_ due: \_\_\_
- Trust boundaries considered: *[list]*
- Review trigger: *[at design freeze + any major architecture change + **at least annually for
  released/supported products even without design change** (62443-4-1 SR-2)]*

## 5\. Security requirements — CRA Annex I Part I (2) applicability checklist

*[Go through every row.*

- *"Applicable?" is Yes unless you can justify N/A in writing — an empty justification is not N/A.*
- *"Mechanism" names the concrete implementation, not an intention.*
- *Status:*
  - *✅ in place with evidence*
  - *☐ open (owner + date)*
  - *W \= waiver in §10 (Residual risks and waivers).*

*This table, with evidence links, is the core of what the client's conformity assessment needs from us.*]

| Req. | Applicable? | Mechanism | Status / evidence |
| :--- | :--- | :--- | :--- |
| (a) No known exploitable vulnerabilities at release *[CVE scanning, triage + VEX, CI gate]* | | | |
| (b) Secure default configuration *[no default/shared credentials, safe out-of-box settings]* | | | |
| (c) Security updates + secure update mechanism *[signing, delivery, automation or documented justification for manual]* | | | |
| (d) Access control protection *[authn/authz, password storage, rate limiting]* | | | |
| (e) Confidentiality — data at rest and in transit *[TLS, storage encryption, key handling]* | | | |
| (f) Integrity — code, data, configuration *[signed boot, signed updates, verified rootfs]* | | | |
| (g) Data minimisation *[store/transmit only what the function needs; nothing sensitive in logs]* | | | |
| (h) Availability / resilience *[DoS resistance, watchdog, safe fallback]* | | | |
| (i) Minimise impact on other devices/networks | | | |
| (j) Attack-surface minimisation *[firewall, interface binding, disabled debug ports, minimal services]* | | | |
| (k) Security-relevant logging/monitoring *[what is logged, where, retention]* | | | |
| (l) Vulnerability handling + free, timely security updates *[via §8 (CVD interface and client emergency contact) + support SLAs]* | | | |
| (m) Secure decommissioning / data removal *[factory reset scope, documented for users]* | | | |

## 6\. Cyber security provisions for consumer IoT \- EN 303 645 (if applicable)

| Req. (reference to EN 303 645 provision) | Applicable? | Mechanism | Status / evidence |
| :--- | :--- | :--- | :--- |
| **5.0 Reporting implementation** | | | |
| Provision 5.0-1 | | | |
| **5.1 No universal default passwords** | | | |
| Provision 5.1-1 | | | |
| Provision 5.1-2 | | | |
| Provision 5.1-2A | | | |
| Provision 5.1-3 | | | |
| Provision 5.1-4 | | | |
| Provision 5.1-5 | | | |
| **5.2 Implement a means to manage reports of vulnerabilities** | | | |
| Provision 5.2-1 | | | |
| Provision 5.2-2 | | | |
| Provision 5.2-3 | | | |
| **5.3 Keep software updated** | | | |
| Provision 5.3-1 | | | |
| Provision 5.3-2 | | | |
| Provision 5.3-3 | | | |
| Provision 5.3-4A | | | |
| Provision 5.3-4B | | | |
| Provision 5.3-5 | | | |
| Provision 5.3-6A | | | |
| Provision 5.3-6B | | | |
| Provision 5.3-7 | | | |
| Provision 5.3-8 | | | |
| Provision 5.3-9 | | | |
| Provision 5.3-10 | | | |
| Provision 5.3-11 | | | |
| Provision 5.3-12 | | | |
| Provision 5.3-13 | | | |
| Provision 5.3-14 | | | |
| Provision 5.3-15A | | | |
| Provision 5.3-15B | | | |
| Provision 5.3-16 | | | |
| **5.4 Securely store sensitive security parameters** | | | |
| Provision 5.4-1 | | | |
| Provision 5.4-2 | | | |
| Provision 5.4-3 | | | |
| Provision 5.4-4 | | | |
| **5.5 Communicate securely** | | | |
| Provision 5.5-1 | | | |
| Provision 5.5-2 | | | |
| Provision 5.5-3 | | | |
| Provision 5.5-4 | | | |
| Provision 5.5-5 | | | |
| Provision 5.5-6 | | | |
| Provision 5.5-7 | | | |
| Provision 5.5-8 | | | |
| **5.6 Minimize exposed attack surfaces** | | | |
| Provision 5.6-1 | | | |
| Provision 5.6-2 | | | |
| Provision 5.6-3 | | | |
| Provision 5.6-4A | | | |
| Provision 5.6-4B | | | |
| Provision 5.6-5 | | | |
| Provision 5.6-6 | | | |
| Provision 5.6-7 | | | |
| Provision 5.6-8 | | | |
| Provision 5.6-9 | | | |
| **5.7 Ensure software integrity** | | | |
| Provision 5.7-1 | | | |
| Provision 5.7-2 | | | |
| **5.8 Ensure that personal data is secure** | | | |
| Provision 5.8-1 | | | |
| Provision 5.8-2 | | | |
| Provision 5.8-3 | | | |
| **5.9 Make system resilient to outages** | | | |
| Provision 5.9-1 | | | |
| Provision 5.9-2 | | | |
| Provision 5.9-3 | | | |
| **5.10 Examine system telemetry data** | | | |
| Provision 5.10-1 | | | |
| **5.11 Make it easy for users to delete user data** | | | |
| Provision 5.11-1 | | | |
| Provision 5.11-2 | | | |
| Provision 5.11-3 | | | |
| Provision 5.11-4 | | | |
| **5.12 Make installation and maintenance of devices easy** | | | |
| Provision 5.12-1 | | | |
| Provision 5.12-2 | | | |
| Provision 5.12-3 | | | |
| **5.13 Validate input data** | | | |
| Provision 5.13-1A | | | |
| Provision 5.13-1B | | | |

## 7\. Update strategy and support period

- Update mechanism: *[framework, signing, rollback/recovery behavior, delivery channel; if any
  manual step remains, record the risk-assessment justification]*
- Dependent components (OS layers, BSP, third-party) update path and documentation per release: ☐
- **Support period:** \_\_\_ *[agreed with client; must be stated in user information per Annex II
  and drives monitoring duration in §8 (CVD interface and client emergency contact)]*
- After support ends: *[client takes over vulnerability handling / monitoring retainer — record the
  choice; a report won't check whether the contract is active]*

## 8\. CVD interface and client emergency contact

| | |
| :--- | :--- |
| Client's public vulnerability channel | *[URL / SECURITY.md / manual reference — Annex II (2)]* ☐ |
| WizzDev CVD policy | Published: wizzdev.com *[link]* + `/.well-known/security.txt` on WizzDev domains |
| WizzDev channel | [security@wizzdev.pl](mailto:security@wizzdev.pl) — direct reports for this product follow WZD-SDL-P01 (client informed immediately; client owns disclosure) |
| SBOM per release | *[formats + where registered — Dependency-Track project name]* ☐ every fielded release registered |
| SBOM availability to users (Annex II (9)) | *[publication channel]* ☐ |
| **Client emergency contact (24 h path)** | Source of truth: **company Who-is-Who register** (restricted) — mirror this project's row here: Primary: *[name, email, phone, hours]* · Backup/out-of-hours: \_\_\_ · Confirmed by client: ☐ Y/N (interim contact valid until confirmed) · Escalation if unreachable in 2 h: \_\_\_ |
| Regulatory reporting | Who files ENISA/CSIRT reports: *[client, with our technical input]* · Client confirmed aware of 24 h / 72 h / 14 d cadence: ☐ · Contact re-verified quarterly at monitoring review; update the Who-is-Who register and this row together — they must not drift apart |

## 9\. Client deliverables package (handover checklist)

☐ This plan (signed, current)

☐ Threat model

☐ SBOMs per release + user publication channel

☐ Verification evidence (§5 \- Security requirements \- with links: scan reports, test results, pen-test if L3)

☐ User security documentation per Annex II (CRA)

☐ Update & rollback strategy incl. support period

☐ CVD policy/contact + emergency-contact record

☐ Waiver register (§10 \- Residual risks and waivers)

☐ *[L3 only: traceability matrix, key-management/provisioning plan, EOL plan]*

## 10\. Residual risks and waivers

*[Every consciously accepted risk gets a row. A waiver without a closure condition and a review
trigger is not a waiver — it's a hidden defect. Critical/High waivers need Security Lead sign-off;
client-facing acceptances need the client's written acceptance referenced here.]*

| ID | Item | Acceptance basis | Closure condition | Review trigger |
| :--- | :--- | :--- | :--- | :--- |
| W1 | | | | |

## 11\. Change log

| Version | Date | Change | Author |
| :--- | :--- | :--- | :--- |
| 0.2 | | plan at kickoff | |

---

**Sign-off:**

Tech Lead \_\_\_\_\_\_\_\_ date \_\_\_\_

Security Lead \_\_\_\_\_\_\_\_ date \_\_\_\_

**Next review:** *[next release milestone — reviews are event-driven, not calendar-driven]*
