# Three new maps: progress

Maps: Prairie Junction, Ironhook Port, Patchwork Ridge. Also cars that can leave the ground,
dirt events open to every car, and four extras.
Sources: `docs/DRIFTLINE_Three_New_Maps_Mockup.html` (text sections only) and
`docs/DRIFTLINE_Three_New_Maps_Data.zip`.

## Parts

- [x] 1. Dirt for everyone
- [x] 2. Maps load and drive
- [x] 3. Tutorial on Prairie Junction
- [x] 4. Prairie Junction look
- [x] 5. Cars in the air
- [x] 6. Port look, part one
- [x] 7. Port look, part two
- [x] 8. Patchwork Ridge look and hazards
- [x] 9. Freight train and jump record
- [x] 10. Foggy mornings and crane loads
- [x] 11. Measure and finish

## Notes

1. Done. `Tyres.loose()` = road type with dust (gravel, dirt). Part 2 must give the line, rivals and ranked tyres the
   road type of a route with `road_stretches`. New medal boards: `tools/gen_medal_times.tscn -- missing=1`.
   `tests/test_dirt_for_everyone.gd` passes 6/6; the other edited tests run in part 11.
2. Done. Set files: `MapSet.of()`; stretches: `RoadTypes.cells()/route_road()`, `Track.route_road`. Light is held by
   `"hour"` in environments.json. No traffic and plain box buildings until parts 4, 6-8. New routes have no medal
   times until part 11, so `test_time_trial` "every board has a reference" fails until then.
   Bot runs: use `mode=sprint` on sprints (`mode=circuit` on any sprint spams a RaceProgress error, old maps too).
3. Done. Steps carry from_m/to_m; timeouts are a running clock (TutorialRule.window). 176 s + 3 s countdown.
4. - Part 4: set pieces come from scripts/maps/set_builder.gd (placed() joins PropPlacer.placed, so walls, drawing and smacks need no second path). New kits are in data/prop_kits.json; barn, grain silo and farmhouse were reused.
- Set smackables nearer than 0.9 m to the paved edge are moved out to it. Kits a set file names that do not exist yet are skipped.
5. - Part 5: scripts/logic/air_motion.gd (flight, also for ghosts and replays) and raised_roads.gd (lift, steel edges, safe respawn); numbers in physics.json "air". Ruleset ignores "air" for maps without raised roads or ramps, so no existing time-trial board is reset.
- Only raised roads and ramps launch cars: natural hills on existing maps would have launched them even at a 2 m tolerance. A sharp ramp-up crest can give a small hop at high speed.
6. - Part 6: scripts/maps/port_builder.gd draws the containers (ribbed within 120 m, one box per stack beyond), the stacks under the raised roads, steel decks, drop strips, JUMP boards and ramps. Stacks are walls via TerrainMap.stamp_buildings.
7. scripts/maps/port_builder.gd (shells, cranes, ships, parking); scripts/race/set_hazards.gd holds things that follow the race clock (forklift crossings; crane loads go here too). Port sprint traffic is data/traffic.json; only night_shift is a sprint. tests/test_port_shells.gd 5/5, bot night_shift finished 2nd of 4. Old noise: every traffic car logs a 'rear_wheels' meta error (was there before).
8. scripts/logic/road_wear.gd (potholes, studs, works; numbers in hazards.json potholes) and maps/ridge_builder.gd; set pieces in set_builder.gd. Rivals keep clear of works (hard) and steer round potholes (soft). Leaf piles of the set run on every event. tests/test_ridge_hazards.gd 8/8; bot finishes all five routes. Watch: fast potholes are 2 health each, a careless lap meets dozens.
9. scripts/race/set_train.gd (numbers: data/traffic.json train; sounds train_horn and crossing_bell from tools/gen_audio.py). scripts/logic/jump_record.gd (data/physics.json jump_record), best per tier in Profile.jumps. county_road_run times the train on the player, other routes get one every 95 s. tests/test_train_and_jumps.gd 7/7.
10. Morning fog: data/weather.json kind morning_fog + map_variant (30% on Patchwork Ridge), RidgeBuilder.fog_marks, wet leaf piles. Crane loads: crane_loads in the port set file (two spots on Night Shift / Steps road), SetHazards, numbers data/traffic.json crane_load; off in time trials. tests/test_fog_and_loads.gd 6/6.

11. Done 2026-12-27. Headless bot runs finish on all 15 new routes; the stops seen were wrecked rivals (hp 0) and short stalls a respawn cleared.
- 2026-12-27 (second session): the tests this work broke are fixed and pass (env_presets, landmarks, map_network, map_previews, smackables, prairie_look, ridge_hazards, props except the known city_apartment_05f). The rest waited for the handling-fix session's part 9 (see below).
- Full run 718/748. Not from this work: car rating, brake, top speed, camera, time trial boards and Parts.apply-on-null errors (the handling-fix session's part 9, in progress: it owns medals, ghosts, cars.json), and test_settings (steer_defaults).
- Draw calls about 175-270 on new maps (limit 150; existing maps 230-270). Triangles on High up to about 790k on Patchwork (existing maps 645-750k), under 400k on Medium.
- Watch: potholes plus walls can wreck rivals on Patchwork Ridge.
- 2026-12-27 (finished): medal times, ghosts and boards for the new routes are in (handling-fix session). Its full GUT run: 748 tests, 2 failures left, the known city_apartment_05f and test_ui_audit (trials screen off-screen at 19.5:9 and 21:9 in the full run, passes alone).
- Bot races finish on all 15 new routes. Harbour Circuit and The Steps did not at first: the cars run up to 20 m wide at one corner, so the lap did not count. Those two routes now have 24 m checkpoints (data/modes.json gate_half_by_route_m, tests/test_route_gates.gd).
- The limits of 150 draw calls and 400,000 triangles (High) are still not met, see above.

## To test by hand on the phone

- Prairie Junction: the tutorial from start to finish; the train at the crossing in County Road Run; frame rate on Main Street.
- Ironhook Port: each drop of The Steps (landing, camera, "Jump N m"); no way off the raised roads; respawn near a ramp; forklifts and crane loads; night readability.
- Patchwork Ridge: potholes slow and fast, with Street and Off-road tyres; a foggy morning (next corner readable, mirrors and signs visible); wet leaves; whether rivals get wrecked too often.
- Every map: a time trial (no fog, no loads), a rain or night event, the minimap and preview picture, frame rate on High and Medium.

## Planned answers used

Part 1, not covered by the prompt:
- Time trials lend everyone Sport parts. On a loose road a car standing on Off-road runs Off-road (new, spec quality);
  everyone else runs Sport. The weekly car stays on Sport.
- Rivals fit Off-road on gravel and dirt and stay on Street elsewhere, so tarmac balance is unchanged.
- Mara keeps the Falke (`king_car` in data/campaign.json); without the dirt rule she would have taken a Powerhouse.
- Dirt route tiers are now F to S. This changes dirt_rally.json, so old dirt best times show "old season".

Part 2:
- A route counts as loose (tyre hint, rivals, wear) when 45% or more of it is gravel or dirt (`route_loose_share` in
  data/modes.json). On Patchwork Ridge only Forest Loop does.
- No walls.json or road_types.json entries for the new maps: the defaults are right, and editing those files would start
  a new time trial season on every map.
- Police patrols can appear on all three new maps. No Police Pursuit events there.

- Part 4: power poles stand at least 6.8 m beyond the road edge (off_m 12 is from the road centre), so the 6 m scenery rule holds.

- Part 5: take-off only from built things (raised roads, ramps), never from natural ground.

## New ideas (not built)
