---
id: GDM-34
title: Camera Views
status: Built
depends_on: [GDM-01, GDM-21]
---
## Story
As a player, I choose where I look from.

## Rules
1. Chase, close chase, bonnet, bumper, cockpit. The camera button in the race, key C, or Settings; kept in the save. The button also takes a tap from a second finger while the first steers.
2. Low views mark cars within 12 m beside the player and show the distance to the police behind.
3. Five dashboards by car category. Rain and snow on the glass. The speed, gear and revs are on the dashboard, not on the HUD; the nitro screen shows the shots left.
4. The replay has them all, for any racer and the police.

Tunables: data/physics.json -> camera.views

## Implementation notes
- Files: scripts/camera_rig.gd, scripts/cars/cockpit.gd, race_hud.gd, replay_player.gd. Dev: view=cockpit.
