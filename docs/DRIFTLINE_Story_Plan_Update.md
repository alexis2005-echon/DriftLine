# DriftLine story plan: update 1.3

Changes sections 5 to 7 (GDM-22, GDM-16, UI-09) of `DRIFTLINE_Modes_and_Progression_Plan.pdf` (v1.2). Where the two differ, this file wins. Everything not named here stays as in the PDF: chapters, events, routes, star goals, characters and scenes.

PR numbers are from data/cars.json on 2026-12-25 (GDM-12). campaign.json stores the need of each event as a number; the validator of package 12.1 checks it against the rules below, so a new rating shows up as a failed check.

## 1. The Kings

| Ch. | King | Car | PR | He asks for | Loaner (with Sport Turbo) | Loaner PR |
|---|---|---|---|---|---|---|
| 1 | Dex Domingo | **Precinct** (was Pfennig) | 171 | 146 | Pfennig | 161 |
| 2 | Mara Quill | Falke | 253 | 228 | Hayate | 234 |
| 3 | Silas Reef | Lanze | 379 | 354 | Hime | 360 |
| 4 | Ada Vale | Rennwolf | 468 | 443 | Brawler | 448 |
| 5 | Ines Calder | Argent | 564 | 539 | Duelist | 549 |
| 6 | Orin Kade | Nordlys | 668 | 643 | Carbonio | 649 |

- A King drives the strongest car of his tier **that may enter his route** (data/access.json). Of equals, the most expensive.
- Mara races on dirt, where Powerhouse cars are not allowed. So she keeps the Falke, although the Magnate (PR 282) is the strongest Tier D car. The Tier D King quest runs on the closed circuit and does use the Magnate.
- The King never drives the player's car. If the player brings the same car, he takes the next strongest and asks for 25 less than that (GDM-23).
- `PrRules.boss`, `king_need` and `loaner` need the route's environment as an extra argument. Today they look at the tier only.

## 2. PR each event asks for

| Chapter | 1 | 2 | 3 | 4 | 5 | 6 | 7 | King |
|---|---|---|---|---|---|---|---|---|
| 1 Home Streets (F) | 115 | 115 | 123 | 115 | 115 | 115 | 138 | 146 |
| 2 Dust (D) | 215 | - | 218 | 215 | 221 | 215 | 225 | 228 |
| 3 Salt Air (C) | 315 | - | 325 | 315 | 315 | 335 | 344 | 354 |
| 4 City Lights (B) | 415 | 415 | - | 415 | 415 | 415 | 436 | 443 |
| 5 Thin Air (A) | 515 | 515 | 521 | 515 | 515 | 515 | 533 | 539 |
| 6 The Line (S) | 615 | 615 | 615 | 622 | 615 | 615 | 636 | 643 |

- Events 1 and 2, and every event without rivals (zones, pursuit, time attack), ask for the weakest car of the tier.
- Races and Jace duels climb from there to the King's number: event 3 a quarter of the way, 5 and 6 half, 7 three quarters.
- `-` is an event with a special vehicle (Mochi van, Pipsqueak kart, Fare taxi). No PR.
- No rival is more than 30 PR above the player (GDM-07). The King is the only exception.
- Table of Kings (6-7): the five beaten Kings drive five different Tier S cars, the closest to the player's PR within that limit.

## 3. Loaners

- Replaces rule 7. The loaner is the weakest car of the tier that is strong enough and may enter the route, stock with a Sport Turbo. Every event above has one. Loaner events pay in full.
- Dirt events of chapter 2 (1, 4, 5, 6, 7, King): Import and Touring cars only. A player with an Outlaw, a Magnate or any other Powerhouse gets the loaner offer with that reason.

## 4. Rewards

| First win over a King | v1.2 | Now |
|---|---|---|
| Drift Dollars | 3 x the tier purse | 1 x the tier purse |
| Car | none | Pink slip: 1 of 3 cars, face down (GDM-24) |
| Licence, Line Plate, livery, parts package, XP | as in v1.2 | no change |

The slip is given once per King, whether he is beaten in the story or in the quest (rule 8 of GDM-22).

| Chapter | Paid before | Pays now | Cheapest car of the next tier | Share |
|---|---|---|---|---|
| 1 (F) | 6,100 | 5,300 | 12,000 | 44% |
| 2 (D) | 16,400 | 14,600 | 35,000 | 42% |
| 3 (C) | 44,000 | 40,000 | 90,000 | 44% |
| 4 (B) | 115,300 | 106,300 | 220,000 | 48% |
| 5 (A) | 256,300 | 238,300 | 550,000 | 43% |

Package 12.6 is done when a chapter pays **40 to 50%** of that car (was 45 to 55%).

## 5. Changes from what was built since v1.2

- Save: Stats and campaign fields go into save **v7**. v6 is the whole-car kits (package 11.1).
- Weather (GDM-25): story events are clear, like quests, so a star goal means the same for everybody. An event may set its own weather in campaign.json.
- Radio lines (GDM-16 rule 3): there is no swipe zone any more. They must not cover the position bar, the minimap or the curve arrow.
- PR check: use the prompt that exists (scripts/ui/pr_prompt.gd) for every event, not only for Kings. The event sheet shows the PR needed and the player's.

## 6. Dex's pink slip

- Decided 2026-12-25: his three slips never hold an Outlaw or a Magnate. They are Powerhouse cars and may not enter 6 of the 8 events of chapter 2. Built (GDM-24 rule 2).

## 7. Changed while building (2026-12-25)

- Drift, combo and zone goals: the plan's numbers were first guesses from before the handbrake drift. They now lie between what a driver who only races scores and what one who drifts all lap scores. data/campaign.json has the numbers.
- Pay per chapter with a driver who only races: 49, 66, 38, 38 and 34% of the next tier's cheapest car (section 4 aimed at 40 to 50%). Drifting on purpose pays far more, see the drift payout of data/economy.json.
- Save version 8 (signature, SYS-09) follows version 7.
