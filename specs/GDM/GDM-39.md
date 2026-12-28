---
id: GDM-39
title: Daily Challenge
status: Built
depends_on: [GDM-09, GDM-10, GDM-18, GDM-30, GDM-38]
---
## Story
As a player, I have one short event a day, and days in a row are worth something.

## Rules
1. Monday drift 6,000; Tuesday sprint in the rain; Wednesday tandem 5,000; Thursday cargo run; Friday touge; Saturday one dirt lap at bronze or better; Sunday suspect hunt and a roulette ticket.
2. A lent car and a fixed road. No car health, repairs or setup. Try as often as you like; the runs pay nothing.
3. Seven days in a row: a roulette ticket and 20 Gold. A missed day starts the count again.
4. A clock set back counts for nothing (the latest date the game has seen, as for the daily reward).

Tunables: data/daily.json.

## Implementation notes
- Files: scripts/logic/daily_challenge.gd, main.gd (_ask_daily, _start_daily, dev arg daily=0..6), room_events.gd (card), race_director.gd (ctx.daily). tests/test_daily_challenge.gd.
- Not done: phone check.
