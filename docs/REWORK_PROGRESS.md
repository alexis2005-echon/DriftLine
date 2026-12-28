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
