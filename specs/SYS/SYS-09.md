---
id: SYS-09
title: Save Signature and Clock Guard
status: Built
depends_on: [SYS-01, SYS-07]
---
## Story
As a player, I cannot break my own save by accident, and simple edits do not work.

## Rules
1. Save version 8: the data is one string, signed with HMAC-SHA256 (`sig`). The key is a value in the code plus player_uid. The exact text that was written is checked.
2. A wrong signature loads save.json.bak when that one is right. Otherwise the main file is loaded and profile.edited stays true. Progress is never deleted. An edited save plays the whole offline game.
3. Older saves have no signature and are trusted once.
4. On load, cars, parts and kits that do not exist are taken out.
5. The daily reward pays once per day number, and never for a day before the latest one seen.
6. Launch arguments and user://tuning.json work in debug builds only.
7. It stops a text editor, not an expert. No online rule may depend on it.

## Acceptance
- GIVEN money changed in save.json THEN the backup loads, or the save is marked edited, and nothing is lost
- GIVEN 100 saves and loads THEN the signature is always valid
- GIVEN the date moved back a day and forward again THEN the daily reward pays once

## Open questions
(none)
- Built: scripts/logic/save_seal.gd, save_system.gd. Tests: tests/test_save_seal.gd.
