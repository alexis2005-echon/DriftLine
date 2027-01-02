# Tier A remodel: progress

Status: 44-52, 73, 234, 235, 236 have new lights. 237, 238, 239, 241, 242 are modelled. 240 is finished, leave it. The ten
remodelled cars and their kits are in the project since 2 January 2027; the eight new ones wait for the merge session.

## Second pass (44-49)
NEEDS ANOTHER LOOK: 45, 46, 47, 48, 49. Two reasons: rear lights never compared with a photo (45, 46, 48, 49; for 47 the sheet only),
and real outline gaps a little over 3 cm (45, 46, 47, 48, 49). 44 passes except its wing edge.

Largest gap in cm per view, as compare_views.py prints it, and after the comma what is left of it on the body itself, when mirrors,
wing edges, pipes and the outermost tips of nose and tail are set aside.

| Id | Car | Triangles | Side | Top | Front | Rear | Lights checked against | Failed checks |
|---|---|---|---|---|---|---|---|---|
| 44 | Oni | 2396 | 20.0 wing edge, body under 4 | 18.9 pipes, nose corner 4.7 to 5.8 | 11.7 roof edge, body 2.8 | 21.9 roof edge, body 2.5 | front: own photo and sheet; rear: sheet only | nose corner from above |
| 45 | Ronin | 2395 | 69.4 pipes, 6.1 is the roof antenna, body 4.4 at the tail | 12.5 mirror, body 5.3 nose corner | 28.6 roof edge and wing, body 4.4 | no sheet | front: own photo and sheet; rear: side view of the sheet only | 1; rear lights not checked |
| 46 | Kabuto | 2398 | 12.2 tail edge, 10.0 open pop-up, body 3.3 | 11.4 mirror, body 4.7 nose corner | 85.3 ground line, body 3.1 | 20.0 roof edge, body 2.2 | front: own photo and sheet; rear: sheet only | 1 (just over); rear colours not checked |
| 47 | Ironclad | 2384 | 25.0 wing, body 4.4 nose | 11.9 splitter, body 4.4 | no sheet | 25.6 wing, body 2.8 | front: own photo and top view; rear: sheet only | 1 (4.4) |
| 48 | Defiant | 2181 | 27.8 tail edge, body 2.8 | 12.8 tail edge, body 4.4 | 48.6, see below | 49.7, see below | front: own photo and sheet; rear: written descriptions only | 1 (top); rear lights not checked |
| 49 | Duelist | 2365 | 3.3 | 5.3 nose tip, body 3.6 | 27.2 mirror, body 5.0 shoulder | 20.6 mirror, body 3.3 | front: own photo and sheet; rear: sheet of the older car | 1 (front); rear lights not checked on the later car |

What the lights are
- 44: tall stepped lamp, silver bowl, two projectors in a dark field at its foot, light strip up the outer edge. Four round rear lamps:
  red rings, the outer pair with a red middle, the inner pair with a clear one.
- 45: light strip along the top, three lit cells under it, fog lamp in the corner duct. Rear: red hook that points forward round the corner,
  arms above and below, in a dark housing. Its shape comes from the side view.
- 46: two small rounds in each pop-up, clear slim lamp under it, fog lamp in the dark slot. Rear: one red band from side to side, divided
  where the sheet divides it. Which fields are clear or orange is not known.
- 47: dark teardrop cover with a small and a large round light. Rear: four round lamps in dark rings. Their dark middle is a guess.
- 48: dark band with two ring lamps a side (lit ring, dark bowl, lit middle) and two bright frames in the grille. Rear: the sheet is the 2008 car
  with one bar; the photo's car is the 2015 one, whose lights are split in two and echo the grille (maker's text). Built that way, outline by eye.
- 49: silver teardrop bowl, two projectors, a small light at the end. Rear: red wedge round the corner with a clear strip.

Compromises
- 44: silver parts of the lamps use the accent colour, because Rim is bronze on this car. Same on 48, where Rim is black.
- 45: no roof fins, flat rear duct instead of a recessed one (triangles). Wheels now five spokes, as on the real car (it has five pairs).
- 46: six wheel spokes, the real car has seven.
- 47: strakes reach 2 cm below the bumper, on the sheet 8 cm. They are wedges out of the floor now, nothing sticks out at a corner.
- 48: the sheet's front and rear views are drawn smaller than its side view, so their heights cannot agree. Sheet width 2.03 m, real 1.92,
  model 1.96.
- 49: the vent behind the front wheel is a flat dark field, not a recess.

Wings: 44 has curved-down ends and wedge supports now. 47 wedge supports. 45, 46 unchanged in kind. 48, 49 a lip only. None added, none removed.

## Photos wanted (pictures on the web do not load in a session, so please save them to docs/car_references/photos/<id>_rear.jpg)
- 45 rear corner: https://www.evo.co.uk/honda/civic-type-r/204036/honda-civic-type-r-fk8-2017-2022-pictures
- 46 rear, early car: https://www.evo.co.uk/honda/nsx/207900/honda-nsx-na1-pictures
- 47 front and rear, 2005 race car: https://www.supercars.net/blog/2005-chevrolet-corvette-c6r-gallery
- 48 rear, 2015 car: https://blog.consumerguide.com/2015-dodge-challenger-rt-scat-pack-gallery/
- 49 rear, 2009-2012 V12: https://www.autoexpress.co.uk/aston-martin/v8-vantage/13374/aston-martin-v12-vantage-pictures
- Later also, front corner and rear corner of: 50, 51, 52, 234, 235, 236, 237, 238, 239, 241, 242 (the local photos show one side only)

## Second pass (50, 51, 52, 73, 234, 235, 236)
NEEDS ANOTHER LOOK: 50, 51, 73, 234, 235, 236 (rear lights never compared with a photo). 52 passes except a 4.4 cm tail corner.

| Id | Car | Triangles | Side | Top | Front | Rear | Lights checked against | Failed checks |
|---|---|---|---|---|---|---|---|---|
| 50 | Pfeil | 2398 | 24.4 wing, body 3.3 | 20.0 tail tip, body 8.9 (older car on the sheet) | 52.8 wing, body 3.3 | 48.6 wing, body 3.9 | front: own photo; rear: side view and the older sheet | 1 (flanks); rear lights not checked |
| 51 | Picador | 2395 | 10.6 tail edge, body 2.2 | 11.7 mirror, body 3.9 | 36.7 roof edge, body 2.2 | 38.3 roof edge, body 2.8 | front: own photo; rear: sheet only | 1 (top 3.9); rear lights not checked on the later car |
| 52 | Argent | 2400 | 12.8 tail edge, body 3.9 | 6.7 nose tip, body 4.4 | 18.1 mirror, body 1.9 | 15.8 mirror, body 3.3 | front and rear: own photo (three views) | 1 (4.4) |
| 73 | Vanguard | 2399 | as 51 | as 51 | as 51 | as 51 | follows 51 | as 51 |
| 234 | Daimyo | 2180 | 38.3 wing, body 5.6 under the wing | 4.7 | 15.6 mirror, body 2.8 | 15.8 mirror, body 3.1 | sheet only | 1; no photo of the real car here |
| 235 | Orka | 2135 | 17.2 mirror, 11.1 lamp tops | 10.8 mirror, body 3.9 | 31.9 roof edge, body 2.8 | 20.6 mirror, body 1.9 | sheet only | 1; no photo here |
| 236 | Komet | 2272 | 5.0 | 7.5 tail tip, body 3.9 | 40.8 roof edge, body 6.9 shoulder | 19.7 mirror, body 5.3 | sheet only | 1; no photo here |

What the lights are
- 50: silver round bowl, one projector and a small light above it, slim clear strip lamp in the bumper. Rear: thin red wedge round the
  corner with a clear strip.
- 51, 73: dark blade, two bright rings with a lit middle, light strip up the inner edge. Rear: red field over a clear one.
- 52: two silver ovals a side, each a large and a small light. Raised prow with a plain disc, a silver bar in each slat. Rear: red wedge
  round the corner with a light strip, two small reds in the dark band.
- 234: clear field inside, two round lights outside. Rear: three round reds and a clear one in a dark pod.
- 235: upright round lamps, clear corner lamps, red band from side to side.
- 236: wide oval with an upper and a lower lit half. Rear: red band with a clear field on each side. Which fields are orange is not known.

Compromises: 52 has the gills as a dark field with two bars instead of a recess, and no rubbing lip at the tail (triangles).
50: ten spokes on the real car, eight here.

## New cars (237, 238, 239, 241, 242), modelled from their sheets
NEEDS ANOTHER LOOK: all five. No photo of these cars in the project, so which part of a lamp is red, orange or clear was read off the
drawing or chosen; shapes and places come from the sheet.

| Id | Car | Triangles | Side | Top | Front | Rear | Lights checked against | Failed checks |
|---|---|---|---|---|---|---|---|---|
| 237 | Vesuvio | 2292 | 10.6 open pop-up, body 6.1 rear window | 95.8 sheet outline leaks, body not measurable there | 36.1 wing, body 7.5 shoulder | 34.2 wing, body 6.9 shoulder | sheet only | 1 |
| 238 | Branchia | 2255 | 25.0 tail edge, body 3.9 | 13.9 nose tip, body 4.7 | 6.4 shoulder | 3.1 | sheet only | 1; the front view draws the roof 9 cm too high |
| 239 | Spigolo | 2196 | 30.0 open pop-up and wing | 42.2 sheet outline leaks | 15.0 mirror | 10.0 mirror, body 3.9 | sheet only | 1; faint sheet, read by eye |
| 241 | Caracal | 2188 | 9.4 tail edge, body 7.2 wiper and mirror on the sheet | 31.9 stray lines, sheet drawn 5% too wide | 9.2 mirror, body 2.2 | sheet outline leaks | sheet only | 1 |
| 242 | Cottonmouth | 2392 | 20.0 tail edge, body 2.2 | 9.4, body 8.1 | 7.8 roof edge, body 3.3 | 14.4 roof edge, body 2.2 | sheet only | 1 (top: top and front view disagree by 6 cm, model lies between) |

What the lights are
- 237: covered lamps in the hood's edge (lit square, clear field), one pop-up a side behind them. Rear: four round reds with a clear middle
  in a mesh panel.
- 238: pop-ups; clear lamps beside the black band in the bumper. Rear: black slats, red behind them at both ends.
- 239: clear fields in the hood, pop-ups with two rounds behind them, square lamps in the bumper. Rear: clear, red, red in one slim lamp a side.
- 241: dark oval with two round lights, small oval below. Rear: black slats, red behind them at both ends.
- 242: long clear lamp with three lights, round fog lamp. Rear: red and clear in a wide lamp over a slim one.
Compromises: 239 has no separate wheel-arch flares and no raised boxes behind the windows. 238's upright rear window is a narrow strip.
242 is as long as its sheet (4.31 m, real 4.49).
238, 239, 242 run a little narrower in front where the sheet says so (track_f in 238 and 242).

## GLBs and kits
The GLBs of the new cars (234-239, 241, 242) are in assets/cars/Tier_A. The remodelled 44-52 and 73 are there too, with their 30 kits in assets/kits. After any change to one of them, bake its kits again and copy both together. Every script builds its
own GLB (Python 3.13, `pip install bpy==5.3.1`). Build in a private copy.

## Good to know
- `python tools/blender/cars/extra_A.py close 44` makes compare/44_close.png (both corners, front, rear, two views from below).
  `... cost 44` lists what each line of dress() costs in triangles.
- extra_A.py: lamp() (layers), ring_lamp(), disc() (a light inside a scoop), pipes() (20 triangles a pipe), bar() and blade() (no hidden ends),
  slim() (cheap handles and mirrors, call before k.side), side_floor() and floor_strips() (close the slits in the underside: call both last).
- floor_pads(k) after side_floor(k) closes the last white specks inside the wheels.
- A dark panel that looks broken up in the middle of the tail: use flush_tail(k, outline) instead of patch().
- A lamp after a scoop() on the same spot vanishes, the skin is gone there: use disc().
- front_sweep must stay smaller than front_overhang minus arch_r, or the nose corner folds into the wheel arch (49 had this).
- A rear lamp is half hidden when its top lies above the belt at the tail: raise the last value of belts.
- wheel_style 5_spoke costs 40 triangles less than multi_spoke, 6_spoke 24 less.

## Checked 2 January 2027
Private copy, Godot 4.8 for Linux: all GLBs import, 30 of 30 kits of 44-52 and 73 fit, test_car_glb, test_car_meshes, test_headlights and
test_car_damage pass (27 of 27). 47_widebody first had 8 points in a front tyre; cured by making 47 about 1 cm narrower behind the front
wheel. The kits of the eight new cars have not been baked.

## Next
1. Photos for the cars listed under Photos wanted, then compare their lights once more.
2. Merge session: put docs/new_cars_A.json into the game and bake the new cars' kits.
