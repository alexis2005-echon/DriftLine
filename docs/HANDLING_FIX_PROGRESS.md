# Handling fix progress

- [x] 1. Photo mode opens by accident
  - Cause confirmed: `_on_tap` emitted `photo` at step 3. Removed; only the camera button opens it. UI-26 updated, 1 test added. Open: none.
- [x] 2. Tyre wear
  - Cause confirmed (unlabelled health bar over tyre text). Now CAR % and live TYRES % side by side; wear only from `VehicleSim.slide_m` (tyres.json `life_slide_m` 180, from AI average 211 m/race). Open: tyre type name no longer on HUD.
- [x] 3. Car body goes through fences and barriers
  - Cause confirmed (centre only). `VehicleSim._wall_pass` now sweeps the body (walls.json `body`); Bayline parapet, bridge rail and raised edge moved to their drawn faces. 2 tests. Open: the 6 points can miss something thin against the middle of a side.
- [x] 4. Invisible objects
  - Causes: closures solid 3 m deep (drawn 0.6), exit barriers 0..3 m (drawn 0.9..1.5), 3 m building cells wider than models and turned 90 degrees. All now solid only where drawn (`TerrainMap.wall_building`). Scan of all 55 routes: 0 undrawn. Open: lap reset checked by reading only.
- [x] 5. Car-to-car hits
  - Hitter/receiver in `CarCollision.resolve_all`, loss of control in `VehicleSim.lose_control` (walls.json `collision.hit`), HIT popup with stronger shake. Pursuit, tandem and traffic unchanged. Open: feel untested on a phone.
- [x] 6. Wheel and tilt steering
  - 70/16 degrees, dead 1.5/1, smoothing 0.04, curve, `CarModel.steer_rate` 10 for analog, stored in ghost head. Open: a saved value equal to an old default is taken as unchanged.
- [x] 7. Speed, torque, gears, sense of speed
  - `top_speed_kmh` per car, accel x0.6, uneven gears + torque curve + v² drag (`gearbox.gd`, physics.json); AI braking distance, brakes +25%, grip_lateral 17, drift_drag 7, distances for police/rubber band/curve arrow; `speed_sense` effects and wind loop. Open: feel on a phone; car PR order (test_car_rating) is re-measured in part 9.
- [x] 8. Camera angles on the new maps
  - Not reproduced headless: on all six maps the button shows and clicks, all five views give different poses, and along whole routes Chase and Close never come closer than 5 m (no map limit, no solid_top/camera_floor squeeze). One real gap fixed on every map: the camera button now also takes a second finger while the first steers. Test `test_camera_maps.gd`. Open: needs the phone, mode and map where it failed.
- [x] 9. Measure once and finish
  - Save version 14 with a one-time notice. Car PR re-measured (`rate_cars.py`: FIRST 15, PER_MPS 11, F tier 19; Komrad and Blackjack stay at 150 and 180 km/h, Komrad PR 115). King PR and event PR in campaign.json rescaled. Electric cars pull less at speed than in part 7.
  - 327 medal times and ghosts regenerated. The test driver now also tries the brake button, because without it 57 boards had no valid lap. Bot finished one route on each of the 12 maps with no script errors. Invisible-object scan: 0.
  - Full GUT run (748 tests, 12 failed). Fixed: nitrous and slipstream could push far past top speed; the chase camera let the speed gauge cover the car (look-ahead back to 11 m); settings defaults lacked `steer_defaults`; gymkhana goal 4,500; tests updated for the new brakes, pull and barrier face.
  - Not from this work, left as is: `test_props` (`city_apartment_05f` has 320 triangles, cap 300). `test_ui_audit` (trials screen wider than 19.5:9 and 21:9) failed in the full run and passed alone.
  - Open: medal times come from a script, so check by hand that they feel fair.

## New ideas (not built)
