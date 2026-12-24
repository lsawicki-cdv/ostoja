# Spike — self-hosted-supla-local-trial

Date: 2026-12-24
Reads: docs/sdd/research/2026-12-24-self-hosted-supla/research.md (K4, K6, K7, K8; gaps G1, G2, G4, G5)

## Question

Before any AWS cost: how much memory and disk does the official Supla stack use, which database version installs
cleanly, does Supla's Linux device program (sd4linux) work as a virtual device against it, does a backup restore, and
do Ostoja's calls and live updates work against a private server?

## Tried

On the development computer (x86_64), all files in the scratchpad. Several copies of `supla-docker` v26.11 (cloud
26.11.02, server 26.11.01), each with its own project name, no published ports, memory limits and an internal Docker
network without internet access. So nothing reached Supla, and nothing was registered. The account was made up. Another
Supla installation on the same computer was left alone.

sd4linux was built from supla-device `d0b49d0` and given nine channels. The REST calls were made by a script that
skipped the certificate check. Ostoja's own `SuplaSrpcClient` was run from a throwaway Dart script.

## Answer

**The stack works as a private server for Ostoja with virtual devices, with four things to handle: the database
version, the backup, the certificate on 2016 and the start order.**

| Question | Result |
| --- | --- |
| Fresh install, `mariadb:12.3.3` (the default) | Fails: SQL syntax error at `= @path`, the cloud restarts in a loop |
| Fresh install, `mariadb:12.2.2` | Works, ready in about 15 s |
| Fresh install, `mariadb:11.8` (11.8.10, long-term support) | Works. `DATABASE_VERSION` needs the patch number (`mariadb-11.8.10`) |
| Memory | About 350 MiB in use; the peaks add up to about 520 MiB (cloud 316, database 166, server 38), with 4 parallel clients, 3878 requests in 25 s, median 26 ms |
| Disk | Images 1.9 GB unpacked; a new database 168 MB |
| sd4linux, certificate check on | Refused: "self-signed certificate" |
| sd4linux, certificate check off | Registered at once with nine channels |
| Channels | Thermometer, temperature and humidity, door sensor, light, roller shutter, thermostat, dimmer, electricity meter, water meter: all reported state |
| Actions | Light, thermostat target, dimmer and shutter (shut, 40 %, open) carried out. The shutter moves only after its opening and closing times are set |
| Value change at the device | Seen over REST at the first check, 0.5 s later |
| History | First rows after 10 minutes for both thermometers and both meters, stored in MariaDB |
| Sign-in and token as Ostoja does them | `webapp-auth`, a token with the fourteen scopes, and every read the app uses except user icons and a schedule by id answered 200. The token names the private server |
| `SuplaSrpcClient`, bundled Supla CA | `LiveProtocolError`, as expected |
| `SuplaSrpcClient`, trusting a trial CA that signed the server's certificate | Registered, connected and got pushed values, without a code change |
| Sign-up switched off | 423, as wanted |
| Wrong password | Third attempt answers 429; the right password is then refused too |

**Backup.** The file from `supla.sh backup` does not restore into an empty database. It stops with "FUNCTION
supla.supla_is_now_active does not exist", because the dump leaves out stored routines. The cloud then starts, but
with 38 of 60 routines. Two ways restored everything (60 tables, 60 routines, the account, nine channels):

1. a dump with `mariadb-dump --routines --single-transaction` into an empty database;
2. the `supla.sh` file into a database that the cloud had already set up, followed by a restart of the cloud.

After the first way, on a new copy with another database password, the virtual device reconnected with its saved
identity, the old token worked and an action was carried out.

**Start order.** `supla-server` gives up for good ("FATAL, too many start retries too quickly") when the database is
not ready in time, while its container still shows "Up". This was seen while the cloud was failing. In the normal
starts a later retry succeeded.

**Contact with Supla.** An unregistered server asks `autodiscover.supla.org` for push tokens every minute. Here the
network blocked it.

## Recommendation

- 2 GB of memory is enough for one household by these numbers, so the smallest AWS sizes of the research (about $13.50
  to $26 a month) fit.
- Pin `mariadb:11.8` with its full version, and pin both Supla images.
- Write an own backup job (`--routines --single-transaction`, plus `.env` and `ssl/`) instead of `supla.sh backup`.
- Watch the server process, not only the container's state.
- For live updates, let the app trust one more authority for the private server; the client itself needs no change.
  This changes the trust decision of ADR-0021, so it needs an ADR.
- Carry these into the M8 work breakdown.

## Open questions

- arm64 was not run, only x86_64.
- An upgrade and a rollback between two Supla releases were not tried.
- The Ostoja app itself was not run against the server; that needs a publicly trusted certificate.
- 960 and 970, covers with tilt, valve, gates and the two-setpoint thermostat (422) were not simulated.
- Memory was measured for about 10 minutes with one device, not over days.
- How to get a certificate from Supla's private-cloud authority is still unknown.
