---
id: GDM-36
title: Tyres, Road Types and Slopes
status: Built
depends_on: [GDM-05, GDM-12, MAP-03, GDM-25]
---
## Story
As a player, I pick tyres for the road, and hills change how fast I go and stop.

## Rules
1. Four tyre types (Street, Sport, Off-road, Drift) in stock, Budget, Sport, Pro and Drift Wizard quality. They replace the old Tires part; an owned Tires part became a new Sport set of the same quality.
2. A car can own several sets and switch between them. Drift tyres slide 15% wider and 25% sooner.
3. Each road has a type (tarmac, city asphalt, worn asphalt, cobble, gravel, dirt), some with areas of another type; off the road is gravel. Grip is the tyre x road table times season and weather, never under 45%.
4. A set lasts 12 to 25 races at Budget, 20% longer per quality step. No loss until 60% is worn, then grip falls to 75%. Only drifting wears: metres slid, weighted by slip angle (an average race costs one of the set's races); the wrong road doubles it. Crashes take car health, never tyres. The HUD shows CAR and TYRES (percent left, live) as two labelled readouts.
5. Before a race the game offers a one-tap swap when a better owned set exists, and warns from 80% wear.
6. Slopes: hill = clamp(0.9 x grade, -0.12, 0.12), grade measured 4 m ahead and behind. Top speed and thrust are multiplied by (1 - hill). Rivals use the same rule and plan braking with it.
7. Pass Descent runs downhill.
Tunables: data/tyres.json, data/road_types.json, data/physics.json -> slope.*.

## Acceptance
- GIVEN the same car on dirt
  THEN Off-road tyres grip more than Sport tyres
- GIVEN an uphill
  THEN top speed is lower than on the flat

## Open questions
(none)

Tests: tests/test_driving_rules.gd.
