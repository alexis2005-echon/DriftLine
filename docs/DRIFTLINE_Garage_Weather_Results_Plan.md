# DriftLine garage, driver, weather, night driving and results: plan

Status: built on 2026-12-25. The specs in `specs/` are the reference; this file is the original plan. What changed from it:

- Weather is automatic and saved per route until that race is finished. No picker. Rain with fog was added at 3%. See GDM-25.
- Blind attack gives no speed, points or nitro and has no time limit. Its only gain is that rivals lose sight of you. See GDM-15.
- Slingshot, blind attack and the headlights fade in and out instead of switching.
- Spec numbers: weather GDM-25, leaf piles GDM-26, headlights ENV-13, brake streaks ENV-14, roadside ENV-15, garage UI-23, driver UI-24, results UI-25.
- There is one Garage screen: your own cars stand in your room, a car for sale stands in the car shop.
Mockup: `docs/DRIFTLINE_Garage_Weather_Results_Mockup.html` (open in a browser, works offline). Overview picture: the `.png` with the same name.

The mockup shows look, timing and controls. The numbers in this file are the ones to build. All of them go into `data/*.json`.

## 1. What I found in the current code

| Finding | Effect on this plan |
|---|---|
| Distance fog is almost invisible. `world_env.gd` never sets `fog_density`, and Godot 4.8 defaults it to 0.01, which means 1% strength in depth fog. A test render confirmed it (Compatibility renderer; the game uses Mobile). | Rain and fog must set `fog_density = 1.0`. Clear weather stays as it is, so today's maps do not change look. |
| Headlights light nothing. `car_controller.gd` draws see-through cones and a flat patch 18 m long, with no light source. | Replaced by a real light, section 4. |
| The blind attack hardly pays. A surprised rival drops to 94% speed for 0.6 s. At 25 m/s that is 0.9 m. | New payoff, section 5. |
| Slipstream has no limit. Follow a rival for 10 s and you gain 19 to 29 m, just for sitting there. | New shape, section 6. |
| `Bush.glb` and `Decal_Leaves_Scatter.glb` are in the project but not used. | Used in section 7. |
| 99 building and prop positions are in the map data (`placements`), but the models were never made, so they are skipped. | Making them is the fastest way to more buildings, section 7. |
| The race replay already records every car 20 times a second. | It gives us the results picture without slowing the race, section 9. |

## 2. Decisions I made for you

Change any of these before building. The rest of the plan follows from them.

| # | Question | Choice in this plan |
|---|---|---|
| 1 | Does rain's 50% apply to grip and view, or only view? | Both. Grip x0.5 and view x0.5 |
| 2 | Who picks the weather? | The player, on the event screen: Clear, Rain, Fog |
| 3 | Which modes have weather? | Circuit and Sprint. Not Pursuit, quests, the tutorial or Test Drive |
| 4 | Are the three garage rooms unlocked? | All free from the start |
| 5 | What does "visibility when lights are off" mean? | You can still read your own car, you see less road, and rivals lose sight of you |
| 6 | Do rivals feel rain and leaves too? | Yes, same grip rules as the player |
| 7 | Which profile screen opens the character editor? | The Driver tab, because that is the profile in the game |
| 8 | Do clothes cost anything? | No, every option is free. Looks never change driving |

## 3. Garage rooms and car viewer (new spec UI-22)

**Rooms.** Three full rooms, closed on all sides, so the camera can go all the way round.

| Room | Look | Light |
|---|---|---|
| Home garage | Concrete floor, rug, roller door, pegboard tools, workbench, shelves | Warm, late afternoon |
| Tuner workshop | Dark brick, two-post lift, tyre rack, tool chests, hazard lines, neon sign | Cool white with orange and cyan |
| Skyline loft | Glossy floor with a reflection, glass walls, night city, trophies, sofa | Clean white strips |

The car shop gets its own bright dealer floor, so a car for sale never looks like one you own.

**Viewer controls**, the same in Garage, car shop and the Shop's Parts, Kits and Paint tabs:

| Action | Result |
|---|---|
| Drag | Orbit all the way round, 2 to 64 degrees up |
| Pinch | Zoom, 3.8 to 8.6 m |
| Front, Side, Rear, Top, Wheel | Camera glides there in about 0.4 s |
| Double tap | Back to Front |
| 5 s without touch | Slow turn. Off with Reduced motion |

**Build**
- New `scripts/ui/car_viewer.gd`: one viewer with orbit, zoom and presets. It replaces the preview code in `car_select.gd` and `car_stage.gd`. `Showroom` goes.
- New `scripts/ui/garage_rooms.gd` and `data/garage_rooms.json`: rooms built with `MeshBuilder`. One merged mesh per room, plus one for glowing parts and one for signs.
- `car_select.gd`: the 3D view fills the screen, with name, stats, car strip and buttons on a panel at the bottom. Two modes: **Garage** (owned cars) and **Car shop** (cars for sale, with price). Filters and paint swatches stay, above the car strip.
- `room_garage.gd`: the active car card is shown in the chosen room (still rendered once).
- `profile.gd`: new `garage_room`, default `home`. Old saves load without a migration step.
- The loft's reflection is a flipped copy of the car under a see-through floor. Off on Low.

**Limits:** room under 6,000 triangles, one shadow light on Medium and High, at most 3 small lights, and only one live viewer at a time.

### Driver character (new spec UI-24)

The player gets a low-poly person who stands beside the car in all three garage rooms. They are edited in the **Driver** tab.

**Driver tab.** The level card at the top becomes: character on the right, level, XP and next reward on the left, and a **Customize** button. Tier ladder, Kings, totals and Settings stay below it.

**Editor.** Large character on top (drag to turn), choices below. The camera moves to the part being edited.

| Part | Choices | Colours |
|---|---|---|
| Skin | | 6 tones |
| Hair | Short, Buzz, Spiky, Curly, Bob, Bun | 8 |
| Headwear | None, Cap, Beanie, Helmet | 8 |
| Face | None, Glasses, Shades, Mask | |
| Top | T-shirt, Hoodie, Jacket, Race suit | 8 |
| Bottoms | Jeans, Cargos, Shorts | 6 |
| Shoes | Trainers, Boots | 8 |

Rules
1. A choice shows at once. **Done** saves, Back leaves the saved look as it was.
2. A helmet hides hair and face items. A race suit covers the legs, and the Bottoms tab says so. The hidden choices are kept.
3. A new game starts with a ready-made look, so nobody has to use the editor.
4. In the garage the character stands beside the car and never between it and the camera. When the player orbits, they fade out and back in at a free spot. They are hidden in the Wheel close-up and straight from above.
5. They breathe, shift weight and look around. They stand still with Reduced motion.
6. They are not in the car shop, the Shop tabs or races.

**Build**
- New `scripts/logic/driver_look.gd` (pure): the choices, default look, and checks for unknown values. Choices live in `data/driver.json`.
- New `scripts/ui/driver_model.gd`: builds the person from simple parts, as in the mockup's `driver.js`. Four moving parts (body, head, two arms), so it needs no skeleton or animation files.
- New `scripts/ui/driver_editor.gd`: the editor. Option pictures are rendered once each, like the car cards.
- `room_driver.gd`: level card with the character (rendered once, not live) and the Customize button.
- `car_viewer.gd`: places the character. The Skyline loft reflection includes them.
- `profile.gd`: new `driver_look`. Old saves get the default look without a migration step.

**Limits:** at most 5,000 triangles and 5 draw calls (the mockup person uses 3,100 by default and 5,000 at worst). One character on screen at a time.

## 4. Lights at night (change ENV-07, new ENV-13 and ENV-14)

**Headlights that light the road (ENV-13)**
- Two shadowless `SpotLight3D` on the player's car: reach 85 m, soft edge, low beam. They light road, curbs, signs, bushes and rivals.
- The cones stay only as a faint haze, at about a quarter of today's strength.
- Rivals keep a cheap glow on the road. It must follow the road surface, because today's flat patch cuts into hills.

| Quality | Player | Rivals |
|---|---|---|
| Low | 1 light, 60 m | Glow only |
| Medium | 2 lights | Glow only |
| High | 2 lights | Real light on the nearest 2 |

**Brake light streaks (ENV-14)**
- A thin red ribbon trails from each tail lamp while a car brakes. The player brakes with the handbrake.
- Up to 6.5 m long, fading along its length, gone about 0.4 s after release. Full strength at night, 40% by day.
- New `scripts/vfx/light_streaks.gd`: one mesh for all streaks, so one draw call. Player and 2 nearest rivals on Medium, all cars on High, off on Low.
- Lamp positions come from the tail lamp surface of each car model, so all 69 cars work without hand tuning.
- The replay already stores braking, so streaks show there too.

## 5. Blind attack rework (change GDM-15)

| | Now | New |
|---|---|---|
| Time until hidden | 1.5 s | 1.0 s |
| How long lights can stay off | No limit | 8 s, shown as a ring on the headlight button. Refills in 12 s with lights on |
| Your car | Black, with a cyan ring on the road | Soft moonlight edge on the body. The ring goes |
| Your view | Same as with lights on | About 130 m |
| Surprised rival | 94% speed for 0.6 s (0.9 m) | 88% speed for 1.0 s (3.0 m at 25 m/s) |
| Reward for the pass | None | "Blind attack" banner, +400 drift points, +20% nitro |
| Risk | None | Any wall hit or bump turns the lights on and empties the ring |

Rules
1. The pass counts when a rival that has lost you ends up at least 6 m behind you. Once per rival every 20 s.
2. When the ring is empty, the lights come on by themselves. They cannot go off again below 25%.
3. With lights on, your car keeps a fainter version of the same edge light, because it is nearly black today.
4. "Sees you" and "Lost you" stay as they are.

Build: new `scripts/logic/blind_attack.gd` (pure, no nodes), `ai_racecraft.gd` (surprise numbers), `drift_scorer.gd` (`add_bonus`), `car_controller.gd`, `touch_controls.gd`, `race_hud.gd`, `data/ai.json`.

## 6. Slipstream nerf and rework (change GDM-19)

Following closely now **charges** a tow. The payoff comes when you **pull out**.

| | Now | New |
|---|---|---|
| Zone behind the rival | 5 to 20 m, 1.8 m to each side | 4 to 12 m, 1.2 m to each side |
| Lowest speed | 54 km/h | 65 km/h |
| Time to fill | 0.6 s | 1.5 s |
| While following | Top speed +8%, thrust +3 | Top speed +3%, thrust +1 |
| After leaving | Bonus fades in 1.3 s | **Slingshot** at full charge: top speed +5%, thrust +4, for 1.2 s |
| Wait before the next one | None | 4 s |
| While drifting | Works | Does not charge |

Metres gained over a car with no tow, from the game's own `car_model.gd`:

| Time following | Tsubame (F) now / new | Ryujin (B) now / new | Kamui (S) now / new |
|---|---|---|---|
| 3 s | 4.4 / 1.7 | 5.8 / 2.2 | 6.4 / 2.5 |
| 6 s | 10.4 / 3.9 | 14.1 / 5.3 | 15.4 / 5.8 |
| 10 s | 19.0 / 7.1 | 26.4 / 9.9 | 28.9 / 10.9 |

That is about 62% less. Nitro and slipstream top speeds still never multiply, and a hit still clears the charge.

## 7. Roadside: bushes, trees, buildings (new ENV-15)

Bushes need a new `verge` layer in `prop_placer.gd`, because today every prop must stay 6 m off the road. The verge layer starts 3 m off the edge, behind the guardrail line (2.5 m). Corner views stay clear: nothing on the inside of sharp corners.

| Map | Bushes at the road | Trees per km2, now to new | Buildings and big props |
|---|---|---|---|
| City | Planters and trimmed bushes, every 14 m | 90 to 160 | 12 corner shops, 6 kiosks |
| Suburban | Round bushes, every 7 m | 1,020 to 1,150 | 36 garden pieces already placed, 14 houses, 6 shops |
| Coastal | Dune shrubs, every 9 m | 420 to 600 | 12 already placed (seafood shacks, jetties, boats), 10 beach shops |
| Mountain Pass | Ferns and low shrubs, every 9 m | 660 to 800 | 14 already placed (log cabins, tea house, rocks, logs), 4 more cabins |
| Dirt Rally | Dry scrub, every 8 m | 480 to 600 | 28 already placed (farmhouses, silos, tractors, bales), 2 barns |
| Closed Circuit | Low hedges, every 12 m | 180 to 260 | 9 already placed (pit building, control tower, tents), 2 grandstands |

- "Already placed" means the position is in the map data and only the model is missing. That is 18 low-poly kits to make, each under 300 triangles.
- New buildings stand at least 12 m from the road edge. In City, Suburban and Dirt Rally there is no guardrail, so they also need a collision footprint like today's buildings. Bushes never block a car.
- Low draws 40% of the bushes, Medium 70%, High all.
- The existing limits stay: under 150 draw calls and 400,000 triangles on screen. If a map goes over, bushes are cut first.

## 8. Leaf piles, rain and fog

**Leaf piles (new GDM-23)**
- 5 to 8 piles per route, on the outer 2 m of the road, at fixed spots per map in `data/hazards.json`. Dry leaves on most maps, palm leaves on Coastal, cut straw on Dirt Rally.
- Driving over one: grip x0.5 for 0.6 s, a short body wobble, a burst of leaves and a "Low grip" note.
- In the simulation, a car holding an arrow at top speed runs 3 to 4 m wider. That is enough to feel, not enough to end a race.
- Piles do not slow the car, break the combo or cost the clean race bonus. Never within 60 m of the start or on the racing line. One pile can only trigger once every 2 s per car.

**Weather (new GDM-24)**

| | Clear | Rain | Fog |
|---|---|---|---|
| Grip | 100% | 50% | 100% |
| View by day (City) | 560 m | 280 m | 140 m |
| View by night (City) | 440 m | 220 m | 110 m |
| Look | As today | Rain streaks, wet dark road, puddles, spray behind cars | Pale flat sky, soft lamps |

- View is the distance where the fog hides everything. The Clear numbers are the fog distances already written in `environments.json`; today you see even further, because that fog barely shows. Each value uses the map's own fog distance, so other maps differ a little. It is the same on every quality level, so nobody sees more on a cheaper setting.
- Lights off in fog or rain uses the shorter of the two view distances.
- The rain look reuses the wet road and puddles already in `road.gdshader` (`damp`). Rain streaks are one draw call: 300 on Low, 700 on Medium, 1,300 on High.
- On dirt, rain stops at 45% grip, because dirt already starts at 75%.
- The event screen gets a Weather row above the tier picker. The choice is saved with the last event.

**What 50% grip does to the cars**, measured with `car_model.gd`:

| | Tsubame (F) dry / rain | Ryujin (B) dry / rain | Kamui (S) dry / rain |
|---|---|---|---|
| Tightest held drift, radius | 7 m / 14 m | 8 m / 15 m | 9 m / 18 m |
| Road needed for a 90 degree drift from top speed | 23 m / 35 m | 32 m / 50 m | 33 m / 52 m |
| Turn radius with arrows only at speed | 59 m / 118 m | 110 m / 220 m | 121 m / 242 m |

The tightest corners in the maps have a 14 m radius on a 14 m wide road. So rain is playable but hard: players must start drifting about 50% earlier, and fast cars need the full road width in the sharpest corners. If your phone test feels unfair, change `rain.grip` from 0.5 to 0.65. Nothing else needs to change.

Build: `car_model.gd` and `vehicle_sim.gd` get one `grip_mult` (weather x leaves), also given to `ai_driver.gd` so rivals slow down for corners in rain. New `scripts/logic/weather.gd`, `data/weather.json` and `scripts/vfx/rain.gd`. Changes in `env_preset.gd`, `world_env.gd`, `event_select.gd` and `race_director.gd`.

## 9. Results screen (new UI-23, replaces the race part of UI-06)

| Time | What the player sees |
|---|---|
| 0.0 s | The picture of your best moment, moving very slowly. Your place lands |
| 0.5 s | **Time**, then **Score**, then **Best speed**, each counting up, 0.4 s apart |
| 4.6 s | Place shrinks to the top, stars pop, the leaderboard slides in from last to first, your row in orange |
| 5.3 s | Drift Dollars and XP. A level-up card shows here when earned |
| 6.7 s | **Continue**, **Restart** and **Replay** ease in below the leaderboard |

- A tap jumps to the next step, so a player in a hurry needs 3 taps. Reduced motion shows everything at once.
- Tapping the Drift Dollars line opens today's full breakdown (place, drift, first win, clean race). Nothing is lost.

**The picture**
1. During the race, `best_moment.gd` remembers the 1-second window that earned the most drift points. Without a drift, it takes the moment of top speed.
2. After the finish, the cars are set back to that moment from the replay recording. Smoke runs for half a second, hidden behind the finish banner.
3. A low camera in front of the car takes one picture without the HUD. It checks three angles and uses the first where nothing blocks the car.
4. Then the 3D view stops, which also saves battery. The picture is not stored.

The light is that of the finish, not of the moment itself. The difference is small unless the race crossed sunset.

**Leaderboard times.** Rivals still driving when you finish get an estimated gap: distance left divided by their average speed. It is marked with "about".

**Other modes.** Pursuit gets the picture and the same steps with its own numbers, and no leaderboard. Quests and the tutorial keep today's simple card, because they have no recording.

Build: `results_screen.gd` (race part rewritten), new `scripts/logic/best_moment.gd` and `scripts/race/result_photo.gd`, `race_director.gd`, `vehicle_sim.gd` (`best_speed`), timings in `data/feedback.json`.

## 10. Build order

Each step can be tested on the phone and committed alone.

| Step | Work | Phone check |
|---|---|---|
| 1 | Headlights, night edge light, brake streaks | Can you read the road at night? Frame rate at night on Medium |
| 2 | Slipstream and blind attack | Do both feel worth using, but not needed? |
| 3 | `grip_mult`, rain, fog, weather picker | One rain race on Switchback Loop and one with a tier S car |
| 4 | Leaf piles | Do you notice them in time? |
| 5 | Bushes, trees, 18 building kits | Frame rate in City and Suburban |
| 6 | Results screen and picture | Does the picture show the car clearly on all 6 maps? |
| 7 | Car viewer and garage rooms | Drag and pinch, loading time of a room |
| 8 | Driver character and editor | Every choice is readable at phone size, and the look is still there after a restart |

Two other open jobs touch the same files:
- **Car kits plan:** do it before step 7, or the viewer's kit code gets written twice.
- **New race HUD layout:** the mockup shows the earlier button layout. Steps 2 and 3 only add a ring, a banner and a chip, so they fit either layout.

The project has many uncommitted changes from other work (HUD, matchmaking, pink slips, settings, `profile.gd`). Commit them before starting. The grip and slipstream numbers here use the uncommitted steering values in `data/physics.json`.

## 11. Tests

Small and headless, one file each:
- `test_blind_attack.gd`: hidden after 1.0 s, 8 s limit, one reward per pass, a hit empties the ring
- `test_slipstream.gd` (update): zone, charge, one slingshot, 4 s wait, never multiplied with nitro
- `test_weather.gd`: view and grip values per map, same on all quality levels, clear weather unchanged
- `test_hazards.gd`: piles off the racing line and away from the start, grip returns to exactly 1.0
- `test_results.gd` (update): best moment choice, estimated gaps, step order, tap to skip
- `test_props.gd` (update): verge distance, clear corners, budgets
- `test_driver_look.gd`: old save gets the default look, unknown values fall back, a saved look loads again, never stands between camera and car
- One headless rain race per map: every rival finishes without a respawn

## 12. Extra ideas, not in this plan

- Bonus Drift Dollars for racing in rain or fog
- Unlocking garage rooms by level or with Gold
- Random or changing weather during a race
- Saving or sharing the results picture
- Rivals using slipstream and blind attacks against you
- Earned outfits (Kings, trophies, story), or a clothes shop
- Poses, body shapes, and a name on the character
- The character on the results picture or podium
- Tapping the character in the garage to open the editor
- Street lamps that reveal you during a blind attack
