---
id: ENV-16
title: Seasons
status: Built
depends_on: [GDM-25, GDM-26]
---
## Story
As a player, I see the year pass and feel it on the road.

## Rules
1. Spring, summer, autumn, winter. Three game days of racing each (36 minutes). A new save starts in summer.
2. An event keeps the season it had when it was first seen until it is finished, like the weather. Choose event shows it with its note.
3. Spring: wet patches. Summer: dusty road edge. Autumn: leaf carpets and twice as many leaf piles, more fog. Winter: 80% grip, snow on the edge, marked ice patches; rain falls as snow, a storm is a blizzard.
4. Differences per map: no snow on Coastal, 90% grip on the cleared Closed Circuit, mud on Dirt Rally, ice only on the big bridge of Bayline, red leaves on Maple.
5. No patches within 60 m of the start and the finish or in braking zones. Total grip never under 45%.
6. Time trials, medal ghosts, side quests and Highway Run have no season. The duel with Ines on Leaf Fall is always in autumn.

Tunables: data/seasons.json

## Implementation notes
- Files: scripts/logic/season.gd, road_patches.gd, scripts/vfx/road_season.gd, season_fall.gd, map_builder.gd, road_surface.gd, vehicle_sim.gd, event_select.gd, tests/test_seasons.gd.
- Saved: season_day and held_season in the profile. Dev: season=winter.
- Rivals in winter: 1 to 10% behind the test driver, 7% on average (tests/soak/ai_soak.gd season=winter).
