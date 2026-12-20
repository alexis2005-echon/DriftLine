---
id: PCU-06
title: Style Score & XP Multiplier
status: Built
depends_on: [PCU-05, GDM-14]
---
## Story
As a player, a well-built car earns more XP.

## Rules
1. "How the car looks" is measured by rules: slots filled, rarity, family coherence, neon at night.
2. Slot base points: front bumper 10, rear bumper 10, side skirts 8, wide body 20, spoiler 12, hood / roof 10, neon underglow 15. Rarity multiplies points: Common ×1.0, Rare ×1.3, Epic ×1.6.
3. Style = Σ slotPoints × rarity × (1 + setBonus) + neonNightBonus. setBonus: 3 kits of the same family +15%, 5 or more +30% (the largest family count counts). neonNightBonus: +15 on night maps when the neon kit is equipped.
4. XP multiplier = 1 + Style / 250, capped at ×1.50. The multiplier is shown in the garage (Customize tab) and on the results screen, and applies to race XP only.
Tunables: data/style.json

## Acceptance
- GIVEN a stock car
  THEN multiplier = ×1.00
- GIVEN 5 Common Street kits
  THEN Style = (10+10+8+12+10) × 1.30 = 65 → ×1.26

## Open questions
(none)
