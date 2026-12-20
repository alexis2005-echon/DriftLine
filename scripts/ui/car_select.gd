class_name CarSelect
extends CanvasLayer
## Garage: scrollable roster by category and tier, locked cars greyed with level/price,
## stat bars, 3D turntable preview, Buy (DD / Gold), Set Active, Test Drive (GDM-12, GDM-13, CAR-01/03).

signal back
signal test_drive(car_id: int)

const FILTERS := ["All", "Import", "Powerhouse", "Touring", "Electric"]
const STATS := [["ACC", "acceleration"], ["TOP", "top_speed"], ["HDL", "handling"], ["GRIP", "grip"], ["BOOST", "boost"]]

var _filter := "All"
var _selected := 1
var _list: VBoxContainer
var _head: Label
var _title: Label
var _status: Label
var _msg: Label
var _bars: Array[ProgressBar] = []
var _vals: Array[Label] = []
var _buy_dd: Button
var _buy_gold: Button
var _set_active: Button
var _drive: Button
var _preview_root: Node3D
var _model: Node3D
var _filter_buttons: Array[Button] = []
var _paint_cfg: Dictionary
var _paint_row: HFlowContainer
var _badge_btn: Button


func _ready() -> void:
	layer = 20
	_selected = GameState.profile.active_car
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.11, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24 + inset.x
	root.offset_right = -24 - inset.z
	root.offset_top = 20 + inset.y
	root.offset_bottom = -20 - inset.w
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	_head = _label(root, 32)
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	root.add_child(frow)
	for f in FILTERS:
		var b := Button.new()
		b.text = f.to_upper()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 70)
		b.add_theme_font_size_override("font_size", UiTheme.fs(24))
		b.pressed.connect(_on_filter.bind(f))
		frow.add_child(b)
		_filter_buttons.append(b)

	_build_preview(root)

	_title = _label(root, 40)
	for s in STATS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		root.add_child(row)
		var l := Label.new()
		l.text = s[0]
		l.custom_minimum_size = Vector2(110, 0)
		l.add_theme_font_size_override("font_size", UiTheme.fs(26))
		row.add_child(l)
		var pb := ProgressBar.new()
		pb.max_value = 100.0
		pb.show_percentage = false
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 26)
		row.add_child(pb)
		_bars.append(pb)
		var v := Label.new()
		v.custom_minimum_size = Vector2(60, 0)
		v.add_theme_font_size_override("font_size", UiTheme.fs(26))
		row.add_child(v)
		_vals.append(v)
	_paint_cfg = JsonData.load_file("res://data/paint.json")
	_paint_row = HFlowContainer.new()
	_paint_row.add_theme_constant_override("h_separation", 6)
	root.add_child(_paint_row)
	_status = _label(root, 30)
	_msg = _label(root, 28)
	_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))

	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 8)
	root.add_child(arow)
	_buy_dd = _action(arow, "BUY DD", func() -> void: _buy("dd"))
	_buy_gold = _action(arow, "BUY GOLD", func() -> void: _buy("gold"))
	_set_active = _action(arow, "SET ACTIVE", _on_set_active)
	_drive = _action(arow, "TEST DRIVE", func() -> void: test_drive.emit(_selected))
	_action(arow, "BACK", func() -> void: back.emit())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	UiTheme.setup(root)
	_rebuild()


func _label(parent: Control, size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _action(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 90)
	b.add_theme_font_size_override("font_size", UiTheme.fs(24))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _build_preview(parent: Control) -> void:
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.custom_minimum_size = Vector2(0, 380)
	parent.add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = Vector2i(1032, 380)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cont.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.19, 0.27)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.position = Vector3(0, 3.4, 7.2)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.7, 0), Vector3.UP)
	_preview_root = Node3D.new()
	vp.add_child(_preview_root)


func _process(dt: float) -> void:
	if _preview_root:
		_preview_root.rotation.y += dt * 0.7


func _on_filter(f: String) -> void:
	_filter = f
	_rebuild()


func _rebuild() -> void:
	for i in FILTERS.size():
		_filter_buttons[i].set_pressed_no_signal(FILTERS[i] == _filter)
	for ch in _list.get_children():
		ch.queue_free()
	var p := GameState.profile
	var last_tier := ""
	for c in Config.roster:
		if _filter != "All" and c.category != _filter:
			continue
		if c.tier != last_tier:
			last_tier = c.tier
			var h := Label.new()
			h.text = "TIER %s   (unlocks at level %d)" % [c.tier, Config.tier_unlock_level(c.tier)]
			h.add_theme_font_size_override("font_size", UiTheme.fs(26))
			h.add_theme_color_override("font_color", UiTheme.tier_color(c.tier))
			_list.add_child(h)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 78)
		b.add_theme_font_size_override("font_size", UiTheme.fs(26))
		var locked := not p.is_owned(c.id) and p.level < c.unlock_level
		var state := ""
		if c.id == p.active_car:
			state = "ACTIVE"
		elif p.is_owned(c.id):
			state = "OWNED"
		elif locked:
			state = "Lv %d  |  %s DD / %d Gold" % [c.unlock_level, _num(c.price_dd), c.price_gold]
		else:
			state = "%s DD / %d Gold" % [_num(c.price_dd), c.price_gold]
		b.text = "  %02d  %s   %s   PR %d      %s" % [c.id, c.display_name.to_upper(), c.category, c.performance_rating, state]
		b.modulate = Color(0.5, 0.5, 0.55) if locked else UiTheme.tier_color(c.tier).lightened(0.45)
		b.pressed.connect(_select.bind(c.id))
		_list.add_child(b)
	_select(_selected)
	UiTheme.finalize(_list)


func _select(id: int) -> void:
	_selected = id
	var c := Config.car(id)
	var p := GameState.profile
	_head.text = "GARAGE     Lv %d   %s DD   %d Gold" % [p.level, _num(p.wallet.dd), p.wallet.gold]
	_title.text = "%s    %s %s    PR %d" % [c.display_name.to_upper(), c.tier, c.category.to_upper(), c.performance_rating]
	_title.add_theme_color_override("font_color", UiTheme.tier_color(c.tier))
	var vals := [c.acceleration, c.top_speed, c.handling, c.grip, c.boost]
	for i in 5:
		_bars[i].value = vals[i]
		_vals[i].text = str(int(vals[i]))
	var owned := p.is_owned(id)
	if id == p.active_car:
		_status.text = "ACTIVE CAR"
	elif owned:
		_status.text = "OWNED"
	else:
		_status.text = "Level %d needed for Drift Dollars   |   %s DD  or  %d Gold (Gold skips the level)" % [c.unlock_level, _num(c.price_dd), c.price_gold]
	_buy_dd.disabled = owned
	_buy_gold.disabled = owned
	_set_active.disabled = not owned or id == p.active_car
	_build_paint_row(id)
	_show_model(id)


func _show_model(id: int) -> void:
	var c := Config.car(id)
	if _model:
		_model.queue_free()
	var owned := GameState.profile.is_owned(id) and not c.special
	var col: Variant = Paint.color_for(GameState.profile, id, _paint_cfg) if owned else null
	var badge := Paint.badge_for(GameState.profile, id, _paint_cfg, c.display_name) if owned else c.display_name
	var st: Variant = Paint.stripe_for(GameState.profile, id, _paint_cfg) if owned else null
	_model = CarModels.instance_for(id, Config.car_models, badge, col, true, {}, st if st is Color else Color(0, 0, 0, 0))
	_preview_root.add_child(_model)


## Paint swatches (colours and owned liveries) and the badge button, for owned cars only.
func _build_paint_row(id: int) -> void:
	for ch in _paint_row.get_children():
		ch.queue_free()
	var c := Config.car(id)
	_paint_row.visible = GameState.profile.is_owned(id) and not c.special
	if not _paint_row.visible:
		return
	var cur := str(GameState.profile.paint.get(str(id), {}).get("color", "stock"))
	for s in Paint.swatches(GameState.profile, _paint_cfg):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(72, 72)
		b.tooltip_text = s.name
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.html(s.color) if s.color != "" else Color(0.3, 0.32, 0.38)
		sb.set_corner_radius_all(10)
		sb.set_border_width_all(6 if s.id == cur else 2)
		sb.border_color = Color.WHITE if s.id == cur else Color(0, 0, 0, 0.5)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		if s.color == "":
			b.text = "A"
			b.add_theme_font_size_override("font_size", UiTheme.fs(26))
		b.pressed.connect(func() -> void:
			if Paint.set_color(GameState.profile, id, s.id, _paint_cfg):
				GameState.save()
				_build_paint_row(id)
				_show_model(id))
		_paint_row.add_child(b)
	_badge_btn = Button.new()
	_badge_btn.focus_mode = Control.FOCUS_NONE
	_badge_btn.custom_minimum_size = Vector2(300, 72)
	_badge_btn.text = "BADGE: " + Paint.badge_for(GameState.profile, id, _paint_cfg, "CAR NAME")
	_badge_btn.add_theme_font_size_override("font_size", UiTheme.fs(24))
	_badge_btn.pressed.connect(func() -> void:
		Paint.cycle_badge(GameState.profile, id, _paint_cfg)
		GameState.save()
		_build_paint_row(id)
		_show_model(id))
	_paint_row.add_child(_badge_btn)
	var stripe_btn := Button.new()
	stripe_btn.focus_mode = Control.FOCUS_NONE
	stripe_btn.custom_minimum_size = Vector2(300, 72)
	var sd: Dictionary = _paint_cfg.stripes[clampi(int(GameState.profile.paint.get(str(id), {}).get("stripe", 0)), 0, _paint_cfg.stripes.size() - 1)]
	stripe_btn.text = "STRIPE: " + str(sd.name).to_upper()
	stripe_btn.add_theme_font_size_override("font_size", UiTheme.fs(24))
	stripe_btn.pressed.connect(func() -> void:
		Paint.cycle_stripe(GameState.profile, id, _paint_cfg)
		GameState.save()
		_build_paint_row(id)
		_show_model(id))
	_paint_row.add_child(stripe_btn)


func _buy(cur: String) -> void:
	var c := Config.car(_selected)
	var r := GameState.buy(_selected, cur)
	if r.ok:
		_msg.text = "Bought %s." % c.display_name
	elif r.reason == "level":
		_msg.text = "Reach level %d first (or pay Gold)." % c.unlock_level
	elif r.reason == "funds":
		_msg.text = "Need %s more %s." % [_num(r.need), "Drift Dollars" if cur == "dd" else "Gold"]
	else:
		_msg.text = "Already owned."
	_rebuild()


func _on_set_active() -> void:
	if GameState.set_active(_selected):
		_msg.text = "%s is now your active car." % Config.car(_selected).display_name
	_rebuild()


static func _num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	for i in s.length():
		if i > 0 and (s.length() - i) % 3 == 0:
			out += ","
		out += s[i]
	return out
