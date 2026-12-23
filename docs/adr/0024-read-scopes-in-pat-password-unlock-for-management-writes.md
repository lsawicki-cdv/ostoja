# 0024. Read scopes in the stored token, password unlock for management writes

Date: 2026-12-23
Status: proposed, supersedes ADR-0021
Feature: management-token

## Context

Roadmap M7b adds management: devices, client apps, access IDs, the account, and editing scenes, groups and locations.
ADR-0021 stores one never-expiring PAT with ten scopes. They cover schedules and reactions, but none of the rest
(research `docs/sdd/research/2026-12-13-web-and-management/research.md`, K4). A PAT's scopes are fixed when it is
created (K3), so each added scope signs every user out once.

A PAT with every management scope could delete devices or reset them to factory settings if it were stolen, for example
from browser storage, and it would never expire. `POST /api/webapp-auth` returns a token with nearly every scope that
lasts about 20 minutes and has no refresh. `POST /api/3/logout` revokes it.

The engineer chose (2026-12-23) read scopes in the PAT and the password for writes, with an unlock that lasts until the
short-lived token expires.

## Decision

Everything ADR-0021 decided stays, except the token's scopes and the use of the short-lived token:

- **API.** REST, pinned to version 3 (`/api/3/`), for everything except the live values below.
- **Stored token (changed).** A PAT holding exactly fourteen scopes: `channels_r`, `channels_rw`, `channels_ea`,
  `locations_r`, `scenes_r`, `scenes_ea`, `channelgroups_r`, `channelgroups_ea`, `schedules_r`, `schedules_rw`,
  `iodevices_r`, `clientapps_r`, `accessids_r` and `account_r`. All are required and checked through
  `GET /api/3/token-info` at sign-in and at every session start; a token missing one, or refused at start, is not used:
  the app signs out and the sign-in screen names the missing scopes. No further write scope is added to it.
- **Management unlock (new).** A request that needs a scope outside the fourteen, or the web app's own role, uses the
  short-lived token. The app first checks that the PAT still works. The user types their e-mail and
  password; the app sends them once to `POST /api/webapp-auth` on
  the signed-in account's own cloud, whose host the prompt names, and accepts the token only when that cloud and the
  user id in `token-info` match the signed-in account. The token is held in memory until it expires, the user locks,
  or the session ends; the app then asks the cloud to revoke it, best effort. If the app is killed or the browser tab
  closes, the token is gone from memory but stays valid until it expires. It is never stored or logged.
  A request the fourteen scopes allow uses the PAT.
- **Getting the PAT.** After an e-mail and password sign-in the app creates `Ostoja · <install id>` with exactly these
  scopes, or the user pastes one made in the web UI.
- **Session.** The PAT stays until the user signs out, revokes it, or the start check fails.
- **E-mail sign-in flow.** The e-mail and password go to `POST /api/webapp-auth` on the server shown to the user; the
  app creates the PAT, deletes the install's earlier PATs and drops the short-lived token, which does not become an
  unlock. Then it sends the password once more, to register the install over SRPC (variant D), to the account's cloud
  host on port 2016, only when that host passes the host rule: `*.supla.org` for the default sign-in server, exactly
  the typed host for another server. The screen names both destinations. The password and the short-lived token are
  never stored or logged.
- **Live values.** SRPC brings channel values only, for the kinds and fields live-updates design §5.4 covers; other
  fields and kinds stay on REST.
- **What the phone keeps.** The PAT; and, for registered installs, the SRPC host, the e-mail, a GUID and an AuthKey
  (16 bytes each from a CSPRNG) in secure storage. Later SRPC sessions log in with e-mail and AuthKey, only to the
  stored host. Installs signed in with a pasted PAT do not use SRPC.
- **Trust.** TLS to the account's cloud host, port 2016, verified against Supla's CA `SUPLA.ORG CA` only, shipped as an
  app asset, with the system roots not loaded, and the host name checked; never unverified.
- **Lifecycle and fallback.** Foreground only; reconnect with a back-off from 2 s to 60 s; a refused login or a
  protocol error stops SRPC until the next app start. REST polling every 60 s while SRPC is connected and every listed
  channel is covered, otherwise every 10 s.
- **Sign-out.** Forgets the PAT, the SRPC identity and any management unlock; the PAT and the client app stay in the
  account.

ADR-0023 still changes storage and live values for the web build.

## Consequences

- Every user signs in once more, or makes a new token. An e-mail sign-in on a phone also registers a new SRPC client
  app, so Supla sends one e-mail.
- Management views open without a prompt. Every change that needs a new scope, renaming a scene included, asks for the
  password when no unlock is active.
- A stolen PAT gains no new write scope. It can read more: devices, client apps, the account's details, and access IDs
  with their passwords, which the cloud returns in plain text. What ADR-0021's token could already write, it
  still can. That includes access IDs: the cloud's `PUT /accessids/{id}` checks no scope, so any token of
  the account can change one (research K7).
- During an unlock the app's memory holds a token that can change or delete almost anything in the account. Anyone
  holding the unlocked phone can use it until it expires.
- Users type their Supla password into the app more often, and three wrong passwords lock sign-in for 20 minutes.
- A user who signed in with a pasted PAT also needs the account's password for management changes.
- ADR-0021's other consequences hold: a self-hosted server with its own CA has no SRPC, and a change of Supla's CA needs
  an app update.
