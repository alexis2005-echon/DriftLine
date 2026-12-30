# DriftLine Critique Criteria

Use this to judge the whole game: first minutes, driving, race logic, rivals, UI, maps, modes, story, economy, looks, sound, speed, safety and release. It has **18 areas and 179 checks**, of which **35 are critical (★)**.

- Standards come from the game's own specs, data files and your past decisions.
- Standards marked **†** are proposed targets. Change them if you disagree, before scoring starts.
- This file holds no scores. Scores go in a copy of the sheet in section 5.

## 1. How to run a critique

Every check names how it must be tested. A check tested another way is marked NT (not tested).

| Test | Who | What it can prove | Checks using it |
| --- | --- | --- | ---: |
| **Code** | Claude Code | Rules, numbers, data, automated tests. It cannot prove feel, looks, sound or phone speed. | 68 |
| **Phone** | You | Feel, looks, sound and speed, on the Nubia Neo 5 5G and the Tecno Spark 20 | 128 |
| **New player** | 5 people who never played it | Whether things are understood. Watch and stay silent. | 26 |

When a check lists two tests, do both. The lower score counts.

1. Write down the build version, date, phones and quality setting.
2. Run the Code checks, then the Phone checks, then the New player checks.
3. Judge only what is in the build. Plans do not count.
4. Test at least one route per map, one car per tier, and all three control types.

## 2. Scoring

| Score | Meaning |
| ---: | --- |
| **0** | Broken, missing, or works against the player |
| **1** | Works, but a normal player would notice the problem |
| **2** | Meets the standard as written |
| **3** | Clearly better than the standard. Needs a written example. |
| **NT** | Not tested. Leave it out of the maths, and never guess. |

- **Area score** = points earned ÷ (3 × checks tested) × 100. Meeting every standard gives 67.
- **Critical cap:** a ★ check at 0 limits its area to 30. A ★ check at 1 limits it to 55.
- **Coverage:** an area with less than 70% of its checks tested is "provisional".
- **Game score** = each area score × its weight, added up, ÷ total weight of the areas scored.

| Game score | Reading |
| ---: | --- |
| 0 to 39 | Not ready to show |
| 40 to 54 | Playable, for close testers only |
| 55 to 66 | Good base, with visible weak spots |
| 67 to 79 | Meets its own standard, ready for the public |
| 80 and up | Stands out among mobile racers |

**Release gate, separate from the score.** The game is ready for the public only when:

1. No ★ check is at 0 or NT.
2. No area is under 50.
3. No S1 or S2 problem is open.

## 3. How to write a problem

Every score of 0 or 1 needs one entry. No entry, no low score.

| Field | What to write |
| --- | --- |
| Check | Area and number, such as `DRIVE-2` |
| Severity | **S1** crash, lost progress or race cannot finish. **S2** hurts most players or most races. **S3** noticeable, but the player can live with it. **S4** small polish. |
| Where | Map, route, car, screen, phone and quality, or file and line |
| What happens | What you saw, and what should happen |
| Proof | Video, screenshot, log, number or test name |
| Repeat rate | Such as "4 of 5 tries" |
| Player effect | One sentence, from the player's side |
| Fix direction | One sentence, no code |

Rules for a fair critique:

- Report what was seen, not what the code seems to intend.
- Keep opinion apart from fact. Write "Opinion:" first.
- One problem, one entry. If it affects several checks, list them in the same entry.
- Name the best three things as well, so that fixes do not damage them.

## 4. The criteria

### START: First ten minutes and tutorial (weight 6)

*Does a new player understand the game and want a second race?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| START-1 | ★ **Control choice** | The game asks once how to steer (arrows, wheel, tilt), and every hint matches the answer | Code, Phone |
| START-2 | ★ **Learn by doing** | A new player steers, drifts, holds a combo, drifts a corner and fires nitrous with no help from you | New player |
| START-3 | Length | Tutorial ends in under 3 minutes, and no step can stall it | Code, New player |
| START-4 | Hint wording | Each hint is short enough to read while driving, one at a time, clear of the road and the thumbs | Phone |
| START-5 | Handbrake timing | After the corner step, the player can say when to pull and when to release | New player |
| START-6 | Skip and reward | Skip works any time after a prompt, the tutorial never returns by itself, the reward pays once | Code |
| START-7 | Later lessons | Brake, tyres, damage, gutter, headlights, PR, parts and repair are each explained once, when first needed | Code, New player |
| START-8 | Hand-off | After the tutorial one highlighted button leads to the first upgrade, then the first race | Phone, New player |
| START-9 | First win feeling | The first normal race is finished without being wrecked, lost or lapped † | New player |
| START-10 | Pull | Asked "one more race?", at least 4 of 5 new players say yes † | New player |

### DRIVE: Driving and drifting (weight 11)

*Is moving the car fun even with no race on?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| DRIVE-1 | ★ **Drift start** | Handbrake plus steering opens the slide smoothly: no sudden snap out | Phone |
| DRIVE-2 | ★ **Drift exit** | On release the car is straight within 1 second and does not whip back or keep sliding | Phone |
| DRIVE-3 | Drift hold | A slide can be held as long as wanted and swung side to side without the car stopping | Phone |
| DRIVE-4 | Grip driving | Without the handbrake the car only grips; steering alone never starts a drift | Code, Phone |
| DRIVE-5 | Speed sense | Speed feels fast but controllable at each tier, and the number on the gauge matches the feeling | Phone |
| DRIVE-6 | Acceleration | Speed builds through the gears without an instant jump to top speed; shifts are felt | Phone |
| DRIVE-7 | Braking | The brake is strong enough to save a corner, and reverse works from a standstill | Phone |
| DRIVE-8 | Car contrast | Import, Powerhouse, Touring and Electric cars are told apart by feel alone † | Phone |
| DRIVE-9 | Upgrade contrast | Fitting one part of each type gives a difference the driver can feel, not only a higher PR | Phone |
| DRIVE-10 | Road and tyre contrast | Tarmac, worn road, cobble, gravel and dirt feel different, and the right tyre clearly helps | Phone |
| DRIVE-11 | Slopes and jumps | Hills change speed by a fair amount; landings do not throw the car off line | Phone |
| DRIVE-12 | Body motion | Roll, squat, dive, wheel spin and front-wheel steering match what the car is doing | Phone |

### CTRL: Controls and camera (weight 6)

*Do the thumbs and the eyes ever get in the way?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| CTRL-1 | ★ **No missed input** | Steering, handbrake and nitrous pressed together all register, every time | Code, Phone |
| CTRL-2 | ★ **Thumb comfort** | Three races in a row cause no cramp and no accidental press † | Phone |
| CTRL-3 | Tap steering | Small corrections are possible; arrow size and gap suit both small and large hands | Phone, New player |
| CTRL-4 | Wheel steering | Turns far enough, returns to centre, and does not fight the thumb | Phone |
| CTRL-5 | Tilt steering | Centre is set at the countdown, can be reset in pause, and does not drift off | Phone |
| CTRL-6 | HUD editor | Move, resize, mirror, save and reset work; overlaps are blocked; the layout survives a restart | Code, Phone |
| CTRL-7 | Chase camera | The next corner is always visible, including in a full slide | Phone |
| CTRL-8 | Other views | Close, hood, bumper and cockpit never clip into the car, walls, tunnels or cliffs | Phone |
| CTRL-9 | Pause and focus | A pause, call or lost focus releases every button; nothing stays pressed on return | Code, Phone |

### RULES: Race rules and logic (weight 8)

*Is the result always correct, and does the player know why?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| RULES-1 | ★ **Correct finish** | Place, lap count and time are right at the line, also in a photo finish and after a respawn | Code, Phone |
| RULES-2 | ★ **Checkpoints** | A lap counts only with every checkpoint in order; no shortcut gains time | Code |
| RULES-3 | ★ **No dead race** | Every race can be finished: no stuck car, endless wait or missing finish line on any route | Code |
| RULES-4 | Start | Countdown, grid and launch are fair; no car is hit or blocked before it can move | Phone |
| RULES-5 | Missed checkpoint | The respawn and the 3 second penalty are applied once, shown, and explained | Code, Phone |
| RULES-6 | Respawn | The car returns on the road, facing the right way, outside traffic, and cannot be used to gain ground | Code, Phone |
| RULES-7 | Wrong way | A warning shows after 2 seconds and clears as soon as the car turns round | Code |
| RULES-8 | Final lap | The player always knows laps left or metres to go, and the last lap is announced | Phone |
| RULES-9 | Score and combo | Points follow angle and speed; the combo builds to x5 and breaks only for its stated reasons | Code, Phone |
| RULES-10 | Clean race | The +10% bonus is given with no wall hit and no bump, and refused with one (police contact does not count) | Code |
| RULES-11 | Wreck | At 0 health the car rolls out, is listed last, and results open without a wait | Code |
| RULES-12 | Restart | A restart gives the same route, rivals and weather with nothing carried over from the last run | Code |

### RIVAL: Rivals and difficulty (weight 7)

*Do rivals feel like drivers, and is losing fair?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| RIVAL-1 | ★ **Win rate** | An average player wins about half of normal races, in every tier | Phone, New player |
| RIVAL-2 | ★ **No visible cheating** | Rivals never seem to gain speed from nowhere; catch-up help stays unnoticed | Code, Phone |
| RIVAL-3 | Matching | Rivals are at most 30 PR above the player, and the event PR gate gives no hopeless race | Code |
| RIVAL-4 | Close racing | The field stays close enough that at least one pass happens each lap † | Phone |
| RIVAL-5 | Personality | Clean, aggressive, drifter, late braker and steady rivals can be told apart by watching † | Phone |
| RIVAL-6 | Racecraft | Rivals pass, defend and leave room; they do not drive through the player or block in a pile | Phone |
| RIVAL-7 | Mistakes | Rival errors look human and give a chance to pass, not a free win | Phone |
| RIVAL-8 | Same rules | Rivals follow the same grip, slope, gutter, weather and hit rules as the player | Code |
| RIVAL-9 | Difficulty curve | Each chapter and tier is a little harder than the last, with no sudden wall or dip | Phone |
| RIVAL-10 | Kings | A King is the hardest race of the chapter and can still be beaten with the loaner car | Phone |

### HIT: Contact, damage and road hazards (weight 5)

*Does every hit make sense?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| HIT-1 | ★ **Solid world** | The car never passes into or through a wall, fence, car, building or container | Code, Phone |
| HIT-2 | ★ **No invisible walls** | Nothing stops the car where the player sees open road | Code, Phone |
| HIT-3 | Fair cost | A graze costs little, a hard hit costs much, and both are felt at once | Phone |
| HIT-4 | Car-to-car hits | The car driving in slows sharply and the car that was hit briefly loses control; the player can tell who was at fault | Phone |
| HIT-5 | Chain crashes | One mistake never turns into repeated hits with no chance to recover | Phone |
| HIT-6 | Health | Damage builds at a rate that leaves a normal race finishable; only repeated errors wreck a car | Code, Phone |
| HIT-7 | Damage look | Loose bumper, smoke and heavy smoke match the health number, and the paint stays clean | Phone |
| HIT-8 | Smackables | The player can guess before the hit whether an object will break, slow or stop the car | Phone, New player |
| HIT-9 | Gutters | A gutter can be seen, entered on purpose and left on purpose; the +15% feels like skill | Phone |
| HIT-10 | Leaving the road | Going off slows the car and cuts grip by terrain, and never pays as a shortcut | Code, Phone |
| HIT-11 | Potholes, leaves, roadworks | Seen early enough to avoid at race speed | Phone |

### HUD: Race HUD and feedback (weight 6)

*Can the player read everything without looking away from the road?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| HUD-1 | ★ **One-glance read** | Place, laps or distance, speed and health are each read in about half a second † | New player |
| HUD-2 | ★ **Road stays clear** | No HUD part, popup or thumb covers the next corner | Phone |
| HUD-3 | Layout | Buttons and readouts match the current layout spec (GDM-03, UI-02) and sit where the thumbs rest | Code, Phone |
| HUD-4 | Message order | One message at a time, most urgent first; none is lost in a busy moment | Code, Phone |
| HUD-5 | Curve arrow | Warns early enough to act, shows the right direction, and can be turned off | Phone |
| HUD-6 | Mini-map | Shows the road ahead, the next car and the finish without needing study | Phone |
| HUD-7 | Cause and effect | SLOWED, BUMP, GUTTER RUN, SLIPSTREAM and HIDDEN appear at the moment they happen and are understood | New player |
| HUD-8 | Drift reward | Points and combo are exciting but do not distract; the total stays long enough to read | Phone |
| HUD-9 | Hidden when unused | No nitrous button without the part, no turbo bar without a turbo | Code |
| HUD-10 | Bright and dark | All HUD text is readable over snow, a bright sky, night and fog | Phone |

### MENU: Menus, garage and shop screens (weight 6)

*Can the player find and do anything without thinking?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| MENU-1 | ★ **Fast to race** | From opening the app to the countdown takes 3 taps or fewer for a returning player † | Phone |
| MENU-2 | ★ **No dead end** | Every screen and pop-up has a working back, including the Android back button | Code, Phone |
| MENU-3 | One main action | Each screen has one clear main button, and it is the largest | Phone |
| MENU-4 | Same style | Every screen uses the shared fonts, colours, spacing and button shape | Code, Phone |
| MENU-5 | No clutter | Each screen shows only what is needed now; no text is cut off, overlapped or squeezed | Phone |
| MENU-6 | Choose event | Map, route shape, length, weather, tier, PR needed and prize are all clear before START | New player |
| MENU-7 | Garage | Cars can be filtered, compared and changed quickly; the 3D view turns smoothly | Phone |
| MENU-8 | Performance parts | The player sees what a part changes, what it costs and what is fitted, before paying | New player |
| MENU-9 | Looks | Kits, paint, rims and decals preview on the car at once and can be undone before paying | Phone |
| MENU-10 | Prompts | Anything that loses progress or spends money asks first, says what is lost, and the safe choice is the easy one | Code, Phone |
| MENU-11 | Results | Place, time, drift, bonuses and rewards add up, can be skipped, and lead to a clear next step | Code, Phone |
| MENU-12 | Screen fit | Nothing sits under a notch or rounded corner on either test phone | Phone |

### MAP: Maps and tracks (weight 6)

*Is each route worth driving twice?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| MAP-1 | ★ **Route is clear** | A first-time driver never wonders where the road goes, at any junction or closed exit | New player |
| MAP-2 | ★ **Clean road** | No gap, floating piece, bump, overlap or ground poking through the road on any route | Code, Phone |
| MAP-3 | Identity | 4 of 5 testers can name the map from one screenshot | New player |
| MAP-4 | Flow | Each route mixes fast, medium and tight parts, with at least one corner players remember † | Phone |
| MAP-5 | Drift corners | Corners are wide enough and shaped to reward a slide | Phone |
| MAP-6 | Passing places | Each route has at least two real places to overtake † | Phone |
| MAP-7 | Barriers and signs | Curbs, chevrons and barriers sit where they help and never mislead | Phone |
| MAP-8 | Scenery | No long empty stretch; the roadside suits the place | Phone |
| MAP-9 | Landmarks | Each map has one landmark that helps the player know where they are | Phone |
| MAP-10 | Length | Route length suits a phone session, about 1.5 to 4 minutes a race † | Code, Phone |

### MODE: Special modes and quests (weight 4)

*Does each mode earn its place?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| MODE-1 | ★ **Clear goal** | In every mode the player knows the goal, the clock and how to fail within 10 seconds † | New player |
| MODE-2 | Police pursuit | A hunt is won by skill (slams, spikes, roadblock), not by staying close; it is winnable and can be lost | Phone |
| MODE-3 | Race pursuit | Taking down all 4 cars is hard but possible by hand | Phone |
| MODE-4 | Police in races | Heat rises in steps the player notices; roadblocks and spikes always leave a 5 m gap and early warning | Code, Phone |
| MODE-5 | Touge duel | The gap, who leads and how to win are clear in both runs | New player |
| MODE-6 | Tandem drift | Distance, angle and line are readable while following, and medals suit human scores | Phone |
| MODE-7 | Highway run | Near misses feel risky and fair; there is always a free lane | Code, Phone |
| MODE-8 | Time trial and ghost | Medal times are beatable by hand; restart is instant; the ghost does not distract | Phone |
| MODE-9 | Quests and cargo | Delivery, taxi, truck and drift points play differently from a race and are properly tuned | Phone |
| MODE-10 | Daily challenge | Short, fair in the lent car, and worth coming back for | Phone |
| MODE-11 | Worth keeping | For each mode, 3 of 5 testers would play it again by choice; if not, mark it to cut or merge † | New player |

### STORY: Story, events and long-term goals (weight 4)

*Is there a reason to return tomorrow?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| STORY-1 | ★ **Always a next step** | The player always sees what to do next and what it unlocks | New player |
| STORY-2 | ★ **No hard stop** | No event blocks the story without a way round (loaner, help after losses, skip) | Code, Phone |
| STORY-3 | Goals make sense | Every star goal is reachable by hand and gets harder in a steady line | Phone |
| STORY-4 | Variety | No chapter repeats the same route and event type too often | Code |
| STORY-5 | Characters | Jace and the Kings are remembered by name and style after their chapter † | New player |
| STORY-6 | Cutscenes | Short, skippable, framed correctly in landscape, and match the story and the cars used | Phone |
| STORY-7 | Writing | Text is short, natural, free of spelling errors, and never contradicts the game | Code |
| STORY-8 | Pink slips | Picking a card feels exciting and fair, and the reward is explained | New player |
| STORY-9 | Trophies and medals | They reward different ways to play and show progress | Code, Phone |

### MONEY: Economy, upgrades and balance (weight 5)

*Is every purchase a fair deal, and every race worth the time?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| MONEY-1 | ★ **Fair pay** | Drift pay stays near a quarter of the purse and never above half, in every tier | Code |
| MONEY-2 | ★ **No trap purchase** | A dearer car or part is never strictly worse than a cheaper one of the same kind | Code |
| MONEY-3 | Pace | A new car takes about 12 to 20 races in every tier | Code |
| MONEY-4 | No grind wall | Repairs and tyres never cost more than a normal race earns | Code |
| MONEY-5 | No broke player | A player with 0 DD and a damaged car can always race and recover | Code |
| MONEY-6 | Best farm | No single event pays far more per minute than the rest † | Code |
| MONEY-7 | Part choices | At least two sensible builds exist per tier; no part is always the only answer † | Code, Phone |
| MONEY-8 | Level unlocks | Parts, kits and cars unlock steadily, and the reason for a lock is shown | Code, Phone |
| MONEY-9 | Roulette | Published odds match real results, the pity counter is shown, and duplicates pay out | Code |
| MONEY-10 | Two currencies | The player can say what Drift Dollars and Gold are each for | New player |

### LOOK: Graphics, cars and weather (weight 5)

*Does it look good, and can you still see?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| LOOK-1 | ★ **Road is readable** | Road edge, cars and hazards are visible in night, rain, fog, storm and lights-off at half brightness | Phone |
| LOOK-2 | ★ **No flicker** | No flickering surface, popping object or missing model on any map or quality level | Phone |
| LOOK-3 | Car models | Cars look like cars, not boxes, and kits, rims and decals fit without gaps or clipping | Phone |
| LOOK-4 | One art style | Cars, props, buildings, people and UI look like one game | Phone |
| LOOK-5 | Clean edges | Cars, lines and fences do not shimmer or look jagged in motion | Phone |
| LOOK-6 | Effects | Smoke, sparks, skid marks and streaks add drama and never hide the road | Phone |
| LOOK-7 | Weather and seasons | Each looks clearly different and matches its effect on grip | Phone |
| LOOK-8 | Night | Headlights and street lamps light the road believably, without washed-out cars | Phone |
| LOOK-9 | Low quality | Low still looks finished and hides nothing a High player can see in time | Phone |
| LOOK-10 | Replay and photo | Replay angles show the action; photo mode saves a picture worth sharing | Phone |

### SOUND: Sound, music and vibration (weight 2)

*Could you race with eyes on the road and learn from your ears?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| SOUND-1 | ★ **Clean playback** | No clipping, stuck loop, gap or missing sound, on phone speaker and earphones | Phone |
| SOUND-2 | Engine | Pitch follows revs and shifts, and car categories sound different | Phone |
| SOUND-3 | Tyres and hits | Skid, loose road, wall, metal and gutter sounds match what happens, and how hard | Phone |
| SOUND-4 | Mix | Engine, music, siren and alerts can all be heard; nothing tires the ear after 20 minutes † | Phone |
| SOUND-5 | Music | Fits menu, race and pursuit, and changes without a hard cut | Phone |
| SOUND-6 | Vibration | Marks hits, drifts and shifts, stays subtle, and can be turned off | Phone |
| SOUND-7 | Interruptions | Sound stops on a call or in the background and returns correctly | Phone |

### PERF: Speed, heat and loading (weight 7)

*Does it stay smooth on an entry-level phone?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| PERF-1 | ★ **Frame rate** | Low and Medium average 60 FPS on both test phones; if a phone cannot, the 30 FPS option is steady | Phone |
| PERF-2 | ★ **Worst moment** | A night police chase with the full grid has no freeze longer than 0.1 second † | Phone |
| PERF-3 | Draw budget | Low, Medium and High stay within 100, 150 and 200 draw calls | Code, Phone |
| PERF-4 | Triangle budget | Low, Medium and High stay within 120,000, 250,000 and 400,000 triangles | Code, Phone |
| PERF-5 | First-time stutter | First crash, nitrous, siren and helicopter cause no hitch | Phone |
| PERF-6 | Loading | A race loads in under 10 seconds on the Tecno Spark 20, and progress keeps moving † | Phone |
| PERF-7 | Long session | After 30 minutes there is no slowdown, serious heat or growing memory use † | Phone |
| PERF-8 | Auto step-down | When effects drop to save speed, the player does not notice | Phone |
| PERF-9 | Battery | 30 minutes of play uses 12% battery or less † | Phone |
| PERF-10 | Install size | The APK holds only game files, and its size is reported each build | Code |

### SAFE: Stability, saves and fair play (weight 5)

*Can the player trust the game with their progress?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| SAFE-1 | ★ **No crash** | No crash or freeze in 20 mixed races and every menu, on both phones † | Phone |
| SAFE-2 | ★ **Save is safe** | Closing the app mid-race, mid-purchase or mid-roulette loses and duplicates nothing | Code, Phone |
| SAFE-3 | Old saves | A save from each earlier version still loads with the correct cars, money and parts | Code |
| SAFE-4 | Exactly once | Every reward and payment happens once, even with fast double taps | Code |
| SAFE-5 | Odd input | Fast taps, back during loading, screen lock and split screen cause no broken state | Phone |
| SAFE-6 | Clean log | No errors in the log during load, race, results and exit | Code |
| SAFE-7 | Tests | The full test suite passes, and the bot run shows no stuck, unfinished or broken race | Code |
| SAFE-8 | Tampering | An edited save or a clock set back gives nothing; known offline limits are written down | Code |
| SAFE-9 | Spec matches game | Numbers in specs/, data/ and on-screen text agree | Code |

### ACCESS: Accessibility and settings (weight 3)

*Can people with different eyes, hands and phones play?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| ACCESS-1 | ★ **Text and touch size** | Text contrast is at least 4.5:1, touch targets are at least 48 dp, and text is readable on the smaller phone | Code, Phone |
| ACCESS-2 | Not colour alone | Every colour cue also has a word, icon or shape, in all three colour-blind modes | Code, Phone |
| ACCESS-3 | Reduced motion | Turns off shake, zoom, slow motion, flash and speed lines, and keeps useful cues | Code, Phone |
| ACCESS-4 | Left-handed | The mirrored layout works in every mode, including police tools | Phone |
| ACCESS-5 | Text size | The largest text setting breaks no screen | Code, Phone |
| ACCESS-6 | Settings make sense | Each setting has a clear name, works at once and is kept after a restart | Phone, New player |
| ACCESS-7 | Playable muted | No important cue exists only as sound | Phone |
| ACCESS-8 | Simple English | Words are short and familiar; terms like PR and DD are explained once | New player |

### SHIP: Identity and release readiness (weight 4)

*Could a stranger install this today and recommend it?*

| # | Check | Standard to meet | Test |
| --- | --- | --- | --- |
| SHIP-1 | ★ **Legal safety** | No real car name, logo, badge, track name or unlicensed font, sound or model appears in the game or its images | Code |
| SHIP-2 | ★ **Clean install** | The APK installs, opens and reaches a race on a phone that never had it, in aeroplane mode | Phone |
| SHIP-3 | ★ **Consent** | Nothing is logged without consent, and the APK asks for no permission it does not need | Code |
| SHIP-4 | Own identity | Testers can say what makes DriftLine different from other drift games † | New player |
| SHIP-5 | Version | The build has a version name and number, shown in the game | Code |
| SHIP-6 | Nothing unfinished | No placeholder text, developer button or debug overlay in the release build | Code, Phone |
| SHIP-7 | Unready features | Online is clearly marked as coming soon and never blocks play | Phone |
| SHIP-8 | Credits | Licences and map credits are complete and can be found | Code |
| SHIP-9 | Feedback path | A tester can report a problem with the version and phone model in under a minute † | Phone |

## 5. Score sheet

Copy this into a new file for each critique, such as `docs/critiques/2026-12-29.md`.

**Build:** ____ **Date:** ____ **Phones:** ____ **Quality:** ____ **New players:** ____

| Area | Weight | Checks | Tested | Points | ★ cap | Score |
| --- | ---: | ---: | ---: | ---: | --- | ---: |
| START First ten minutes and tutorial | 6 | 10 | | | | |
| DRIVE Driving and drifting | 11 | 12 | | | | |
| CTRL Controls and camera | 6 | 9 | | | | |
| RULES Race rules and logic | 8 | 12 | | | | |
| RIVAL Rivals and difficulty | 7 | 10 | | | | |
| HIT Contact, damage and road hazards | 5 | 11 | | | | |
| HUD Race HUD and feedback | 6 | 10 | | | | |
| MENU Menus, garage and shop screens | 6 | 12 | | | | |
| MAP Maps and tracks | 6 | 10 | | | | |
| MODE Special modes and quests | 4 | 11 | | | | |
| STORY Story, events and long-term goals | 4 | 9 | | | | |
| MONEY Economy, upgrades and balance | 5 | 10 | | | | |
| LOOK Graphics, cars and weather | 5 | 10 | | | | |
| SOUND Sound, music and vibration | 2 | 7 | | | | |
| PERF Speed, heat and loading | 7 | 10 | | | | |
| SAFE Stability, saves and fair play | 5 | 9 | | | | |
| ACCESS Accessibility and settings | 3 | 8 | | | | |
| SHIP Identity and release readiness | 4 | 9 | | | | |
| **Total** | **100** | **179** | | | | |

**Release gate:** ★ checks clear? ____ All areas 50 or more? ____ No open S1 or S2? ____

**Top 5 problems to fix first** (S1 first, then the most players affected)

1.
2.
3.
4.
5.

**Best 3 things to protect**

1.
2.
3.

## 6. Questions for new players

Ask after they play for 15 minutes. Do not explain anything first.

1. What is this game about?
2. How do you start a drift? How do you end one?
3. Why did you win or lose your last race?
4. What slowed your car down?
5. What would you buy next, and why?
6. What does PR mean?
7. What annoyed you the most?
8. What was the best moment?
9. Would you play another race now?
10. What would you tell a friend about it?
