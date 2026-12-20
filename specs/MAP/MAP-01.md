---
id: MAP-01
title: Environments & Access
status: Built
depends_on: [GDM-12, CAR-01]
---
## Story
As a player, the map type matches the car.

## Rules
1. City / Urban / Street and Track: all categories, all tiers.
2. Dirt Rally: Touring and Import, Tier F–C only.
3. Event Select hides events a car cannot enter and explains why.
4. Mountain Pass, Coastal, Suburban and Closed Circuit carry no extra restriction in the plan (Mountain Pass is described as "Touring/Import friendly" only).
Tunables: data/access.json; each track/map JSON has an "environment" field.

## Acceptance
- GIVEN a Powerhouse car
  THEN no Dirt event can be entered
- GIVEN a Tier B Import
  THEN Dirt events are hidden

## Open questions
(none)

## Implementation notes
- Built: Event Select is map -> route. Each route card shows the minimap with the route drawn on it, length, mode, turns, tier range and access. Events the active car cannot enter are greyed with the reason.
- Event tier picker: limited to the tiers the player's level unlocks (and the route's tier range). Rivals and payout use the picked tier; the player keeps the active car.
