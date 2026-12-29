# Five features left out of 0.9.4

Branch fix-phases. One commit per step, no push, no merge. Full GUT runs once before and once after.
The uncommitted sound and police radio work found on 30 Dec was committed first (d5e492c), as asked.

Sources: docs/DRIFTLINE_Chase_Tutorial_Plan.pdf (its recommended answers are used for all eight questions),
docs/DRIFTLINE_Game_Review.md. No list of the 18 events exists; they are designed here (3 per chapter).

| Step | Status | Commit | Result | Open |
| --- | --- | --- | --- | --- |
| 1 Off-road slowdown by terrain | done | this commit | cap per map: pavement 85%, loose 80%, grass 70%, rock 65%, sand 60%; off-road tyres lose 40% of it; test_offroad and test_gutters 11/11 | how it feels: phone |
| 2 Low quality draw calls (limit 100) and triangles (limit 120,000) | part done | this commit | triangles max 122k before the fog change, City 119k after (was 173k), Closed Circuit 112k (was 190k); draw calls 118 to 157, about 44 of them HUD | draw calls still over 100; Low fog ends 20 m closer: check on the phone |
| 3 Pursuit start film, one start place, rolling start | done | 405a9b5 | 7.8 s film, frames checked; police now start on the suspect's road with 90 m run-up (was another road); no 3-2-1 | phone |
| 4 Takedown and arrest films, police side | done | 405a9b5 | frames checked; test_chase_scenes 8/8; Back now skips a film | phone |
| 5 Takedown and arrest films, chased player | part done | 405a9b5 | arrest before the results, tested; also fixed: a race never paused on focus loss | rival taken down by a patrol in a circuit race has no arrest; chased frames not looked at |
| 6 Lessons: gutters, blind attack, cops | done | 168b65d | card and driving view checked; test_lessons 13/13; reward moved to the end of the course | not played by hand; difficulty: phone |
| 7 Menu tour (Workshop and Garage) | done | 0e08a7e | 49 steps, one picture per step looked at; test_shop_tour 4/4 (full tour spends nothing, restart resumes, old players none) | not tapped through on a phone |
| 8 18 story events | done | this commit | events 8 to 10 in every chapter (66 in all, 198 stars); goals measured with tools/story_goals.tscn; map checked at phone and 16:9 shapes; test_campaign 12/12 | none driven by hand; duels and touge not added (each needs its own film); a chapter now pays about a third more |
| 9 Full tests, AI soak, economy sim, screen smoke | todo | | | |

## Note for the next APK
new_sounds/ (76 MB of source sounds, with import files) is inside the project folder and would be exported.
Leave it out in export_presets.cfg before exporting.
