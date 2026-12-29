---
id: GDM-28
title: Films
status: Built
depends_on: [GDM-16, GDM-22, SYS-10]
---
## Story
As a player, I see who I race and where, and I can skip it at any time.

## Rules
1. Story films stand in for story cards: the prologue (first launch, before the tutorial; for older saves the next time the tutorial is started), six chapter openings, six King duels, four Jace duels (1-3, 2-5, 3-6, 6-4) and the ending (6-K_after and ch6_close in one). Everything else stays a card.
2. A film shows the lines of its scenes from data/story.json, each once. No words live in data/cutscenes.json, except on race intros.
3. Before a race a film uses that race's own track, light and cars: the player's car with its paint and kit, the rival he meets. It ends on the race camera and the countdown follows. The race waits behind the loading screen; nothing is built twice.
4. The prologue, the ending and a film watched again (SCENE on the story map) load what they need. The ending takes the track of the race just won.
5. Race intros: 8 to 10 s before Circuit and Sprint, another one at night. Police Pursuit has its chase start film instead (rule 10). Not before duels with a film, quests, zones, time trials, test drives or a restart. A tap anywhere ends it.
6. SKIP is always on screen; Android back does the same. A skipped story film counts as seen.
7. Settings, Driving tab: Story films (off = cards) and Race intros (this also switches the chase films off). Reduced motion takes the shake, flash and whip cuts out.
8. Kings and Jace drive the same car in the film and in the race: paint and kit are `looks` in data/cutscenes.json.
9. Bot runs show no films.
10. Chase films are staged in the running race on its own cars; the race stands still, the HUD and traffic are hidden, SKIP or a tap (after 0.3 s) ends them and every car is then where the last frame has it.
    - Pursuit start, 7.8 s: police on patrol or parked (they take turns), the suspect goes by, siren, pull out, hand over to the race camera. Not on a restart.
    - Takedown (police side): the hit, then the wreck. The last suspect also gets the spin and the arrest; earlier ones get the short cut.
    - Arrest without a takedown film behind it: when a race pursuit ends busted and the last one was never arrested.
    - Chased player: at 0 health with the police on it (their spikes or roadblock did it, or a patrol car within 80 m), the takedown and arrest play before the results. Any other wreck is as before.
    - The arrest is calm: raised hands, hands behind the back, an officer beside. No force, no weapons.

## Files
- data/cutscenes.json; scripts/logic/cutscenes.gd; scripts/cutscenes/ (player, garage, overlay); assets/audio/cutscene/; assets/shaders/cutscene.gdshader
- main.gd: _open_story, _play_film, _open_race. race_director.gd: intro_film, film_ctx, film_mode.
- Dev: `-- scene=prologue`, `-- scene=3-K_before`, `-- campaign=1-1`, `-- mode=circuit`.
- Chase films: scripts/logic/chase_scenes.gd, scripts/cutscenes/chase_film.gd; pictures: tools/film_shots.tscn. Plan: docs/DRIFTLINE_Chase_Tutorial_Plan.pdf.
- Tests: tests/test_cutscenes.gd, tests/test_chase_scenes.gd.

## Open questions
- Not built: an arrest for a rival that a patrol car takes down during a circuit or sprint race.
- The chase films are not checked on a phone yet.
- Not measured on a phone yet: the longer first load (two maps), and the freeze frame of a duel, which draws the rival a second time.
