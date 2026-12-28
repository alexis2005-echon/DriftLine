# Big Rework progress

Plan: `docs/DRIFTLINE_Big_Rework_Plan.pdf`. Each part is about 1 hour. Work top to bottom.

## Step 1: Landscape and dialogs (PDF pages 5, 9)

- [x] 1.1 Project set to landscape 2340x1080; race controls and HUD laid out for landscape, both hands; portrait control layouts removed. Done: controls, HUD, project.godot, tests. Open: health and tyre readouts join the speed in step 3.
- [x] 1.2 Brake input (button, S / Down), 12 m/s2, reverse to 18 km/h from standstill. Done: button and keys, data/physics.json brake.*, recorded in ghosts. Open: per-part brake power in 2.2.
- [x] 1.3 Cameras: chase fov 46, back 10 m, height 4.6 m; other views, replay, photo mode, results picture. Done: chase, close, bonnet, bumper, cockpit, replay, photo mode, results picture, name tags. Open: look at the views on the phone; screen car previews come with 1.5.
- [x] 1.4 Story films (18) and race intros (3) framed for landscape. Done: overlay on a landscape canvas, shots narrowed by landscape_zoom 0.65 (data/cutscenes.json). Open: not looked at yet; watch a few films on the phone.
- [x] 1.5 Screens in landscape, group A: title, hub, garage, car select, shop, Kits and paint. Lists in two columns, car beside them. Done: splash, Race, Garage, Shop, Events rooms, car screen, Shop screen (parts, kits, paint, roulette). Driver room moves with 1.7.
- [x] 1.6 Screens in landscape, group B: events, story map, location map, rivals, quests, daily, time trial. Done: events (location map left, list right), story map, time trial (two columns), quest board (two columns of cards). Open: the rivals line-up is on the loading screen and moves with 1.7; the daily reward window comes with 1.8; look at the screens on the phone.
- [x] 1.7 Screens in landscape, group C: results, pause, settings, loading, driver editor, photo screen, tutorial overlays, every screen left. Done: results (board left, place, payout and buttons right), pause, settings (two columns), driver room and editor, loading line-up, photo tools at the right, pink slips side by side; the UI audit now walks these screens too. Open: look at them on the phone.
- [x] 1.8 Shared GameDialog with a queue: upgrade, buy, reward, not enough money, repair and tyres. Never in a race, never two at once. Done: scripts/ui/game_dialog.gd; parts, cars, kits and spins ask first; rewards for level up, first win, package, roulette and daily login; films and story cards hold the line too. Open: repair and tyres is built but nothing opens it until step 3; paint is free today, so it has no window and no "Don't ask again" tick until it or the rims cost something (3.4).
- [x] 1.9 "Fit parts" renamed "Customize performance"; layout check at 16:9, 19.5:9, 21:9; full GUT; specs. Done: renamed; the UI audit passes at all three ratios; full GUT 546 of 547 (the one failure is the known city_apartment_05f count); specs GDM-01, GDM-03, UI-02, UI-14, UI-21 updated and UI-27 added. Open: nothing was looked at on a screen; films, camera views and screens need a look on the phone.

## Step 2: Driving (PDF pages 6-8). Finish all before measuring.

- [x] 2.1 Handbrake ramps: slip_in 3.6/s from 25% to 100% in 0.3 s, slip_out 3.4/s from 30% to 100% in 0.3 s, 38 degrees. Done: ramps in data/physics.json drift.*, car_model.gd. Open: feel on the phone.
- [x] 2.2 Brakes part: 12 / 13 / 14 / 16 / 18 m/s2 (none, Budget, Sport, Pro, Drift Wizard); rivals use the same limits. Done: Parts slot Brakes, brake button and rivals use the car's limit, upgrade window shows the stopping distance. Open: none.
- [x] 2.3 Slopes: grade over 4 m ahead and behind, hill = clamp(0.9 * grade, -0.12, 0.12); rivals too, braking plans included. Pass Descent turned to go downhill. Done: physics.json slope.*, rivals plan braking with the grade; Pass Descent now falls 17 to 76 m. Open: drive it.
- [x] 2.4 Road types per road in map data; tyre x road grip table; season and weather on top, floor 45%. Done: data/road_types.json and tyres.json, tint, skid pitch and dust per road. Open: look at the road tints on the phone.
- [x] 2.5 Tyre types Street, Sport, Off-road, Drift replace the Tires part; save migration. Done: Tyres shop tab, save version 9 turns Tires parts into Sport sets, packages and roulette can give a spare set. Open: none.
- [x] 2.6 Measure once: car_pace.gd, rate_cars.py, campaign.json PR, gen_medal_times.gd; clear old best times and ghosts with a message. Done: car_pace, PR, campaign PR, 225 medal boards and ghosts, old times cleared with a message; quest q_truck_2 tip time 0.9 s. Open: one bot DNF in the pace run (Stampede, downtown_loop).
- [x] 2.7 Full GUT; specs. Done: full GUT 564 of 565 (only the known city_apartment_05f), specs GDM-04, GDM-05, GDM-36, SYS-01. Open: none.

## Step 3: Health, repairs, tyre wear, rims, setup (PDF pages 3, 7, 8)

- [x] 3.1 car_health.gd: 100 health, losses, performance steps, out at 0, rivals floor 15, modes with health off. Done: car_health.gd, data/health.json, steps apply at or under 50/30/10, damage overlay, smoke, sparks, HUD bar. Open: visuals not seen yet.
- [x] 3.2 Damage stays on the car; paid repair in garage, free patch to 40; save migration. Done: garage Repair button and free patch to 40. Open: none.
- [x] 3.3 Tyre wear, several sets per car, warnings, one-tap swap before a race. Done: wear, spare sets, warnings on car and event cards, repair and swap prompts before a race. Open: none.
- [x] 3.4 Rims (looks only) and Tyres tabs in Kits and paint. Done: data/wheels.json, Rims tab, tread look per tyre type. Open: look at rims on the phone.
- [x] 3.5 Car setup, four sliders; off in time trials and daily challenge. Done: data/setup.json, Setup tab, off in time trial and daily. Open: none.
- [x] 3.6 Prizes raised; economy_sim.gd gives 12-20 races per new car. Done: first prizes +10%, repair table kept at the plan's numbers; economy_sim passes all tiers (12.8 to 19.0 races per car). Open: none.
- [x] 3.7 Full GUT; specs. Done: same full run, specs GDM-35, GDM-37, CAR-02, UI-21. Open: none.

## Step 4: Traffic (PDF page 4)

- [x] 4.1 Eight models moved from docs/DRIFTLINE_Traffic_Models_Reference.txt into vehicle_models.gd. Done: eight models in vehicle_models.gd with tail lamps and indicators; wheels merged into the body to save draw calls; no jeepney outside City/Suburban, no bus outside City/Bayline. Open: look at them on the phone.
- [x] 4.2 One traffic system: lanes 3.6 m off centre, keep right, both directions, solid. Done: data/traffic.json, traffic_flow.gd + road_traffic.gd; old traffic.gd removed (its one test replaced in tests/test_traffic.gd). Open: Highway Run keeps its own lane traffic.
- [x] 4.3 Behaviours and chances, in races and pursuit. Done: following, stopping, overtaking, brake check, pulling over; rivals move over for oncoming cars. Open: watch it on the phone.
- [x] 4.4 Draw/triangle limits check; full GUT; specs. Done: triangles 200k to 256k, full GUT, GDM-33. Open: draw calls are over the limit of 150: sprint 162 (city, Bridge Run), pursuit 152, also with traffic off.

## Step 5: Police pursuit (PDF page 2; Free Roam Pursuit Plan for details)

- [x] 5.1 Health replaces the Takedown bar; bust_meter.gd and every closeness bar removed; last hit is the player's. Done: suspect health, slam, spikes and block damage in data/police.json. Open: feel on the phone.
- [x] 5.2 Free roam: start, suspect picks its way at junctions, escape rule, last seen point. Done: suspect_route.gd, suspect mark, minimap last seen point. Open: the extra suspect stages (boost, ramming) of the free-roam plan are not built; pursuit traffic is 5, not 12, because of draw calls.
- [x] 5.3 Suspect hunt event. Done: one suspect in free roam, clock and escape. Open: play it.
- [x] 5.4 Race pursuit event: four racers, stars per car taken down. Done: stars for 1, 3 and 4 cars. Open: play it.
- [x] 5.5 Story: 1-5 and 3-4 hunts; 4-4, 5-5, 6-5 race pursuits. Done: data/campaign.json. Open: difficulty with a real player (the bot takes 0 to 1 of 4).
- [x] 5.6 100 automatic hunts per map, no stuck suspect; full GUT; specs. Done: city and suburban 100 each, 0 stuck; specs GDM-09, GDM-31, GDM-32. Open: none.

## Step 6: Events (PDF pages 10, 11)

- [x] 6.1 Cargo run: Hauler pickup, six boxes with own box physics, 4 of 6 wins. Done: data/cargo.json, cargo_bed.gd, delivery_run.gd, pickup body, quests and story 2-2. Open: box fall speed tuned with a bot (5 m/s); feel it on the phone.
- [x] 6.2 Kings in touge duels: Ines (5-K, Leaf Fall), Dex rematch (7-1, Upper Stacks). Done: campaign type touge; the King drives a loaner-strength car at tier pace (modes.json touge.story_bonus). Open: check how hard it is on the phone (only a bot drove it).
- [x] 6.3 Rival grudges. Done: three steps in data/rivals.json, faster car, own paint, line on the line-up and tag, half a first prize at the top; save version 10. Open: see a line-up with a grudge on the phone.
- [x] 6.4 Tandem drift. Done: tandem.gd scoring, tandem_rules.gd, four roads in the event lists, medals, best score saved; closed circuit and summit score faster (they have fewer bends). Open: medals tuned with a bot only; try them on the phone.
- [x] 6.5 Daily challenge. Done: data/daily.json week, card in the Events room, lent car, runs pay nothing, seven days give a ticket and 20 Gold, clock check. Open: each day ran with a bot; try the card on the phone.
- [x] 6.6 Full GUT; specs. Done: full GUT 590 of 592; the two failures were the known city_apartment_05f and a film test for the new touge type, fixed with the story map's missing name and re-run. Specs GDM-10, GDM-27, GDM-30, GDM-38, GDM-39. Open: nothing was looked at on a screen.

## New ideas (not part of the plan)

- Draw calls: draw the race HUD's top bar as fewer pieces (it is about 27 of them).
- A teaching card for the first tandem run.
