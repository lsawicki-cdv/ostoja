# Rejected information — control-breadth

Each findings file keeps its own "Rejected Information" table with the source and the condition to re-include. This
file groups them; nothing here is used by research.md.

| Group | Rows | Files | Why rejected |
| --- | --- | --- | --- |
| Identifying data: captions, ids, location names, host, live config values | 2 | ostoja-fixtures-live #1, #2 | Safety rule (CLAUDE.md); key names suffice |
| M2 and M2b areas: meters, sensors, history, meter screen, sensor labels, ADR-0009 format | 7 | ostoja-app #1-#3, #5; ostoja-fixtures-live #3; safety-and-split #4 | Not M3 control |
| M4 scope: scenes, groups, schedules feature | 2 | supla-source-control #3; safety-and-split #5 | Roadmap M4 |
| Other functions not in M3: Digiglass | 1 | supla-source-control #2 | Not listed in the brief |
| App-local features of the official app: saved colours, presets, calibration flows, widget refresh, timer `durationSec` | 5 | supla-source-control #4, #5; gaps-core-android #2, #3; gaps-hvac-rename #1 | Not REST control behaviour |
| Continuous dimming commands (RGBW command 13-18) | 1 | gaps-core-android #1 | Not in the REST action set |
| Integrations: Google Home, Alexa, MQTT, webhook, offline scopes | 4 | supla-source-hvac-rename #1; gaps-core-android #4; gaps-hvac-rename #3 | Not used by the app |
| Full HVAC config editing: pump, master thermostat, local UI lock | 2 | supla-source-hvac-rename #2; gaps-hvac-rename #2 | Beyond modes and schedule |
| Process and vendor detail: fixture recording, Auraton catalogue, sign-in copy, M2 icon option, live counts owned by another gatherer | 5 | ostoja-fixtures-live #4; safety-and-split #1-#3; ostoja-app #4 | Process or other milestones |
| Duplicates covered by another gatherer | 3 | supla-source-control #1; supla-source-hvac-rename #3; gaps-core-android #5 | Already in another file |

Total rejected rows: 32 (after grouping).
