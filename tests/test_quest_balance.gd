extends GutTest
## GDM-10 quests against the handbrake drift (GDM-05): a scripted player with two arrows and a handbrake can finish them.

const ScriptedPlayer := preload("res://tests/soak/scripted_player.gd")
const DT := 1.0 / 60.0


## Enough of a race for the real quest rules: the track, the player's car, no markers.
class Stage extends RaceDirector:
	func add_marker(_pos: Vector2, _color: Color, _radius: float) -> MeshInstance3D:
		return null
	func add_gate(_s: float, _kit: String) -> MeshInstance3D:
		return null
	func add_cone(_pos: Vector2) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		add_child(m)
		return m


## Plays a quest to its end with `each_tick(rule, pilot)` choosing how to drive. Returns the finished rule.
func _play(id: String, car: CarStats, each_tick: Callable) -> QuestRule:
	var quest := Quests.by_id(Config.quests, id)
	var stage := Stage.new()
	autofree(stage)
	stage.track = Track.new()
	autofree(stage.track)
	stage.track.load_from(Config.track_data(str(quest.track)), false, true)
	stage.player = CarController.new()
	autofree(stage.player)
	var sim := stage.player.sim
	stage.player.model = sim.model
	sim.configure(car if car != null else Config.special_by_key(str(quest.vehicle)), Config.physics, Config.surfaces)
	sim.attach(stage.track)
	sim.auto_respawn = true
	var pose := stage.track.grid_pose(stage.track.player_slot)
	sim.place(pose.pos, pose.heading)
	var pilot: ScriptedPlayer = ScriptedPlayer.new()
	pilot.set_route(stage.track.routes[0], pose.pos, stage.track.road_width, Config.ai)
	var rule := QuestRules.create(str(quest.mode))
	rule.setup(stage, quest)
	pilot.take_gutters = not rule is DeliveryRun
	pilot.use_brake = rule is DeliveryRun
	pilot.grip_only = rule is DeliveryRun
	while not rule.finished:
		each_tick.call(rule, pilot)
		pilot.drive(sim, DT)
		rule.tick(DT)
	gut.p("%s: %s in %.1f s, %s, score %s" % [id, "won" if rule.success else "lost", rule.time, rule.lines, str(rule.get("score"))])
	return rule


func test_trucks_and_deliveries_can_be_driven_without_tipping_or_spilling() -> void:
	for id: String in ["q_truck_1", "q_truck_2", "q_delivery_1", "q_delivery_2"]:
		assert_true(_play(id, null, func(_r: QuestRule, _p: ScriptedPlayer) -> void: pass).success, id)
	assert_false(_play("q_delivery_2", null, func(_r: QuestRule, p: ScriptedPlayer) -> void: p.show_off = true).success, "drifting all the way spills it")


func test_a_short_tap_of_the_handbrake_keeps_the_slip_under_the_quest_limits() -> void:
	for id: String in ["q_truck_1", "q_truck_2"]:   # cargo has no slide limit: its boxes are tested in test_cargo
		var quest := Quests.by_id(Config.quests, id)
		var m := CarModel.new()
		m.configure(Config.special_by_key(str(quest.vehicle)), Config.physics)
		m.reset(Vector2.ZERO, 0.0)
		m.vel = Vector2(0.0, -20.0)
		var most := 0.0
		for i in 60:   # already turning, then a quick tap of 0.15 s
			m.step(1.0, i >= 24 and i < 33, 1.0, 0.0, false, Surface.lookup(Config.surfaces, "asphalt"), DT)
			most = maxf(most, absf(m.slip_deg()))
		var limit := float(quest.params.yaw_limit_deg)
		gut.p("%s: a tap reaches %.1f of %.0f deg" % [id, most, limit])
		assert_between(most, 5.0, limit, id)


func test_the_taxi_can_slow_down_for_its_passengers() -> void:
	assert_true(_play("q_taxi_1", null, func(r: QuestRule, p: ScriptedPlayer) -> void:
		p.slow_to = float(r.params.pickup_speed_mps) - 1.0 if not r._carrying and r.player_pos().distance_to(r._target) < 160.0 else 0.0).success)


func test_drift_scores_are_within_reach() -> void:
	assert_true(_play("q_gymkhana_1", null, func(r: QuestRule, p: ScriptedPlayer) -> void:
		p.show_off = r._zones.any(func(z: Vector2) -> bool: return r.player_pos().distance_to(z) < float(r.params.zone_radius_m) + 6.0)).success)
	assert_true(_play("q_neon_1", null, func(r: QuestRule, p: ScriptedPlayer) -> void: p.show_off = r._score() < float(r.params.goal_score)).success, "without any style score")
	for car: int in [1, 23, 56]:
		var r := _play("q_driftking_1", Config.car(car), func(rule: QuestRule, p: ScriptedPlayer) -> void:
			var s := rule.d.track.main.s_of(rule.d.player.sim.main_idx)
			p.show_off = rule._zones.any(func(z: Vector2) -> bool: return s > z.x - 15.0 and s < z.y))
		assert_true(r.success, "car %d gets a medal" % car)
