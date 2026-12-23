---
id: ENV-09
title: Flare Gates
status: Built
depends_on: [ENV-02]
---
## Story
As a player, I see checkpoints and the finish line without anything hanging over the cars.

## Rules
1. Burning flares on both sides of the road mark every checkpoint. The start/finish line has two pairs. They replace the overhead arches and the gantry.
2. Checkpoints are teal and have a plain white painted line. Start and finish are orange and have a chequered line. Painted lines run straight across the road, also on bends.
3. Visual only: no change to collision, checkpoint detection, AI, laps or the HUD.
4. Nothing hangs over the road. Stands stay outside the road edge on every route.
5. All gates on a track take two draw calls. No real lights and no particle nodes.
6. The flares of a gate flare up when the player passes it (checkpoint, lap, finish). Reduced motion turns this off.
7. Colour-blind mode uses UiTheme.checkpoint_color() for checkpoints.
8. The tunnel mouth, footbridge and drift-zone gates do not change. The river arch is gone: the arch bridge replaces it (MAP-07).
Tunables: data/dressing.json (flare_gates)

## Acceptance
- GIVEN any checkpoint, start or finish
  THEN flares stand on both sides, off the road, and no gate mesh is overhead
- GIVEN any track
  THEN all flare gates use two draw calls
- GIVEN the player passes a gate with Reduced motion off
  THEN that gate's flares flare up and then settle
- GIVEN Reduced motion on
  THEN there is no burst

## Open questions
(none)

## Implementation notes
- Files: scripts/maps/flare_gate.gd, assets/shaders/flare_fx.gdshader, scripts/maps/road_dressing.gd, scripts/track.gd, scripts/race/race_director.gd, data/dressing.json, tests/test_flare_gate.gd.
- Not done: phone check of frame rate near the finish line on Low and Medium, smoke on tight bends, teal on grass in daylight.
