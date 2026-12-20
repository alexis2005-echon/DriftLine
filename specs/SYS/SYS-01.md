---
id: SYS-01
title: Save & Cloud Save
status: Built
depends_on: [GDM-11, GDM-13, GDM-14]
---
## Story
As a player, my progress is kept between sessions and later across devices.

## Rules
1. Local autosave after every reward (race result, level-up, purchase, daily reward). (plan section 11)
2. Save file user://save.json: versioned JSON {version, saved_at, data}; data = wallet (DD, Gold, log), XP, level, owned cars, active car, settings, first-win tracks, daily streak, parts packages, roulette tickets.
3. Atomic write: write save.json.tmp, keep the old file as save.json.bak, then rename the temp file over save.json.
4. Load order: save.json, then save.json.bak, then a fresh profile. A corrupt or invalid file is never loaded.
5. A migration stub upgrades older versions step by step.
6. Cloud save (Play Games / Game Center sync) is an interface stub only. No network code yet.
(Rules 2–6 come from the session brief.)

## Acceptance
- GIVEN a granted reward
  THEN the file on disk already holds it
- GIVEN a save/load round trip
  THEN the profile is identical
- GIVEN a corrupt save.json
  THEN the backup is loaded

## Open questions
(none)
