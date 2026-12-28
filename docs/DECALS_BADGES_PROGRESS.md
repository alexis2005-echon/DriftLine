# Decals and car badges progress

Sources: `docs/DRIFTLINE_Decals_Badges_Data.json` (source of truth), `DRIFTLINE_Decals_Badges_Atlas.png`, the mockup (text only).

## Part 1: Names
- [x] 1.1 Atlas in assets/decals/, data/makers.json, data/decals.json, "maker" on every car, CarStats.full_name(), test. Done: Makers class, tests/test_makers.gd.
- [x] 1.2 Maker badge and names on the car screens, full name in story talk and results, maker filter in the shop. Done: garage, car screen (the car shop, with the 6-badge filter), parts shop stage, race room, film lines, pink slip; UI audit passes. Open: look at long names on the phone.
- [x] 1.3 Specs: CAR-04 (the 6 makers), PCU paint and customizing. Done: CAR-04 rule 3, PCU-02.

## Part 2: Badges and chrome names
- [x] 2.1 car_badge.gd: one mesh per maker, one material. Done: assets/shaders/badge.gdshader, sizes in makers.json "badge", tests/test_badges.gd.
- [x] 2.2 Placement on grille and trunk, data/badge_fixes.json. Done: CarBadge.places (rays; plate = rear trim patch); 69 cars x stock and kits pass, no per-car fix needed yet.
- [x] 2.3 Badges on every car; the Label3D text badge and badge_text removed; test. Done: CarBadge.fit from CarModels.instance_for (args car_name/with_badge gone). Paint.badge_for and the Badge row stay until 4.3.
- [x] 2.4 Chrome names on the 33 listed cars; test. Done: TrunkName (letters laid over the surface, shared badge material, hidden past 35 m), UiTheme.CHROME. Open: look at it on the phone.

## Part 3: Decals on cars
- [x] 3.1 car_decals.gd: zones and limits measured from the car. Done: data/decals.json "zones"; only car 67 has no rear window.
- [x] 3.2 Decal mesh clipped from the car's triangles, one material, windshield separate. Done: one mesh, assets/shaders/decal.gdshader (hide_windshield flag); a full car is under 400 triangles.
- [x] 3.3 Saved per car, save version up by one, migration, test. Done: DecalSet, save v12 (decals, decal_sets, owned_decals), paint.json badge_tags.

## Part 4: Decals tab
- [x] 4.1 Decals tab: zones, slots, tray with group filter, car turns to the zone. Done: scripts/ui/decals_tab.gd.
- [x] 4.2 Sliders and buttons, live preview. Done: one refit per frame.
- [x] 4.3 Buying and trying on; Badge row removed from Paint; test. Done: tests/test_decals_tab.gd; Line Breaker trophy now names the decal.
- [x] 4.4 Saved sets and copy to car; test. Done. Open: try the tab with fingers on the phone.

## Part 5: Rivals and Kings
- [x] 5.1 data/rival_decals.json: Kings, story rivals, 8 shared sets. Done: 6 Kings, Jace, 8 shared (RivalDecals).
- [x] 5.2 Shown wherever the rival's car appears; cached; test. Done: race, pursuit suspects, film cars; built while the grid loads. The loading screen shows no 3D cars.

## Part 6: Everywhere else
- [x] 6.1 Player decals in garage, race, replay, ghost, photo, cutscenes, results; thumbnails rebaked.
  - tests/test_decals_everywhere.gd 3/3. Replay, photo and results show the race car; driver view hides the whole body. 69 thumbnails rebaked (stock look, with badges and chrome names).
- [x] 6.2 Draw calls and triangles with a full grid, full GUT, specs.
  - Full GUT: 651 of 653 pass; city_apartment_05f (known) and a literal font size in decals_tab.gd, fixed after and its two test files re-run 18/18. Triangles 205k of 400k. Open: draw calls 173, limit 150 (165 without badges and decals).

## Notes
- 2026-12-26: `BIG_REWORK_PROGRESS.md` has no open part. `CONTROLS_PARTS_PROGRESS.md` does (1.8, 2.x, 3.x, 4.x) and a second session is working on it in this folder.

- Prices are Drift Dollars ("credits" in the plan): second brand of a group 500 to 900, third 1,000 to 1,500.
- The atlas is copied to assets/decals/atlas.png; the docs/ file stays, so the prompt still finds its sources.
- A badge stays off a spot where a kit wing or lip hides it; on Regalia widebody and Plume sport the badge moves a few cm for that.
- Migration: car 67 has no rear window, so its old badge text lands on the rear bumper.
- The trophy "Line Breaker" (data/trophies.json) now names its reward "Line Breaker decal".
- The six maker badges of the car shop sit in the header: in the list column they left the cards no room.
- "Use set" and "Copy to car" both work from a saved slot.
- Story rival = Jace only; the ten quick-race drivers wear the shared sets.

- Badges are not drawn beyond 30 m, decals beyond 60 m (distance only, not a player option).
- Draw calls, sprint start grid (Bridge Run): 173 with badges and decals, 165 without. The limit of 150 was already broken before this task. Triangles 205k of 400k.

## Ideas (not built)
