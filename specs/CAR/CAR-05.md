---
id: CAR-05
title: Liveries and Car Looks
status: Built
depends_on: [CAR-03, CAR-04, SYS-11]
---
## Story
As a player, every car has a look of its own that I can earn and wear.

## Rules
1. All 74 cars have one signature livery in data/liveries.json: name, body colour, pattern, 2 or 3 colours, scale, offset, finish, up to 4 decals and an unlock rule. No two share a design. Names are original.
2. Patterns are the 13 in scripts/logic/liveries.gd, drawn by assets/shaders/car_paint.gdshader and sized from the car itself. They continue over body kit parts that share the paint.
3. The five police cars and Precinct have police-style signature liveries, all different. Police cars in races keep the police look.
4. Unlock: level = the tier's unlock level + 0 to 5 and story = an event of the tier's chapter, from its 2nd event to its King, both rising with the price of the car. The car must be owned to wear it.
5. Workshop > Paint has a Livery row: None, the car's signature, then earned King and story liveries. The Garage previews the livery of a car the player does not own.
6. A livery and a plain colour are separate choices; picking a colour takes the livery off. The player's decals lie on top. Livery decals are not owned decals and use no decal slot.
7. The far view draws the main colour only.
8. Body shading is computed at load (CarGlb.shade), stripes are drawn by the paint shader, a custom rim replaces the factory rim, and kit trim uses car_trim.gdshader. A kit is at most 600 triangles; body and wheels of a car at most 1,800.

## Acceptance
- GIVEN data/liveries.json THEN there are 74 unique rows with valid patterns, decals and rules
- GIVEN a worn livery THEN it is still worn after saving and loading

## Open questions
(none)
- Built: tests/test_liveries.gd, tests/test_paint.gd, tests/test_decals.gd.
