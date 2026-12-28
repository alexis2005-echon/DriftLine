---
id: GDM-40
title: Hit and Gutter Rules
status: Built
depends_on: [GDM-02, GDM-05, ENV-17, ENV-18]
---
## Story
As a player, I know what a hit costs and what a gutter gives, and rivals follow the same rules.

## Rules
Hits:
1. Soft: 3% speed. Light: 5% speed (beach ball none) and +25 drift points, for the first 40 in a race. Together soft and light take at most 12% per second.
2. Heavy: 18% speed, 4 health, breaks the drift combo and ends the clean race bonus. Below 50 km/h it acts as solid.
3. Solid: like a wall. A suspect loses 5 health on a heavy or solid hit.
4. The player, rivals, police and suspects use the same code. A car is always pushed free.

Gutters:
5. A car enters above 40 km/h, within 12 degrees of the channel, with a wheel at it.
6. In the gutter it reaches 115% of its entry speed over 0.5 s, never more than 115% of its top speed, with 1.3225 times the grip. Weather and tyres still lower the grip. One boost per gutter.
7. The throttle only pulls a slow car up to what the road itself holds. Boost still adds its thrust.
8. Steering away or the handbrake takes the car out. Too fast for the grip throws it out. A missed entry costs 3% speed.
9. Rivals, police and suspects take gutters by tier (F 0.2, D 0.35, C 0.5, B 0.65, A 0.8, S 0.95, King 0.98), chosen once per gutter from their own seeded stream. Traffic never does. The tutorial has none.
10. Feedback: "GUTTER RUN +15%", sound, sparks (dust on dirt), haptics, body lean, also in replays.

Tunables: data/smackables.json, data/gutters.json

## Acceptance
- GIVEN a car and a rival in the same gutter
  THEN both get the same speed gain
- GIVEN any car in a gutter
  THEN it never passes 115% of its top speed

## Open questions
(none)

## Implementation notes
- Files: scripts/logic/gutter_run.gd, gutter_line.gd, ai_driver.gd, vehicle_sim.gd, race_director.gd, tests/test_gutters.gd, tests/test_smackables.gd.
- Saves of version 12 and older lose their best times and ghosts once, with a message. Medals stay.
- Rivals miss some tight gutters (angle over 12 degrees).
