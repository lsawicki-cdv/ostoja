# Live history check — sensor-history

Date: 2026-11-22. Read-only: one `GET /api/3/channels` (200), then one
`GET /api/3/channels/{id}/measurement-logs?order=DESC&limit=2` (200) for the first `THERMOMETER` (40) channel and the
first `ELECTRICITYMETER` (310) channel, picked by function. No PATCH. Raw replies stayed outside the repository and the
token went through a mode-600 header file, deleted afterwards; a script printed only aggregates. The record holds no
token, host, caption, identifier or history value.

## A1 — row keys and types: holds

Both replies returned 2 rows.

- Thermometer row: `date_timestamp` (integer), `temperature` (number, float).
- Electricity meter row: `date_timestamp` (integer) and, as integer or null, `phase1_fae`, `phase1_rae`, `phase1_fre`,
  `phase1_rre`, `phase2_*`, `phase3_*` (same four suffixes), plus `fae_balanced` and `rae_balanced`. Both rows have the
  same keys.

## A3 — meter phases: holds

In both rows: `phase1_fae` is an integer; `phase2_fae`, `phase3_fae` and `fae_balanced` are null. The non-null set is
the same in the two rows (one used phase, as in the live-state check), so summing the phases' `*_fae` is right and
`fae_balanced` is not usable on this account. All reactive and reverse-energy keys are null.

## A2 — logging interval: holds

Thermometer: newest row 6.1 minutes old, gap between the two rows 10.0 minutes. Meter: newest row 6.2 minutes old, gap
10.0 minutes. This matches the 10-minute interval, so 30 days fit one request and the freshness rule (§5.2) skips no
row.

## Conclusion

A1, A2 and A3 hold; no design change needed. T2 can proceed.
