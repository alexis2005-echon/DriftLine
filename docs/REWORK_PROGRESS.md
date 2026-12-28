# REWORK progress

- [x] **Part 1. Calculation fixes** (commit `50df2b9`)
  - Cause: `hazards.json`, `time.json` and `traffic.json` read during races; every car swept the walls and scanned all 740 parked cars each tick; strips, roadblocks and the police racing line built mid-race.
  - Changed: caches, wall pass skipped on clear road, opponents decide at 20 Hz, one-piece far cars, prebuilt hazards, at most 3 physics catch-up steps.
  - Measured (headless laptop, mean ms per tick, old to new, back to back): city 3.76 to 2.60, Bayline 3.67 to 2.42. Run in one earlier session against the first baseline: Ironhook harbour 8.55 to 5.66, forest 7.88 to 4.65. Rival lap times stayed close (one city rival 45.0 s to 51.9 s).
  - Police sprints after the change (mean / worst single tick): Bayline 5.23 / 44.1 ms (heat 2 worst 44.1), port 6.65 / 42.5 ms (heat 2 40.6, heat 3 42.5). The old numbers (4.74 / 13.9 and 9.47 / 38.4) came from a less loaded laptop, so the worst ticks are not comparable.
  - Finding: a human player never rebuilt the racing line on a pursuit turn; only the dev bot did. The real hitch there was the suspect route plus gutter line on one tick (now split over two).
  - Open: the suspect route rebuild alone can still take 7-17 ms on one tick.
- [x] **Part 2. Rendering policy** (stopped here; waiting for phone numbers)
  - Cause: presets had no draw budgets, `grass_density` never reached the map, port objects ignored quality.
  - Changed: budgets in `data/settings.json`, view distance on every object, far port stacks merged (1023 to 920 boxes), hidden columns under decks dropped, painted helicopter circle below High, automatic step-down with a 30 fps question, overlay shows ms, calls, triangles, 3D scale and step.
  - Checked: related tests; a short windowed race on the laptop at Ironhook on Low and High with no script errors. Not measured on a phone, and the look of the new distances and fog is not checked by eye.
  - Open: on that laptop sample Low used 156 draw calls (budget 100), High 175 (budget 200). Draw call and triangle budgets are shown, not enforced. The damage smoke emitter is still built on the first heavy hit.

## Ideas (not built)

- Split the suspect route rebuild over two ticks.
- Build the damage smoke emitter at load instead of on the first heavy hit.
- The unmerged `perf-flicker` branch has msaa and short shadow map changes that could be merged after phone testing.

## Police lag, step 2 (branch `police-lag`, not pushed, not merged)

Plan: `docs/POLICE_LAG_INVESTIGATION.md`. One commit per fix.

- [x] Bumper, damage smoke and gutter sparks built at load and warmed up; no more `rear_wheels` load error.
- [x] HUD lines and boxes batched, small parts trimmed on far cars.
- [x] Step-down shortens scenery 5% at a time and the fog follows.
- [x] LOD hysteresis; far props and parked cars now reach the fog (parked cars 220 / 350 / 500 m).
- [x] Coarse Low terrain stays fine under roads.
- [x] MSAA 2x with an Anti-aliasing switch.
- Laptop, police sprints after all fixes: Low 114-119 draw calls (budget 100), High 159-161 (budget 200); no script errors. Nothing checked on a phone or by eye.
- Not done: baked shader noise (changes the pattern, repeats every 64 units, cannot be compared headless) and fewer prop groups on Low (bigger chunks would pop more).

## Part 3, changed by the owner

- [x] Gauge only. No 1.3x top speed and no torque change: the car drives as before. The speedometer number gains a quarter of what the car gains, then closes the gap at 5 km/h per second, and drops with the car at once (`data/feedback.json` "gauge").

## After the first phone test (owner's choice)

- 3D resolution is 100% on every preset again (was 60 / 75 / 90%): the edges looked pixelated even with MSAA. Step-down may now lower it only to 85% before it moves on to effects, scenery and extras. This draws up to 2.8 times as many pixels as before on Low; frame rate not yet checked on a phone.
- [x] The cockpit dash is a speedometer too and still showed the real speed: it now follows the same rule (`SpeedGauge.Lag`). Checked in a headless bot race on `city:downtown_loop` (chase and cockpit); not seen on a screen.
