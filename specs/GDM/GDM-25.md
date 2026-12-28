---
id: GDM-25
title: Automatic Weather
status: Built
depends_on: [GDM-07, ENV-10, SYS-03]
---
## Story
As a player, I sometimes find rain or fog on a route and have to drive for it.

## Rules
1. Circuit and Sprint from Choose event only. Not Pursuit, quests, duels, the tutorial or Test Drive. The player cannot pick it.
2. Each route rolls its own weather the first time it is seen: rain 18%, fog 12%, rain and fog together 3%, otherwise clear. Fog is 2.5 times as likely between 4:30 and 8:00, and 1.5 times on Mountain Pass and Coastal.
3. The roll is saved. A restart, quitting the race or closing the game does not change it. Finishing the race uses it up, and the next visit rolls again.
4. Rain halves the grip (never below 45% in total on dirt). Fog leaves it. Rain and fog together do both.
5. View: rain 50%, fog 25%, together 25% of the fog distance of the map, the same on every quality level. Lights off uses the shorter of the two views.
6. Choose event names the weather in the route list and says what it does above the prize.
7. Rivals drive on the same grip and slow down for it.
8. A top-three finish earns more Drift Dollars on place and drift pay: rain 25%, fog 15%, both 60%. XP and Gold stay. Choose event shows it on the route and above the prize; the results show it on its own line, also when it was missed.

Tunables: data/weather.json

## Acceptance
- GIVEN a route with rain WHEN the race is restarted or the game reopened THEN it still rains
- GIVEN a finished race THEN the route rolls again
- GIVEN fourth place in rain THEN the bonus is 0
- GIVEN rain THEN rivals finish without leaving the road

## Implementation notes
- Files: scripts/logic/weather.gd, scripts/vfx/rain.gd, assets/shaders/rain.gdshader, race_director.gd, vehicle_sim.gd, ai_driver.gd, event_select.gd, tests/test_weather.gd. Soak: ai_soak.gd -- pack weather=rain.
- The economy target (12 to 20 races per car) still holds with the bonus in tests/sim/economy_sim.gd: 12.3 to 18.7.
- Not done: phone check.
