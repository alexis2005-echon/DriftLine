---
id: PCU-05
title: Whole-car Kits
status: Built
depends_on: [PCU-02, CAR-03]
---
## Story
As a player, I change the whole look of my car with one kit made for it.

## Rules
1. Every roster car has three kits of its own: Minimal (Common), Sport (Rare) and Widebody (Epic), 207 in total. One tap fits a whole kit; there are no single parts. Without a kit the car is Stock. The six special vehicles have no kits.
2. Minimal: slim lip, thin skirts, rear valance, at most a small tail lip. Sport: bumper with splitter, skirts, finned diffuser, medium wing, tail or roof spoiler, hood vents where the hood is plain. Widebody: flares over all four wheels, deep bumper, wide skirts, large diffuser, large wing or tail.
3. Kits are cosmetic only (no performance stats). A Widebody moves the wheels out 4.5 cm to fill its flares; the hitbox is unchanged (fairness).
4. A kit fits only its own car. No two cars in a category share a recipe. Names and shapes are original.
5. A car whose model has a wing of its own (25 cars) keeps it: Sport and Widebody add a lip, end plates or a second blade.
6. Fit: every edge starts inside the metal, no metal comes through a cover, the main lamps stay visible (low fog lamps move to the kit's face), nothing enters the space of a tyre at any steering angle, and nothing hangs below 7.5 cm.
7. Bought in the Shop's Kits tab for DD or Gold (Minimal 10%, Sport 25%, Widebody 50% of the car tier's base price; Gold at least 5, 10, 15), or won. Buying puts the kit on. The kit worn is saved per car.
8. A kit token gives a random kit not owned yet for a car the player owns, or 20 Gold when there is none (the Shop asks first). A Rare kit reward works the same way, but gives a kit token when there is none.
Tunables: data/kits.json (recipes, generated), data/style.json

## Acceptance
- GIVEN any of the 207 kits
  THEN KitCheck finds no problem on its car, and it has at most 600 triangles and 2 materials
- GIVEN any kit
  THEN car stats are unchanged
- GIVEN a save from before whole-car kits (v5)
  THEN each old kit is one kit token, every car is Stock, and paint, stripe and badge are unchanged

## Open questions
(none)

## Implementation notes
- tools/gen_kits.gd holds the table of all kits, writes data/kits.json, bakes assets/kits/<id>.res and checks the fit. Run it after a car GLB, a recipe or the builder changed.
- scripts/cars/kit_hull.gd measures a car, kit_mesh.gd builds a kit on it, kit_check.gd checks it. Tests: tests/test_kits.gd.
