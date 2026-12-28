class_name RaceFeedback
extends RefCounted
## What the player sees, hears and feels of the car: effects, sounds, haptics and camera shake.
## Split from RaceDirector (CODE-01); `d` is the race it works for.

var d: RaceDirector


func _init(director: RaceDirector) -> void:
	d = director


func _setup_feedback() -> void:
	AudioManager.race_music(d._pursuit)
	AudioManager.engine_start(d.player.car_id, d)
	d._skid = SkidMarks.new()
	d.add_child(d._skid)
	d._skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
	d._rival_skid = SkidMarks.new()
	d.add_child(d._rival_skid)
	d._rival_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))


## Per tick: edge-triggered effects (drift start, boost, wall hit, car bump, respawn) + engine/skid sound + skid marks.
func _feedback(dt: float) -> void:
	var sim := d.player.sim
	var drifting := sim.model.drifting
	var boosting := sim.nitrous.is_active()
	var sliding := DriftScorer.fx_strength(sim.model.slip_deg(), drifting, Config.feedback.vfx.drift_fx) > 0.0
	if sliding and not d._prev_drift:   # one pulse per drift, once the slide is visible
		Haptics.pulse("drift_start")
	if boosting and not d._prev_boost:
		var b: Dictionary = Config.feedback.vfx.boost
		AudioManager.sfx("boost")
		Haptics.pulse("boost")
		d.cam.shake(float(b.shake_amp), float(b.shake_dur_s))
		d.juice.on_boost_start()
	d._prev_drift = sliding or (d._prev_drift and drifting)
	d._prev_boost = boosting
	d.juice.speed_mps = sim.model.speed()
	var fast_lines := 0.0
	if not d.juice.sense.is_empty():
		fast_lines = float(d.juice.sense.lines_alpha) * Juice.speed_amount(d.juice.speed_mps * 3.6, float(d.juice.sense.lines_from_kmh), float(d.juice.sense.lines_full_kmh))
	d._lines_a = move_toward(d._lines_a, 1.0 if boosting else maxf(d.juice.sling * 0.7, fast_lines), dt / 0.25)
	d.hud.set_speed_lines(d._lines_a > 0.01, d._lines_a)
	if d.juice.on_combo(sim.scorer.combo) and d.track.map_id == "closed_circuit":
		AudioManager.sfx("crowd_cheer")   # the crowd cheers a big combo on the circuit
		if d.track.life != null:
			d.track.life.cheer()
	_wall_feedback()
	_air_feedback()
	_smack_feedback()
	_wear_feedback()
	_gutter_feedback()
	d._player_respawn()
	d._skid.update(d.player, dt)
	d.streaks.tick(d._all_cars(), d._night_amount(), dt)
	for c in d.rivals:
		if not c.frozen:
			d._rival_skid.update(c, dt)
	AudioManager.drive_update(d.player)


## The player's car has landed: a light shake and a thud (dust and the dip are drawn by the car itself).
func _air_feedback() -> void:
	var sim := d.player.sim
	if sim.landed_s <= 0.0:
		return
	if sim.landed_s > 0.15:
		var w: Dictionary = Config.physics.walls
		d.cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
		Haptics.pulse("collision")
		AudioManager.sfx("wall_hit", 0.55)
	if d.jump != null:
		var metres := d.jump.landed(sim)
		if metres > 0.0:
			d.hud.popup("JUMP", "Jump %s" % JumpRecord.text(metres))
	sim.landed_s = 0.0


## A pothole or the studs of a centre line under the player's car: a thud or a short rattle, and the car body jumps.
func _wear_feedback() -> void:
	var sim := d.player.sim
	var ev := sim.bump_event
	if ev == "":
		return
	sim.bump_event = ""
	var cfg := RoadWear.config()
	if ev == "studs":
		AudioManager.sfx("knock", 1.9)
		Haptics.pulse("drift_start")
		return
	AudioManager.sfx("knock", 0.75)
	d.player.motion.kick(Vector2(sim.bump_side, 0.4), float(cfg.kick_mps))
	if ev == "hole_fast":
		var w: Dictionary = Config.physics.walls
		d.cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
		Haptics.pulse("collision")


## A roadside thing the player's car knocked down (ENV-17): its sound, a shake and a haptic that match the hit, and the
## points it paid.
func _smack_feedback() -> void:
	var sim := d.player.sim
	var ev := sim.smack_event
	if ev == "":
		return
	sim.smack_event = ""
	var fx: Dictionary = SmackIndex.config().fx
	var sound := str(fx.sound[ev])
	if ev != "soft" and sim.smack_last in fx.wood:
		sound = str(fx.sound.wood)
	elif sim.smack_last in fx.jet:
		sound = str(fx.sound.jet)
	AudioManager.sfx(sound)
	var w: Dictionary = Config.physics.walls
	match ev:
		"heavy":
			d.cam.shake(float(w.shake.hit_amp), float(w.shake.hit_dur_s))
			d.player.spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FF7A1A"))))
			Haptics.pulse("collision")
			d.juice.on_impact()
		"light", "points":
			d.cam.shake(float(w.shake.graze_amp) * 0.5, float(w.shake.graze_dur_s))
			Haptics.pulse("drift_start")
			if ev == "points":
				d.hud.popup("SMACK", "SMACK +%d" % int(SmackIndex.config().hits.light.points))


## ENV-18: what the player sees, hears and feels of a gutter.
func _gutter_feedback() -> void:
	var run := d.player.sim.gutter
	var ev := run.event
	if ev == "":
		return
	run.event = ""
	var fx: Dictionary = GutterFinder.config().fx
	if fx.sound.has(ev):
		AudioManager.sfx(str(fx.sound[ev]))
	var w: Dictionary = Config.physics.walls
	match ev:
		"enter":
			d.hud.popup("GUTTER", "GUTTER RUN +%d%%" % roundi(float(GutterFinder.config().speed_gain) * 100.0))
			Haptics.pulse("boost")
		"miss":
			d.cam.shake(float(w.shake.graze_amp) * 0.5, float(w.shake.graze_dur_s))
			Haptics.pulse("drift_start")
		"thrown":
			d.cam.shake(float(w.shake.graze_amp), float(w.shake.graze_dur_s))
			Haptics.pulse("collision")


## Wall hit / car bump reactions for the player (GDM-05, ENV-07): shake, haptic, sound, sparks (orange on a wall, white
## on a bump), the red SLOWED tag on a wall or BUMP popup on a car, a 40 ms hit-stop and a paint flash. A graze shakes less
## than a hit.
func _wall_feedback() -> void:
	var sim := d.player.sim
	var graze := sim.wall_graze
	var ev := sim.consume_wall_event()
	if ev == "":
		return
	_impact_fx(ev, graze)


func _impact_fx(ev: String, graze: bool) -> void:
	var w: Dictionary = Config.physics.walls
	var sp: Dictionary = Config.feedback.get("sparks", {})
	if ev == "bump" or ev == "stun":   # stun: hit hard enough to lose control
		d.cam.shake(float(w.collision.shake_amp) * (1.8 if ev == "stun" else 1.0), float(w.collision.shake_dur_s) * (1.8 if ev == "stun" else 1.0))
		d.hud.popup("HIT" if ev == "stun" else "BUMP", "HIT" if ev == "stun" else "BUMP")
	else:
		var amp := float(w.shake.get("graze_amp", w.shake.hit_amp)) if graze else float(w.shake.hit_amp)
		var dur := float(w.shake.get("graze_dur_s", w.shake.hit_dur_s)) if graze else float(w.shake.hit_dur_s)
		d.cam.shake(amp, dur)
		d.hud.tag_slowed()
		d.player.spark_burst(Color.html(str(sp.get("wall", "#FF7A1A"))))
	Haptics.pulse("collision")
	AudioManager.sfx("wall_hit")
	d.juice.on_impact()
	d.player.contact_flash()
