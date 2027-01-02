# Tier S remodel: progress

Order: 64, 66, 67, 68, 57, 74, 53, 54, 55, 56, 58, 59, 60, 61, 62, 63, 65, 69, 243, 244, 245, 246: all modelled.
247-250 are finished, leave them alone.

## DONE: all 22 cars, 2027-01-02
- All 22 GLBs rebuilt from their scripts and copied to assets/cars/Tier_S together with the 54 kits of 53-69 and 74.
- Godot 4.8, private copy: import without errors, gen_kits 0 problems (most triangles 314 / 578 / 600), test_car_glb 6 of 6, test_car_meshes 1 of 1,
  test_headlights 12 of 12, test_car_damage 8 of 8. Nothing else was run, and nothing was looked at in the running game or on a phone.
- The same four tests also pass in a trial copy with 243-246 in the roster and the changed kit rows below.
- Overview: docs/car_references/compare/tier_S_contact_sheet.png

## FOR THE MERGE SESSION
- docs/new_cars_S.json: 243-246, and `existing_table_rows_to_change` for 62, 67 and 68. Their Sport and Widebody kits still carry a wing of their
  own on top of the new factory wing. Change the three rows, then bake 62, 67 and 68 again (tried: 0 problems). 53, 58 and 59 have only a low
  lip: their rows bake without problems as they are.
- Also open the project once in the editor so that the four new GLBs are imported.

## Modelled (22 of 22)
Largest gap in cm per view, as compare_views.py prints it. "Body" = the largest one left without mirrors, wings, the top row of the
roof (one or two pixels that turn into a wide number), broken lines on the sheet, and the last 3 cm of nose and tail.
| Id | Car | Triangles | Side | Top | Front | Rear | Front lights checked | Rear lights | Wing |
|---|---|---|---|---|---|---|---|---|---|
| 64 | Supremo | 2382 | 7.8 mirror, body 3.9 | 5.3 | 38.6 roof row, 6.1 mirror foot, body 3.1 | 44.7 roof row, 8.1 broken line, body 5.8 | photo 64_Supremo.png | sheet only, NOT CHECKED | none |
| 66 | Fulcrum | 2360 | 20.6 tail tip, body 2.8 | 5.3 tail tip, body 3.9 | 18.3 roof row, 7.5 roof edge, body 3.3 | 10.6 roof row, 4.4 roof edge, body 3.3 | photo 66_Fulcrum.png | sheet only, NOT CHECKED | none (folded, as on the photo) |
| 67 | Arachne | 2334 | body 5.0 | 16.7 tail tip, 7.5 nose tip, body about 5 | 8.1 roof edge, body 2.8 | 8.3 roof row, body 2.5 | photo 67_Arachne.png | sheet only, NOT CHECKED | ADDED: raised on two struts, as on the photo |
| 68 | Nordlys | 2372 | 6.1 nose tip, body 4.4 | 11.9 nose tip, body 5.6 | 3.1 | 2.2 | photo 68_Nordlys.png (lamps small and dark there) | sheet only, NOT CHECKED | ADDED: on two long arms, photo and sheet |
| 57 | Thunderhead | 2269 | 3.3 | 10.8 tail tip, body 4.4 | 15.0 roof row, body 5.3 | 17.5 roof row, body 5.0 | photo 57_Thunderhead.png | sheet only, NOT CHECKED | none (flush, as on the photo) |
| 74 | Sentinel | 2388 | as 66 | as 66 | as 66 | as 66 | as 66 (photo 66_Fulcrum.png) | as 66, NOT CHECKED | none, as 66 |
| 53 | Kamui | 2369 | 14.4 tail lip, body 3.9 | 8.9 nose tip, body 4.7 | 10.6 roof row, body 3.3 | 21.7 roof row, body 3.3 | photo 53_Kamui.png | sheet only, NOT CHECKED | ADDED: low carbon lip on the deck, as on photo and sheet |
| 54 | Shura | 2389 | 11.7 nose tip, body 3.9 | 8.9 nose tip, body 4.4 (6.1 beside the mirror) | 17.2 roof row, body 3.3 | 16.4 roof row, body 2.2 | photo 54_Shura.png | sheet only, NOT CHECKED | carbon wing kept (it had one) |
| 55 | Kodama | 2280 | 16.1 tail lip, body 3.3 | 11.9 tail tip, nose and tail about 6, middle not measurable | 2.8 up to z 0.33, race car above | 2.8 up to z 0.86, race car above | photo 55_Kodama.png | race car sheet only, NOT CHECKED | none |
| 56 | Rattler | 2327 | no matching sheet | no sheet | no matching sheet | no matching sheet | photo 56_Rattler.png | concept car sheet only, NOT CHECKED | wing kept (it had one) |
| 58 | Desperado | 2358 | body 3.9 | 21 tail tip, 10.6 nose corner; sheet drawn 5 percent too wide, body about 4 to 5 | 19.7 roof row, 6.7 roof edge, body 3.9 | 34 roof row, body 4.7 (sheet drawn without ground, lined up by eye) | photo 58_Desperado.png and sheet | sheet only, NOT CHECKED | ADDED: low lip across the tail in body colour |
| 59 | Stampede | 2206 | 16.7 tail tip, body 3.9 | 12.2 mirror, 7.2 tail tip, 6.1 nose tip, body 3.9 | 35.0 roof row, body 3.6 | 25.0 roof row, 6.1 roof edge, body 2.5 | photo 59_Stampede.png | sheet only (older car), NOT CHECKED | ADDED: low lip on the deck in body colour, as on the photo |
| 60 | Hellhound | 2386 | no matching sheet (10 on average) | 9.4 at the wide arches, 7.5 nose | no matching sheet | no matching sheet | photo 60_Hellhound.png | sheet only (older car), NOT CHECKED | black blade on the deck kept (it had one) |
| 61 | Carbonio | 2247 | no sheet | no sheet | no sheet | no sheet | photo 61_Carbonio.png | NO SOURCE, NOT CHECKED | high wing kept (it had one), struts red now |
| 62 | Colossus | 2396 | 2.8 | 7.5 nose and tail tip, body 3.3 | 10.8 mirror foot, body 5.6 | 8.9 roof row, 10.0 mirror foot, body 6.4 | photo 62_Colossus.png and sheet | sheet only, NOT CHECKED | ADDED: raised on two struts, as on the photo |
| 63 | Nocturne | 2340 | body 4.4 (the sheet's outline is 3 cm thick) | 13 nose and tail tip, body 5.0 | wing, body 5.3 | wing, body 7.2 | photo 63_Nocturne.png and sheet | sheet of the standard car, NOT CHECKED | high wing kept (it had one) |
| 65 | Sarthe | 2211 | 32.8 tail tip, body 2.2 | 14.7; sheet drawn 7 percent too wide | 40.8 roof row, 7.5 mirror foot, body 6.9 (sheet with turned wheels, scale by eye) | not measurable | photo 65_Sarthe.png and sheet | sheet only, NOT CHECKED | none |
| 69 | Fenghuang | 2393 | no sheet | no sheet | no sheet | no sheet | photo 69_Fenghuang.png | NO SOURCE, NOT CHECKED | swan-neck wing, as on the photo (it had a wing) |
| 243 | Paragon | 2117 | 8.3 mirror, body 3.9 | 11.9 tail tip, body 5.3; sheet drawn 4 percent too wide | 32 mirror, 24 roof row, body 4.7 | 31 roof row, 9.2 and 6.9 at mirror and roof edge | colour sheet, no photo | colour sheet | none |
| 244 | Libeccio | 2376 | scoop, fin and wing, else 2 to 3 | 27 nose corner, 14 mirror, body 6.7 | wing, body 2.2 | wing, body 2.2 | sheet of the standard car, NOT CHECKED | sheet of the standard car, NOT CHECKED | big wing, roof scoop and shark fin added from descriptions, no picture |
| 245 | Donnerkeil | 2235 | 19.4 tail tip, 5.0 nose tip, body 2.8 | 12.8 tail tip, body 4.7 | roof row, body 4.4 | roof row, body 3.6 | sheet only, NOT CHECKED | sheet only, NOT CHECKED | small raised blade, as on the sheet |
| 246 | Richter | 2177 | 9.4 nose, 7.8 nose, body 6.7 | 9.4 tail tip, body 4.7 | 12.5 scoop, body about 3; road line by eye | 19 and 13 at scoop and sill, body 4.7 | patent drawing, NOT CHECKED | patent drawing, NOT CHECKED | wing that grows out of the fenders, as on the drawing |

Left out through `skip` in views_S.json: mirrors, tyres, 67's wing, and on 68 the sheet's roof fin and wing arms (y -0.15 to 2.6, so
68's roofline between windscreen foot and deck is by eye from the photo, not measured). Likewise mirrors on 53, 54 and 55, 54's wing (the
sheet has another one) and 55's race car parts. 55's top sheet is white on white: its sides (0.35 to 2.7 m) can not be measured.
60: the sheet is the older narrow car and 12 cm lower. Heights were scaled up to the real 1.460; width 2.012, length 5.017 and wheelbase 2.946
(carbuzz.com, edmunds.com). views_S.json has the narrow car's width (1.923), so the printed gaps mean little.
61: no sheet. Length 4.580, width 2.045, height 1.135, wheelbase 2.560 (en.wikipedia.org/wiki/Lamborghini_Sesto_Elemento); other sites say 4.78 m.
All curves are by eye from one photo. The wing reaches 1.155.
56: the sheet is a lower concept car, so compare_views.py prints gaps up to 90 cm that mean nothing. Length, width, height and wheelbase
(4.463, 1.941, 1.246, 2.510) were checked against the maker's 2016 specification sheet: https://s3.amazonaws.com/chryslermedia.iconicweb.com/mediasite/attachments/2016_Dodge_Viper_Specs8p8494relih5em1i7jbcj7sinc.pdf
56's front overhang (0.88) and curves are by eye between sheet and photo.

## NEEDS ANOTHER LOOK
| Id | Why |
|---|---|
| all but 243 | Rear lights and tails come from the sheets: no rear photo here, and web pictures do not load in the session |
| 67 | Body up to 5 cm in side and top view, 8 cm at the roof edge from the front. Real targa panels are off on the photo; here the dark panels are in |
| 68 | 4 to 6 cm at the nose in side and top view. The sheet is the later version with a roof fin; photo decides roof, hood and wing |
| 64 | 5.3 cm in the top view, 5.8 rear |
| 57 | 5.3 cm at the buttresses from the front |
| 69 | No sheet and one photo: everything by eye. Tail and rear lights have no source here (kept from the old model) |
| 245 | The sheet has the roof off: the hard roof from windscreen to engine cover is by eye |
| 246 | Follows the patent drawing (4.55 m long, real car about 4.86 m). Up to 9.4 cm at the nose from the side. Sill 3 cm higher than drawn so that the kits clear the road |
| 244 | Roof scoop, fin, wing, fins at the nose and the red lines have no picture here. Nose corner up to 27 cm in the top view (round, the real one is squarer) |
| 65 | Front and rear sheets show turned front wheels, so their scale is by eye |
| 63 | 7.2 cm at the rear roof edge, 5.3 at the front |
| 243 | 4 to 7 cm at the roof edge |
| 61 | No sheet and one photo. The real nose is flatter and sharper and its lamps stand more upright. Tail, engine cover and tail lamps have no source here |
| 60 | No matching sheet: heights scaled, arches, hood and bumpers by eye from the photo |
| 58 | Side view's tail ends 12 cm earlier than the real length allows; the model keeps the real length. Engine cover is one dark pane |
| 62 | 5.6 cm at the front fenders and 6.4 at the rear ones, seen from the front and the rear (corners not round enough) |
| 59 | Body 3.9 cm in the side and top view. Four pipes are as the old model had them, not on the sheet |
| 56 | No matching sheet: roofline, overhangs and plan are by eye; the tail is the concept car's |
| 55 | Rear comes from a race car: lamps, outlets and pipes need a photo. Top view only measured at nose and tail |
| 53 | 4.7 cm in the top view near the front wheels, the tail lip sits higher than the sheet's |
| 54 | 4.4 cm in the top view. Rear bumper is the standard car's; the photo's version may have another |
| 74 | Same gaps as 66 |
| 66 | Slits round the side duct and the mouth are closed now, as on 74 |
| 66 | Best match. 3.9 cm in the top view, roof edge 7.5 in the front view |

## Real lights, one line per car
- 64: slim triangle that climbs the fender to a point, dark inside, one projector low and inside, one light strip up the outer edge.
  Rear: one ring lamp each side, 17 cm across, dark centre.
- 66: hooked dark shape that runs on into the mouth, slim lens under the upper edge, thin light line along the lower one.
  Rear: one thin line of light round the outside of a mesh that swells at the corners and falls to the bumper.
- 67: upright teardrop under clear glass, four square projectors. Rear: slim dark lamp, two floating blades that meet at the corner.
- 68: dark almond leaning up the fender, one big projector, light line under it. Rear: capsule, light round a dark slot.
- 57: broad wedge, a light blade above and two chambers below, dark bars between. Rear: big ring lamps with a dark core.
- 74: as 66. Blue line along the top of the door blade, light six-spoke wheels, dark paint.
- 53: slim dark wedge climbing outwards, six square lenses in a row. Rear: slanted dark lamp, one lit bar and a thin line round its lower outer edge.
- 54: dark wedge up the fender, two projectors, a jagged light line along the lower edge; light bar in the bumper duct. Rear: two rings a side
  (20 and 15 cm) with dark cores.
- 55: dark three-cornered lens lying back on the fender, two projectors, a blade of light on top. Rear: slim dark lamp with three round lights,
  tall mesh outlet under it, three pipes in a triangle.
- 56: dark cat's eye up the fender, two projectors, light line along its lower edge. Rear: half-round lamp in two panes, slot under it.
- 58: big dark teardrop under clear glass up the fender, three round lights. Rear: two rounds a side in bright rings on a dark oval, slats between.
- 59: slim dark scowl, pointed inside, three slanted bars, a projector, a thin line below; a light bar in the bumper. Rear: three upright bars.
- 60: two halo rings a side with a dark bowl and a small lens, in one dark band. Rear: one dark band, a racetrack of light at each end.
- 61: upright slanted lozenge, two lenses, light line along the lower edge. Rear: two arrows of light on a dark panel (from the old model).
- 62: flat bright bowl under clear glass, one long and two round lenses. Rear: two rings a side with dark cores.
- 63: dark four-cornered pane on the slope, wide above, two projectors, angled light line. Rear: dark pod at each corner, three lit panes over mesh.
- 65: four-cornered dark pane that widens outwards, two projectors, a seam of light along the lower and outer edge. Rear: broad lamp in two panes.
- 69: a claw: slim dark wedge above, one thick line of light down the outer end and back inwards. Rear: one line across with hooks (old model).
- 243: upright clear bowl, two round lenses, amber bar below. Rear: black band, two rounds a side, the outer one with an amber core.
- 244: clover of two large rounds and a small one. Rear: three rounds stacked at each end of a dark recess, four pipes in one ring.
- 245: dark leaf that leans outwards, two round lenses in bright rings. Rear: dark wedge in two panes, pipes in a long recess.
- 246: a large and a small round a side in bright bowls, fog lamp and amber bar below. Rear: four lit louvres in a dark frame.

## Wings added, for the merge session
67 and 68 have a factory wing now. Their TABLE rows in tools/gen_kits.gd were not changed (not allowed here): check both. 53 has a low deck lip now (none before): check its row too. 54, 56, 60, 61, 63 and 69 still have their wing. New: 62 has a
raised wing, 58 and 59 a low lip in body colour. Check rows 58, 59 and 62 as well.

## State of the files
- Scripts, GLBs and kits belong together and are all in the project. After a change of a script: run it (Python 3.13, bpy 5.3.1), import, bake
  the kits of that car with gen_kits.gd -- ids=NN, run the four tests.
- docs/new_cars_S.json has 243-246 (same layout as new_cars_A.json). Ratings are estimates.
- docs/car_references/compare/NN_views.png are repaired or turned copies of sheets that views_S.json points to. Keep them.

## Good to know
- views_S.json has all 22 cars (61 and 69: photo only). Checked against the grid for all: look at the wheel positions of the others before modelling.
- 246's sheet is a patent drawing of about 4.55 m, the real car is about 4.86 m.
- `python tools/blender/cars/extra_S.py grid <id>` lays a grid in metres over every view (read lamps and openings straight off it);
  `extra_S.py corners <id>` renders front corner, rear corner, below and whole car. Both write to /tmp/tier_s.
- extra_S.run() replaces run_skin_car. It joins flat splinters only while the whole joined face stays within `slack` of one plane. Keep
  slack between 0.002 and 0.0036: more, and patches sink into the paint. Look at the glass and stripes after every change of it.
- New in extra_S.py: sunk() = scoop() for an opening that has a patch round it (no see-through slit); deck_lip() = a lip that the deck does
  not poke through; `extra_S.py holes <id>` finds slits. A slit at a duct's corner goes away when its polygon starts at another corner.
- Lamp rings near the top edge of the tail: raise the belt there above the ring and use cone=0.30, or they smear over the edge (54).
- Measured curves put straight into shape() land within 3 to 5 cm in the first round; then only details are left.
- rear_lean above about 0.08 at the bottom together with a big rear sweep tears the lower corner open (55).
- arch_lips() in extra_S.py = bolted-on wheel arches (60), about 110 triangles for n=5.
- "ground" in a view of views_S.json = pixel row of the road on the sheet, for sheets that are cut off above it (58, 62).
- A see-through line beside a roof in another colour goes away with k.roof(mat, inset=-0.015).
- Cloud copy: staged files of an earlier session stay in the uploads folder. Copy single files from there, never the whole folder: it
  brings back old scripts.
- Lamps: a Head_Lamp part whose top is 2 cm or more below the highest lamp counts as a fog lamp for the kits and costs them triangles. 67's two
  lower projectors moved up 1.5 to 2 cm for that reason (its Widebody kit had 608 of 600 triangles).
- Lowest sill that leaves the kits enough room above the road: about 0.12.
- strip() draws a thin line of light, mitred at its bends. The shoulder can not be lower than the wheel arch + 6 cm: lower arch_z (64).
- compare_views.py takes minutes per car on big sheets because Pillow's flood fill is slow; swapping it for cv2.floodFill in a private
  wrapper makes it a few seconds with the same result.

## Photos wanted
Straight rear and rear three-quarter of: 64 LaFerrari, 66 McLaren P1, 67 Porsche 918, 68 Koenigsegg Agera RS (front lamps lit, too),
57 Ford GT 2017,
53 NSX Type S, 54 GT-R Nismo, 55 LFA (road car), 56 Viper ACR (also straight side),
58 Saleen S7, 59 Mustang GT 2018, 60 Challenger Hellcat Widebody (also straight side and front), 63 Murcielago LP670-4 SV, 65 Audi R8,
69 Yangwang U9 (also straight side, front and top), 244 Zonda Cinque (front, rear and side), 61 Sesto Elemento (also straight side, front
and top), 62 Veyron. Later also: front, rear and side of 245 Carrera GT (roof on), 246 CLK GTR road car. Put them in docs/car_references/photos/<id>_rear.jpg.

## Next
Nothing left in this tier except photos: when rear photos arrive, correct the rear lights, one round per car.
