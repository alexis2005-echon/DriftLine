# Controls and Parts progress

Plan: `docs/DRIFTLINE_Controls_Parts_Plan.pdf`. Each part is about 1 hour. Work top to bottom.

Started 2026-12-26 on the user's word while `BIG_REWORK_PROGRESS.md` still had open parts
(4.4, 5.1-5.6, 6.5, 6.6) and a second session was working in this folder.

## Step 1: Parts and driving (PDF pages 4-6). Finish all before measuring.

- [x] 1.1 Six slots and their numbers in data: engine, transmission, suspension, brakes, turbo, nitrous; save version raised and migration. Done: parts.json, physics.json gearbox/turbo/nitrous, save v11. Open: Turbo and Nitrous count half each toward PR so a full set rates as before.
- [x] 1.2 Gearbox: gearbox.gd used by CarModel; top speed bonus; electric cars; engine sound uses the same gear and revs. Done. Open: none.
- [x] 1.3 Turbo: automatic spool and extra thrust. Done: in gearbox.gd. Open: none.
- [x] 1.4 Nitrous: nitrous.gd replaces boost_meter.gd; shots, one tap one shot, no refill; tutorial lends a part. Done. Open: none.
- [x] 1.5 Rivals and suspects use limited shots and spread them over the race. Done: rivals get the same Nitrous part as the player (like brakes); suspects a Pro one (ai.json flee.nitrous_tier). Open: watch rivals use it.
- [x] 1.6 Tyres: quality adds road grip, not grip stat points; Drift tyre life; no PR for Drift quality. Done. Open: none.
- [x] 1.7 Shop, garage, upgrade window, packages, roulette and quests show the six slots and real numbers. Done; loaners get Sport Turbo and Nitrous; "Boost" stat reads "Nitrous". Open: look at the shop and garage on the phone.
- [x] 1.8 Measure once: car_pace, rate_cars.py, campaign PR, medal times, economy_sim; clear best times and ghosts with a message; full GUT; specs. Done: ratings, King PR, time trial boards updated; economy 12.8-19.0 races per car. Open: none.

## Step 2: Speedometer and sounds (PDF page 4)

- [x] 2.1 SpeedGauge: rev bar, gear number, speed, turbo bar; cockpit dashboards show gear and revs. Done. Open: look at it on the phone.
- [x] 2.2 Nitrous button: ring split per shot. Done with 1.4. Open: none.
- [x] 2.3 Sounds in tools/gen_audio.py: shift clunk x3, turbo whistle, blow-off, nitrous hiss, empty click. Done. Open: listen on the phone and tune volumes (feedback.json audio.drive).
- [x] 2.4 Full GUT; specs. Done. Full GUT 2026-12-26: 624/630, then the one failure of this plan (a literal colour) fixed. Open, not from this plan: city_apartment_05f (known), test_badges and 3 tests in test_touch_scroll (car-maker badges being added by the other session).

## Step 3: Control types (PDF page 2)

- [x] 3.1 Setting control_type (tap, wheel, tilt), one steer value in RaceInput.poll(), 127 steps, ghosts. Done: steering.gd, race_input.gd. Open: none.
- [x] 3.2 Wheel control and its settings. Done: with "follow the thumb" the thumb lands on top of the wheel; wheel size is set in Edit layout. Open: try it on the phone.
- [x] 3.3 Tilt control, sensors, calibration, pause "Set centre", brake moves left. Done; sensors on in project.godot. Open: untested on a real sensor; check both landscape directions.
- [x] 3.4 Tutorial asks the type once and shows matching hints; full GUT; specs. Done: picker, hints, specs, full GUT (see 2.4). Open: none.

## Step 4: HUD editor (PDF page 3)

- [x] 4.1 Layout maths: offsets from anchors in ControlLayout units, applied in fit(); save and cloud save; 16:9, 19.5:9, 21:9 tests. Done: anchors are the four corners and the top and bottom middles (side middles pulled the button stack apart on wider screens). Cloud save is still a stub; layouts ride in the save. Open: none.
- [x] 4.2 Editor screen: drag, size, visibility, Reset, Mirror, Save, Test drive, overlap and safe area check. Done: hud_editor.gd. Open: the check does not count the pause button or top race bar.
- [x] 4.3 Full GUT; specs. Done (see 2.4). Open: none.

## New ideas (not part of the plan)
