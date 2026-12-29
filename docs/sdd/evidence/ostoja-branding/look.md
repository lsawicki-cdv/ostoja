# A look at the running app — ostoja-branding (T8)

2026-12-29, on the branch at `9a02a0b`, with the fake cloud's made-up data only. Pictures were shown to the engineer on a
private page and are not kept here.

## Android (emulator `ostoja_api34`, API 34, 411 x 914 dp)

| Check | Result |
| --- | --- |
| `just ux` | 29 of 29 passed, among them signing in with the taller logo and choosing the dark theme |
| Launcher icon, round and square | Right in both. The square shape was set on the emulator with a temporary overlay, removed afterwards |
| Status bar, upright | White clock and icons on the green app bar, both themes |
| Status bar, on its side (wide layout) | The strip above the rail has the app bar's colour and joins it, both themes |
| Sign-in, channels, thermostat, schedules, Manage, About, both themes | Kit colours and fonts; amber switches; "Schedules" on one line in the bottom bar; the logo in the right version for each theme |
| Sign-in with the keyboard open | The "Sign in" button is behind the keyboard until the user scrolls. Shown to the engineer, who accepted it |

## Web (Chrome, headless, 1280 x 800 and 390 x 844)

| Check | Result |
| --- | --- |
| Sign-in, channels, thermostat, Manage, About, both themes, and the licence page | As on Android; at 1280 the rail and no strip, since there is no status bar |
| Requests to another origin | None |
| Requests under `/font-fallback/` | None on these screens |
| Failed requests, CSP messages | None |
| Fonts loaded | Inter 400 and 500, Space Grotesk 500 and 700, Roboto 400, and Material's icon font, all from the page's origin |
| Favicon | Served and loaded; seen at 64, 32 and 16 px on a comparison page, not in a tab of a browser window |

Port 8080 was taken by another program on the machine, so `just web-fake` built the app but could not serve it. The fake
cloud and the proxy were started by hand with the recipe's own commands, the proxy on port 18080.

## The engineer

- 2026-12-29: compared the redrawn mark and the icons with the brand kit and accepted them (T5).
- 2026-12-29: saw the app in both themes and approved the look, including the sign-in screen.
