class_name RaceFeedback
extends RefCounted
## What the player sees, hears and feels of the car: effects, sounds, haptics and camera shake.
## Split from RaceDirector (CODE-01); `d` is the race it works for.

const SMOKE_PUFFS := 8   # the most puffs one impact may have

var d: RaceDirector
var _rival_audio: Array[AudioStreamPlayer3D] = []
var _passby_veh_cd := 0.0
var _passby_obj_cd := 0.0
var _impact_smoke: Array[CPUParticles3D] = []
var _smoke_i := 0
var _hit_at := Vector3.ZERO
var _hit_paint := Color(0.7, 0.7, 0.7)
var _hit_has_meta := false
var _warned := false
var _scrape_audio: AudioStreamPlayer
var _scrape_spark_t := 0.0


## Maps impact closing speed (m/s) to "rub", "hit" or "crash".
static func tier_for(closing: float, cfg: Dictionary) -> String:
	if closing < float(cfg.get("hit_mps", 3.0)):
		return "rub"
	if closing < float(cfg.get("crash_mps", 9.0)):
		return "hit"
	return "crash"


func _init(director: RaceDirector) -> void:
	d = director


func _setup_feedback() -> void:
	AudioManager.race_music(d._pursuit)
	AudioManager.engine_start(d.player.car_id, d)
	for rc in d.rivals:
		AudioManager.load_rival_engine(AudioMap.engine_profile(rc.car_id))
	_rival_audio.clear()
	for i in mini(2, d.rivals.size()):
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 7.0
		p.max_distance = 58.0
		p.volume_db = float(Config.feedback.audio.drive.get("rival_db", -13.0))
		d.add_child(p)
		_rival_audio.append(p)
	d._skid = SkidMarks.new()
	d.add_child(d._skid)
	d._skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
	d._rival_skid = SkidMarks.new()
	d.add_child(d._rival_skid)
	d._rival_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
	if d.road_traffic != null:
		d.road_traffic.skid = d._skid
	if d.hazards != null:
		d.hazards.skid = d._skid
	_impact_smoke.clear()
	for i in 2:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.visible = false
		p.one_shot = true
		p.explosiveness = 0.85
		p.local_coords = false
		p.amount = SMOKE_PUFFS
		p.lifetime = 0.85
		p.direction = Vector3(0, 1, 0)
		p.spread = 55.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 3.8
		p.gravity = Vector3(0, 1.2, 0)
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.6
		p.mesh = SmackFx.soft_dot(Color(0.85, 0.85, 0.88, 0.45), 1.0)
		p.finished.connect(p.hide)
		d.add_child(p)
		_impact_smoke.append(p)
	_scrape_audio = AudioStreamPlayer.new()
	_scrape_audio.bus = "SFX"
	var grind := AudioManager.load_sound("gutter")
	if grind != null:
		if grind is AudioStreamOggVorbis:
			var dup := (grind as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
			dup.loop = true
			_scrape_audio.stream = dup
		else:
			_scrape_audio.stream = grind
	d.add_child(_scrape_audio)


## Compiles pooled impact smoke emitters behind the loading screen.
func warm_up(on: bool, at: Vector3) -> void:
	for p in _impact_smoke:
		if not is_instance_valid(p):
			continue
		p.position = at + Vector3.UP * 0.5
		if not on:
			p.restart()
		p.emitting = on
		p.visible = on


func _burst_smoke(at: Vector3, puffs: int) -> void:
	if puffs <= 0 or _impact_smoke.is_empty():
		return
	var p := _impact_smoke[_smoke_i]
	_smoke_i = (_smoke_i + 1) % _impact_smoke.size()
	p.position = at + Vector3.UP * 0.5
	p.amount = clampi(puffs, 1, SMOKE_PUFFS)   # CPUParticles3D has no amount_ratio
	p.visible = true
	p.restart()
	p.emitting = true


func stop_extra_audio() -> void:
	for p in _rival_audio:
		if is_instance_valid(p):
			p.stop()
	if is_instance_valid(_scrape_audio):
		_scrape_audio.stop()
	if d.road_traffic != null:
		d.road_traffic.stop_audio()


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
	var warn := sim.model.oversteer_warn > 0.5
	if warn and not _warned:   # the tail is stepping out: one tick, about a quarter second before the spin
		Haptics.pulse("slide_warn")
	_warned = warn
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
	_sideswipe_feedback(dt)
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
	_tick_rival_audio_and_passbys(dt)


func _tick_rival_audio_and_passbys(dt: float) -> void:
	_passby_veh_cd = maxf(_passby_veh_cd - dt, 0.0)
	_passby_obj_cd = maxf(_passby_obj_cd - dt, 0.0)
	if AudioManager.is_race_paused():
		for p in _rival_audio:
			p.stop()
		return
	var ppos := d.player.model.pos
	var pvel := d.player.model.vel
	var pspd := d.player.model.speed()
	# Nearest 2 active rivals get lightweight 3D engine loops
	var nearest := []
	for i in d.rivals.size():
		var c := d.rivals[i]
		if c.frozen or not c.visible:
			continue
		var d2 := c.model.pos.distance_squared_to(ppos)
		if d2 < 58.0 * 58.0:
			nearest.append([d2, c])
			if d2 < 7.0 * 7.0 and _passby_veh_cd <= 0.0 and (pvel - c.model.vel).length() > 12.0:
				_passby_veh_cd = 1.8
				AudioManager.sfx("passby_vehicle")
	nearest.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for slot in _rival_audio.size():
		var p := _rival_audio[slot]
		if slot >= nearest.size():
			p.stop()
			continue
		var rc: CarController = nearest[slot][1]
		var prof := AudioMap.engine_profile(rc.car_id)
		var stream := AudioManager.load_rival_engine(prof)
		if stream == null:
			p.stop()
			continue
		if p.stream != stream:
			p.stream = stream
		p.global_position = rc.global_position
		p.pitch_scale = clampf((0.62 + 0.95 * rc.model.gearbox.revs) * AudioMap.engine_tune(rc.car_id), 0.55, 1.75)
		if not p.playing:
			p.play()
	# Roadside object/barrier whoosh when flying past close to the road edge
	if pspd > 24.0 and _passby_obj_cd <= 0.0 and d.track != null:
		var half_w := d.track.road_width * 0.5
		if absf(d.player.sim.main_lat) > half_w - 2.1 and absf(d.player.sim.main_lat) < half_w + 3.5:
			_passby_obj_cd = 2.6
			AudioManager.sfx("passby_object", randf_range(0.92, 1.12))


## The player's car has landed: clean 4-wheel suspension thud vs sloppy/nose-first bounce + wobble.
func _air_feedback() -> void:
	var sim := d.player.sim
	if sim.landed_s <= 0.0:
		return
	if sim.landed_s > 0.12:
		var w: Dictionary = Config.physics.walls
		if sim.land_quality == "sloppy" or sim.land_quality == "flipped":
			d.cam.shake(float(w.shake.hit_amp) * 0.75, float(w.shake.hit_dur_s))
			d.cam.kick(Vector2(0.0, 1.0), 0.55)
			Haptics.pulse("collision")
			AudioManager.sfx("wall_hit", 0.65)
			d.player.motion.kick(Vector2(sim._land_wobble_dir * 0.7, 0.9), 8.0)
		else:
			# Clean 4-wheel landing: satisfying suspension thud, gentle settle.
			d.cam.shake(float(w.shake.graze_amp) * 0.65, float(w.shake.graze_dur_s))
			Haptics.pulse("drift_start")
			AudioManager.sfx("wall_hit", 0.42)
			d.player.motion.kick(Vector2(0.0, 0.35), 3.5)
	if d.jump != null:
		var metres := d.jump.landed(sim)
		if metres > 0.0:
			d.hud.popup("JUMP", "Jump %s" % JumpRecord.text(metres))
	sim.landed_s = 0.0
	sim.land_quality = ""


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
			var is_fork := sim.smack_last == "forklift"
			var cr_cfg: Dictionary = Config.feedback.get("crash_tiers", {}).get("crash", {})
			d.cam.shake(float(w.shake.hit_amp), float(w.shake.hit_dur_s))
			d.player.spark_burst(Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FFF4C2"))))
			Haptics.pulse("collision")
			d.juice.on_impact(float(cr_cfg.get("hitstop_s", 0.09)) if is_fork else -1.0)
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


func _impact_fx(ev: String, graze: bool, closing: float = -1.0, at: Vector3 = Vector3.ZERO, vel: Vector2 = Vector2.ZERO, paint: Color = Color(0.7, 0.7, 0.7), horn: String = "") -> void:
	var w: Dictionary = Config.physics.walls
	var sp: Dictionary = Config.feedback.get("sparks", {})
	if ev == "bump" or ev == "stun":
		var tiers: Dictionary = Config.feedback.get("crash_tiers", {})
		var spd := d.player.sim.last_closing if closing < 0.0 else closing
		var tier_id := tier_for(spd, tiers)
		var tier: Dictionary = tiers.get(tier_id, {})
		d.cam.shake(float(tier.get("shake_amp", w.collision.shake_amp)), float(tier.get("shake_dur_s", w.collision.shake_dur_s)))
		var sign_txt := str(tier.get("sign", "HIT"))
		d.hud.popup(sign_txt, sign_txt)
		d.player.spark_burst(Color.html(str(sp.get("bump", "#FFFFFF"))), int(tier.get("sparks", 9)))
		var pos := _hit_at if (at == Vector3.ZERO and _hit_has_meta) else (at if at != Vector3.ZERO else d.player.position)
		var col := _hit_paint if _hit_has_meta else paint
		_hit_has_meta = false
		var perf: Dictionary = Config.physics.get("perf", {})
		var parts_n := mini(int(tier.get("parts", 0)), int(perf.get("parts_max", 26)))
		if parts_n > 0 and d.track != null:
			var smfx := d.track.get_node_or_null("SmackFx") as SmackFx
			if smfx != null:
				smfx.burst_crash_parts(pos, d.player.model.vel if vel == Vector2.ZERO else vel, parts_n, col)
		_burst_smoke(pos, int(tier.get("smoke", 0)))
		if bool(tier.get("skid", false)) and d._skid != null:
			d._skid.scrape(d.player.model.pos, d.player.position.y, d.player.model.vel if vel == Vector2.ZERO else vel)
		Haptics.pulse(str(tier.get("haptic", "collision")))
		AudioManager.sfx(str(tier.get("sound", "wall_hit")), 1.0, "SFX", float(tier.get("sound_db", 0.0)))
		if tier.has("extra_sound"):
			AudioManager.sfx(str(tier.extra_sound))
		if tier_id == "crash" and horn != "":
			AudioManager.sfx(horn)
		var hs := float(tier.get("hitstop_s", 0.0))
		if d.net == null and hs > 0.0:
			d.juice.on_impact(hs)
		if tier_id == "crash" or tier_id == "hit":
			d.cam.kick(d.player.sim.last_hit_dir, 1.0 if tier_id == "crash" else 0.55)
		d.player.contact_flash()
		return
	var amp := float(w.shake.get("graze_amp", w.shake.hit_amp)) if graze else float(w.shake.hit_amp)
	var dur := float(w.shake.get("graze_dur_s", w.shake.hit_dur_s)) if graze else float(w.shake.hit_dur_s)
	d.cam.shake(amp, dur)
	d.hud.tag_slowed()
	d.player.spark_burst(Color.html(str(sp.get("wall", "#FFF4C2"))))
	Haptics.pulse("collision" if not graze else "rub")
	AudioManager.sfx("wall_hit")
	if not graze:
		if d.net == null:
			d.juice.on_impact(0.042)
		d.cam.kick(d.player.sim.last_hit_dir, 0.85)
	d.player.contact_flash()


## Continuous sparks and metal-grinding audio while sideswiping another vehicle.
func _sideswipe_feedback(dt: float) -> void:
	var sim := d.player.sim
	var scraping := sim.sideswipe_t > 0.0 and d.state == RaceDirector.State.RACING and not AudioManager.is_race_paused()
	if not scraping:
		if is_instance_valid(_scrape_audio) and _scrape_audio.playing:
			_scrape_audio.stop()
		_scrape_spark_t = 0.0
		return
	var k := clampf(sim.sideswipe_intensity, 0.25, 1.0)
	if is_instance_valid(_scrape_audio) and _scrape_audio.stream != null:
		_scrape_audio.volume_db = lerpf(-16.0, -5.0, k)
		_scrape_audio.pitch_scale = lerpf(1.25, 1.65, k)
		if not _scrape_audio.playing:
			_scrape_audio.play()
	_scrape_spark_t -= dt
	if _scrape_spark_t <= 0.0:
		_scrape_spark_t = 0.06
		var sp: Dictionary = Config.feedback.get("sparks", {})
		d.player.spark_burst(Color.html(str(sp.get("wall", "#FFF4C2"))), 6)
		Haptics.pulse("rub")
