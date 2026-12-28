---
id: CAR-01
title: Categories & Stat Profiles
status: Built
depends_on: [GDM-05, GDM-12]
---
## Story
As a player, each category drives differently and I can feel it.

## Rules
1. Four categories with profile multipliers (ACC / TOP / HDL / GRIP / BOOST): Powerhouse 1.00 / 1.18 / 0.80 / 0.72 / 1.10; Touring 1.12 / 1.00 / 1.00 / 1.00 / 1.00; Import 0.90 / 0.86 / 1.20 / 1.12 / 1.04; Electric 1.28 / 0.72 / 1.14 / 1.08 / 0.90.
2. Base stat = tierStat (F 30, D 40, C 50, B 60, A 70, S 80) + 2 × rankInCategory (max +8); stat[i] = base × profile[category][i]. The result is stored per car in data/cars.json.
3. Stats are 0–100 display values mapped to physics constants. Top speed is the exception: each car has `top_speed_kmh` (data/cars.json, data/special_vehicles.json), and the stat is derived from it (100 = 350 km/h). The mapping table is data/stat_mapping.json.
4. Powerhouse: low drift grip, long slides. Import: fast steering response. Electric: instant torque, low top-speed cap. Touring: balanced.
5. Engine sound family per category (V8 rumble, inline-6, rotary/4-cyl scream, EV whine). (Audio is Phase 9, not built.)
5b. Balance pass (tools/balance_stats.py): every stat of every car and special vehicle is pulled toward the starter car (Tsubame) by new = anchor + (old - anchor) × k (k 0.45 for ACC and TOP, 0.5 for HDL, GRIP and BOOST), so the S tier tops out near 1.9× the starter top speed instead of 2.7×. Tier order and the order inside a tier are unchanged.
Tunables: data/stat_mapping.json, data/cars.json.

## Acceptance
- GIVEN same-tier cars of each category on Apex International
  THEN Powerhouse is fastest on the straight and Import is fastest through the S-section
- GIVEN an Electric car
  THEN 0–100 km/h is the quickest in its tier

## Open questions
(none)

## Phase 3 implementation notes
- Built: stat → physics mapping per car and per category (grip, yaw rate, torque curve), validated headless (tests/validate/validate_roster.gd).
- The straight-line check and the 0–100 check run in the validator. The S-section check needs the Apex track (Phase 7) and is not built.
- Top speed is each car's `top_speed_kmh`, near that of a real car of its kind, with race cars and hypercars held to 350 km/h so the maps stay drivable (the Transmission adds its share on top). Acceleration is the stat mapping times `accel.scale` 0.6. The balance pass (rule 5b) no longer shapes top speed.
