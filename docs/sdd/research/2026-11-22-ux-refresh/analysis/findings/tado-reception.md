# Findings: tado reception (RQ1, RQ2)

Category: `tado-reception` (web). Access date for every URL: 2026-11-22. Evidence only, no design decisions.
Confidence: H = two independent public sources or official page plus a second source; M = one solid source (press or
official help); L = single review, forum snippet or search-result snippet only.
Method note: WebFetch could not open tado community pages (301 to `https://tado.com/help`), TechRadar (body not
returned) or the Play Store (JS shell, no rating text). Items marked "snippet" come from search-result summaries and
were not read in full. No assets were downloaded; everything is paraphrased.

## 1. Press and review sources

| # | Source | Date | What it says about the app | Conf. |
| --- | --- | --- | --- | --- |
| P1 | T3 review of Smart Thermostat X, https://t3.com/home-living/smart-home/tado-smart-thermostat-x-review | 2025-01-09 | Home tab shows one tile per device, colour-coded by state (off, on schedule, heating); tiles can be reordered; tap a tile to control it. Per-thermostat schedules (temperature per time of day), geofencing home/away, boost button, radiator lock, per-device stats, room air quality. Reviewer calls the app a delight and very intuitive. Complaints: paywalled features (Auto-Assist, 3.99/month), no accurate battery-life figure (only a low-battery alert), account re-creation at setup. Review says nothing detailed about visual design of the app. | M |
| P2 | nextpit.de review, https://www.nextpit.de/tado-x-test | 2024-10-06 | App praised as very easy to use despite many features; per-room time-block schedules, separate home/away plans, sharing with guests, humidity and air-quality views. Complaints: many functions (full geofencing, open-window detection, Care & Protect, Energy IQ) need a subscription; X devices cannot be managed together with older tado devices (two accounts); no IFTTT-style automation. | M |
| P3 | Matter Alpha, https://www.matteralpha.com/explainer/how-tado-got-it-wrong-what-smart-home-companies-can-learn | 2025-08-28 | Business, not UX: a planned monthly app fee was called a "marketing test" after forum backlash, then a two-tier model (basic free, Auto-Assist paid) stayed. Users' anger moved from forums to Reddit and Trustpilot. Nothing about UI. | M (for the pricing context only) |
| P4 | T3 news, https://www.t3.com/home-living/smart-home/your-tado-thermostat-can-now-better-detect-open-windows-and-mould-and-its-app-looks-smarter-than-ever | 2026-10-22 | Says the app was updated to look more polished and modern, with a customisable home screen and iOS Live Activities. Only the summary was readable (page truncated). | L |
| P5 | TechRadar review (old model), https://www.techradar.com/reviews/tado-smart-thermostat | undated, old hardware | Body not retrievable by fetch. Search snippet only: control interface judged more complicated than Nest; unfavourable comparison with Nest's dial display. | L (snippet) |
| P6 | heatable.co.uk, https://heatable.co.uk/new-boilers/advice/tado-x-review | 2026 | Hardware-focused review of 2nd-gen X; snippet only, no app UX detail read. | L |
| P7 | if design award listing, https://ifdesign.com/en/winner-ranking/project/tado/130967 | n/a | Design-award text frames the approach as clean, with interaction appearing only when needed (snippet). Tado's own claim to a jury, not independent critique. | L |

## 2. Store and review-site sources

| # | Source | Observation | Conf. |
| --- | --- | --- | --- |
| S1 | App Store (UK), https://apps.apple.com/gb/app/tado/id574418486 | Rating 4.6 of 5 from about 38k ratings; version notes say only "various UI, stability and performance improvements" (current 10.10), no named redesign. Store text lists per-room schedules, Room Link, Matter support, step-by-step install guidance, and a subscription tier. Sampled reviews praise installation, reliable geofencing, temperature graphs; complain about limited scheduling (one schedule, no holiday variants), no group boost, subscription creep. One reviewer says controls sit behind menus and confirmations. | M |
| S2 | Google Play `com.tado`, https://play.google.com/store/apps/details?id=com.tado&hl=en | Fetch returned only the page shell; Android rating and review text not obtained. Gap, queries tried: WebFetch of the listing URL. | none |
| S3 | Trustpilot UK page 7, https://uk.trustpilot.com/review/www.tado.com?page=7 (reviews dated Aug-Nov 2026) | Praise: easy to use, simple and well designed, GPS home/away works, remote on/off. Complaints: one reviewer calls the app confusing, outdated and in need of a redesign; another not intuitive; another clunky registration; history trimmed and energy view now paid; internet loss stops control (cloud dependency). Trustpilot skews to support/billing complaints. Individual reviews, small sample. | L |
| S4 | Trustpilot pages 3-10 (same site, other pages), e.g. https://uk.trustpilot.com/review/www.tado.com?page=4 | Search snippets: scheduling takes long (per device, 7 days, built from blocks); some functions only on the website; praise for detail and navigation after switching from Nest. | L (snippet) |

## 3. Official help pages used as a cross-check (belong to tado-official, cited because they back reception claims)

| # | Source | Observation | Conf. |
| --- | --- | --- | --- |
| H1 | http://support.tado.com/en/articles/4190245-how-can-i-get-started-with-the-tado-app | Home screen order: Quick Actions (one tap, all rooms), room tiles, "Skills" (Geofencing, Air Comfort, Energy IQ), Edit to rearrange or hide tiles; bottom bar with Home, Settings, More. Tile colour encodes the target temperature: greens below 19 C (energy saving), yellow to orange warmer, grey off or frost protection. Large number is the current temperature, small number the target (or the level being worked toward while heating), humidity with a droplet icon, small symbols for manual control. Tap a tile for schedule, climate report, manual temperature and override duration. Page is written for X devices. | M-H (official plus P1 colour-coded tiles) |
| H2 | https://support.tado.com/en/articles/6569610-can-i-use-dark-mode-on-my-tado-app | Dark mode set in Settings > Appearance: System default, Dark, Light. | M |
| H3 | tado press release 2022-09 (found via search): https://tado.com/bg-en/press-releases/tado-black-st (fetch returned 404 on 2026-11-22) and https://www.computerbase.de/2022-11/tado-schwarzes-smartes-thermostat-und-darkmode-verfuegbar/ | Dark mode rolled out autumn 2022 following system setting; in-app toggle came later (community post: app v7.8, Android beta). Snippet only. | L-M |

## 4. Forum and community sources (all lower confidence; snippets, pages not fetchable)

| # | Source | Observation |
| --- | --- | --- |
| F1 | https://community.tado.com/en-gb/discussion/comment/28001/ ("New Room Screen feedback") | One user: new room screen makes changing the target easier and saves a tap, but the top area is cluttered, the current-inside temperature is hard to read, and the large slider sits too far from the value it sets. Another asks why the slider is huge while the text is tiny. Later the current temperature was enlarged (snippet). |
| F2 | https://community.tado.com/en-gb/discussion/comment/25746/ and /27873/ ("Improvements to the manual control") | tado polled users on two directions: (1) a reworked room screen, (2) direct control from the home screen. tado chose (1); people who wanted (2) were disappointed. |
| F3 | https://community.tado.com/en-gb/discussion/comment/28939 and /27995 | After the UI update the manual slider moved to 0.5 degree steps; users asked for 0.1 back because 20.4 versus 20.5 is hard to hit on a slider. Commenters note each redesign disrupts people who only want to change a temperature. |
| F4 | https://community.tado.com/en-gb/discussion/comment/47156/ and /48624/ (dark mode) | Early dark mode followed the phone only; users wanted an in-app toggle. One says the dark theme made room status hard to read at a glance (poor contrast between tile colours). |
| F5 | https://community.tado.com/es/discussion/1728/what-do-the-tile-colours-on-the-app-actually-mean | Users asked what the tile colours mean; one suggested colour should show active heating rather than target temperature. |
| F6 | https://community.tado.com/en-gb/discussion/10171/home-screen-flag-highlight-rooms-currently-on-manual-override and /25069/released-symbol-showing-schedule-or-manual | Users wanted a visible marker for manual override on the home tile; tado later released a symbol showing schedule versus manual. |
| F7 | https://community.tado.com/en-gb/discussion/comment/89413 ("Use a button instead of a slider") | A user asks for buttons instead of a slider (snippet only; suggests step-based control is wanted by some). |
| F8 | https://community.tado.com/en-gb/discussion/13362/ios-beta-6-40-are-horrible and https://community.homey.app/t/new-tado-app-v1-05/57030 | Redesigns have repeatedly drawn complaints (loss of functions, changed controls). Homey thread is about a third-party integration app, not tado's own. |

## 5. Praise and complaints about the app UX (summary, with source ids)

Praise (recurring):
- Simple, intuitive basic control; tiles on one home screen; colour-coded state (P1, P2, S3, H1).
- Per-room schedules built from time blocks; home/away by location works reliably (P1, P2, S1, S3).
- Per-room temperature graphs and humidity shown on the tile (S1, H1; community asked for humidity on tiles, search snippet).
- Customisable and reorderable home screen (P1, H1, P4).

Complaints (recurring):
- Subscription gating of features (P1, P2, P3, S1, S3): the most frequent complaint across all sources, but not a UX-pattern issue.
- Redesign churn and controls moved or coarsened: 0.5 degree slider, extra taps, confirmations (F1-F3, F8, S1, S3).
- Slider readability and fine control: large slider far from its readout, hard to pick a precise value (F1, F3).
- Tile colour meaning not self-evident; dark theme contrast weak for status (F4, F5).
- Schedules slow to edit and limited in variants (S1, S4).
- Battery shown only as a low alert, not a level (P1).
- History/energy views reduced or paid (S3).
- Cloud dependency: no control when the internet is down (S3, single review).

## 6. Visual language as described by third parties

- Colour use in the app: temperature-keyed tile colours (green, yellow to orange, grey) (H1); warm orange is the brand's recognisable colour, per the unofficial guide below (L).
- Large current temperature with smaller target on the tile (H1).
- Clean, minimal, "interaction only when needed" framing (P7, tado's own claim).
- Dark mode exists with system/dark/light setting (H2).
- No independent source describes typography, spacing, motion or icon style of the Android app. Gap; queries tried: "tado app review UX interface room temperature dial usability", "tado app UX case study critique design thermostat app", "tado community new app interface feedback ... dark mode". No design write-up or case study of the tado app itself was found; the only case study hit (IDEO, https://www.ideo.com/case-study/kickstarting-europes-biggest-smart-energy-company) is about early product/market fit, not UI.
- Unofficial brand interpretation: https://madegooddesigns.com/tado-brand-guidelines/ states it is not affiliated with tado, avoids tado's orange as trade dress, treats the logo and the degree-sign device as protected, and uses invented colours; not an authority on tado's palette (L).

## 7. RQ2: generic pattern versus tado-distinctive (classification with evidence)

Rule: "generic" = also seen in other thermostat/smart-home products or Material guidance in the cited source; "distinctive" = tied to tado's brand or product concept in a cited source; "unknown" = no source found.

| Element | Class | Evidence | Conf. |
| --- | --- | --- | --- |
| Room tile with large current temperature and smaller target | generic | tado H1; Lyric Round companion app also shows a large current temperature beside a dial (https://www.macrumors.com/review/honeywell-lyric-round-thermostat/, snippet) | M |
| Humidity on the room tile with a droplet icon | generic | H1; widespread in sensor apps. Community asked for it, snippet only | M |
| Per-room tiles on a home screen, reorderable | generic | P1, H1; no source claims it is unique | M |
| Bottom navigation bar (Home, Settings, More) | generic (Material navigation bar pattern) | H1 | M |
| Circular dial as the main control | generic across thermostats (Nest, Lyric), but NOT the tado app's room control: tado uses a large slider on the room screen | dial: https://medium.com/building-for-the-home/designing-a-new-member-of-the-thermostat-family-36c81ebc5cb9 (Nest design write-up, snippet), P5 (tado compared unfavourably to Nest dial); tado slider: F1, F3 | M |
| Large vertical slider for target temperature with step size | tado-specific interaction (slider, 0.5 step), but sliders are a generic control | F1, F3, F7 | L |
| Colour-coded tiles by target temperature (green energy saving, yellow to orange warm, grey off) | distinctive to tado's scheme (the mapping is theirs; "colour by state" itself is generic) | H1, P1, F5 | M |
| Orange brand colour and warm/cool palette | distinctive (trade dress per the unofficial guide) | madegooddesigns page (L); no official brand page found | L |
| tado name, degree-sign logo, wordmark | distinctive, protected | UK IPO decision for word mark "tado" held by tado GmbH, classes 9, 35, 42: https://www.ipo.gov.uk/t-challenge-decision-results/o031726.pdf (snippet) | M (mark exists) |
| Quick Actions row (one tap affects all rooms) | partly distinctive product concept | H1 | L |
| "Skills" section (Geofencing, Air Comfort, Energy IQ) | distinctive naming and feature set | H1 | M |
| Manual-override symbol on tile (hand), schedule symbol | generic idea, tado's own icons | F6, H1 | L |
| Schedule editor as day blocks per room | generic pattern (time blocks), slow per complaints | P2, S4 | L |
| Dark mode following the system with in-app override | generic | H2, F4 | M |
| Illustration set and typography | unknown (no public source describes them) | gap | none |
| Brand guidelines / press kit of tado | not found publicly | queries: "tado brand guidelines trademark logo usage press kit"; only third-party and logo-database pages | none |

IP items named in sources to avoid (from the above): the tado name and degree-sign logo (IPO record), the orange trade dress (per the unofficial guide, not tado's own statement), the specific "Skills" naming, and tado's exact tile colour mapping as a recognisable scheme. Any rights statement beyond the trademark record is not confirmed by an official source; legal advice is outside this research.

## 8. Contradictions and open questions

- Praise for ease of use (P1, P2, S3) versus complaints that controls sit behind menus or the app feels dated (S1, S3). Possible cause: different app versions and hardware generations (older V3+ versus X); not resolved.
- Reviewers call tile colours helpful (P1) while forum users find the meaning unclear and dark-mode contrast poor (F4, F5): colour-only state coding is a recurring accessibility question.
- Press describes a new, more polished look (P4, 2026-10) but store version notes name no redesign (S1); the extent of the latest redesign is unverified.
- Dial versus slider: press compares tado with Nest's dial (P5) while community feedback concerns tado's slider (F1); no source shows a tado dial on the Android room screen. Needs confirmation from tado-official findings.
- Google Play rating and Android-specific reviews not obtained (S2).
- No independent UX critique exists for tado's app (single-source reception only); requirement of two independent sources per pattern is met only for: tile colour coding, per-room schedules, geofencing home/away, subscription complaints, dark mode.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Subscription pricing, paywalled feature list, fee backlash | P1, P2, P3, S1 | Business model, not UI pattern | Scope includes feature gating or monetisation |
| 2 | Hardware design (white radiator head, thermostat noise) | P1, S1 | Hardware, not app UX | Scope covers devices |
| 3 | Third-party integration complaints (API limits, Homey, Home Assistant) | S3, F8 | Integration and API, out of scope (tado API excluded) | Scope covers integrations |
| 4 | Support quality, Trustpilot customer-service complaints | S3, S4 | Not about app UX | Scope covers support |
| 5 | Compatibility between tado generations (two accounts) | P2 | Product line issue | Scope covers account model |
| 6 | Nest, Lyric dial design write-ups and patents | Medium, MacRumors, patents | Other products, used only as generic evidence | Scope covers dial interaction design |

## Actor Relevance

Research plan defines no per-actor sections (actor-agnostic); omitted.
