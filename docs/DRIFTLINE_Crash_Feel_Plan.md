# DRIFTLINE Crash Feel Plan

**Date:** 2026-12-30 · **Status:** plan only, no game file changed
**Preview:** open `DRIFTLINE_Crash_Feel_Mockup.html` in this folder (works offline). It plays each hit under today's rules and the proposed ones.

**Goal:** hits look and feel like hits, and touching a rival no longer ruins your race or theirs.

---

## 1. What is wrong today

| You see | Cause in the code |
| --- | --- |
| **Forklift just falls down** | `SetHazards.tick()` turns it 1.4 rad in a single frame and freezes it. The speed and side of the hit are never used. Traffic forklifts do the same in `RoadTraffic.show_cars()`. |
| **Traffic: nothing happens** | `RoadTraffic.touch()` never moves the traffic car when you hit its nose or tail (`c.push` is set to 0). A side hit moves it 0.8 m. It gets no sparks, wobble or parts. You get one small shake, whatever the speed. |
| **Fast oncoming cars** | You are pushed out by 0.35 m per tick at most. From about 110 km/h that is too slow: your car sinks 1.5 to 4 m into the other one and carries on. |
| **Rival hit feels like a rock** | `hitter_loss: 0.75` removes 75% of your **whole** speed, and it already applies in full at 5 m/s (18 km/h) of closing speed. |
| **Rival pushed off course** | The rival gets a 45° kick, half of which turns its actual direction of travel, then 2 s at a quarter of its steering. |
| **Rival gets boosted** | The bounce is added to the rival's real speed, and it keeps it. |
| **Side contact feels random** | `resolve_all()` names the "hitter" from each car's total speed along the contact line. Door to door, that depends on which circles touch, not on who steered in. |

**The side-contact fault**, with you steering into a rival at 110 km/h. Only the starting position changes:

| Your start, relative to the rival | Your lowest speed | Rival's lowest speed |
| --- | ---: | ---: |
| 2.5 m behind | **53** | 98 |
| 2.0 m behind | 97 | **52** |
| Level | **52** | 98 |
| 0.5 m ahead | 98 | **52** |

**One earlier rule changes.** The 75% loss and the 2 s loss of control were built from your 27 December driving rules. This plan replaces both.

---

## 2. Target result

At 110 km/h, lowest speed in the seconds after the hit, with no steering:

| Hit | You now | You after | The other vehicle after |
| --- | ---: | ---: | --- |
| Forklift | 88 | 88 | Thrown, spins, grinds along on its side, spills its load |
| Traffic car, same way | 4 | 74 | Knocked out of the lane, spinning, stops with hazard lights on |
| Traffic car, oncoming | 63, partly through it | 72 | Thrown back and aside |
| Truck, bus | 4 | 27 | Rocks and stops; you slide off its side |
| Rival, from behind (86 km/h) | 28 | 94 | Shoved a little, wiggles, holds its line |
| Rival, side by side | 97, rival 52 | 108, rival 108 | Trades paint |

These figures come from a small copy of the collision rules, not from the game. The copy leaves out walls, hills and full rival AI. Step 1 confirms today's figures in the real code before anything changes.

---

## 3. The changes

### Step 1: Pin down today's faults

Add small tests to `tests/test_car_hits.gd` and `tests/test_traffic.gd` that show the faults: side contact at several offsets, a rear hit's effect on both speeds, and a head-on at 150 km/h. They fail now and must pass at the end.

### Step 2: Rival contact

Files: `scripts/logic/car_collision.gd`, `scripts/logic/vehicle_sim.gd`, `data/walls.json`

1. **Loss follows the closing speed, not your total speed.** You lose half of the exchanged speed, never more than 30% of your own.
2. **The car that is hit is moved, not sped up.** It gets a `shove`: extra movement that fades over 0.6 s. Its real speed and heading do not change, so there is no boost and no turn off the road.
   - Apply the shove before `_wall_pass()`, so walls still stop it.
   - Within 1.5 m of the road edge, drop the part that points outward.
   - Clear it on respawn.
3. **Slide off, do not stick.** On a nose-to-tail hit, you slip to the side you are already on and the rival slips slightly the other way.
4. **Smaller loss of control.** A 4° to 18° wiggle that turns only the body, with 0.2 to 0.8 s of softer steering.
5. **Correct hitter.** Nose to tail: the faster car behind. Side by side: the car with more speed *across the road* towards the other. About equal: half each.
6. **One crash per contact.** For 1 s after a hit, the same two cars only push apart. No second loss, damage or cue.

`collision.hit` in `data/walls.json`:

| Key | Now | New |
| --- | ---: | ---: |
| `hitter_loss` | 0.75 | removed |
| `max_loss` | - | 0.30 |
| `restitution` (hard hits only) | 0.35 | 0.10 |
| `scrub` (both cars) | 0.12 | 0.02 |
| `hard_mps` (full strength) | 5 | 14 |
| `kick_deg` | 45 | 4 to 18 |
| `kick_turn_share` (hard-coded 0.5 today) | 0.5 | 0 |
| `kick_rate` | 4 | 9 |
| `stun_s` | 2.0 | 0.2 to 0.8 |
| `steer_share` / `throttle_share` | 0.25 / 0.5 | 0.6 / 0.8 |
| `shove_s`, `shove_side_max_mps` | - | 0.6, 3.0 |
| `slide_hitter_mps`, `slide_hit_mps` | - | 4.5, 2.0 |
| `same_contact_s` | - | 1.0 |

Police cars in normal races follow the same rules. Police Pursuit and Tandem use the light bump path (`hard = false`) and stay as they are, because pursuit takedowns are balanced around it.

### Step 3: Traffic that reacts

Files: `scripts/logic/traffic_flow.gd`, `scripts/race/road_traffic.gd`, `data/traffic.json`

1. **Stop cars overlapping.** Push the player out by the full overlap and remove the speed going into the vehicle. This fixes the head-on fault.
2. **Give each kind a weight** in `kinds`:

| Kind | `mass` | When hit |
| --- | ---: | --- |
| hatch, sedan | 0.9, 1.0 | Knocked loose |
| suv, pickup | 1.3 | Knocked loose |
| van, jeepney | 1.4, 1.6 | Knocked loose |
| truck, bus, container truck | `solid` | Rocks, brakes, stays in place |
| forklift | `light` | Step 4 |

3. **Add a `LOOSE` state** next to `DRIVE`, `PASS` and the others. The car leaves its rail and slides with friction of 9 m/s². It spins 60° plus 9° per m/s of closing speed, hops slightly and is thrown out of your line. It stays inside the road edge.
4. **After it stops:** hazard lights and light smoke. Once it has stood for 8 s and is 40 m or more from the player, it returns to its path.
5. **You lose at most 35%** against a loose car. Against a solid one you stop hard, then slide off its side.
6. **Tell the rivals.** The knocked car's real position goes into `AiField`, so rivals steer round it.

### Step 4: Forklift crash

Files: `scripts/race/set_hazards.gd`, `scripts/race/road_traffic.gd`, `scripts/cars/vehicle_models.gd`

One function, `tip_pose(seconds_since_hit, hit_velocity, side)`, gives the whole movement. Crossing and traffic forklifts both use it.

| Time | What you see |
| --- | --- |
| 0 s | Freeze frame, sparks, metal clang. The pallet load bursts. |
| 0 to 0.45 s | Hops about 0.35 m and rolls onto its side, away from your car |
| 0.45 s to about 2 s | Grinds along the road, spinning, with sparks and scrape marks |
| Until it settles | Rocks twice and rests |

- It travels further the faster you hit it: about 21 m at 110 km/h.
- The model gets a pallet and five crates on its forks. The planks and crates reuse the `SmackFx` debris pool.
- Speed loss (20%) and health loss (4) stay the same.

### Step 5: Feedback that matches the hit

Files: `scripts/race/race_feedback.gd`, `scripts/logic/juice.gd`, `data/feedback.json`, `data/settings.json`

`_impact_fx()` takes the closing speed and picks one of three strengths. Rivals, traffic and police all use it.

| | RUB | HIT | CRASH |
| --- | --- | --- | --- |
| Closing speed | under 3 m/s | 3 to 9 m/s | over 9 m/s |
| Hit-stop | none | 0.05 s | 0.09 s |
| Shake (0.35 today) | 0.15 for 0.12 s | 0.6 for 0.28 s | 1.0 for 0.5 s |
| Sparks | 9 | 22 | up to the quality cap |
| Parts and smoke | none | 6 parts, 1 puff | 26 parts, smoke, skid marks |
| Sound (existing files) | `knock`, quiet | `wall_hit` | `wall_hit` + `metal_clang`, and the horn for traffic |
| Vibration | short tick | one firm pulse | double pulse |
| Sign on screen | small RUB | HIT | large CRASH |

- `camera_shake_max_m` goes from 0.6 to 1.0, or the CRASH shake is cut off.
- The **Low** preset has `spark_max: 0`, so those phones never see a spark. Give Low 6 sparks and 6 parts.
- Both cars get the sparks and the body wobble, not only yours.
- Reduced motion still turns off shake, hit-stop and wobble. Ranked races keep hit-stop off.

### Step 6: Replays

Position and heading are already recorded. Roll and hop are not, so a tipped traffic forklift is not shown lying down in a replay. Log each knock (time, vehicle, velocity, side) as `add_knock()` does for smackables, and draw the pose from that log.

---

## 4. Rules that stay the same

- Any contact still breaks the combo and ends a clean race.
- Health costs per hit stay the same. Total damage drops, because one crash no longer counts several times.
- Walls, smackables, crane loads and the train are not touched.

## 5. Checks

| Check | Pass when |
| --- | --- |
| Step 1 tests | All pass |
| `test_car_hits.gd` | Rewritten: it currently expects the 75% loss and the 2 s stun |
| `test_port_shells.gd`, `test_walls.gd` | Pass unchanged |
| Rear hit | The rival's own speed never rises. You keep at least two thirds of yours right after the hit. |
| Side contact, 15 offsets | Neither car loses more than 10%, wherever they touch |
| Head-on at 190 km/h | The cars never overlap by more than 0.3 m |
| Rival pack soak (`tests/soak/ai_soak.gd`) | Stuck cars and respawns no higher than before. Compare lap times too: rivals now lose less in contact and may get faster. |
| Phone, Low and Medium | No frame drop when three crashes happen together |

**Before starting:** `data/feedback.json`, `data/settings.json` and `scripts/car_controller.gd` have uncommitted changes. Commit them first.

## 6. Extra ideas, not in this plan

- Short slow motion on the first CRASH of a race
- Rubs under 3 m/s cost no health and keep the race clean
- Traffic cars that roll over at very high speed
- The same crash reactions in Highway Run and Police Pursuit
