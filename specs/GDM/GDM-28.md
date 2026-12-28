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
5. Race intros: 8 to 10 s before Circuit, Sprint and Police Pursuit, another one at night. Not before duels with a film, quests, zones, time trials, test drives or a restart. A tap anywhere ends it.
6. SKIP is always on screen; Android back does the same. A skipped story film counts as seen.
7. Settings, Driving tab: Story films (off = cards) and Race intros. Reduced motion takes the shake, flash and whip cuts out.
8. Kings and Jace drive the same car in the film and in the race: paint and kit are `looks` in data/cutscenes.json.
9. Bot runs show no films.

## Files
- data/cutscenes.json; scripts/logic/cutscenes.gd; scripts/cutscenes/ (player, garage, overlay); assets/audio/cutscene/; assets/shaders/cutscene.gdshader
- main.gd: _open_story, _play_film, _open_race. race_director.gd: intro_film, film_ctx, film_mode.
- Dev: `-- scene=prologue`, `-- scene=3-K_before`, `-- campaign=1-1`, `-- mode=circuit`.
- Tests: tests/test_cutscenes.gd.

## Open questions
- Not measured on a phone yet: the longer first load (two maps), and the freeze frame of a duel, which draws the rival a second time.
