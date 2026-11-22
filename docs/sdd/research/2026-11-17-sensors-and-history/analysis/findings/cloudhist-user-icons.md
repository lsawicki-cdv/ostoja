# Findings: user icons contract (supla-cloud)

Category: cloud-history-icons · Research questions: RQ4 · Source root: `/home/lsawicki/Projects/CDV/supla/supla-cloud`
Read-only gathering. No network requests. Paths are relative to the supla-cloud root.

## F1. How a channel refers to its icon

- Channel JSON field `userIconId`: integer or null, always present (`src/Serialization/IODeviceChannelSerializer.php:60`). Same pattern for channel groups (`IODeviceChannelGroupSerializer.php:49`) and scenes (`SceneSerializer.php:53`).
- Channel JSON field `altIcon`: integer, serialized from the entity getter `getAltIcon()` which returns 0 for null (`src/Entity/Main/IODeviceChannel.php:466-468`). Its Symfony group is `basic` (`IODeviceChannel.php:186-189`), so it is in the default response.
- Relation `userIcon`: ManyToOne to `supla_user_icons`, nullable, `ON DELETE SET NULL`, group `channel.userIcon` (`IODeviceChannel.php:191-197`). The serializer exposes only the id (`userIconId`), not the object.
- Precedence rule for writes: `src/Serialization/RequestFiller/UserAltIconRequestFiller.php:11-22`.
  - If `userIconId` is in the request: a non-zero id must belong to the user and have the same function (`Assertion::eq`, `:15`), otherwise 400. Both cases reset `altIcon` to 0 (`:17-18`).
  - `altIcon` is applied only when no user icon is set (`:20-21`).
- Range check for `altIcon`: `IODeviceChannel.php:470-473` asserts `0 <= altIcon <= function.maxAlternativeIconIndex`.

Confidence: High.

### F1a. maxAlternativeIconIndex per function (`src/Enums/ChannelFunction.php:531-557`)

Functions not listed have max 0 (`ChannelFunction.php:250-252`), so only `altIcon = 0` is valid for them.

| Function (constant) | Max altIcon |
| --- | --- |
| POWERSWITCH | 7 |
| LIGHTSWITCH | 2 |
| CONTROLLINGTHEGATE | 2 |
| OPENINGSENSOR_GATE | 2 |
| STAIRCASETIMER | 1 |
| THERMOSTAT, THERMOSTATHEATPOLHOMEPLUS | 3 |
| DIGIGLASS_VERTICAL, DIGIGLASS_HORIZONTAL | 1 |
| ELECTRICITYMETER | 1 |
| SCENE | 19 |
| GENERAL_PURPOSE_MEASUREMENT | 45 |
| GENERAL_PURPOSE_METER | 14 |
| THERMOMETER | 7 |
| HUMIDITYANDTEMPERATURE | 7 |
| ALARM_ARMAMENT_SENSOR | 3 |
| HEATORCOLDSOURCESWITCH | 5 |
| CONTAINER | 3 |
| SEPTIC_TANK | 1 |
| WATER_TANK | 3 |
| MOTION_SENSOR | 4 |
| BINARY_SENSOR | 9 |
| ACTION_TRIGGER | 45 |

Not listed (max 0), relevant to M2: HUMIDITY, PRESSURESENSOR, WINDSENSOR, RAINSENSOR, IC_ELECTRICITYMETER, IC_GASMETER, IC_WATERMETER, IC_HEATMETER, FLOOD_SENSOR, CONTAINER_LEVEL_SENSOR, and the opening/door sensors (OPENINGSENSOR_DOOR, OPENINGSENSOR_WINDOW, OPENINGSENSOR_ROLLERSHUTTER, OPENINGSENSOR_ROOFWINDOW, OPENINGSENSOR_GATEWAY, OPENINGSENSOR_GARAGEDOOR). Confidence: High (absence from the table).

Meaning of altIcon: the cloud stores only the index. The built-in variant images are not in the cloud. The web app builds the built-in choices from `function.maxAlternativeIconIndex` with negative placeholder ids (`frontend/src/channels/channel-alternative-icon-chooser.vue:89-93`). A search of `public/` for `*icon*` found only `public/assets/img/favicons`. Confidence that no built-in icon set exists in the cloud: Medium (search by file name only).

## F2. Icon storage and image count

- Table `supla_user_icons`, entity `src/Entity/Main/UserIcon.php` (`@ORM\Table`, `:28`).
- Columns: `func` (function id), `image1` (blob, not null) to `image4` (blob, nullable), `image_dark1` to `image_dark4` (blobs, nullable) (`UserIcon.php:68-100`).
- Images stored are PNG bytes (`UserIconController.php:151`, `getImageAsString(IMAGETYPE_PNG)`).
- Number of images per icon = `count(function.possibleVisualStates)` (`UserIconController.php:163`, `ChannelFunction.php:227-229`). The server requires all of them for a new icon (`Assertion::notNull`, `UserIconController.php:169-171`, message "Icon for this function must consist of N images").
- Dark variants are optional per index. When a dark image is absent, `getImagesDark()` falls back to the light image at the same index (`UserIcon.php:160-175`).

### F2a. Visual states (= images per icon) for functions relevant to M2 (`src/Enums/ChannelFunction.php:559-640`)

| Function (constant) | Visual states (ordered) | Count |
| --- | --- | --- |
| THERMOMETER | default | 1 |
| HUMIDITY | default | 1 |
| HUMIDITYANDTEMPERATURE | humidity, temperature | 2 |
| WINDSENSOR, PRESSURESENSOR, WEIGHTSENSOR, WEATHER_STATION, DISTANCESENSOR, DEPTHSENSOR | default | 1 |
| RAINSENSOR | empty, full | 2 |
| NOLIQUIDSENSOR, HOTELCARDSENSOR, ALARM_ARMAMENT_SENSOR, MAILSENSOR | empty, full | 2 |
| OPENINGSENSOR_DOOR, OPENINGSENSOR_WINDOW, OPENINGSENSOR_GATE, OPENINGSENSOR_GATEWAY, OPENINGSENSOR_GARAGEDOOR | opened, closed | 2 |
| OPENINGSENSOR_ROLLERSHUTTER, OPENINGSENSOR_ROOFWINDOW | revealed, shut | 2 |
| CONTAINER, WATER_TANK | empty, half, full | 3 |
| SEPTIC_TANK | empty, half, full | 3 |
| CONTAINER_LEVEL_SENSOR, FLOOD_SENSOR, MOTION_SENSOR, BINARY_SENSOR | low, hi | 2 |
| ELECTRICITYMETER, IC_ELECTRICITYMETER, IC_GASMETER, IC_WATERMETER, IC_HEATMETER | default | 1 |
| THERMOSTAT, THERMOSTATHEATPOLHOMEPLUS | off, on | 2 |
| GENERAL_PURPOSE_MEASUREMENT, GENERAL_PURPOSE_METER | default | 1 |

Notes:
- Read-only sensors in the table above take their state names from the enum, not from the state JSON. The mapping from channel state to image index is client-side (see F5).
- No function in this table has a smoke, CO or gas alarm constant. `grep` of `src/Enums/ChannelFunction.php` for SMOKE, CO_, CARBON, GAS_ and ALARM found only `ALARM_ARMAMENT_SENSOR = 236` (`:148`). Confidence: High (absence). Function-id detail belongs to cloudstate findings.
- Full list read from `possibleVisualStates()` (`:559-640`); rows above are the subset relevant to M2.

Confidence: High.

## F3. User icon endpoints

All under `/api/{version}/` (`config/routes.yaml:14-15`).

| Method and path | Purpose | Role check (annotation) | Evidence |
| --- | --- | --- | --- |
| GET `/user-icons` | List icons of the user; query `function` (comma-separated function NAMES, e.g. `CONTROLLINGTHEGATE`), `ids` (comma-separated), `include=images` | `ROLE_CHANNELS_R` | `UserIconController.php:212-225`, filter code `:227-235` |
| GET `/user-icons/{id}` | One icon; `include=images` returns base64 PNGs | `userIcon.belongsToUser(user)` and `ROLE_CHANNELS_R` | `:240-256` |
| GET `/user-icons/{id}/{imageIndex}` | Raw PNG for one state; query `dark` (truthy value gives dark image) | `userIcon.belongsToUser(user)` and `ROLE_CHANNELS_FILES` | `:258-281` |
| POST `/user-icons` (multipart) | Create or replace icon | `ROLE_CHANNELS_RW` | `:67-103` |
| POST `/user-icons.base64` (JSON) | Create or replace icon from base64 | `ROLE_CHANNELS_RW` | `:106-130` |
| DELETE `/user-icons/{id}` | Delete; channels get `userIcon = null` and `altIcon = 0` | `ROLE_CHANNELS_RW` | `:283-302` |

Notes:
- `include` for the list and single endpoints allows only `images` (`getDefaultAllowedSerializationGroups` returns `['images']`, `:62-64`; enforcement in `src/Controller/Api/RestController.php:41-60`).
- `function` filter takes enum NAMES, parsed by `ChannelFunction::fromStrings` (`UserIconController.php:226-229`). The web app uses names too (`frontend/src/channels/channel-alternative-icon-chooser.vue:89`).
- The list returns only icons owned by the caller (`getUser()->getUserIcons()`, `:235`).
- Image index is 0-based: `$images[$imageIndex]` with `images` built from `image1..image4` in order (`:269-276`, `UserIcon.php:143-158`). Out of range gives 404 (`:278-279`).

Confidence: High.

### F3a. Image response

- Content type: `image/png` always (`UserIconController.php:276`).
- Dimensions: normalised at write time to 210 x 156 px. If the input is not exactly that size, the code resizes to height 156 keeping aspect ratio and crops to 210 x 156 (`UserIconController.php:143-152`). Input formats accepted by `Gumlet\ImageResize` were not verified.
- Caching: `@Cache(maxage="86400", smaxage=86400)` on the image route (`UserIconController.php:267`). The emitted `Cache-Control` header was not checked at runtime.
- Dark: `?dark=<truthy>` selects `imagesDark`, with per-index fallback to light (`:270-272`, `UserIcon.php:160-175`).

Confidence: High (code). Medium (exact header values and accepted input formats).

### F3b. JSON shape of an icon

- `id` (int), `functionId` (int) from `UserIconSerializer.php` (`addExtraFields`).
- `function` is declared in the OpenAPI annotation (`UserIconController.php:46`), but the serializer output for it was not verified.
- `images` and `imagesDark` only when `include=images`: arrays of base64 PNG strings, light and dark (`UserIconSerializer.php`, `isSerializationGroupRequested('images')`). Note `imagesDark` is the raw dark list, not the fallback-filled list. Confidence: Medium.

## F4. Auth scope for icons

- Header-based token: each scope `X` gives role `ROLE_X` upper-cased (`src/Auth/SuplaOAuth2Authenticator.php:86-89`). A token with `channels_r` therefore has `ROLE_CHANNELS_R`.
- Hierarchy: `ROLE_CHANNELS_RW` implies `ROLE_CHANNELS_R`, and `ROLE_CHANNELS_R` implies `ROLE_CHANNELS_FILES` (`config/packages/security.yaml:79-80`).
- Result: `channels_r` satisfies the list, single and image endpoints (`ROLE_CHANNELS_R` and `ROLE_CHANNELS_FILES` both granted). `channels_files` is not needed for header auth.
- Query-string token path: `?access_token=` is accepted only when the token has the `channels_files` scope (`SuplaOAuth2Authenticator.php:97-104`). The web app uses this path for `<img>` tags via a separate download token (`frontend/src/common/filters.js:13-16`, `frontend/src/channels/channel-user-icon-preview.vue:8`). A PAT with only `channels_r` cannot use that path. Confidence: High.

Confidence overall: High.

## F5. Client-side selection of the image index (reference, web app)

- The web app picks the image index from the channel state's name suffix (`frontend/src/channels/function-icon.vue:84-94`): `-closed`, `-on`, `-onoff`, `-cool` give index 1; `-offon`, `-partial` give 2; `-onon` gives 3; anything else gives 0. Index 3 needs four visual states, which exist only for DIMMERANDRGBLIGHTING-style functions (`ChannelFunction.php:559-640`).
- The index is then used with `/api/user-icons/{id}/{index}` (`function-icon.vue:109-115`).
- For a user icon object already loaded with `include=images`, the web app builds `data:image/png;base64,...` from `userIcon.images[index]` (`function-icon.vue:109-112`).

Confidence: High (code). Note: this mapping is client-side. It is evidence of one client's choice, not a cloud contract.

## F6. Icon write rules (context only, read-only in M2)

- Replacing an icon with `sourceIcon` re-points channels, channel groups and scenes to the new icon, then removes the old one (`UserIconController.php:190-206`).
- Observation: `UserIcon::getChannelGroups()` returns `$this->channels` (`src/Entity/Main/UserIcon.php:134-136`), so the replace loop at `UserIconController.php:197-199` iterates channels, not channel groups. Consequence (not run): channel groups that used the old icon may be nulled by the `ON DELETE SET NULL` relation instead of re-pointed. Confidence: Medium (code reads as a bug; no test found).

## F7. Tests covering icons

- Not searched in depth. A grep of `tests/` for `user-icons` was not run in this pass. Gap.

## Actor Relevance

No Actors section in the research plan. Not applicable.

## Rejected Information

| # | Information | Source | Why rejected | Re-include if |
| --- | --- | --- | --- | --- |
| 1 | Icon create, replace and delete endpoints (multipart and base64) | `src/Controller/Api/UserIconController.php:67-130`, `:283-302` | Write operations (`ROLE_CHANNELS_RW`); M2 is read-only | Icon editing in scope |
| 2 | Scene and channel-group `altIcon` and `userIconId` | `ChannelGroupController.php:49`, `ScenesController.php:63`, `IODeviceChannelGroupSerializer.php:49`, `SceneSerializer.php:53` | Groups and scenes are M4 | Groups or scenes in scope |
| 3 | Virtual-channel default `altIcon` values (OpenWeather, energy price forecast) | `src/Model/VirtualChannel/OpenWeatherVirtualChannelConfigurator.php:39-101`, `EnergyPriceForecastVirtualChannelConfigurator.php:19` | Configurators for virtual channels; not M2 functions | Virtual channels in scope |
| 4 | Built-in icon mapping by function and altIcon in the web app | `frontend/src/channels/channel-alternative-icon-chooser.vue:89-93` | Client rendering; the cloud stores only the index | Client-side icon design is in scope (apps category) |
| 5 | Stored ImageResize details for other image formats | `UserIconController.php:143-152` | Only matters for uploads, which M2 does not do | Upload feature in scope |
| 6 | Icon deletion side effect on channels (`altIcon` reset) | `UserIconController.php:283-302` | Write path | Icon editing in scope |
