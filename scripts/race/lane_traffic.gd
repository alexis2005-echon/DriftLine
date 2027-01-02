class_name LaneTraffic
extends Node
## GDM-29: the cars of LaneRows on the road. They run on rails, so they cost no physics.

var rows := LaneRows.new()
var cars: Array[CarController] = []
var _track: Track


func setup(track: Track, cfg: Dictionary, tier: String, start_s: float, car_ids: Array[int], seed_value: int) -> void:
	_track = track
	rows.setup(cfg, tier, start_s, seed_value)
	for i in rows.cars.size():
		var c := CarController.new()
		c.car_id = car_ids[i % car_ids.size()]
		add_child(c)
		c.setup(track, c.car_id, false)
		c.tag_on_hud = true   # traffic has no name
		c.set_draw_distance(float(Config.physics.get("perf", {}).get("traffic_m", 330.0)))
		cars.append(c)
	show_cars(0.0)


## Puts the car nodes where the numbers say.
func show_cars(dt: float) -> void:
	var m := _track.main
	for i in cars.size():
		var r := rows.cars[i]
		cars[i].visible = r.live
		if not r.live:
			continue
		var s := fposmod(float(r.s), m.length)
		var h := m.heading_at_s(s)
		cars[i].show_pose(m.pos_at_s(s) + Vector2(cos(h), sin(h)) * float(r.lat), h + clampf(float(r.push) * 0.05, -0.4, 0.4), Vector2(sin(h), -cos(h)) * float(rows.cfg.traffic_speed), 0.0, 0, 1.0, dt <= 0.0)
