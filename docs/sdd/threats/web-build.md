# Threats — web-build

Status: approved
Approved-by: Łukasz Sawicki · 2026-12-14
Risk-accepted-by: Łukasz Sawicki · 2026-12-14
Reads: docs/sdd/design/web-build.md, docs/adr/0023-web-build-keeps-session-only-state-on-one-origin.md,
docs/adr/0022-web-build-through-local-same-origin-proxy.md, docs/sdd/psp.md, docs/sdd/threats/cloud-proxy.md,
docs/sdd/threats/email-sign-in.md, docs/sdd/threats/mobile-app-foundation.md

Tier L1 threat discussion, 2026-12-14, between the engineer (Łukasz Sawicki, Tech Lead) and Claude.

The Android build's boundaries are unchanged. The proxy's boundaries and threats are in the cloud-proxy threat
model (P1–P11), whose P5 this model takes over for restored tabs. The web build adds:

- a browser page on the origin `http://127.0.0.1:8080` (or `localhost:8080`) that holds the PAT, takes the e-mail
  and password, and shows the account's channel data;
- the browser's session storage (the PAT and its cloud URL) and local storage (the install id) for that origin;
- the page's own code and fonts, served by the proxy from the build.

> Superseded by management-read-views design §11 · 2026-12-23: local storage also holds the theme choice, which is not
> secret (management-read-views design §5.7).

Threats named:

- (W1) **A script in the page reads the token.** Covered by the CSP in `index.html` (`script-src 'self'
  'wasm-unsafe-eval'`, no inline script, engine settings in a same-origin `flutter_bootstrap.js`), and by Flutter
  drawing on a canvas: text from the cloud, such as captions, is never parsed as HTML.
- (W2) **The token sent to another site.** Covered by `connect-src 'self'` (the page talks only to the proxy), by the
  proxy forwarding only to `*.supla.org` (cloud-proxy P3), and by `ProxyRoutingClient` refusing any other host
  before a request.
- (W3) **Clickjacking:** another site frames the app to trick a click. Covered by the proxy's
  `X-Frame-Options: DENY` (a `<meta>` CSP cannot set `frame-ancestors`).
- (W4) **Third parties learn of each use, or serve the engine's code.** Covered by building CanvasKit in
  (`--no-web-resources-cdn`), bundling Roboto, and pointing fallback-font fetches at the page's own origin; the
  plan takes Roboto from its official source and records its licence.
- Accepted: (W5) **The token reaches the disk** (cloud-proxy P5, restored tabs). A browser that restores tabs keeps
  session storage, with the PAT, in the profile on disk; anyone who can read the browser profile can take the
  token. Without tab restore the token lasts only while the tab is open.
- Accepted: (W6) **Left-over PATs.** A tab closed without signing out leaves its `Ostoja · <install id>` PAT on the
  account until the next e-mail sign-in in the same browser deletes it, or until the user revokes it in the Supla
  web UI. Each origin (`127.0.0.1`, `localhost`) is its own install with its own PAT.
- Accepted: (W7) **Same-user access.** A browser extension, or any program running as the user, can read the page's
  storage or memory; this is the same trust the user gives the browser profile.
- Accepted: (W8) **An unattended tab.** Anyone at the unlocked computer can use the open app until the tab is
  closed, as with an unlocked phone.
- Accepted: (W9) **Password manager.** The browser may offer to save the Supla password typed into the sign-in
  form; that is the user's choice in the browser. The app never stores it and, unlike the phone, sends it only once,
  to the sign-in server through the proxy.

> Superseded by management-token design §11 · 2026-12-23: W9 — sent only once is true for the sign-in. Each management
> unlock sends the password once more, to the account's own cloud through the proxy; it is still never stored.

Not threats, recorded so they are not read as gaps: an e-mail sign-in in a second tab signs the first tab out (an
availability cost of deleting the install's earlier PATs), and the install id in local storage is not secret.

The engineer added no threats. No design change came from this discussion.
