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
3. Twelve low-poly 3D interiors (`data/cockpits.json`, `scripts/cars/cockpit_interiors.gd`): compact, classic, sport_import, muscle, saloon, grand_tourer, supercar, racer, hypercar, electric, worker, kart. Driver sits left, right or middle (`camera.views.cockpit.side_m`), clamped inside the car width, with a sampled bonnet cached per car id and tier-based trim colours.
4. Dashboard readouts (`assets/shaders/gauge.gdshader`) show lagged speed (`SpeedGauge.Lag`), gear (hidden on single-gear cars), revs, turbo spool, car health, tyres left (`Tyres.left_percent`) and nitro shots, using each car's `dial_max` and hiding parts or modes not present (and unknown values in replays). Police cars add a dash radio and roof flashers synced to the light bar; Fare adds a taxi meter; Kart omits roof, pillars, windscreen and weather glass and shows steerable front wheels.
5. In the cockpit view (except kart), the live `RearMirror` takes the interior's frame colour and corner radius, restoring the default frame in every other view. Rain and snow on the glass work for all non-kart interiors.
6. The replay has them all, for any racer and the police.

Tunables: data/physics.json -> camera.views, data/cockpits.json

## Implementation notes
- Files: scripts/camera_rig.gd, scripts/cars/cockpit.gd, scripts/cars/cockpit_interiors.gd, assets/shaders/gauge.gdshader, scripts/ui/rear_mirror.gd, scripts/ui/race_hud.gd, replay_player.gd. Dev: view=cockpit.
