extends GutTest
## NET-04: an online race pays once, at most N a day, and the record survives a save and load.


func test_a_race_pays_once() -> void:
	var o := {}
	assert_true(NetResults.pay_allowed(o, "r1", 100, 10))
	NetResults.mark_paid(o, "r1", 100)
	assert_false(NetResults.pay_allowed(o, "r1", 100, 10), "same race id again")
	assert_true(NetResults.pay_allowed(o, "r2", 100, 10))
	assert_false(NetResults.pay_allowed(o, "", 100, 10), "no id, no pay")


func test_the_daily_limit_stops_pay_and_resets_next_day() -> void:
	var o := {}
	for i in 3:
		NetResults.mark_paid(o, "r%d" % i, 7)
	assert_false(NetResults.pay_allowed(o, "new", 7, 3))
	assert_true(NetResults.pay_allowed(o, "new", 8, 3), "a new day pays again")


func test_the_paid_list_stays_short() -> void:
	var o := {}
	for i in 100:
		NetResults.mark_paid(o, "r%d" % i, 1)
	assert_lte((o.paid as Array).size(), 40)
	assert_false(NetResults.pay_allowed(o, "r99", 2, 10), "recent ids are kept")


func test_the_record_survives_a_save() -> void:
	var p := Profile.new_game(1)
	NetResults.mark_paid(p.online, "abc", 5)
	var q := Profile.from_dict(p.to_dict())
	assert_false(NetResults.pay_allowed(q.online, "abc", 5, 10))
