# iOS findings: user icons and built-in icons (RQ4, app behaviour)

Source root: `/home/lsawicki/Projects/CDV/supla/supla-ios` (paths relative to this root, `SUPLA/...` unless stated).
Category: `ios-app` (prefix `ios-`). Scope: how the official iOS app references, downloads, stores and selects channel
icons (user icons and built-in icons, `altIcon`). Cloud-side contract (endpoint behaviour, formats, scopes) is owned by
`cloud-history-icons` and is only cross-referenced here. Behaviour and data shapes only; no code is copied.

Method: Grep for `userIconId`, `altIcon`, `user-icons` and the icon use cases, then bounded reads of the icon
selection, the download use cases, the local store and the producers. No network requests were made.

## 1. Where the icon reference comes from on iOS

- A channel carries `usericon_id` (user icon id) and `alticon` (alternate icon index). They are written from the
  channel record received over the device protocol (`UseCase/Channel/UpdateChannelUseCase.swift:117` for
  `AltIcon`, `:126` for `UserIcon`; setters in `SAChannelBase+CoreDataClass.m:85-127`). The REST JSON was not
  consulted for these fields in this repo. Confidence: High for the iOS path; cross-check in `cloud-history-icons`.
- Groups use `alticon` (`UseCase/Group/UpdateGroupUseCase.swift:103`). Scenes use `usericon_id` and `alticon`
  (`UseCase/Scene/UpdateSceneUseCase.swift:96-97`, `UseCase/Scene/GetSceneIconUseCase.swift:30`). Groups and scenes are
  M4; recorded here only because they share the icon store.
- The per-channel icon input is a `FetchIconData` value (`Model/CoreData/FetchIconData.swift:19-27`): function,
  `altIcon`, profile id, channel state, icon type (single, first, second), `userIconId`, and an optional thermostat
  subfunction (cool or heat).

## 2. Resolution order (channel)

`UseCase/ChannelBase/GetChannelBaseIconUseCase.swift:55-65`:

1. Compute the built-in name for the function (section 4).
2. If `userIconId` is not zero, return a user-icon result: profile id, icon id, the slot (section 3) and the built-in
   name as the fallback (`IconResult.userIcon`, `Model/CoreData/IconResult.swift:22`).
3. Otherwise return the built-in icon for the name (`originalSuplaIcon`).

The user icon is therefore used whenever an id is set, even if the image has not been downloaded yet. The rendering
side then has to fall back when the file is missing (`UserIconsUseCase.swift:39-50` returns nil when the file does
not exist; the caller's fallback was not traced). Confidence: High for the order; Medium for the caller fallback.

## 3. Slot selection (which image of the icon is shown)

Each user icon has up to four image slots per variant, named `icon1` to `icon4` (`Model/UserIcon.swift:19-20`). The
slot is chosen per function (`GetChannelBaseIconUseCase.swift:72-101`):

| Function (app) | Rule | Slot | Evidence |
| --- | --- | --- | --- |
| THERMOMETER | always | icon1 | line 76 |
| HUMIDITYANDTEMPERATURE | type second (humidity) gives icon1; type first (temperature) gives icon2 | icon1 or icon2 | lines 74-75 |
| CONTROLLINGTHEGARAGEDOOR, CONTROLLINGTHEGATE | state closed gives icon2; partially opened gives icon3; other gives icon1 | icon1-3 | lines 77-82 |
| HVAC_THERMOSTAT, HVAC_DOMESTIC_HOT_WATER | cool subfunction gives icon2, otherwise icon1 | icon1 or icon2 | line 86 |
| DIMMERANDRGBLIGHTING | dimmer and RGB on/off combinations map to icon1-4 (off/off = 1, on/off = 2, off/on = 3, on/on = 4) | icon1-4 | lines 87-103 |
| all others | active state gives icon2, inactive gives icon1 | icon1 or icon2 | line 105-106 |

"Active" means the state value is closed, on, or transparent (`Model/ChannelState.swift:52-58` (`Value.isActive`)). For binary sensors
and other on/off functions, "closed" therefore counts as active (see also the sensors findings, binary state).

Confidence: High (read from the switch).

Observation: for HUMIDITYANDTEMPERATURE the slot numbering is the reverse of the default pattern (temperature uses the
second slot, humidity the first). This is code-derived and not checked against the cloud's image order.

## 4. Built-in icon names (no user icon)

Selection: `UseCase/Icon/GetDefaultIconNameUseCase.swift:71-80`. The producers are tried in the order of the list
(lines 83-148). Every producer whose `accepts` matches runs and overwrites the name; the loop has no `break`, so the
last matching producer wins. If none matches, the name is the "unknown" icon.

Name construction: static producers (`IconNameProducers/StaticIconNameProducer.swift:25`) use a fixed name and append a
state suffix unless `withSuffix` is false. Suffixes come from `addStateSuffix` (`GetDefaultIconNameUseCase.swift:22-60`):
open, closed, on, off, transparent, empty, full, half. Opaque and not-used states add no suffix.

Per-function altIcon handling (from the producers):

| Function (app) | altIcon values with names | Other | Evidence |
| --- | --- | --- | --- |
| ELECTRICITY_METER and IC_ELECTRICITY_METER | 1 = "powerstation"; otherwise the electricity meter name | none | `IconNameProducers/ElelectricityMeterIconNameProducer.swift:24-28` |
| GENERAL_PURPOSE_MEASUREMENT | 1-46 map to named measurement icons (air, current, fan, insolation, PM, smog, sound, voltage, CO, NO2, O3, cash, car, and others); default is a generic GPM icon | suffix from state | `IconNameProducers/GeneralPurposeMeasurementIconNameProducer.swift:22-~75` |
| GENERAL_PURPOSE_METER | 1 = electricity meter, 2 and 4 = gas meter, 3 = water meter, 5-8 septic tank icons, 9-11 water tank icons, 12-14 coal, salt, klop; default generic | suffix from state | `IconNameProducers/GeneralPurposeMeterIconNameProducer.swift:22-~45` |
| BINARY_SENSOR | 1-9 map to numbered binary sensor icons; default generic | suffix from state | `IconNameProducers/BinarySensorIconNameProducer.swift` |
| MOTION_SENSOR | 1-4 numbered; default generic | suffix from state | `IconNameProducers/MotionSensorIconNameProducer.swift` |
| CONTAINER | 1-3 numbered; default generic | suffix from state | `IconNameProducers/ContainerIconNameProducer.swift` |
| WATER_TANK | 1-3 numbered; default generic | suffix from state | `IconNameProducers/WaterTankIconNameProducer.swift:25-29` |
| THERMOMETER | 1-7 named (tap, floor, water, heating, cooling, heater, home); default "thermometer" | no suffix | `IconNameProducers/HumidityAndThermometerIconNameProducer.swift` |
| HUMIDITY | none | "humidity", no suffix | `GetDefaultIconNameUseCase.swift:104` |

Static names (no altIcon) include: gateway (gateway opening sensor and gateway lock, line 84), door (door sensor and door
lock, lines 88-89), roller shutter, roof window, facade blind, terrace awning, projector screen, curtain, vertical blind,
garage door, pump, heat-or-cold source switch, distance, depth, wind, pressure, weight, rain, valve, hotel card, flood
sensor, container level sensor, smoke, CO and gas sensors (lines 84-146). Full list is in the producers array.

Confidence: High for the mapping (read from the producers); Medium for the exact wording of the three-letter groups,
which are summarised here.

## 5. Cloud contract as consumed by iOS (cross-reference only)

Endpoint: `/api/3/user-icons?include=images&ids=<comma-separated icon ids>` (`Core/Networking/SuplaCloud/SuplaCloudService.swift:510`;
URL builder at lines 491-~494; request at 392-~410). Ids are the user icon ids collected from the local store (section 6).

Response shape consumed (`Model/CloudApi/UserIcons/SuplaCloud+UserIcon.swift:21-27`): a list of objects with
`id` (Int32), `functionId` (Int), `function` (the function enum), `images` (list of strings) and `imagesDark` (list of
strings).

Image content: each entry of `images` and `imagesDark` is decoded with `Data(base64Encoded:)` (`UseCase/Icon/UserIconsUseCase.swift:170-180`).
So the cloud delivers base64 text inside JSON, not URLs. Index mapping: slot index 0-3 reads entry 0-3 of the light
list (for icon1-4 light variants) or of the dark list (night variants). A missing entry (array shorter than the index)
produces no file for that slot (`DownloadUserIconsUseCase.swift:72-80`).

Image format, size and count per icon: the iOS code writes the decoded bytes unchanged and renders them with
`UIImage(data:)` (`UseCase/Icon/UserIconsUseCase.swift:39-50`). No format check, no resize, no dimension check was found.
The actual format and pixel size are not determined from iOS. Count: up to four entries per list, because the slot
enumeration has four indices per variant (`UserIconsUseCase.swift:147-~150`).

Batching: at most 10 ids per request (`UseCase/Icon/DownloadUserIconsUseCase.swift:22`). When more ids are pending the
result is marked "repeat" and the download manager runs another pass (`DownloadUserIconsUseCase.swift:47-52`;
`DownloadUserIconsManager.swift`, `finishDownloading`).

Errors: a non-200 response is logged with the body and turned into an error (`SuplaCloudService.swift`, `getUserIcons`,
status check at about line 396-400, error `statusCodeNoSuccess`). A decode error is passed through as an error.

Scope and auth: the request is an OAuth request through the app's session helper (`Core/Infrastructure/RequestHelper.swift:50-55`).
No scope string is set in the iOS repo. Confidence: Medium on "no scope set in this repo".

## 6. Which icons are downloaded

The icon id list is built from the local database (`UseCase/Icon/GetAllIconsToDownloadUseCase.swift`, `invoke`):

- Channels: `ChannelRepository.getAllIcons` (`Repositories/ChannelRepository.swift:153-164`). The predicate takes channels with
  `usericon_id > 0`, `func > 0` and `visible > 0` in the active profile. Hidden channels and channels with function zero
  are excluded from the download list.
- Groups and scenes: the same pattern through `GroupRepository` and `SceneRepository` (`GetAllIconsToDownloadUseCase.swift:29-39`).
- The union is de-duplicated by `UserIconData` (id, subject type, subject id) (`Model/CoreData/UserIconData.swift:20-40`).
- Ids that already have a folder on disk are removed from the list (`GetAllIconsToDownloadUseCase.swift:44-50`).

Confidence: High.

## 7. Local store

Location: the app-group shared container (`UseCase/Icon/UserIconsUseCase.swift:33`), so the same files can be read by
other app extensions in the same group. A widget extension file also refers to user icons
(`SUPLAWidgets/Extensions/UserIcon+Widget.swift`); it was not read.

Layout: `icons/<profileId>/<iconId>/<slot file>` (`UserIconsUseCase.swift:22`, directory helpers at lines 130-140, file helper
at 135-~137). Slot file names are the raw values of the variant enum: `light0` to `light3` and `night0` to `night3`
(`UserIconsUseCase.swift:147-~150`). Each file is the decoded image bytes.

Write rules (`UserIconsUseCase.swift:53-~80`): create the icon folder if missing; if a plain file sits where the folder
should be, remove it and create the folder; overwrite an existing slot file. Errors are logged and not thrown.

Read rules (`UserIconsUseCase.swift:39-50`): the slot file must exist and must not be a directory, otherwise nil. The
returned image is `UIImage(data:)` of the file contents.

Listing: `existingIconIds` reads the names of the profile's icon folders as ids (`UserIconsUseCase.swift:53-~80`, function
at line 28 in the protocol). Confidence: High.

Dark variant selection: the local display mode decides whether a night slot is read. The setting is "always dark" or "auto
with the system in dark style" (`UseCase/Icon/UserIcon+Ext.swift:27-37`). A night variant is used when that is true.

## 8. Download triggers and cache policy

- Trigger: any channel, group or scene update event starts `download()` after a 2-second debounce
  (`Features/AppRoot/AppRootVM.swift:117-120`). Events come from the update events manager (`Core/Events/ListsEventsManager.swift:23`).
- Concurrency: a flag guards against overlapping runs; a run requested while another is active is skipped
  (`UseCase/Icon/DownloadUserIconsManager.swift:31-~40`).
- Per-run work: for each icon in the batch, both light and night slots are stored in one pass
  (`DownloadUserIconsUseCase.swift:58-80`, loop over `IconType.allCases`). Then one update event is emitted per icon
  subject so the list and detail screens re-render (`DownloadUserIconsUseCase.swift:83-90`).
- Freshness: an icon id that has a folder is never fetched again. The check is by id only; no version, timestamp, or
  content hash is compared (`GetAllIconsToDownloadUseCase.swift:44-50`). A change of the image in the cloud for an
  already downloaded id is therefore not picked up by iOS. Confidence: High for the code; the consequence for users is an
  inference.
- Removal: icon folders are removed only when the profile's data is deleted (`UseCase/Profile/DeleteAllProfileDataUseCase.swift:67`,
  `UserIconsUseCase.swift:111-~120`). No pruning of icons no longer referenced by any channel, group or scene was found.
  Confidence: Medium (absence in the files searched).

## 9. Differences from Android

Not verified in this pass; the Android icon cache is owned by the `android-app` category.

## Gaps and no-evidence statements

- The cloud's image format, pixel size and count of images per icon were not checked (`cloud-history-icons`).
- The fallback rendering when a user-icon file is missing was not traced to its caller.
- The widget extension's icon reading was not read.
- `SharedCore` icon helpers used in `IconResult+SuplaExt.swift` were not read.

## Actor Relevance

Not applicable: the research plan is actor-agnostic.

## Rejected Information

| Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- |
| Group and scene icon selection details (scene uses slot 1 with a fixed default name) | `UseCase/Scene/GetSceneIconUseCase.swift:30` | Scenes are M4 | Scope adds scenes |
| Group icon altIcon handling | `UseCase/Group/UpdateGroupUseCase.swift:103` | Groups are M4 | Scope adds groups |
| Thermostat icon subfunction logic beyond the slot rule | `GetChannelBaseIconUseCase.swift:87-88`, `IconNameProducers/ThermostatIconNameProducer.swift` | Thermostat is not an M2 function | Scope adds thermostats |
| Digiglass and gate-lock icon producers | `IconNameProducers/Digiglass*IconNameProducer.swift`, gate producers | Control functions (M3) | Scope adds control functions |
| Rendering code for list and detail screens that consume `IconResult` | `Model/CoreData/IconResult+SuplaExt.swift` | Rendering is not icon acquisition; the fallback question is noted in gaps | Design asks how icons are rendered |
| Widget extension reading icons from the shared container | `SUPLAWidgets/Extensions/UserIcon+Widget.swift` | Widgets are outside M2 | Scope adds widgets |
| Icon-download event flow used to refresh UI | `UpdateEventsManager` (`Core/Events/ListsEventsManager.swift:23`, referenced by `AppRootVM.swift:117-120`) | Live update mechanism belongs to M5 | Scope adds live updates |
