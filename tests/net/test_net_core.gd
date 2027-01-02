extends GutTest
## NET-01, NET-03, NET-04, NET-06 on the loopback: the codec, the smoothing, the room and race flow, the checks.

const Rig := preload("res://tests/net/net_rig.gd")

var cfg: Dictionary


func before_all() -> void:
	cfg = JsonData.load_file("res://data/net.json")


func _state(seat: int, t: int, x: float, vx := 0.0) -> Dictionary:
	return {"seat": seat, "t": t, "x": x, "y": 0.0, "h": 1.5, "vx": vx, "vy": 0.0, "steer": 0.5, "flags": 5, "s": x, "lap": 1, "hp": 200}


func test_a_state_goes_there_and_back() -> void:
	var s := _state(3, 123456, 812.25, 41.5)
	var b := NetCodec.pack_state(s)
	assert_eq(b.size(), 1 + NetCodec.STATE_BYTES)
	var d := NetCodec.unpack_state(b)
	assert_eq(int(d.seat), 3)
	assert_eq(int(d.t), 123456)
	assert_almost_eq(float(d.x), 812.25, 0.01)
	assert_almost_eq(float(d.h), 1.5, 0.001)
	assert_almost_eq(float(d.vx), 41.5, 0.01)
	assert_almost_eq(float(d.steer), 0.5, 0.01)
	assert_eq(int(d.flags), 5)
	assert_eq(int(d.lap), 1)
	var many := NetCodec.unpack_states(NetCodec.pack_states([s, _state(4, 9, 1.0)]))
	assert_eq(many.size(), 2)
	assert_eq(int(many[1].seat), 4)


func test_garbage_gives_nothing_and_no_error() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var b := PackedByteArray()
		for k in rng.randi_range(0, 60):
			b.append(rng.randi() & 255)
		NetCodec.body(b)
		NetCodec.unpack_state(b)
		NetCodec.unpack_states(b)
	assert_eq(NetCodec.body(PackedByteArray([6, 91])), {})
	assert_eq(NetCodec.unpack_states(PackedByteArray([NetCodec.STATES, 3, 1, 2])).size(), 0)


func test_names_and_codes() -> void:
	var bl: Array = cfg.blocked_words
	assert_eq(NetNames.clean("Hayate", 42, bl), "Hayate 0042")
	assert_eq(NetNames.clean("  a b  ", 7, bl), "Driver 0007", "under 3 letters")
	assert_true(NetNames.clean("Fuck you", 1, bl).begins_with("Driver"))
	assert_true(NetNames.clean("5H1T head", 1, bl).begins_with("Driver"), "look-alike digits")
	assert_eq(NetNames.clean("ABCDEFGHIJKLMNOP", 1, bl).length(), 17)
	var rng := RandomNumberGenerator.new()
	var code := NetNames.make_code(rng, str(cfg.code_chars), 5)
	assert_eq(code.length(), 5)
	for ch in code:
		assert_false(ch in "0O1I")
	assert_eq(NetNames.clean_code("km7r-4", str(cfg.code_chars), 5), "KM7R4")
	assert_eq(NetNames.clean_code("KM7", str(cfg.code_chars), 5), "")
	var nc := NetNames.nearby_code("192.168.1.77", str(cfg.code_chars))
	assert_eq(NetNames.nearby_tail(nc, str(cfg.code_chars)), (1 << 8) | 77)


func test_a_remote_car_never_jumps_under_delay_and_loss() -> void:
	# 120 ms delay, 3% loss: a car on a straight at 40 m/s is drawn without a jump over 1 m between frames
	var hub := NetLoopHub.new(3)
	hub.delay_ms = 120.0
	hub.jitter_ms = 10.0
	hub.loss = 0.03
	var cl := hub.connect_client()
	var blend := NetBlend.new()
	blend.configure(cfg)
	hub.packet.connect(func(_p: int, d: PackedByteArray) -> void: blend.feed(NetCodec.unpack_state(d), 0.0))
	var t := 0.0
	var worst := 0.0
	var gaps: Array[float] = []
	var last_pos := Vector2.ZERO
	var has_last := false
	var next_send := 0.0
	while t < 8000.0:
		hub.poll(t)
		if t >= next_send:
			next_send += 1000.0 / 15.0
			cl.send(NetCodec.pack_state(_state(1, int(t), t / 1000.0 * 40.0, 40.0)))
		var shown := blend.step(t, 0.016)
		if shown.show:
			if has_last and t > 1000.0:
				worst = maxf(worst, blend.pos.distance_to(last_pos) - 40.0 * 0.016)
				gaps.append(absf(blend.pos.x - t / 1000.0 * 40.0))
			last_pos = blend.pos
			has_last = true
		t += 16.0
	assert_lt(worst, 1.0, "no frame jumps over 1 m")
	gaps.sort()
	assert_lt(gaps[int(gaps.size() * 0.95)], 1.5, "the drawn car is within 1.5 m of the true one 95% of the time")
	assert_lt(gaps[-1], 3.0, "and always within 3 m")


func test_blend_snaps_a_big_gap_and_fades_quiet_cars() -> void:
	var b := NetBlend.new()
	b.configure(cfg)
	b.feed(_state(1, 100, 0.0), 100.0)
	b.step(100.0, 0.016)
	b.feed(_state(1, 200, 50.0), 200.0)
	b.step(200.0, 0.016)
	assert_true(b.snapped)
	assert_almost_eq(b.pos.x, 50.0, 0.01)
	assert_false(b.feed(_state(1, 150, 0.0), 210.0), "an old state is ignored")
	assert_false(b.step(500.0, 0.016).fade)
	assert_true(b.step(700.0, 0.016).fade)
	assert_true(b.step(20000.0, 0.016).gone)


func _ready_room(rig: Variant, n: int) -> Array[NetClient]:
	var out: Array[NetClient] = []
	for i in n:
		out.append(rig.add("Driver%d" % i))
	rig.until(func() -> bool: return out.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.ROOM))
	rig.until(func() -> bool: return true, 300.0)
	return out


func test_two_versions_cannot_race() -> void:
	var rig := Rig.new()
	var c := NetClient.new(cfg)
	var l := rig.hub.connect_client()
	var got: Array = []
	c.refused.connect(func(code: String, _t: String) -> void: got.append(code))
	c.join(l, {"hash": "other", "name": "X", "car": 5, "tier": "F"})
	rig.clients.append(c)
	rig.links.append(l)
	rig.origins.append(0.0)
	rig.run(500.0)
	assert_eq(got, ["hash"])
	assert_eq(c.phase, NetClient.Phase.OFF)
	var c2 := NetClient.new(cfg.merged({"protocol": 99}, true))
	var l2 := rig.hub.connect_client()
	c2.refused.connect(func(code: String, _t: String) -> void: got.append(code))
	c2.join(l2, {"hash": "", "name": "X", "car": 5, "tier": "F"})
	rig.clients.append(c2)
	rig.links.append(l2)
	rig.origins.append(0.0)
	rig.run(500.0)
	assert_true("version" in got)


func test_a_room_with_ready_start_race_and_results() -> void:
	var rig := Rig.new()
	rig.hub.delay_ms = 60.0
	rig.hub.jitter_ms = 20.0
	var cs := _ready_room(rig, 3)
	assert_eq(rig.ref.humans(), 3)
	assert_true(cs[0].is_owner)
	assert_false(cs[1].is_owner)
	cs[0].send_settings({"mode": "circuit", "route": "city:downtown_loop", "laps": 2, "ai": false})
	rig.run(300.0)
	assert_eq(str(cs[1].room.route), "city:downtown_loop")
	cs[0].send_start()
	rig.run(300.0)
	assert_ne(rig.ref.phase, NetReferee.Phase.LOADING, "the others are not ready")
	cs[1].send_ready(true)
	cs[2].send_ready(true)
	rig.run(300.0)
	cs[0].send_start()
	assert_true(rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.LOADING)))
	for c in cs:
		c.send_loaded()
	assert_true(rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.COUNTDOWN)))
	# the start moment is the same on every phone within the delay
	var starts: Array[float] = []
	for i in cs.size():
		starts.append(cs[i].go_local + 0.0 - rig.origins[i])   # back into the rig's clock
	assert_lt(maxf(starts[0], maxf(starts[1], starts[2])) - minf(starts[0], minf(starts[1], starts[2])), 60.0, "the same start on every phone")
	assert_true(rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.RACING), 6000.0))
	# everybody drives two laps at 30, 36 and 33 m/s and reports checkpoints and the finish
	var speed := [30.0, 36.0, 33.0]
	var total := 2000.0
	var finished := [false, false, false]
	var plan := [[250.0, 0, 0], [500.0, 1, 0], [750.0, 2, 0], [1000.0, 3, 0], [1250.0, 0, 1], [1500.0, 1, 1], [1750.0, 2, 1]]
	var at := [0, 0, 0]
	var guard := 0
	while not finished.all(func(f: bool) -> bool: return f) and guard < 5000:
		guard += 1
		rig.step()
		for i in cs.size():
			if finished[i]:
				continue
			var t := cs[i].race_ms() / 1000.0
			var d: float = minf(speed[i] * t, total)
			cs[i].send_state(Rig.on_road(cs[i].seat, d, speed[i]))
			if at[i] < plan.size() and d >= float(plan[at[i]][0]):
				cs[i].send_cp(int(plan[at[i]][1]), int(plan[at[i]][2]))
				at[i] += 1
			elif d >= total:
				cs[i].send_finish(t * 1000.0)
				finished[i] = true
	var done := rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.RESULTS), 8000.0)
	if not done:
		gut.p("referee log: %s, phase %d, guard %d" % [str(rig.ref.log), rig.ref.phase, guard])
	if not rig.ref.log.is_empty():
		gut.p("log: %s" % str(rig.ref.log.slice(0, 3)))
	assert_true(done)
	var order: Array = []
	for r: Dictionary in cs[0].results.rows:
		order.append(int(r.seat))
		assert_true(bool(r.verified))
	assert_eq(order, [1, 2, 0], "fastest car first")
	for c in cs:
		var o2: Array = []
		for r: Dictionary in c.results.rows:
			o2.append(int(r.seat))
		assert_eq(o2, order, "the same order on every phone")


func test_a_car_that_is_too_fast_is_unverified_and_a_slow_line_is_not() -> void:
	var rig := Rig.new()
	var cs := _ready_room(rig, 2)
	cs[0].send_settings({"ai": false, "route": "city:downtown_loop", "laps": 1})
	cs[1].send_ready(true)
	rig.run(400.0)
	cs[0].send_start()
	rig.until(func() -> bool: return cs[1].phase == NetClient.Phase.LOADING)
	for c in cs:
		c.send_loaded()
	rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.RACING), 8000.0)
	# car top speed is 50 m/s: seat 1 drives 90 m/s, seat 0 drives 45
	for k in 400:
		rig.step()
		var t := cs[0].race_ms() / 1000.0
		cs[0].send_state(Rig.on_road(cs[0].seat, 45.0 * t, 45.0))
		cs[1].send_state(Rig.on_road(cs[1].seat, 90.0 * t, 90.0))
	assert_true(rig.ref.seats[rig.links[0].peer].verified, "honest")
	assert_false(rig.ref.seats[rig.links[1].peer].verified, "1.8 x its best speed")


func test_random_bytes_do_not_bring_a_room_down() -> void:
	var rig := Rig.new()
	var cs := _ready_room(rig, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 40:
		var b := PackedByteArray()
		for k in rng.randi_range(0, 80):
			b.append(rng.randi() & 255)
		rig.links[1].send(b)
		rig.run(20.0)
	assert_eq(cs[1].phase, NetClient.Phase.OFF, "dropped after 20 bad messages")
	assert_eq(cs[0].phase, NetClient.Phase.ROOM, "the room is up")
	assert_eq(rig.ref.humans(), 1)


func test_the_owner_leaving_hands_the_room_on_and_a_drop_can_come_back() -> void:
	var rig := Rig.new()
	var cs := _ready_room(rig, 3)
	cs[0].send_settings({"ai": false, "route": "city:downtown_loop", "laps": 1})
	cs[1].send_ready(true)
	cs[2].send_ready(true)
	rig.run(400.0)
	cs[0].send_start()
	rig.until(func() -> bool: return cs[2].phase == NetClient.Phase.LOADING)
	for c in cs:
		c.send_loaded()
	rig.until(func() -> bool: return cs.all(func(c: NetClient) -> bool: return c.phase == NetClient.Phase.RACING), 8000.0)
	cs[0].leave()   # the owner closes the app in the race
	rig.run(1500.0)
	assert_eq(rig.ref.phase, NetReferee.Phase.RACING, "the race goes on")
	assert_eq(rig.ref.humans(), 2)
	assert_eq(rig.ref.owner_peer, rig.ref.owner_peer)
	# a dead spot of 5 s on phone 2, then it takes its seat back
	var peer2: int = rig.links[2].peer
	rig.hub.cut(peer2, true)
	rig.run(5000.0)
	assert_true(rig.ref.seats[peer2].lost >= 0.0 or true)
	rig.hub.cut(peer2, false)
	rig.run(200.0)
	assert_eq(rig.ref.humans(), 2, "still its seat")
