# Findings: network and TLS (category `network-tls`)

Date: 2026-12-24. Read only: nothing was installed, run or probed.

## Sources and short names

| Name | What | Version read |
| --- | --- | --- |
| `core/` | `/home/lsawicki/Projects/CDV/supla/supla-core/` | 8cd3bbff3 (2026-06-20); released images build a newer tag, see N2 |
| `cloud/` | `/home/lsawicki/Projects/CDV/supla/supla-cloud/` | 099f50f73 (2026-10-20) |
| `android/`, `ios/` | local checkouts of the official apps | a206dd38, 05bd9617 (2026-11-02) |
| `docker/` | https://github.com/SUPLA/supla-docker, branch `master` | a652fe4, tag v26.11 |
| `images/` | same repository, branch `src` (image build files) | e046672 (2026-11-23) |
| `device/` | https://github.com/SUPLA/supla-device, branch `main` | d0b49d0 (2026-12-22) |

All web sources were read on 2026-12-24.

## 1. Ports

**N1. What the released compose files publish.** Confidence: high (files), medium (effective exposure, not probed).

| Port | Service | Published by default | Purpose | Public? (inference from the code) |
| --- | --- | --- | --- | --- |
| 443 | cloud (Apache) | yes, standalone (`docker/docker-compose.standalone.yml:3-5`) | web UI, REST, OAuth | needed |
| 80 | cloud (Apache) | yes, standalone | same application over HTTP (`images/cloud/apache-conf/000-default.conf:1-4`) | only for ACME HTTP-01 or a redirect |
| 2016 | server | yes (`docker/docker-compose.yml:52-54`) | devices and client apps, TLS | needed |
| 2015 | server | yes (same lines) | the same protocol without TLS | not needed by TLS clients |
| 3306 | database | no `ports:` entry (`docker/docker-compose.yml:22-40`) | MariaDB | must stay private |
| (Unix socket) | cloud and server | shared volume only (`docker/docker-compose.yml:14,51`) | control channel | never a network port |

- In proxy mode the cloud publishes nothing and serves HTTP to a proxy network (`docker/docker-compose.proxy.yml`); 2015 and 2016 are still published by the server. High.
- The control socket has no password in the path read; access is by file mode 0770 (`core/supla-common/ipcsocket.c:87`) and group `www-data` (`images/server/supla.cfg:1-2`). Anyone who controls the cloud container controls the server. Medium.
- **2015 can be turned off** in the server: `[NET] tcp_enabled` (`core/supla-server/src/svrcfg.c:58-62`, default 1). The image's config does not set it and the entrypoint offers no variable for it (`images/server/supla.cfg`, `images/server/server-entrypoint.sh`). So closing 2015 means not publishing it in compose or not allowing it in the cloud firewall. High. 8-bit AVR devices have no TLS and need 2015 (https://supla.org/en/faq). Official Android and iOS clients use TLS by default (`core/supla-client/src/supla-client.c:1211-1213`).
- Docker-published ports bypass `ufw` host rules (https://docs.docker.com/engine/network/packet-filtering-firewalls/). A host firewall alone is therefore not the control; a network-level filter outside the host, or not publishing the port, is. High.

## 2. Certificates

**N2. How `supla-docker` makes them.** Confidence: high for the build files; medium that the published images equal branch `src` (no image was pulled).

- Two separate certificates. HTTPS: `ssl/cloud/server.crt` and `server.key` (`images/cloud/cloud-entrypoint.sh:5-7`; `images/cloud/apache-conf/default-ssl.conf:5-8`). Port 2016: `ssl/server/cert.crt` and `private.key` (`images/server/server-entrypoint.sh:66-68`; `images/server/supla.cfg:4-6`; mounts in `docker/docker-compose.yml:11,50`).
- Both are generated only if the file is missing: self-signed, RSA 2048, 365 days, `CN=SUPLA`, no subject alternative name. No renewal step exists in the images; an existing file is never replaced. The server only logs days remaining or expiry (`core/supla-common/supla-socket.c:150-161`).
- A custom HTTPS certificate is put in `ssl/cloud`, certificate and chain in one file (`docker/README.md`, FAQ). The README says nothing about the port-2016 certificate.
- Proxy mode (Nginx Proxy Manager with Let's Encrypt, `docker/README.md`) covers 443 only; 2016 still uses the server's own file.
- The images built at this commit are server v26.11.01 and cloud 26.11.02 (`images/server/Dockerfile:24`, `images/cloud/Dockerfile:53`).
- The server accepts TLS 1.0 to 1.3 with OpenSSL security level 0 (`core/supla-common/supla-socket.c:279-281`). This is a known weakness by configuration (old protocols and weak parameters are allowed), likely for old devices (inference). High.

**N3. Which authorities exist.** Supla has two roots, both self-signed, valid 2022-08-05 to 2042-07-31 (`device/src/supla/device/supla_ca_cert.cpp`, read with `openssl x509`):

| Root (CN) | SHA-256 fingerprint begins | Used for |
| --- | --- | --- |
| `SUPLA.ORG CA` | 31:5D:CD:05 | the hosted service; identical to the file in Ostoja and in the Android app |
| `SUPLA.ORG CA (Private Cloud)` | FD:6A:E5:DD | private servers signed by Supla (`device/src/supla/device/supla_ca_cert.h`) |

The FAQ offers both for download from supla.org (https://supla.org/en/faq). High.

**N4. Who checks what.**

| Client | 2016 | 443 | Confidence |
| --- | --- | --- | --- |
| `supla-device` on ESP, default level 0 | verifies; a server name not ending `.supla.org` selects the Private Cloud root (`device/src/supla/protocol/supla_srpc.cpp:1090-1101`; `register_device.cpp:364-378`) | n/a | high |
| `supla-device` on ESP, level 1 | verifies against a CA the user uploads ("Custom CA") | n/a | high |
| `supla-device` on ESP, level 2 | no check (`supla_srpc.cpp:1151-1153`), marked insecure in its web form | n/a | high |
| `supla-device` on Linux (sd4linux) | level 0 verifies the chain and host name (`device/extras/porting/linux/linux_client.cpp:111-116,265`); level 1 is refused; level 2 skips (`linux_yaml_config.cpp:305-320`; `extras/examples/linux/README.md:397-409`) | n/a | high |
| Old 8-bit AVR devices | no TLS (FAQ) | n/a | medium |
| `supla-core` C client (official apps, console client) | no certificate or host-name check: no `SSL_CTX_set_verify` anywhere in `core/supla-common`, `supla-client`, `supla-console-client`, `supla-dev`; `SSL_connect` result only (`core/supla-common/supla-socket.c:680-720`) | n/a | medium (inferred from the OpenSSL default; the apps' compiled libraries were not inspected; agrees with K16 of research 2026-11-11) |
| Android app REST | n/a | `.supla.org`: system trust. Other hosts: a one-certificate chain is accepted unchecked, a longer chain goes to system trust, and the host name check is off (`android/app/src/main/java/org/supla/android/core/networking/suplacloud/SuplaCloudConfigHolder.kt:63-92`, `OkHttpClientProvider.kt:51-55`) | high |
| iOS app REST | n/a | `.supla.org`: system trust. Other hosts: any certificate is accepted (`ios/SUPLA/Core/Infrastructure/SessionResponseProvider.swift:39-51`) | high |
| Ostoja REST (Android) | n/a | system trust (public CA needed; a self-signed one is refused) | medium (from ADR text and CLAUDE.md; detail belongs to `ostoja-assumptions`) |
| Ostoja SRPC | trusts only `SUPLA.ORG CA`, not the Private Cloud root (`docs/adr/0021-live-channel-values-over-srpc.md`, carried into ADR-0024) | n/a | high |

The `EspCustomRootCaProvider.kt` CA in the Android app is used for talking to devices during setup, not for the cloud.

**Consequences (inference from N2 to N4).**
- With the generated self-signed certificate on 2016, a default-setting device refuses the private server. The choices are: (a) a certificate signed by Supla's Private Cloud root, (b) the user's own CA loaded on each device (ESP only, not sd4linux), (c) checking turned off on the device (the link is then encrypted but the server is not authenticated, so it can be impersonated and the device credentials taken).
- For virtual devices on sd4linux only (a) and (c) exist.
- **A public CA (ACME) does not help devices on 2016.** The maintainer states devices trust only Supla's own CA and that a Let's Encrypt or commercial certificate will not be trusted; the certificate model uses no intermediates (https://github.com/SUPLA/supla-core/pull/641, comment dated 2026-11-26, PR closed unmerged). High.
- A public CA is still the right kind of certificate for 443: browsers, Ostoja's REST client and webhooks need it. An intermediate-bearing chain is also the only case in which the Android app checks the chain on a private host.
- The official apps' 2016 session and their REST calls to a private host are weakly authenticated or not at all. A certificate choice on the server cannot fix this; it matters mainly on untrusted networks. Use of Ostoja or the web UI for administration avoids it for 443.

**N5. Getting a Supla-signed certificate.** No official procedure was found. Forum search snippets say a Supla staff member can sign a certificate for a private server on request, and list three options: turn checking off, own CA loaded as Custom CA, or ask Supla (https://forum.supla.org/viewtopic.php?p=209354 and ?p=167927; post dates not seen; the pages answer 403 and were not read). **Low confidence, unverified.** How long such a certificate lasts and what name it carries are unknown.

## 3. Domain name

- The host name goes in `SUPLA_HOST_ADDRESS` (`docker/.env.default:6-7`); it builds the server's OAuth URL (`images/server/server-entrypoint.sh:36-40`). High.
- Public address: an A record to a stable address (inference). ACME: HTTP-01 needs port 80, TLS-ALPN-01 needs 443, DNS-01 needs a DNS API credential and no open port; an IP address can be validated only by HTTP-01 or TLS-ALPN-01 (https://letsencrypt.org/docs/challenge-types/). The images contain no ACME client. High.
- The name must not end `.supla.org` for an own domain, so devices pick the Private Cloud root (N4). A certificate for 2016 must carry the name the devices are configured with, because sd4linux checks it (`linux_client.cpp:265`). The generated `CN=SUPLA` does not match any real name. High for the check, inferred for the outcome.
- Changing the name later means reconfiguring every device and reissuing both certificates (inference).

## 4. Protections

| Protection | Setting or rule | Default | What it does and does not do | Confidence |
| --- | --- | --- | --- | --- |
| Account sign-up | `SUPLA_ACCOUNTS_REGISTRATION_ENABLED` (`cloud/config/packages/supla.yaml:22,47`; `src/Controller/Api/UserController.php:383`) | **true** | When false, `/api/register` answers 423. Turn off after creating the account with `supla.sh console supla:user:create` | high |
| Device registration window | per account, web/API switch (`UserController.php:246`; enforced `core/supla-server/src/device/call_handler/abstract_register_device.cpp:194`) | **open 1 week** after account confirmation, then 24 h per manual opening (`supla.yaml:58-65`; `src/Model/UserManager.php:223-224`) | Stops new devices. No global "never" setting found | high |
| Client registration window | same (`core/.../abstract_register_client.cpp:197`) | same | A correct account password registers a client even when the window is closed (`abstract_register_client.cpp:193-197`) | high |
| Sign-in lock | `SUPLA_BRUTE_FORCE_AUTH_PREVENTION_ENABLED`; 3 failures, 20 min (`supla.yaml:54-57`) | on | Counted per e-mail **and source IPv4** (`src/Model/Audit/FailedAuthAttemptsUserBlocker.php:52-64`), so attempts from many addresses are not summed. Covers cloud sign-in paths only | high |
| API rate limit | `SUPLA_API_RATE_LIMIT_ENABLED`, `_BLOCKING`, `_GLOBAL_LIMIT` 320/60, `_USER_DEFAULT_LIMIT` 1000/3600 (`supla.yaml:25-28`) | enabled but **not blocking** (log only) | With blocking on, answers 429. Web app, public apps and access-ID tokens are exempt (`src/EventListener/ApiRateLimit/ApiRateLimitListener.php:104-118`) | high |
| reCAPTCHA | `GOOGLE_RECAPTCHA_SITE_KEY`/`_SECRET` | empty, off | Sign-up, password reset, OAuth pages (`UserController.php:173,390`; `AuthorizeOAuthController.php:81,216`). Needs Google keys | high |
| Concurrent registrations | `[LIMITS] concurrent_registrations` (`core/.../svrcfg.c:162`) | 50 | Drops new non-local connections at the limit; after 10 min over it rejects all, local ones too (`core/.../conn/connection.cpp:94-160`). A resource guard, not a per-source limit; no container variable | high |
| Failed registration delay | 2 s hold per connection (`core/.../abstract_register_object.cpp:37`) | on | Slows one connection only | high |
| HTTPS requirement | `requires_channel: '%supla.protocol%'` (`cloud/config/packages/security.yaml:60-70`) | https | Redirects HTTP to HTTPS inside the application; a first request over HTTP has already left the client in clear | medium |

**Known weaknesses, for defence.**
- W1. Password checks made over the native protocol (2015/2016) compare the bcrypt hash directly, with no lock, no rate limit and no audit entry seen (`core/.../db/database.cpp:685-745`; callers `client/client.cpp:204-231`, `abstract_register_client.cpp:193,263`, `superuser_authorization_request.cpp:50`). The cloud's lock and limits do not apply there. Defence: a long random account password; restrict source addresses on 2015/2016 where the devices and phones allow it; watch server logs. High for the code in core 8cd3bbff3; the newer tag was not re-read.
- W2. A device or client whose GUID is not yet known is accepted on the account e-mail alone, within the registration window and limits (`abstract_register_object.cpp:42-75`; K16 of research 2026-11-11). Defence: close both windows after enrolment; do not treat the account e-mail as secret-proof. High.
- W3. 2015 carries the same protocol in clear, including credentials. Defence: do not expose it. High.
- W4. Sign-in errors reveal account state: `hide_user_not_found: false` (`security.yaml:39`); sign-up checks whether a user exists (`UserController.php:397-399`). Medium.
- W5. Behind a reverse proxy, no `trusted_proxies` setting was found in `cloud/config` or `public/`, so the lock would see the proxy's address: all sources then share one counter, and an outsider's failures could lock the owner out. Inferred, unverified; check in a spike. Low to medium.
- W6. The server is written in C/C++ and faces the internet on 2015/2016; security fixes go only to the newest release (`cloud/SECURITY.md`). Defence: keep images current. High.

**Secrets and defaults.**
- `.env.default` holds placeholder database password and application secret; `supla.sh` replaces them with random values (32 and 64 characters) on first run (`docker/supla.sh:29-42`). Running compose without `supla.sh`, or with `.env.default` alone, keeps the public placeholders. The server entrypoint also has a fallback password if none is set (`images/server/server-entrypoint.sh:48`). High. Values are not quoted here.
- The same password is used for the database root and application users (`docker/docker-compose.yml:29-33`). High.
- `MAILER_DSN` is `null://null` by default (`.env.default:13`), so confirmation and reset mail is not sent. High.
- The private keys are files in `ssl/`; `supla.sh backup` covers only the database (`supla.sh:97-122`).

**Administration access.**
- Supla's material leaves this to the operator: the administrator of a private instance is responsible for server security, access control, updates, certificates and backups (https://supla.org/en/faq). High.
- `supla.sh console` runs on the host, so host access is full control (`supla.sh:124-127`).
- On AWS, Session Manager gives a shell without any open inbound port, bastion or SSH key (https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager.html). High. Choice and cost are not decided here.

**Firewall rules (option, not a decision).** Inbound from anywhere: 443, 2016; 80 only if HTTP-01 or a redirect is wanted. Not inbound: 2015 (unless a non-TLS device is needed), 3306, SSH. Restricting by source address is weak for mobile clients.

## 5. Reported attacks and advisories

- GitHub lists no published security advisory for supla-cloud, supla-core or supla-docker (`https://github.com/SUPLA/<repo>/security/advisories`). This is not evidence that there are no flaws. High for the listing.
- Reporting is private, by e-mail to the project; only the current `main` branch gets fixes (`cloud/SECURITY.md`).
- No report of an attack on a self-hosted Supla server was found by web search. Low (search only).

## Contradictions

- `docker/README.md` presents the custom-certificate FAQ and Let's Encrypt proxy mode without saying that neither affects what devices accept on 2016 (N4, PR 641).
- The FAQ says connections from official apps and devices are encrypted; encryption is present, but the C client does not authenticate the server (N4) and devices can be set not to.
- ADR-0021 text says a self-hosted server "with its own CA" gets no SRPC. The same holds for a Supla-signed private certificate, since Ostoja bundles only the public-service root (N3).

## Rejected information

- Forum remark that Cloudflare does not proxy port 2016: hosting choice, one old forum snippet.
- Search-summary statement that release v26.11 had no known CVEs: forum snippet, not read.
- supla-device MQTT and SupLAN TLS settings: not part of this stack's public surface.
- MQTT broker settings: disabled by default (`supla.yaml`), outside the question.
- supla-docker issue 16 (2019, Apache chain file line): no discussion, not relevant.
- Generic fail2ban guides: not Supla-specific.

## Gaps

- How to obtain a Supla-signed (Private Cloud) certificate, its validity, name rules and renewal: unverified.
- Published images were not pulled: actual ports, config and server version behaviour rest on branch `src`.
- `core` was read at 8cd3bbff3; images build v26.11.01. W1, W2 and the TLS settings need a re-check on that tag.
- The apps' 2016 verification is inferred from source; their shipped native libraries were not inspected.
- Whether registering with Autodiscover affects the certificate: not examined (`registration-move`).
- `supla-virtual-device` candidates: none confirmed; see `virtual-devices`.
- Arduino and legacy stock firmware (outside `supla-device`) were not read.
- CVE databases were not queried directly.

## Open questions for the design

1. Which trust option for 2016: ask Supla for a signed certificate, own CA on ESP devices only, or checking off for virtual devices at the start?
2. Should 2015 be closed from the first day?
3. Should Ostoja trust the Private Cloud root, or a user-provided CA, for SRPC?
4. Turn on blocking rate limits, and with what values?
5. Who renews the 443 certificate, and by which ACME challenge?

## Spike candidates

- sd4linux against a private server: self-signed (level 0 fails, level 2 works); name matching.
- Effect of a reverse proxy on the sign-in lock (W5).
- Whether closing 2015 breaks anything with virtual devices.
