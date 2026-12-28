---
id: GDM-33
title: Traffic and Police Chopper
status: Built
depends_on: [GDM-08, GDM-21, GDM-31]
---
## Story
As a player, I meet other cars, and a chopper that films the chase.

## Rules
1. One traffic system for Sprints (City, Suburban, Coastal, Midnight Bayline) and pursuits. Everyone keeps right, 3.6 m from the centre line; in a Sprint half of it comes towards you, about every 120 m, six at most, none in the first 150 m or near a roadblock. In a pursuit five drive the streets and turn at junctions.
1b. Eight models: hatchback, old sedan, SUV, pickup, van, jeepney (City, Suburban), box truck, city bus (City, Bayline). 45 km/h; jeepney, truck and bus a little slower.
1c. Behaviour: keeps its distance and stops for a blocked road. Stuck behind a slower one: 6% every 10 s to overtake with 90 m free (indicator 1 s, out, past, back). Followed within 10 m for 3 s: 2% brake check (two flashes, 1 s of braking). A police siren within 40 m: 50% to pull to the kerb and slow.
2. Solid for everyone. Touching one costs speed, health and the clean bonus. Rivals and suspects steer around it.
3. The chopper comes at heat 2, leaves after 40 s and is back at heat 3. At night its light gives away a car without lights.
4. Replay: the CHOPPER camera exists only when the recording has a chopper; while it is away the TV camera is shown. Police, traffic, strips and roadblocks are in the replay.

Tunables: data/traffic.json, data/police.json -> chopper. Tests: tests/test_traffic.gd.

## Implementation notes
- Files: scripts/logic/traffic_flow.gd (how they drive), scripts/race/road_traffic.gd (bodies and contact), chopper.gd, scripts/cars/vehicle_models.gd, race_recording.gd, replay_player.gd.
- The police car model is assets/driftline_pack2/models/modes/Car_Police.glb: it has to be in the export.
