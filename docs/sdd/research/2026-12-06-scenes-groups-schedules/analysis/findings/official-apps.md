# Findings: official Supla apps (RQ6)

Category: official-apps (web). Research type: mixed. Accessed 2026-12-06. Behaviour only; no code copied (GPL-2.0).

## Pinned commits

| Repo | Default-branch HEAD SHA | Base URL for citations |
| --- | --- | --- |
| SUPLA/supla-android | `a206dd38a50d4772a1b45bae2a3793ef90b4695e` | https://github.com/SUPLA/supla-android/blob/a206dd38a50d4772a1b45bae2a3793ef90b4695e/app/src/main/java/org/supla/android/ (written `AND/`) |
| SUPLA/supla-ios | `05bd9617c42e41758346bb04f01a729a3f90ea74` | https://github.com/SUPLA/supla-ios/blob/05bd9617c42e41758346bb04f01a729a3f90ea74/SUPLA/ (written `IOS/`) |

Method: raw files fetched at those SHAs and read; whole-repo file lists (git tree at the SHA, not truncated) searched for
scene, group and schedule names. Line numbers are for the raw file at the SHA.

## Summary

- Both apps: three top-level tabs, Channels, Groups, Scenes (own tabs, not mixed). Each tab is a list grouped into
  location sections (collapsible), with search and drag-reorder.
- Scenes: two slide-out buttons per row, Abort and Execute, sent as the actions interrupt and execute on subject type scene.
  A running scene shows a ticking time-left text, computed from an end time the server pushes.
- Groups: same list layout; a coloured bar shows the share of online members and the share "active" (derived from the member
  values by function); buttons depend on the group function; tapping opens the same detail screen kind as a channel.
- Schedules: no cloud schedule list, detail or enable/disable exists in either app. "Schedule" in both apps means a
  thermostat weekly programme (channel config). Scenes and groups cannot be created or edited in-app: an "Add ... in Supla
  Cloud" button opens the cloud web UI.
- Transport: scenes, groups, their states and their actions go over SRPC (the native client socket), not REST. The REST
  service in both apps covers measurement logs, meter and icon calls only.

## 1. Scenes

| Aspect | Android | iOS |
| --- | --- | --- |
| Placement | Own tab: `ListTab.SCENES` shown by `SceneListScreen` (`AND/features/main/MainListScreen.kt:229-235`; nav bar items at `:243-263`) | Own tab: tab list `[.channels, .groups, .scenes]` (`IOS/Features/Main/ViewComponents/MainTabBar.swift:28`, labels `:86-88`) |
| List layout | Location sections (collapsible via `toggleLocation` with flag SCENE), search box, drag reorder within a section (`AND/features/scenelist/SceneListViewModel.kt:130-158`) | Same: location toggle (`IOS/Features/SceneList/SceneListVM.swift:69`), search (`:74`), move (`:62`) |
| Row content | Icon, caption, optional time-left text, online-style dot; no value, no info icon (`AND/ui/views/list/listitem/SceneListItemView.kt:52-71`; `ListItem.SceneItem` fields: caption, location, status, icon, `estimatedTimerEndDate`, `AND/ui/lists/ListItem.kt:102-113`) | Same shape; `SceneToMainListItemUseCase` fills `estimatedTimerEndDate` from the scene (`IOS/UseCase/Scene/SceneToMainListItemUseCase.swift:43`) |
| Controls | Slide-out left button "Abort", right button "Execute" (`AND/ui/views/list/MainListView.kt:238-258`; strings `btn_abort`, `btn_execute` in `res/values/strings.xml:456-457`). Left = action interrupt, right = action execute, subject type scene (`SceneListViewModel.kt:116-127`). Row tap does nothing ("Not used yet", `:~148`). | Same pair: `.interrupt` and `.execute` on `.scene` (`SceneListVM.swift:45-61`); titles from `Strings.Scenes.ActionButtons.abort/execute` (`SceneToMainListItemUseCase.swift:44-45`) |
| Offline | Buttons hidden when the status is not online (`MainListView.kt:252-253`), but a scene status is hard-wired online (`AND/ui/views/list/StatusIndicator.kt:58-62`, `:84`), so they are always present | Not traced |
| Running state | Server pushes a scene-state record: scene id, ms since start, ms left, initiator id and name, EOL flag (`AND/lib/SuplaSceneState.kt:5-12`). Client turns it into started-at and estimated-end dates (`:40-48`); "during execution" = start <= now < end (`:17-27`). Stored on the scene (start, end, initiator id and name) and a list refresh is emitted (`AND/usecases/scene/UpdateSceneStateUseCase.kt`; `SuplaClient.java:1203-1212`) | Same fields stored (`IOS/UseCase/Scene/UpdateSceneStateUseCase.swift:~65-95`: initiator id and name, started-at, estimated-end, each cleared when absent) |
| Countdown | Row shows a text refreshed every second until the end date, then disappears; format from a shared "timer rest time" formatter (`AND/ui/views/list/ListItemScaffold.kt:94-95`, `:157-181`). Text sits top-right of the row. | `itemEstimatedEndDate` passed to the shared row scaffold (`IOS/Core/UI/Lists/ListItemView/SceneListItem.swift:31`) |
| Initiator | Stored but no UI use found in the scene list files read | Same |
| Errors | Failure of the action call only goes to a default error handler (`SceneListViewModel.kt:116-127`); no scene-specific dialog | Failure not surfaced in VM (`SceneListVM.swift:45-61`: result driven, no handler) |
| Empty list | Button "Add scene in Supla Cloud" (`strings.xml:604`) opens the cloud URL: external browser for the default cloud, in-app web view for a private cloud (`SceneListViewModel.kt:107-113`; `SceneListScreen.kt` `handleSceneEvents`: `navigateToWeb` / `navigateToCloudExternal`) | Empty-state button opens the profile's cloud URL via `router.openUrl` (`SceneListVM.swift:83-89`) |
| Rename | Long-press on the title opens a caption dialog; the change goes by SRPC (`SuplaClient.java:286`, `:695-698`) | Not traced |

Icons: the row icon comes from `GetSceneIconUseCase` (`AND/ui/lists/ListItem.kt:243-253`), content not read.

Confidence: high for placement, buttons, action names, countdown (two files per app or Android plus iOS agree); medium for
offline behaviour.

## 2. Channel groups

| Aspect | Android | iOS |
| --- | --- | --- |
| Placement | Own tab `ListTab.GROUPS` (`MainListScreen.kt:229-234`, nav item `:254-258`) | Own tab (`MainTabBar.swift:28`) |
| Layout | Same location sections, search, reorder (`AND/features/grouplist/GroupListViewModel.kt:195-224`) | Same (`IOS/Features/GroupList/GroupListVM.swift:61-91`) |
| Row | Per-function item: icon, caption, value, left and right button texts from the group function (`AND/usecases/group/GroupToListItemMapper.kt`; `AND/usecases/list/GroupToListItemMapper.kt:43-59`); thermostat (Heatpol) groups show min and max measured temperature (`:79-99`) | Same mapping (`IOS/UseCase/Group/GroupToMainListItemUseCase.swift:126-144`) |
| Aggregated state | Status is a bar with two fractions: `onlinePercentage` (share of member channels online, stored on the group) and `activePercentage` (0-100 from the members' total value) (`AND/ui/views/list/StatusIndicator.kt:49-57`, `:78-84`; `AND/usecases/list/GroupToListItemMapper.kt:50-53`). Active share is computed per function by providers: opened/closed, shading, blinds, projector screen, dimmer, RGB, dimmer+RGB, CCT variants, thermostat (`AND/usecases/group/GetGroupActivePercentageUseCase.kt:~33-45`) from a "total value" string the group keeps (`UpdateChannelGroupTotalValueUseCase`, triggered from `SuplaClient.java:1097-1127`, `:1171`) | Same two fractions: `online / 100` and clamped active share (`GroupToMainListItemUseCase.swift:126-138`, `:153-166`) |
| Controls | Left and right slide-out buttons call `GroupActionUseCase` with the button type (`GroupListViewModel.kt:119-133`, `:187-193`); it extends the same base action use case as channels (`AND/usecases/channel/GroupActionUseCase.kt:~30-36`). Group buttons use the same per-function button strings as channel rows. | `channelBaseActionUseCase.invoke(group, buttonType)` (`GroupListVM.swift:136-141`) |
| Detail | Tap opens a detail screen chosen by group function, legacy or standard; no detail for an offline group unless its function allows it (`GroupListViewModel.kt:175-185`) | Same rule (`GroupListVM.swift:147-157`) |
| Action errors | Valve closed manually, flooding alarm, motor problem (opening, closing) and amperage exceeded become a confirm dialog; confirming re-sends the action as a forced action on subject type group (`GroupListViewModel.kt:119-133`, `:158-169`) | Not traced |
| Add, edit | Add in web (button "Add group in Supla Cloud", `strings.xml:603`; `GroupListViewModel.kt:149-155`); rename in-app (`SuplaClient.java:281`, `:676-680`); member list is read-only (relations arrive over SRPC, `SuplaClient.java:1153-1177`) | Add via `openUrl` (`GroupListVM.swift:83-89`) |

Confidence: high for placement, controls and the two-fraction state (Android and iOS agree). Medium for the exact set of
buttons per function (button-string use cases not read).

## 3. Schedules

Evidence of absence:

- Android: file list of the whole repo at the SHA has schedule files only for the thermostat weekly programme
  (`AND/features/details/thermostatdetail/schedule/*`, `AND/features/details/recuperator/schedule/*`,
  `AND/data/source/remote/hvac/SuplaChannelWeeklyScheduleConfig.kt`) and a UI table widget (`AND/ui/views/schedule/*`).
  No schedule list, repository, or enable/disable use case. Main tabs are only channels, groups, scenes
  (`MainListScreen.kt:229-235`).
- iOS: schedule files only under `IOS/Features/Details/ThermostatDetail/ScheduleDetail/*`, `IOS/Core/SwiftUiComponents/Schedule/*`,
  `IOS/Model/SuplaClient/ChannelConfig/SuplaChannelWeeklyScheduleConfig.swift`; tabs are the same three (`MainTabBar.swift:28`).
- Strings: Android `strings.xml` schedule entries are the thermostat programme dialogs (`:483`, `:512`, `:520-522`) and one
  error that a channel with a schedule cannot change function (`:303`) (read-only warning, not a feature).
- REST: `SuplaCloudService` (Android) declares only `measurement-logs` and a few channel and icon calls (e.g. `:55`, `:89`; none for
  scenes, groups, schedules); iOS `Model/CloudApi/` has only channel, measurement, photo, user-icon and autodiscover files.

Conclusion: neither app lists, enables or disables cloud schedules (the Supla Cloud "schedules" feature). Single
implementation-level reading, two repos agreeing; confidence high that the feature is absent at these SHAs, medium that
nothing exists behind a feature flag (not searched for flags).

The thermostat weekly programme IS editable in-app (quarters and programme settings, saved to the device via SRPC channel
config; `SetWeeklyScheduleConfigUseCase`), which matches Ostoja's existing `config.weeklySchedule` work in M1, not the
cloud schedules of M4.

## 4. Read-only, editable, web

| Subject | In-app | Web view or external browser |
| --- | --- | --- |
| Scene | Execute, abort, rename, reorder, hide per location, collapse location | Create and edit: cloud web UI (empty-list button) |
| Group | Actions, detail control, rename, reorder, collapse | Create and edit members: cloud web UI |
| Schedule | Not present | Not linked either |
| Web mechanism (Android) | | Private cloud: in-app web view (`navigateToWeb`); default cloud: external browser (`navigateToCloudExternal`) |

## 5. Transport: SRPC, not REST

- Actions: `ExecuteSimpleActionUseCase` calls the SRPC client's `executeAction` with action id, subject type and remote id
  (`AND/usecases/client/ExecuteSimpleActionUseCase.kt:42`). Subject types are channel 1, group 2, scene 3
  (carried over: `AND/lib/actions/ActionParameters.kt:36-42`, earlier android-findings, not re-read here).
- State: scene and group state arrive as server-pushed SRPC callbacks into `SuplaClient` (`sceneUpdate` `:1181`, `sceneStateUpdate`
  `:1203`, `channelGroupUpdate` `:1105`, `channelGroupRelationUpdate` `:1153`), stored locally, and UI lists observe the store.
- No polling: running-scene countdown is local arithmetic from a pushed end time. This differs from Ostoja's REST polling, so
  Ostoja will not get pushed scene state; the REST-side shape is for the cloud-REST findings, not these sources.
- Prior evidence (`docs/sdd/research/2026-11-11-mobile-app-foundation/analysis/findings/android-findings.md` F15, F16, F17): its
  claims (scene and group lists, execute and interrupt over SRPC, create and edit in web, rename over SRPC) are re-verified here at
  the SHA above. Its line refs (`SceneListViewModel.kt:110-111`, `:117`, `:124`, `:175`) have moved; current ones are in the tables.

## Contradictions and gaps

- None against the prior findings other than moved lines.
- Not read: the shared icon use cases, the per-function button-string use case, the detail screens for groups, and iOS error
  handling; iOS rename of scenes and groups. Open: what the user sees if a scene is disabled or a device is offline (the apps
  do not distinguish).
- The mapping of "Abort" to interrupt is by action name; the cloud REST name for it is in the cloud findings.

## Rejected Information

| # | Information | Source | Rejection Reason | Re-include If |
| --- | --- | --- | --- | --- |
| 1 | Thermostat weekly schedule editor behaviour (quarters, programmes) | `AND/features/details/thermostatdetail/schedule/*` | Channel config, not cloud schedules (RQ3) | Scope includes thermostat programme editing |
| 2 | Android Auto, widgets and NFC actions on scenes | `AND/` tree, android-findings F18-F20 | Other surfaces than the in-app list | Scope includes widgets or shortcuts |
| 3 | Drag-reorder and collapsed-location persistence details | `SceneListViewModel.kt`, `GroupListViewModel.kt` | Local ordering, not the REST data model | Design adds list ordering |

## Actor Relevance

No Actors section in the research plan; omitted.
