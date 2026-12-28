---
id: ENV-14
title: Brake Light Streaks
status: Built
depends_on: [ENV-13]
---
## Story
As a player, I see braking cars from far away.

## Rules
1. A thin red ribbon trails from each tail lamp while a car brakes, up to 6.5 m, gone about 0.4 s after. Strongest at night.
2. Off on Low. Player and the two nearest rivals on Medium, all cars on High. One draw call. Also in the replay.

Tunables: data/feedback.json -> streaks

## Acceptance
- GIVEN a respawn THEN no ribbon is drawn across the jump

## Implementation notes
- Files: scripts/vfx/light_streaks.gd, race_director.gd, replay_player.gd.
- Not done: phone check.
