# 0023. Web build keeps session-only state on one origin

Date: 2026-12-13
Status: proposed
Feature: web-build

## Context

The web build runs today's app in a browser through the local proxy (ADR-0022). A browser has no Keystore and no
app-private files: `flutter_secure_storage` on the web keeps its key next to the ciphertext and `path_provider` has no
web support (research K9). Any script in the page's origin can read browser storage, and a default Flutter web build
loads its engine and fonts from Google's CDN. The phone keeps the PAT in secure storage (ADR-0021) and history in
files (ADR-0009).

## Decision

- The PAT and the account's cloud URL are kept in the tab's session storage, so they last while the tab is open and
  survive reloads. The install id, which is not secret, is kept in local storage so each e-mail sign-in in the same
  browser still deletes the install's earlier PATs (ADR-0021, E-mail sign-in flow).
- History is kept in memory only, behind the `HistoryStore` port; a new session downloads it again.
- The page loads nothing from another origin: CanvasKit is built in (`--no-web-resources-cdn`) and Roboto is bundled.
  `index.html` sets a Content-Security-Policy that allows only `'self'` (plus what CanvasKit needs:
  `'wasm-unsafe-eval'`, inline styles, `data:` and `blob:` images). No inline script: engine settings, such as a
  same-origin font-fallback path, go in a custom `flutter_bootstrap.js`.
- Live values over SRPC are not used: the web build does not register for SRPC and keeps no SRPC identity.
- The Android build keeps ADR-0009 and ADR-0021 unchanged.

## Consequences

- The user signs in again in each new tab; reloads keep the sign-in. An e-mail sign-in in a second tab deletes the
  first tab's PAT, which then signs out. A browser that restores tabs after a restart keeps session storage on disk
  and restores the tab signed in. An e-mail sign-in sends the password once, only to the sign-in server, and the
  lists poll.
- A PAT whose tab closed without sign-out stays on the account until the next e-mail sign-in in that browser
  deletes it, or until the user revokes it in the Supla web UI.
- A script that runs in the page can still read the token while the session lasts; the CSP limits which scripts run
  and where they can send it (only the proxy, which forwards only to `*.supla.org`).
- Charts in a new session download up to 30 days of logs again.
- The build is a few MB larger, and characters outside Roboto show as empty boxes.
- No third party learns when the app is opened.
