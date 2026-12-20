---
id: SYS-02
title: Settings & Accessibility
status: Built
depends_on: [SYS-01, GDM-03, GDM-04]
---
## Story
As a player, I tune the game to my phone and my needs, and it applies at once.

## Rules
1. Settings are saved with the save system (SYS-01) and apply live, without a restart.
2. Audio: music volume, SFX volume. Haptics: on/off and strength.
3. Graphics quality Low / Medium / High changes shadow quality, particle caps, skid-mark cap and draw distance (data/settings.json). FPS cap 30 or 60.
4. On the first run the game measures frame time for about 2 s and picks Low on slow devices.
5. Steering sensitivity 0.6–1.6× (GDM-03). Auto-brake strength Full / Light (Light brakes later and gentler).
6. Accessibility: camera shake on/off, reduced motion (no shake, no screen flash, no speed lines, instant transitions), colour-blind friendly palette (tier and category colours always also carry a letter), text size (3 steps), left- or right-handed HUD layout.
7. Telemetry consent toggle (SYS-06) and a developer overlay toggle (FPS, tuning panel) live here too.
8. Minimum tap target 48 dp on every screen; layouts use anchors and containers and the OS safe areas.
Tunables: data/settings.json

## Acceptance
- GIVEN a changed setting
  THEN it applies immediately and is still set after a restart
- GIVEN a fresh install on a slow device
  THEN quality starts on Low
- GIVEN any setting missing from an old save
  THEN its default is used

## Open questions
(none)
- Built (Phase 7 part F): Settings toggles for the touch circle and steer dot (touch_guide) and the best-lap ghost car (ghost_car); auto-brake assist slider (autobrake_assist).
