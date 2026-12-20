# DRIFTLINE plan notes

Source: `docs/DRIFTLINE_Development_Plan.pdf` (v1.0, Dec 2026), read as text via `pdftotext`.

## Pitch
Portrait one-thumb low-poly 3D drift racer, high tilted camera (Hot Slide style). Car auto-accelerates and auto-brakes; the player only swipes. Small swipe = clean line, big swipe = drift. Drift points pay Drift Dollars (DD), fill Turbo, and (x Style Score) give XP. 69 cars, 4 categories (Powerhouse, Touring, Import, Electric), tiers F-S, 9 launch tracks.

## Method
Spec-Driven Development: spec -> clarify -> plan -> tasks -> implement -> verify. Spec status: Draft, Ready, Built, Verified, Changed. Definition of Ready: story, rules with numbers, 2 acceptance criteria, no open questions. Definition of Done: acceptance tests green, 60 fps on reference phone, status Verified. No code without a spec ID in the commit message. Balance numbers live in `data/*.json`, never hard-coded.

## Phases (about 44 weeks to soft launch)
| Phase | Specs | Deliverable |
|---|---|---|
| P0 Foundation (2 wk) | constitution, glossary, template, schemas | Godot project, CI headless tests, JSON importer |
| P1 Core Driving Feel (6 wk) | GDM-01..06, MAP-03 | Vertical slice: Tsubame on Apex track, camera, swipe, drift, scoring, boost, auto-brake. Gate: 4/5 testers rate drifting 4/5, 60 fps mid-range Android |
| P2 Race Modes & AI (6 wk) | GDM-07, 08, 09, SYS-03 | Circuit, Sprint, Pursuit with AI |
| P3 Vehicle Roster (7 wk) | CAR-01..04, GDM-12 | 69 cars in cars.json, low-poly models |
| P4 Progression & Economy (6 wk) | GDM-11, 13, 14, SYS-01 | Wallet, XP/level, dealer, cloud save |
| P5 Parts, Shop, Roulette (6 wk) | PCU-01..04 | 5 parts x 4 tiers, roulette with pity |
| P6 Customization & Style (6 wk) | PCU-05, 06 | 7 kit slots, Style Score XP multiplier |
| P7 Maps & Tracks (19 wk) | MAP-01, 02 | 9 tracks + reverse/night variants |
| P8 Side Quests (6 wk) | GDM-10 | Quest board, 7 special modes, 6 special vehicles |
| P9 UI/UX, Audio, Polish (9 wk) | SYS-02, 04, 05, 06 | HUD, FTUE, haptics, audio, VFX |
| P10 Balance, QA, Launch (8 wk) | - | Crash-free 99.5%, soft launch |

Milestones: M1 Vertical Slice W8 (go/no-go), M2 Alpha W24, M3 Content W34, M4 Beta W38, M5 Soft launch W44.

## Spec IDs (34)
- GDM (14) Game Display & Mechanics: 01 camera, 02 auto-accel, 03 swipe steer, 04 auto-brake, 05 drift physics+scoring, 06 boost, 07 Circuit, 08 Sprint, 09 Police Pursuit, 10 side quests, 11 currencies, 12 tiers, 13 unlocking, 14 level/XP.
- PCU (6) Parts/Customization/Upgrades: 01 upgrade tiers, 02 shop, 03 five parts, 04 roulette, 05 body kit slots, 06 Style Score.
- CAR (4): 01 categories/stat profiles, 02 pricing, 03 roster (69), 04 fictionalization.
- MAP (4): 01 environments/access, 02 track catalogue, 03 surface physics, 04 terrain from contour maps.
- SYS (6, added): 01 save, 02 settings, 03 AI driver, 04 onboarding, 05 audio/haptics/VFX, 06 telemetry.

## Architecture
Godot 4 GDScript, Mobile renderer, flat-shaded vertex-colour materials (no textures). Custom arcade model on the ground plane (not rigid body), fixed 60 Hz physics with render interpolation. One racing-line spline per track drives auto-brake, AI, checkpoints. Data-driven cars (JSON -> Resources). Budget: <=120 draw calls, <=150k tris, 1 shadow light, 60 fps on ~10k-peso Android. Tests: GUT, one small file per spec.

## Layout proposed by the plan
`specs/` (000-constitution.md, glossary.md, GDM/, PCU/, CAR/, MAP/, SYS/), `data/` (cars, parts, kits, quests, economy .json), `game/` (Godot 4 project), `tests/` (one file per spec).

## Deviations / plan inconsistencies (decided this session)
- Plan puts the Godot project in `game/`; this repo keeps `project.godot` at the root (per session brief).
- Spec status board lists MAP-04, the layout lists only MAP-01..03. Not needed for P1.
- Drift entry: GDM-05 says |β| > 12° (exit 7°); MAP-03 says dirt entry |β| > 9°. Used 12° on asphalt, 9° on dirt, 7° exit on both.
- Plan formula `v_l *= 1 - grip*dt` alone bleeds speed in a slide; `lateral_to_forward` (physics.json) hands back a fraction of the speed lost. Tuning constant, not a new rule.
- Tsubame stats are not in the text; derived from CAR-01 (tier F base 30, Import profile, rank 0).
