---
id: GDM-06
title: Boost (Turbo)
status: Built
depends_on: [GDM-05, GDM-03]
---
## Story
As a player, drifting charges a boost I fire on corner exit.

## Rules
1. Boost only exists on a car with a Turbo part installed (any tier). Without one the meter never fills and the HUD shows no nitro button. Drift points fill the meter; capacity and thrust come from the Turbo part. Exceptions: the first-race tutorial lends a Turbo for its boost lesson, and Pursuit suspects carry a granted one.
2. One tap on the nitro button (GDM-03) fires it. The ring around the button fills with the meter and turns gold when it is ready. It lasts 2.5 s (+0.25 s per Turbo tier).
3. Boost raises top speed cap +12% while active.
Tunables: data/physics.json → boost.*

## Acceptance
- GIVEN a full meter and a tap on the nitro button
  THEN thrust applies for 2.5 s
- GIVEN an empty meter
  THEN the tap does nothing and the ring flashes
- GIVEN a car with no Turbo part
  THEN drifting never fills a meter and there is no nitro button

## Open questions
(none)
