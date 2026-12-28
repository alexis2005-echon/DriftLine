---
id: GDM-10
title: Side Quests, Special Modes & Vehicles
status: Built
depends_on: [GDM-07, GDM-11, GDM-14, PCU-04, PCU-05, SYS-03]
---
## Story
As a player, I take on odd jobs with unusual vehicles for rare rewards.

## Rules
1. Side quests live on a Quest Board, grouped into short story chapters by crew. Each uses a special mode and often a special vehicle that is not part of the 69-car roster and cannot enter career events.
2. Quests unlock by player level and chapter order; first clear pays the full reward, replays pay 25%. (Chapter 1 Lv 3+ Mochi deliveries; Chapter 2 Lv 10+ Taxi & Gymkhana; Chapter 3 Lv 18+ Neon nights; Chapter 4 Lv 28+ Trucks; Tier Kings unlock with each tier.)
3. Six special vehicles with fixed stats and no upgrades (not sold in the dealer): Mochi (kei van), Fare (taxi), Ember (fire truck), Pipsqueak (go-kart), Hauler (pickup), Lumen (neon show car). They wear no kits.
4. Seven special modes; each is its own rule script reusing the Race Director:
   - Cargo run (Hauler pickup): deliver six loose boxes; at least 4 must still be on board. Reward: Gold, Mochi unlock.
   - Taxi Rush (Fare): pick up and drop passengers before their timer ends; drift tips. Reward: DD, Rare kit.
   - Cone Gymkhana (Pipsqueak): drift around cone clusters inside marked zones in time. Reward: Parts Package.
   - Drift King Zones (your car): score thresholds inside judged zones; bronze / silver / gold. Reward: Gold, Roulette ticket.
   - Neon Night Run (Lumen): night-only route lit by neon; the Style Score of the active car's kit adds score. Reward: Rare kit.
   - Truck Drift (Ember / Hauler): drift a heavy vehicle through a course without tipping (yaw limit). Reward: Gold, Ember unlock.
   - Tier King Duel (your car): 1v1 against the boss of each tier; beat them to unlock their livery. Needs enough PR or a loaner (GDM-23). Reward: Gold, livery, a pink slip (GDM-24).
5. Quest data (goal, requirement, reward, parameters) lives in data/quests.json; special vehicle stats in data/special_vehicles.json.
Tunables: data/quests.json, data/special_vehicles.json

## Acceptance
- GIVEN a first clear
  THEN rewards are granted exactly once
- GIVEN a special vehicle
  THEN it cannot be chosen for career events

## Open questions
(none)

## Phase 8 implementation notes
- Cargo run: the boxes slide in the bed when the truck turns, brakes or takes a bump (only above 70% of its grip) and fall when they hit a side hard; a fallen box stays on the road. 5 and 6 boxes give two and three stars. Numbers: data/cargo.json; logic scripts/logic/cargo_bed.gd; tests/test_cargo.gd.
- Cones, passengers, cargo and zones are simple markers (flat disc plus a tall glowing beacon so they are visible from far away) on the existing placeholder tracks (circuit_loop, city_block).
- Liveries are recorded as unlocked and appear as extra colours in the garage paint row. Medal bonus: each medal level pays once per quest (data/quests.json medal_rewards, or a per-quest override).
