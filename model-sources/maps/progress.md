# DriftLine Map Kit Progress

Model | Status | Triangles | Size (X x Y x Z m)
---|---|---|---
City/Office_04F | done | 170 | 18.00 x 15.00 x 15.30 m
City/Office_06F | done | 208 | 18.00 x 15.00 x 22.60 m
City/Office_08F | done | 266 | 18.00 x 15.00 x 29.80 m
City/Office_11F | done | 214 | 18.00 x 15.00 x 39.90 m
City/Office_15F | done | 156 | 18.00 x 15.00 x 53.40 m
City/Apartment_05F | done | 320 | 18.00 x 15.00 x 19.10 m
City/Apartment_08F | done | 258 | 18.00 x 15.00 x 29.10 m
City/Shops_03F | done | 146 | 18.00 x 15.00 x 12.50 m
City/Parking_04F | done | 136 | 18.00 x 15.00 x 16.60 m

## Overhaul status (Claude Code)
- [x] mountain_pass
- [x] suburban
- [x] city
- [x] coastal
- [x] dirt_rally
- [x] closed_circuit

Set-up checked 2026-12-24: next/ scripts copied to tools/. Mountain Pass PASS, other five maps equal to backup/.

### Mountain Pass (done 2026-12-24)
Checker PASS: routes 10.8 % max in game, wall and drop on 65 % of Summit Run, 3 exit roads, 1 lookout lot, 15 ground areas, 9 forests, 14 placements.
Changed: east-cliff node raised 1.8 m (Switchback Loop slope), long ridges instead of round bumps, foothills and valley in the south.
Leftovers: east exit starts just south of the east bend (the bend itself has no room).

### Suburban (done 2026-12-24)
Checker PASS: routes 10.5 % max in game, 322 houses with no overlap in 17 neighbourhoods with second rows, both sharp joins and both stubs gone, 1 exit road (east), 1 lot at the cul-de-sac, 26 ground areas, 22 groves, 36 garden placements.
Leftovers: none.

### City (done 2026-12-24)
Checker PASS: routes 5.6 % max in game, 420 buildings in rows facing the streets (taller to the centre), main square, park, 4 small car parks, 2 lots, 2 exit roads (south-east and west).
Knot by the north bridge: 4 tiny links merged into 2 junctions, 3 unused roads removed, the second lane to the bridge approach removed (Crosstown Run now drives the other one). Roads within 40 m of the bridges did not move.
Leftovers: the main square is only 38 x 32 m at px (314,816), the largest free block near downtown. Building count capped at 420 for phones.

### Coastal (done 2026-12-24)
Checker PASS: routes 7.8 % max in game (was about 43 % at the worst spot), sharp joins and stubs gone, 34 houses in 7 groups near the water, 2 beach car parks, exits north and south, sand, fields, palm groves, shacks, jetties and boats.
Leftovers: the south exit barrier stands only 13 m past the Coastal Run finish (checker WARN): the map border is 17 m away and a longer exit would need a sharp turn.
The graded heights are lower on the old hill tops (cut) and higher in the dips (fill).

### Dirt Rally (done 2026-12-24)
Checker PASS: routes 8.2 % max in game (was about 38 %), sharp join and stubs gone, gravel yard, exits east and south, fields, dirt tracks, pine woods, 4 farmyards and loose bales.
Leftovers: the two southern hill tops are cut down (road height range 49 m -> 32 m) so that roads close to each other keep gentle banks.

### Closed Circuit (done 2026-12-24)
Checker PASS: routes 7.2 % max in game, roads kept, paddock car park beside the pit area, pit building, control tower and 4 tents, 3 raised spectator banks with sponsor panels, 23 ground areas, 24 forests, 9 placements. No exit roads (none planned).
Leftovers: none.
