---
id: CAR-03
title: Roster & Naming
status: Built
depends_on: [CAR-01, CAR-02]
---
## Story
As a player, I collect 69 cars with memorable names.

## Rules
1. One-word fictional name per car, unique across the game.
2. Name theme hints at category: German/Italian words for Touring, Japanese for Import, Wild-West/American for Powerhouse, mythic for Electric.
3. Roster lives in data/cars.json (schema in the plan Appendix; stats use the keys acceleration, top_speed, handling, grip, boost).
4. Placeholder 3D models are built from a shared kit of parts per body base (Hatch, Sedan, Coupe, SUV/Pickup, Supercar) and loaded by car id: a hand-made scene at res://assets/cars/<id>.tscn replaces the placeholder without code changes. Body base and colour per car: data/car_models.json. The badge is the car's own fictional name.
5. Body and wheels of each car stay at about 2,000 triangles or fewer. The chrome name (at most 1,000) adds at most 1,400 with the two maker badges; the badges are off (data/badge_fixes.json "show": false), so no car draws them.

## Acceptance
- GIVEN the roster
  THEN all 69 names are unique and none matches a real model name
- GIVEN any car
  THEN its tier, category and both prices load from data

## Open questions
(none)
