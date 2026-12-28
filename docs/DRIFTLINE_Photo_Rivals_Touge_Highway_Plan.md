# DriftLine photo mode, rivals, touge duel, highway run and weather bonus: plan

Status: built on 2026-12-25. The rules that count are in the specs: GDM-25 (weather bonus), GDM-27 rivals, GDM-30 touge duel, GDM-29 highway run, UI-26 photo mode.

What came out different from this plan:
- "Pass Descent" is now called "Pass Climb" (its id stays). The driver names are the ones proposed here.
- Highway run is on Bay Circuit until the Tokyo map is in.
- Traffic rows are further apart at tiers C to S. At 45 m the gaps came too fast there.
- The Nervous mistake is stronger than the old ones: it runs wide and lifts for 1.2 s. The old mistakes cost next to no time, so nobody could have used them.
- The rival card is up for 3 s per new rival ahead (longer while a Nervous one feels pressure). All the time, it covered the corner warning.
- The third run of a tied duel is measured against its 13 m head start.
- The line-up stays 3 s on a fresh start, a tap skips it.
Mockup: `docs/DRIFTLINE_Photo_Rivals_Touge_Highway_Mockup.html` (open in a browser, works offline). Overview picture: the `.png` with the same name.

The pictures and clips in the mockup are the real game. The buttons, text and numbers on top are the proposal. The numbers in this file are the ones to build; all of them go into `data/*.json`.

## 1. What I found first

| Finding | Effect on this plan |
|---|---|
| `data/ai.json` already gives rivals five personalities. You cannot tell them apart: on three routes their times were within about 3% of each other and their lines within 0.4 m. No screen names them. | Section 4 makes them stronger and visible. It does not start from zero. |
| Defending only works at tiers A and S (`defend_tiers`). | Blockers defend at every tier. |
| "Pass Descent" climbs from 17 to 75 m. "Summit Run" goes down from 77 to 7 m. | The duel uses Summit Run. Rename or turn round Pass Descent (question 1). |
| Slopes have no effect on speed. | Downhill is a look, not a push. The duel does not depend on it. |
| Pursuit already has slow traffic (`scripts/race/traffic.gd`), but as fully simulated cars that keep to the middle of the road. | Highway run needs lighter cars that keep a lane. |
| The replay stores every car 20 times a second, and the results screen already takes one picture from it. | Photo mode builds on both. |
| Close up, the glowing headlight blocks float a little in front of the car. | Photo mode must fix this, section 3. |
| A bigger weather bonus breaks the economy target. | Section 7 has the tested numbers. |

## 2. Decisions I made for you

Change any of these before building.

| # | Topic | Choice in this plan |
|---|---|---|
| 1 | Who the rivals are | 10 named drivers, two per personality, made from the driver parts you already have |
| 2 | Duel format | Two runs. You chase, then you lead. The better total gap wins |
| 3 | Weather in duels and highway runs | Always clear, so a score means the same for everybody |
| 4 | Blind attack in duels | Works as it does now: hides you from the rival ahead, no speed |
| 5 | How a highway run ends | Only when the clock reaches zero. A crash costs time, it does not end the run |
| 6 | Who gets the weather bonus | Top three only. Weather stays automatic |

## 3. Photo mode (spec UI-26)

**Opens from:** a PHOTO button in the replay (pauses it), a tap on the picture in Results (opens at the best moment), and a camera button on the garage view.

| Control | Rule |
|---|---|
| Drag | All the way round the car, 2 to 64 degrees up |
| Pinch | 3 to 14 m from the car |
| Tilt | -15 to +15 degrees |
| Look | Natural, Sunset, Night, Mono, Film, Neon |
| Shape | 9:16, 4:5, 1:1, 16:9 |
| Background | Sharp or blurred |
| Text | Car and place, on or off |

1. The camera never goes under the ground, through a building or below 0.4 m.
2. On opening, the game plays the last 0.5 s before the chosen moment, so tyre smoke is in the air. `result_photo.gd` already does this.
3. Up close the headlight blocks are hidden and the lamp on the car itself glows.
4. The buttons are never in the picture. It is saved at the phone's full resolution.
5. The picture goes to the phone's Pictures folder. If the phone refuses, it stays in an album inside the game and a message says so.
6. The blur is off on Low quality.

**Build this first, as a small test on your phone: saving one picture.** Godot developers report mixed results when writing to Pictures on Android. If it fails, the album inside the game is the fallback.

Files: `scripts/race/photo_mode.gd`, `scripts/ui/photo_controls.gd`, `scripts/logic/photo_store.gd`, `data/photo.json`. Changed: `replay_player.gd`, `results_screen.gd`, `car_viewer.gd`.

## 4. Rival personalities (spec GDM-27, changes SYS-03)

| Type (name in `ai.json`) | What you see | Change to build | How to beat it |
|---|---|---|---|
| Blocker (`aggressive`) | Moves to your side once per straight | Defends at every tier, from 18 m away | Show one side, take the other. At night, lights off |
| Late braker (`late_braker`) | Late brake lights, runs wide at the exit | `brake_look` 0.7 to 0.55, then 2 m wide after hard stops | Turn in tight, pass on the inside |
| Show-off (`drifter`) | Long smoky slides | `drift_need` 0.75 to 0.5, 6% slower out of corners | Be on the power first |
| Cool head (`clean`) | Same clean line every lap | `consistency` 0.9 to 1.0, never defends | Your own speed |
| Nervous (`steady`) | A pressure ring fills when you stay close | New: 3 s within 12 m gives one mistake, then 8 s of calm | Stay on its bumper and wait |

These are starting values. They are right when:

- each type can be told apart without its name, by you, in a blind test of five short clips
- the five types still finish within 4% of each other over a race
- the AI soak test still finishes all races with no car stuck

**Where the player sees them**

1. **Line-up** during the loading screen: portrait, name, car, type and one line about them. No extra waiting.
2. **In the race:** the name tag shows the driver's name and type icon. Only the nearest rival shows the full tag.
3. **Results:** the leaderboard shows driver names instead of car names.

Drivers: Rafi Cruz and Bea Santos (Blocker), Theo Lang and Marco Bell (Late braker), Lena Voss and Ollie Tan (Show-off), Nadia Frost and Sam Osei (Cool head), Kip Moreno and June Park (Nervous). Names and looks go in `data/rivals.json`.

Rivals in one race are always different types, as in the game today. The same driver always has the same type, so players learn them.

## 5. Touge duel (spec GDM-30)

One rival, one mountain road, two runs. A run takes about 50 to 60 s at tier F and 40 to 50 s at tier C.

1. **Run 1:** the rival leads by 13 m and you chase. **Run 2:** you lead by 13 m.
2. The gap at the finish is the score. The leader gets it if the chaser stays behind. The chaser gets it if it is past.
3. The better total wins. Within 3 m, one more run.
4. A leader who is 80 m ahead wins the duel at once.
5. Catch-up help is off. The rival drives its real pace and its own personality.
6. The rival's PR is within 30 of yours, as in every race.
7. A wall hit costs speed as usual. A respawn counts as losing 20 m.
8. The gap bar at the top is the main display: green near a pass, red near 80 m.
9. Results show Run 1, Run 2 and the total one after another, then CONTINUE, REMATCH and REPLAY.
10. Pay: the event purse for a win, 30% of it for a loss.

**Why 80 m:** I ran 36 computer duels on both mountain roads. Final gaps went from 59 m past the rival to 97 m behind it, and only one passed 80 m. So the early finish is possible but rare. This is a small sample, and people will drive differently, so check it on your phone.

**Roads:** Summit Run now. On your new Irohazaka map, use "Upper Stacks" (2.1 km). "Leaf Fall Downhill" is 3.1 km, which makes two runs too long.

Files: `scripts/logic/touge.gd` (score, pure), `scripts/race/touge_rules.gd`, `scripts/ui/touge_card.gd`. Changed: `race_director.gd`, `race_hud.gd`, `results_screen.gd`, `data/modes.json`.

## 6. Highway run (spec GDM-29)

No rivals. The clock runs down, gates add time, traffic is slow, and passing close pays.

| Item | Value |
|---|---|
| Clock at the start | 30 s |
| Gate | Every 300 m |
| Time per gate | 300 m divided by (tier speed x 0.82), 3% less each gate |
| Tier speed, measured | F 25, C 31, S 34 m/s. Measure D, B and A the same way |
| Near miss | Centres 2.4 to 3.4 m apart sideways, you at least 6 m/s faster |
| Near miss points | 100 x combo, up to x5. The combo ends after 4 s |
| Distance points | 1 per metre |
| Touching a car | -3 s, -30% speed, combo lost |
| Traffic speed | 13 m/s |
| Rows of traffic | Every 45 m, in lanes 4.1 m left, middle, 4.1 m right |

1. Every row keeps at least one lane free, and two rows in a row never force a jump across all three lanes.
2. Traffic moves along the road on rails until it is hit. At most 12 cars exist. They reappear at least 160 m ahead, out of sight.
3. **Run length from the model:** a careful player gets about 2.5 to 3 minutes, a strong one about 3.3 to 4.
4. Three medals by score. They pay 100%, 70% and 50% of the event purse. Set the scores from 20 computer runs per tier.
5. The best score per road and tier is saved. This needs one new field, so it goes in after save v7 (SYS-07).

**Road:** Bayline Loop (4.3 km) on the new Tokyo highway map. Build it after that map. To test earlier, use Bay Circuit on Coastal.

**Watch the frame rate:** the City at night already draws about 158 calls against a limit of 150. This mode has no rivals, which frees some of that, but 12 traffic cars use it again.

Files: `scripts/race/lane_traffic.gd`, `scripts/logic/highway_score.gd`, `scripts/race/highway_rules.gd`. Changed: `race_director.gd`, `race_hud.gd`, `results_screen.gd`, `event_select.gd`, `data/modes.json`.

## 7. Bad weather bonus (adds to spec GDM-25)

| Weather | Bonus on place and drift money |
|---|---|
| Rain | +25% |
| Fog | +15% |
| Rain and fog | +60% |

1. Circuit and Sprint, for a top-three finish. XP and Gold do not change.
2. Choose event shows a small weather icon with the bonus on each route.
3. Results show the bonus as its own line. Outside the top three the line stays, with 0 and "Top three only".
4. The weather rules stay the same: automatic, saved until that race is finished, no picker.

**Tested with your economy simulation.** The target is 12 to 20 races for each new car.

| Rain / fog / both | Paid to | F | D | C | B | A | S | |
|---|---|---|---|---|---|---|---|---|
| none (today) | | 12.6 | 18.6 | 18.9 | 16.9 | 16.0 | 13.6 | in target |
| 40 / 20 / 80% | everyone | 11.5 | 16.9 | 17.6 | 15.2 | 12.3 | 11.0 | too fast |
| 40 / 20 / 80% | top three | 11.7 | 17.5 | 18.5 | 15.8 | 13.8 | 12.1 | too fast at F |
| 25 / 15 / 60% | everyone | 11.7 | 17.5 | 18.3 | 15.7 | 13.4 | 11.8 | too fast |
| **25 / 15 / 60%** | **top three** | **12.2** | **18.0** | **18.6** | **16.3** | **14.6** | **12.5** | **in target** |

The bonus does not fully pay for the time. In rain, rivals need 32% longer per lap at tier F, 45% at C and 49% at S. Paying more breaks the target, so the bonus is a reward for the challenge, not the fastest way to earn.

Files: `data/weather.json`, `scripts/logic/economy.gd`, `event_select.gd`, `results_screen.gd`.

## 8. Order to build

| Step | Package | Size | Needs |
|---|---|---|---|
| 1 | Weather bonus | Very small | Nothing |
| 2 | Rival personalities | Medium | Nothing |
| 3 | Photo mode, starting with the save test on the phone | Medium | Nothing |
| 4 | Touge duel | Medium | Step 2, so the rival has a character |
| 5 | Highway run | Large | Save v7 and the Tokyo highway map |

Another session has started save v7 (package 11.1). Steps 1 to 4 do not touch the save file, so they can run beside it.

## 9. Tests, kept small

- Weather bonus: pays for 3rd, not for 4th, nothing in clear weather
- Personalities: pressure fills only inside 12 m, one mistake, then calm
- Photo: the camera stays above the ground and outside walls on six fixed spots
- Touge: gap score for both runs, a pass, the 80 m finish, the 3 m tie
- Highway: near miss only between 2.4 and 3.4 m, combo and reset, every row leaves a lane free
- Economy simulation and AI soak test again after steps 1 and 2

## 10. Questions for you

1. "Pass Descent" goes uphill. Rename it to "Pass Climb", or turn the route round? **My pick: rename it.** Turning it round changes a race players may already know.
2. Are the ten driver names fine, or do you want your own?
3. There is already a car called "Touge" (tier D). Keep the mode name "Touge duel"? **My pick: yes.** The two never appear in the same list.

## 11. Extra ideas, not in this plan

- Slopes that push the car downhill and slow it uphill
- Story Kings that race you in a touge duel
- A share button for photos (needs an Android plugin)
