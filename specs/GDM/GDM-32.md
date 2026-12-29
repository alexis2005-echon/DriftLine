---
id: GDM-32
title: Police Pursuit: Tools
status: Built
depends_on: [GDM-09, GDM-31]
---
## Story
As the police, I call for help to take a suspect down.

## Rules
1. A slam from 20 km/h faster takes 25 health, spikes 30, a roadblock 35; tools stop at 5 (GDM-09).
2. A hunt has 2 spike strips, 1 roadblock and 1 chopper; a race pursuit 3, 2 and 1. 15 s between calls. Buttons above the steering, keys 1, 2, 3.
3. Spikes land 100 to 180 m ahead of the nearest suspect, a roadblock 135 to 210 m, on open road 24 m clear of a junction. No room: the call is not used up.
4. A suspect may dodge spikes, take the gap of a roadblock, hit it, or turn off at a junction before it (hunt). It goes round traffic.
5. The chopper stops the escape bar for 20 s.
6. A suspect that is taken down stops.

Tunables: data/police.json -> pursuit, data/modes.json -> pursuit

## Implementation notes
- Files: scripts/race/pursuit_tools.gd, scripts/logic/suspect_route.gd (divert), control_layout.gd, race_input.gd, touch_controls.gd.
- Fixed on the way: the second suspect of 4-4, 5-5 and 6-5 had no start place.
