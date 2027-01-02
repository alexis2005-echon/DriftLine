class_name OnlineBroadcast
extends CanvasLayer
## Online Race Cutscenes & Live Broadcast Spectator Mode:
## 1) PRE_RACE: Grid Showcase sweeping across every participant (name, car, grid slot) during online load/countdown
##    wait, seamlessly returning to the player's camera before GO.
## 2) FINISH_CUTSCENE: Brief hero camera celebrating the player's finish while the car brakes to a stop.
## 3) SPECTATE: Live TV broadcast following any still-racing opponent with 1-tap driver switching (Prev/Next + chips)
##    and a "Skip to Summary" button. Zero literal colours (UiTheme tokens only).

signal finish_cutscene_done
signal skip_to_summary

enum Mode { OFF, PRE_RACE, FINISH_CUTSCENE, SPECTATE }

const PRE_SLOT_S := 2.2
const FINISH_CUTSCENE_S := 2.6
const SPECTATE_AUTO_SWITCH_S := 1.6

var mode := Mode.OFF
var director: RaceDirector
var _cine_cam: Camera3D

var _participants: Array[Dictionary] = []   # [{grid, car_ctrl, name, car_name, is_player, rival_idx, ai}]
var _pre_idx := 0
var _pre_t := 0.0
var _finish_t := 0.0
var _spec_rival_idx := 0
var _spec_done_hold := 0.0
var _spec_yaw := 0.0
var _spec_ready := false
var _last_chip_sig := ""

# UI nodes
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _root: Control
var _top_left_pill: PanelContainer
var _top_left_lbl: Label
var _top_status_lbl: Label
var _skip_btn: Button
var _card_panel: PanelContainer
var _badge_lbl: Label
var _title_lbl: Label
var _sub_lbl: Label
var _spec_controls: VBoxContainer
var _chips_row: HBoxContainer


func _ready() -> void:
	layer = 32
	visible = false
	_build_ui()
	UiTheme.setup(_root)


func setup(d: RaceDirector) -> void:
	director = d
	_cine_cam = Camera3D.new()
	_cine_cam.name = "OnlineBroadcastCam"
	_cine_cam.fov = 52.0
	_cine_cam.near = 0.25
	_cine_cam.far = 800.0
	d.add_child(_cine_cam)
	_build_participants()


func _exit_tree() -> void:
	if is_instance_valid(_cine_cam):
		_cine_cam.queue_free()


func _build_participants() -> void:
	_participants.clear()
	if director == null or director.net == null:
		return
	var my_name := GameState.profile.player_name if GameState.profile.player_name != "" else "Driver"
	var my_car := Config.car(director.player.car_id).display_name
	_participants.append({
		"grid": director.net.my_grid,
		"car_ctrl": director.player,
		"name": my_name,
		"car_name": my_car,
		"is_player": true,
		"rival_idx": -1,
		"ai": false,
	})
	for i in director.rivals.size():
		var c: CarController = director.rivals[i]
		var rname := director.net.rival_name(i) if i < director.net.rows.size() else ("Rival %d" % (i + 1))
		var is_ai := bool(director.net.rows[i].get("ai", false)) if i < director.net.rows.size() else false
		var grid_slot := int(director.net.rows[i].get("grid", i + 1)) if i < director.net.rows.size() else i + 1
		_participants.append({
			"grid": grid_slot,
			"car_ctrl": c,
			"name": rname,
			"car_name": Config.car(c.car_id).display_name,
			"is_player": false,
			"rival_idx": i,
			"ai": is_ai,
		})
	_participants.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.grid) < int(b.grid))


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Cinema letterbox bars (shown during PRE_RACE and FINISH_CUTSCENE)
	_top_bar = ColorRect.new()
	_top_bar.color = UiTheme.INK
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_bottom = 86.0
	_root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.color = UiTheme.INK
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bot_bar.anchor_left = 0.0
	_bot_bar.anchor_right = 1.0
	_bot_bar.anchor_top = 1.0
	_bot_bar.anchor_bottom = 1.0
	_bot_bar.offset_top = -126.0
	_root.add_child(_bot_bar)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := SafeArea.insets(get_viewport())
	margin.add_theme_constant_override("margin_left", int(inset.x) + 32)
	margin.add_theme_constant_override("margin_right", int(inset.z) + 32)
	margin.add_theme_constant_override("margin_top", int(inset.y) + 22)
	margin.add_theme_constant_override("margin_bottom", int(inset.w) + 22)
	_root.add_child(margin)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	# Top row: Live / Showcase badge on left, status + Skip button on right
	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 16)
	col.add_child(top_row)

	_top_left_pill = PanelContainer.new()
	_top_left_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = UiTheme.RED
	tsb.set_corner_radius_all(12)
	tsb.content_margin_left = 18
	tsb.content_margin_right = 18
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	_top_left_pill.add_theme_stylebox_override("panel", tsb)
	_top_left_lbl = UiWidgets.label("ONLINE GRID", 30, &"Bold", UiTheme.WHITE)
	_top_left_pill.add_child(_top_left_lbl)
	top_row.add_child(_top_left_pill)

	_top_status_lbl = UiWidgets.label("", 30, &"Bold", UiTheme.MUTED)
	_top_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_top_status_lbl)

	_skip_btn = UiWidgets.button("Skip to Summary ▶▶", "primary", 76, 30)
	_skip_btn.custom_minimum_size = Vector2(310, 76)
	_skip_btn.visible = false
	_skip_btn.pressed.connect(func() -> void: skip_to_summary.emit())
	top_row.add_child(_skip_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	# Lower-third broadcast card + spectator switcher controls
	var bot_row := HBoxContainer.new()
	bot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_row.add_theme_constant_override("separation", 18)
	col.add_child(bot_row)

	_card_panel = PanelContainer.new()
	_card_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = UiTheme.PANEL_DARK
	csb.border_color = UiTheme.YELLOW
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(16)
	csb.content_margin_left = 22
	csb.content_margin_right = 24
	csb.content_margin_top = 12
	csb.content_margin_bottom = 12
	_card_panel.add_theme_stylebox_override("panel", csb)
	var card_row := HBoxContainer.new()
	card_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_row.add_theme_constant_override("separation", 16)
	_card_panel.add_child(card_row)

	var badge_box := PanelContainer.new()
	badge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = UiTheme.YELLOW
	bsb.set_corner_radius_all(10)
	bsb.content_margin_left = 14
	bsb.content_margin_right = 14
	bsb.content_margin_top = 8
	bsb.content_margin_bottom = 8
	badge_box.add_theme_stylebox_override("panel", bsb)
	_badge_lbl = UiWidgets.label("P1", 36, &"Bold", UiTheme.INK)
	badge_box.add_child(_badge_lbl)
	card_row.add_child(badge_box)

	var txt_col := VBoxContainer.new()
	txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt_col.add_theme_constant_override("separation", 2)
	_title_lbl = UiWidgets.label("DRIVER", 36, &"Bold", UiTheme.WHITE)
	_sub_lbl = UiWidgets.label("", 30, &"Muted", UiTheme.MUTED)
	txt_col.add_child(_title_lbl)
	txt_col.add_child(_sub_lbl)
	card_row.add_child(txt_col)
	bot_row.add_child(_card_panel)

	# Spectator switcher (Prev / Next + clickable opponent chips)
	_spec_controls = VBoxContainer.new()
	_spec_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spec_controls.alignment = BoxContainer.ALIGNMENT_END
	_spec_controls.add_theme_constant_override("separation", 8)
	_spec_controls.visible = false
	bot_row.add_child(_spec_controls)

	var nav_row := HBoxContainer.new()
	nav_row.alignment = BoxContainer.ALIGNMENT_END
	nav_row.add_theme_constant_override("separation", 10)
	var prev_b := UiWidgets.button("◀ Prev Driver", "secondary", 70, 30)
	prev_b.custom_minimum_size = Vector2(210, 70)
	prev_b.pressed.connect(func() -> void: cycle_spectate(-1))
	nav_row.add_child(prev_b)
	var next_b := UiWidgets.button("Next Driver ▶", "secondary", 70, 30)
	next_b.custom_minimum_size = Vector2(210, 70)
	next_b.pressed.connect(func() -> void: cycle_spectate(1))
	nav_row.add_child(next_b)
	_spec_controls.add_child(nav_row)

	_chips_row = HBoxContainer.new()
	_chips_row.alignment = BoxContainer.ALIGNMENT_END
	_chips_row.add_theme_constant_override("separation", 8)
	_spec_controls.add_child(_chips_row)


# --- Public Mode Transitions ------------------------------------------------------------------------------------------

func start_pre_race() -> void:
	if director == null or _cine_cam == null or _participants.is_empty():
		return
	mode = Mode.PRE_RACE
	_pre_idx = 0
	_pre_t = 0.0
	visible = true
	_top_bar.visible = true
	_bot_bar.visible = true
	_skip_btn.visible = false
	_spec_controls.visible = false
	var sb := _top_left_pill.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = UiTheme.GREEN
	_top_left_lbl.text = "ONLINE GRID • TIER %s" % director.net.tier
	if director.hud != null:
		director.hud.visible = false
	_cine_cam.fov = 50.0
	_cine_cam.make_current()
	_apply_pre_race_card()


func start_finish_cutscene(place: int, time_s: float) -> void:
	if director == null or _cine_cam == null:
		return
	mode = Mode.FINISH_CUTSCENE
	_finish_t = 0.0
	visible = true
	_top_bar.visible = true
	_bot_bar.visible = true
	_skip_btn.visible = true
	_skip_btn.text = "Skip ▶▶"
	_spec_controls.visible = false
	var sb := _top_left_pill.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = UiTheme.YELLOW
	_top_left_lbl.text = "🏁 RACE COMPLETE"
	_top_left_lbl.add_theme_color_override("font_color", UiTheme.INK)
	_top_status_lbl.text = "Braking to a stop past the finish line…"
	_badge_lbl.text = "P%d" % place
	var my_name := GameState.profile.player_name if GameState.profile.player_name != "" else "Driver"
	_title_lbl.text = "%s • %s" % [my_name, RaceHud.fmt_time(time_s)]
	_sub_lbl.text = "%s • Waiting for remaining drivers" % Config.car(director.player.car_id).display_name
	if director.hud != null:
		director.hud.visible = false
	_cine_cam.fov = 52.0
	_cine_cam.make_current()


func start_spectate() -> void:
	if director == null or _cine_cam == null or director.rivals.is_empty():
		finish_cutscene_done.emit()
		return
	mode = Mode.SPECTATE
	visible = true
	_top_bar.visible = false
	_bot_bar.visible = false
	_skip_btn.visible = true
	_skip_btn.text = "Skip to Summary ▶▶"
	_spec_controls.visible = true
	var sb := _top_left_pill.get_theme_stylebox("panel") as StyleBoxFlat
	sb.bg_color = UiTheme.RED
	_top_left_lbl.text = "● LIVE BROADCAST"
	_top_left_lbl.add_theme_color_override("font_color", UiTheme.WHITE)
	if director.hud != null:
		director.hud.visible = false
	_cine_cam.fov = 58.0
	_cine_cam.make_current()
	_spec_rival_idx = _pick_first_racing_rival()
	_spec_ready = false
	_spec_done_hold = 0.0
	_last_chip_sig = ""
	_refresh_spectate_chips()


func stop() -> void:
	if mode == Mode.OFF:
		return
	mode = Mode.OFF
	visible = false
	if director != null:
		if director.hud != null:
			director.hud.visible = true
		if director.cam != null and is_instance_valid(director.cam):
			director.cam.make_current()


func cycle_spectate(step: int) -> void:
	if director == null or director.rivals.is_empty():
		return
	var n := director.rivals.size()
	for offset in range(1, n + 1):
		var idx := posmod(_spec_rival_idx + step * offset, n)
		if director.rivals[idx] != null and director.rivals[idx].visible:
			_spec_rival_idx = idx
			_spec_ready = false
			_spec_done_hold = 0.0
			_refresh_spectate_chips()
			return


func select_spectate(rival_idx: int) -> void:
	if director == null or rival_idx < 0 or rival_idx >= director.rivals.size():
		return
	_spec_rival_idx = rival_idx
	_spec_ready = false
	_spec_done_hold = 0.0
	_refresh_spectate_chips()


func _pick_first_racing_rival() -> int:
	# Prefer a still-racing human rival first, then any still-racing rival, then rival 0
	for i in director.rivals.size():
		var is_ai := bool(director.net.rows[i].get("ai", false)) if i < director.net.rows.size() else false
		if not is_ai and i + 1 < director.progress.size() and not director.progress[i + 1].finished:
			return i
	for i in director.rivals.size():
		if i + 1 < director.progress.size() and not director.progress[i + 1].finished:
			return i
	return 0


func _remaining_racers_count() -> int:
	var n := 0
	for i in director.rivals.size():
		if i + 1 < director.progress.size() and not director.progress[i + 1].finished:
			n += 1
	return n


func _apply_pre_race_card() -> void:
	if _participants.is_empty():
		return
	var p := _participants[_pre_idx % _participants.size()]
	_badge_lbl.text = "GRID P%d" % (int(p.grid) + 1)
	var suffix := " (YOU)" if bool(p.is_player) else (" (AI)" if bool(p.ai) else "")
	_title_lbl.text = "%s%s" % [str(p.name), suffix]
	_sub_lbl.text = "%s  •  %s" % [str(p.car_name), director.track.display_name]


func _refresh_spectate_chips() -> void:
	var sig := str(_spec_rival_idx) + ":" + str(_remaining_racers_count())
	if sig == _last_chip_sig:
		return
	_last_chip_sig = sig
	for c in _chips_row.get_children():
		c.queue_free()
	for i in director.rivals.size():
		var rname := director.net.rival_name(i) if i < director.net.rows.size() else ("Rival %d" % (i + 1))
		var done := i + 1 < director.progress.size() and director.progress[i + 1].finished
		var lbl := "%s%s" % [rname.left(10), " ✓" if done else ""]
		var b := UiWidgets.button(lbl, "primary" if i == _spec_rival_idx else "secondary", 60, 30)
		b.custom_minimum_size = Vector2(0, 60)
		var target_i := i
		b.pressed.connect(func() -> void: select_spectate(target_i))
		_chips_row.add_child(b)
		UiTheme.finalize(b)


# --- Frame Update (called from RaceDirector._physics_process) ---------------------------------------------------------

func tick(dt: float, countdown_s: float) -> void:
	if mode == Mode.OFF or director == null or _cine_cam == null:
		return
	match mode:
		Mode.PRE_RACE:
			_tick_pre_race(dt, countdown_s)
		Mode.FINISH_CUTSCENE:
			_tick_finish_cutscene(dt)
		Mode.SPECTATE:
			_tick_spectate(dt)


func _tick_pre_race(dt: float, countdown_s: float) -> void:
	if countdown_s <= 1.8:
		stop()
		return
	_top_status_lbl.text = "Waiting for all drivers to load…" if countdown_s > 10.0 else ("Lights out in %d…" % ceili(countdown_s))
	_pre_t += dt
	if _pre_t >= PRE_SLOT_S:
		_pre_t = 0.0
		_pre_idx = (_pre_idx + 1) % maxi(_participants.size(), 1)
		_apply_pre_race_card()
	if _participants.is_empty():
		return
	var p := _participants[_pre_idx % _participants.size()]
	var c: CarController = p.car_ctrl
	if c == null or not is_instance_valid(c):
		return
	var frac := clampf(_pre_t / PRE_SLOT_S, 0.0, 1.0)
	var sweep := 0.0 if UiTheme.reduced_motion else lerpf(-0.42, 0.42, frac)
	var ang := c.model.heading + PI + sweep
	var car_pos := Vector3(c.model.pos.x, c.position.y, c.model.pos.y)
	var offset := Vector3(sin(ang) * 5.6, 2.0, -cos(ang) * 5.6)
	var cam_pos := car_pos + offset
	if director.track != null:
		cam_pos = CameraRig.clear_of_ground(cam_pos, director.track.camera_floor, director.cam.cfg)
	_cine_cam.global_position = cam_pos
	_cine_cam.look_at(car_pos + Vector3(0.0, 0.85, 0.0), Vector3.UP)


func _tick_finish_cutscene(dt: float) -> void:
	_finish_t += dt
	var c := director.player
	if c != null and is_instance_valid(c):
		var frac := clampf(_finish_t / FINISH_CUTSCENE_S, 0.0, 1.0)
		var sweep := 0.25 if UiTheme.reduced_motion else lerpf(-0.65, 0.85, frac)
		var ang := c.model.heading + PI * 0.78 + sweep
		var car_pos := Vector3(c.model.pos.x, c.position.y, c.model.pos.y)
		var cam_pos := car_pos + Vector3(sin(ang) * 6.4, 2.4, -cos(ang) * 6.4)
		if director.track != null:
			cam_pos = CameraRig.clear_of_ground(cam_pos, director.track.camera_floor, director.cam.cfg)
		_cine_cam.global_position = cam_pos
		_cine_cam.look_at(car_pos + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	if _finish_t >= FINISH_CUTSCENE_S:
		finish_cutscene_done.emit()


func _tick_spectate(dt: float) -> void:
	if director.rivals.is_empty():
		return
	var idx := clampi(_spec_rival_idx, 0, director.rivals.size() - 1)
	var c: CarController = director.rivals[idx]
	var rem := _remaining_racers_count()
	_top_status_lbl.text = ("Waiting for %d driver%s to finish…" % [rem, "" if rem == 1 else "s"]) if rem > 0 else "Finalizing race results…"
	_refresh_spectate_chips()

	if c != null and is_instance_valid(c):
		var rp := director.progress[idx + 1] if idx + 1 < director.progress.size() else null
		var done := rp != null and rp.finished
		if done and rem > 0:
			_spec_done_hold += dt
			if _spec_done_hold >= SPECTATE_AUTO_SWITCH_S:
				_spec_rival_idx = _pick_first_racing_rival()
				_spec_ready = false
				_spec_done_hold = 0.0
				_refresh_spectate_chips()
				return
		var rname := director.net.rival_name(idx) if idx < director.net.rows.size() else ("Rival %d" % (idx + 1))
		var car_name := Config.car(c.car_id).display_name
		var kmh := roundi(c.model.speed() * 3.6)
		_badge_lbl.text = "LIVE"
		_title_lbl.text = "%s  •  %d KM/H" % [rname, kmh]
		_sub_lbl.text = "%s  •  %s" % [car_name, "FINISHED ✓" if done else ("Lap %d" % (int(rp.laps_done) + 1) if rp != null else "On Track")]

		var m := c.model
		var spd := m.speed()
		var want_yaw := atan2(m.vel.x, -m.vel.y) if spd > 2.0 else m.heading
		if not _spec_ready:
			_spec_yaw = want_yaw
			_spec_ready = true
		else:
			_spec_yaw = lerp_angle(_spec_yaw, want_yaw, 1.0 - exp(-dt / 0.22))
		var car_pos := Vector3(m.pos.x, c.position.y, m.pos.y)
		# Clean live TV broadcast chase angle slightly higher & wider
		var back := Vector3(-sin(_spec_yaw) * 7.2, 3.2, cos(_spec_yaw) * 7.2)
		var cam_pos := car_pos + back
		if director.track != null:
			cam_pos = CameraRig.clear_of_ground(cam_pos, director.track.camera_floor, director.cam.cfg)
		_cine_cam.global_position = cam_pos
		_cine_cam.look_at(car_pos + Vector3(0.0, 1.1, 0.0), Vector3.UP)
