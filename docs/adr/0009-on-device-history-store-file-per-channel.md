# 0009. On-device history store as one file per channel

Date: 2026-11-22
Status: proposed
Feature: sensor-history

## Context

Until feature sensor-history (milestone M2b) the app kept nothing on the phone except the access token in secure
storage. sensor-history keeps the last 30 days of each opened channel's measurement logs on the phone and downloads
only newer rows on the next visit, close to the official Supla apps (research 2026-11-17 K13). That is a few thousand
rows per channel (one every 10 minutes), the home's temperatures and energy use, which are personal data. The options
were one file per channel in app-private storage, SQLite through sqflite, or drift on top of SQLite. Encrypting the
files with a key in secure storage was also considered.

## Decision

- History is stored behind the `HistoryStore` port by `FileHistoryStore`: one JSON file per channel,
  `<app support directory>/history/<channelId>.json`, carrying a format version and the channel function, written to
  a temporary file and renamed into place.
- Any file that is missing, unreadable, of another version or of another function counts as no history; the app
  downloads it again.
- Rows older than 30 days are dropped on every read, sync and once per app start, together with the files of channels
  the account no longer has. The store is deleted on sign-out and when the cloud rejects the token.
- One store instance belongs to one signed-in session and runs its operations one at a time; clearing it closes it,
  so a write that arrives later (a sync still in flight at sign-out) is ignored.
- The files are not encrypted by the app. They rely on Android's app sandbox and file-based encryption, and on the
  backup and device-transfer exclusions of the `file` domain already in the manifest's rules.

## Consequences

- No database dependency, schema or migration; a format change bumps the version and the app downloads again.
- Each write rewrites the channel's file, which is fine at a few thousand rows and would not be for years of history.
- A rooted or forensically imaged phone exposes up to 30 days of the home's readings; accepted for this tier.
- Several accounts (M7) will need the store keyed by account as well as channel; that milestone revisits this
  decision.
