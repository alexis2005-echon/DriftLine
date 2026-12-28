---
id: GDM-16
title: Story
status: Built
depends_on: [GDM-22]
---
## Story
As a player, I care who I am racing, and I can skip every word of it.

## Rules
1. Every word is in data/story.json: 72 scenes and 48 pairs of radio lines. A line is 90 characters at most, a radio line 70.
2. Scenes: chapter opening and close, before and after each King and Jace duel, one line before every other event. After-scenes need the win.
3. A card shows who speaks, a portrait and the words. Tap = next, SKIP ends the scene. A scene plays once; SCENE on the story map plays it again. The prologue, the chapter openings, every King and Jace duel and the ending are films instead of cards (GDM-28).
4. At most two radio lines per event, at the start and in the last lap (or at 60% of the time), 3.5 s in the message slot of the HUD. Anything about driving goes first. Setting: Story radio.
5. Portraits are drawn from flat shapes in the speaker's colour until there is art.

## Open questions
- Built: scripts/logic/story.gd, scripts/ui/story_card.gd, race_hud.gd (radio). Tests: tests/test_campaign.gd.
