---
id: GDM-06
title: Boost (Turbo)
status: Built
depends_on: [GDM-05, GDM-03]
---
## Story
As a player, drifting charges a boost I fire on corner exit.

## Rules
1. Drift points fill the meter; capacity and thrust come from the Turbo part.
2. Fire with a two-finger tap anywhere (ADDED); lasts 2.5 s (+0.25 s per Turbo tier).
3. Boost raises top speed cap +12% while active.
Tunables: data/physics.json → boost.*

## Acceptance
- GIVEN a full meter and a two-finger tap
  THEN thrust applies for 2.5 s
- GIVEN an empty meter
  THEN the tap does nothing and the bar flashes

## Open questions
(none)
