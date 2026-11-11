# Review — mobile-app-foundation

Status: open
Reads: docs/sdd/plan/mobile-app-foundation.md

## Departures

- Prerequisites
  - Planned: "Tokens never go into files or commits."
  - Done: the token and the safe-channel ID are kept in `~/.config/ostoja.env`, mode 600, outside the repository,
    and sourced into the shell; they never go into the repository, commits, chats or shared dotfiles. Documented in
    `docs/development-setup.md` §8 (small change document-development-setup).
  - Why: engineer's decision on 2026-11-11, so the token survives new shells without retyping.

## Findings

none

## Summary

—
