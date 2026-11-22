# tado-official: tado's own public description of its app (RQ1)

Access date for all URLs: 2026-11-22. Public pages only; paraphrased. Evidence only, no design decisions.
Method note: pages were read through WebFetch (summarising fetcher) and WebSearch snippets, so wording is second-hand;
confidence is capped at Medium unless two official pages agree.

## 0. Access problems and gaps

| Source | Result |
| --- | --- |
| https://play.google.com/store/apps/details?id=com.tado&hl=en | Fetch returned only the page title and store navigation (JS-rendered). No description, what's-new or data-safety text obtained. |
| Search for the Play listing | Returned the developer page https://play.google.com/store/apps/developer?id=tado (rating about 3.8 per search snippet) and https://www.appbrain.com/dev/tado/ (1M+ installs, average 3.85, about 66 thousand ratings; label ambiguous). Third-party, Low confidence. |
| Official release notes for the redesign | "No evidence found": queries "tado new app design redesign release notes", site-restricted to tado.com. Only press releases (section 8). A community thread (https://community.tado.com/en-gb/discussion/17601/app-update-notes) is reported to say update notes are generic; not read. |
| Visual language (colours, fonts, typography) | Not described on any official page read. Only tile colour semantics (section 3) and a dark/light appearance setting. |

## 1. Structure and navigation

- F1.1 The Home Screen is the main view, top to bottom: Quick Actions, room tiles, then "Skills" tiles (Geofencing, Energy IQ,
  Air Comfort). An Edit mode reorders or hides tiles and restores hidden ones.
  Source: https://support.tado.com/en/articles/4190245-how-can-i-get-started-with-the-tado-app. Confidence: Medium
  (support page; corroborated for the tile customisation by the press release in section 8).
- F1.2 A bottom panel switches between three areas: Home Screen, Settings, More. Same source. Confidence: Medium.
  Not stated: icon appearance, iOS versus Android differences.
- F1.3 Settings holds rooms (rename, temperature offset, zone controller), devices, Home (people/access for admins, name,
  address), Skills, notifications and appearance. Appearance offers system/dark/light mode and a humidity-display toggle.
  More holds account, help, webshop, referrals, beta programme, analytics, legal, sign-out. Same source. Confidence: Medium.
- F1.4 App page captions mention a home screen with multi-room control, Geofencing, Air Comfort and a Care & Protect status
  indicator; an "Air Comfort dial" shows room balance. https://www.tado.com/en/app-services/app. Confidence: Low-Medium
  (screenshot captions only; page gives no layout detail).

## 2. Room tile

- F2.1 Each room is one coloured tile; extra tiles can exist for heating, hot water or heat pump. A tile shows humidity (percent
  with drop icon), a large current temperature, and a small target number. While the room is heating or cooling the small
  number is the temperature being worked toward, otherwise the user-set value.
  Source: https://support.tado.com/en/articles/4190245-how-can-i-get-started-with-the-tado-app. Confidence: Medium.
- F2.2 Tile colour is a quick temperature read: green = energy-saving setting, yellow to orange = higher setting,
  grey = Off or frost protection. Same source. Confidence: Medium.
- F2.3 Tapping a tile opens room options: schedule, climate report, manual temperature change. tado X adds a hand icon
  (manual control) and a Balance icon (heat pump). Same source.
- F2.4 A room with a detected open window shows an icon on its tile area; opening the room allows cancelling the shut-off.
  Notifications are not sent if the room is off, Home is in Away, or the room is offline.
  https://help.tado.com/en/articles/9516230-how-does-open-window-detection-work. Confidence: Medium.
- F2.5 Humidity display can be toggled in Appearance settings (F1.3), so humidity on the tile is optional.

## 3. Thermostat control and modes

- F3.1 Manual change: tap the room on the Home Screen, drag a vertical temperature slider; releasing sets the target.
  https://support.tado.com/en/articles/3405566-can-i-adjust-the-temperature-manually-on-my-app-how-long-does-this-manual-change-stay-active.
  Confidence: Medium. The page says "slider"; a circular dial is NOT described for the phone app. A dial/touchscreen is
  described for tado X wall/radiator hardware (https://help.tado.com/en/articles/9230283-can-i-adjust-my-heating-manually-on-my-tado-x-devices-how-long-does-a-manual-change-stay-active, via search snippet).
  Contradiction with the plan's assumption of a "circular dial" in the app: unresolved by official sources.
- F3.2 Duration of a manual change is chosen with a second, horizontal slider (pencil icon at the bottom of the room screen):
  timer up to 12 hours, until next schedule time block, or until the user resumes the schedule. Timer and "until resume"
  ignore Smart Schedule and Geofencing. Same source. Confidence: Medium (same text in the Smart AC support article via search).
- F3.3 Offline behaviour: if devices go offline during a manual setting they keep the last temperature set
  (support.tado.com/en/articles/3405564-..., search snippet). Confidence: Low-Medium.
- F3.4 Quick Actions (home level, all rooms): switch Home/Away (and "Auto" with the paid tier), turn heating off when an
  open window is detected, turn off all rooms, boost heating to maximum for up to 30 minutes, resume schedule.
  https://support.tado.com/en/articles/4190245-how-can-i-get-started-with-the-tado-app and
  https://support.tado.com/en/articles/4996736-what-are-quick-actions (search snippet). Confidence: Medium (two pages).
  Hot water is not controlled by Quick Actions (https://help.tado.com/en/articles/13176725-what-are-quick-actions-for-tado-x, snippet).
- F3.5 Home/Away: each mode applies its own tab of the Smart Schedule; a separate Away temperature can be set; if off,
  rooms stay above 5 C (frost protection). https://help.tado.com/en/articles/13631011-what-does-home-and-away-mean and
  https://help.tado.com/en/articles/9229568-how-do-i-set-up-a-room-smart-schedule-for-my-tado-x-home (snippets). Confidence: Low-Medium.
- F3.6 Switching to Away from the geofencing tile counts as a manual command and disables the schedule until the user
  switches back; a person-symbol on the Geofencing tile marks Away. A manually controlled room does not follow Away
  temperature. Source: F3.1 page. Confidence: Medium.
- F3.7 Child lock can block changes on the device; it is toggled in the app (F3 manual-control article snippet). Low-Medium.

## 4. Schedules

- F4.1 Per-room Smart Schedule, described as creatable "in two clicks"; stored on the device so it keeps running offline.
  https://www.tado.com/en/app-services/app. Confidence: Medium (also snippet from the same site). Press release describes
  "set and forget": https://www.tado.com/en/press/tado-x-launch-for-europe (dated 15 May 2024 by the fetcher).
- F4.2 Schedule has Home and Away tabs (F3.5). Editing UI details (grid, timeline, blocks): "No evidence found" on pages read.

## 5. History and reports

- F5.1 Per-room Climate Report: open the room, tap an icon at upper right. Shows room temperature, outside temperature and
  weather over the day; a coloured line along the bottom marks which setting was active (for example a schedule level,
  green for Away); grey shading marks heat requested, white (off) to dark (high); touch-and-hold on the curve shows details.
  https://support.tado.com/en/articles/5086312-where-can-i-find-a-history-of-my-heating-or-cooling-activity (search snippet,
  not fetched in full). Confidence: Medium-Low.
- F5.2 Energy IQ lives on the Home Screen: month/year picker, switch estimated cost or consumption (kWh/m3), tap any point
  (forecast included), drill-downs by month, heating versus hot water, rooms. https://support.tado.com/en/articles/6185879-what-does-energy-iq-show-me
  (snippet). Confidence: Medium-Low. Energy IQ is a paid feature (F7.1).
- F5.3 History depth gating: with the paid tier 13 months of history, otherwise one day (support article 5086312, snippet).
  Confidence: Medium-Low.

## 6. Notifications

- F6.1 Open Window Detection: push notification when a likely open window is found (if enabled). Free tier notifies only;
  the paid tier turns heating off automatically. Per-room setting under Settings, default pause 15 minutes, per-room state
  shown as off / learning / optimised. https://help.tado.com/en/articles/9516230-how-does-open-window-detection-work.
  Confidence: Medium (help page plus press release in section 8).
- F6.2 Free Geofencing sends a notification when everyone leaves; automation of the response is paid
  (tado.com app page / search snippet). Confidence: Medium.
- F6.3 Push notifications reach only the signed-in Home unless on the paid tier (F6.1 source). Notification categories list
  beyond these: "No evidence found".

## 7. Commercial gating (affects which UX is core)

- F7.1 Free with device: control, per-room schedules, Smart Schedule, Room Link, Geofencing and Open Window as
  notifications. Paid "AI Assist" (Auto-Assist on older systems; EUR 3.99/month or 29.99/year per the app page) adds automated
  geofencing, preheat, adaptive heating, holiday mode, Energy IQ and reports, multi-home, advanced window detection.
  https://www.tado.com/en/app-services/app. Confidence: Medium (prices change).

## 8. Redesign / release information

- F8.1 Press release dated 22 October (year not stated by page; the fetcher guessed 2026): customisable home screen
  (reorder and hide tiles, restore later), already live; AI Open Window Detection with learning/optimised status; a room
  "Mold index" rated Low / Elevated / High; Boost shown in Apple Live Activities / Dynamic Island with a shortcut back to
  schedule. https://www.tado.com/en/press/tado-makes-smart-heating-more-personal-with-new-app-features. Confidence: Medium.
  The date and year should be re-checked on the page before citing in the design.
- F8.2 Standalone Smart Charging app folded into the main app (old app stops 1 July 2026):
  https://support.tado.com/en/articles/14497952-tado-smart-charging-is-moving-into-the-main-tado-app (search snippet). Low relevance.
- F8.3 The app is described as a single app across device generations (V3+ and X) with generation-specific labels; support
  articles differ in wording by generation. Medium.

## 9. Visual language

- F9.1 Official pages read describe no typography, palette, illustration or iconography. The only official visual
  statements: tile colour coding (F2.2), dark/light/system appearance setting (F1.3), "Air Comfort dial" caption (F1.4).
  Confidence for "not described": Medium (limited pages read; Play listing and screenshots inaccessible).

## 10. Not stated by official pages read

Dial in the phone app, animation, haptics, typography, icon set, empty/error/offline states beyond F2.4/F3.3, accessibility,
tablet layout, exact bottom-bar icons, notification category list, schedule editor layout.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Savings claims (up to 55 percent, EUR 485 a year) | tado.com app page | Vendor marketing, not UX | Business case is in scope |
| 2 | Heat Pump Optimizer, hydronic balancing, EV charging, Matter support | tado.com app page, X launch release | Hardware/ecosystem, no Supla counterpart in scope | Scope covers integrations |
| 3 | Subscription prices | tado.com app page | Commercial, volatile | Monetisation comparison is in scope |
| 4 | AC-specific manual control article | support.tado.com 9527353 | Cooling devices outside heating scope | M3 cooling modes are in scope |

## Actor Relevance

Not applicable: the research plan defines no per-actor sections (household user only).
