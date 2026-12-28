---
id: GDM-01
title: Landscape Display & 3D Camera
status: Built
depends_on: []
---
## Story
As a player, I hold the phone sideways and see a 3D world from just behind and above my car.

## Rules
1. Landscape only, either way up (sensor landscape); base size 2340x1080, supports 16:9 to 21:9.
2. Chase camera: FOV 46°, 10 m behind and 4.6 m above the car. Close 52°, bonnet 62°, bumper 68°, cockpit 60°. It turns with a 0.15 s lag and never trails the car by distance.
3. HUD inside OS safe areas (insets from DisplayServer safe area, scripts/ui/safe_area.gd); the race buttons (GDM-03) stay inside them too.
4. Screen zones: place, lap and time top left; map top right; the car a little below the middle; race buttons in the bottom corners with the speed at the bottom centre.
5. Camera leads the car along its velocity (look-ahead 8-11 m); slight yaw into drift.
6. The camera stays at least 2.5 m above the ground under it. When a building, cliff or bridge would hide the car it moves closer and higher, smoothly.
7. Boost zoom, shake, corner roll and the Reduced motion rules apply. Shake is scaled down for the shorter distance.
8. Nothing blocks the view: other cars dither away between the camera and the player, tyre smoke and dust are small and fade near the camera, headlight beams of cars behind or beside the camera are hidden, and the checkpoint line dims up close.
9. Rival name tags keep a small constant size on screen. They are hidden behind the player and more than 60 m ahead, and fade near the screen edges.
10. Replay "Follow" uses this camera. Low chase and TV are unchanged.
11. Medium stays within 150 draw calls and 400k triangles; to hold that at night, blob shadows are off on night tracks and front headlamps are drawn only for a camera ahead of the car.
Tunables: data/physics.json → camera.*

## Acceptance
- GIVEN the phone rotates
  THEN the game stays landscape
- GIVEN a 20:9 phone with a notch
  THEN no HUD element is clipped

## Open questions
(none)
