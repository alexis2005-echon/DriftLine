extends GutTest
## Big Rework page 11: the daily challenge.

const MONDAY := 20815   # 2026-12-28


func test_the_week_of_the_plan() -> void:
	assert_eq(DailyChallenge.weekday(MONDAY), 0)
	var modes: Array = []
	for i in 7:
		var args := DailyChallenge.race_args(MONDAY + i)
		modes.append(args[0] if args[0] != "quest" else args[2].mode)
		var ctx: Dictionary = args[3].ctx
		assert_true(ctx.daily and ctx.loaner)
		assert_not_null(Config.car(args[1]) if args[0] != "quest" or args[2].vehicle == "active" else Config.special_by_key(args[2].vehicle))
		assert_ne(Objectives.text(ctx.daily_goal), "")
	assert_eq(modes, ["sprint", "sprint", "tandem", "delivery_run", "touge", "time_trial", "pursuit"])


func test_the_lent_cars_may_drive_their_roads() -> void:
	for i in 7:
		var e := DailyChallenge.entry(MONDAY + i)
		assert_not_null(DailyChallenge.car_of(e), str(e.title))
	assert_eq(DailyChallenge.race_args(MONDAY + 1)[3].ctx.weather, "rain")


func test_seven_days_in_a_row_pay_a_ticket_and_twenty_gold() -> void:
	var p := Profile.new_game(1)
	var gold := p.wallet.gold
	var tickets := p.roulette_tickets
	for i in 6:
		DailyChallenge.complete(p, MONDAY + i)
	assert_eq([p.wallet.gold, p.roulette_tickets], [gold, tickets])
	var out := DailyChallenge.complete(p, MONDAY + 6)   # Sunday: the hunt's own ticket too
	assert_eq([out.streak, out.gold, out.tickets], [7, 20, 2])
	assert_eq(p.roulette_tickets, tickets + 2)
	assert_false(DailyChallenge.complete(p, MONDAY + 6).counted, "once a day")


func test_a_missed_day_starts_again_and_a_clock_set_back_counts_nothing() -> void:
	var p := Profile.new_game(1)
	DailyChallenge.complete(p, MONDAY)
	DailyChallenge.complete(p, MONDAY + 1)
	assert_eq(DailyChallenge.streak(p, MONDAY + 2), 2)
	assert_eq(DailyChallenge.streak(p, MONDAY + 3), 0)
	assert_eq(DailyChallenge.complete(p, MONDAY + 3).streak, 1)
	p.last_login_day = MONDAY + 10
	assert_false(DailyChallenge.complete(p, MONDAY + 5).counted)
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	assert_eq(back.daily, {"day": MONDAY + 3, "streak": 1})
