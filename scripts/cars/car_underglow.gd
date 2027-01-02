class_name CarUnderglow
extends Node3D
## Emissive underbody neon strips + one OmniLight3D (High graphics, player car only).
## On Low and Medium, only the emissive strips render; AI and traffic cars never get a light.

const STRIP_Y := 0.14
const STRIP_THICK := 0.05
const STRIP_H := 0.035

var item_id := ""
var _item: Dictionary = {}
var _is_player := false
var _quality := "medium"
var _night := 0.0
var _weather := "clear"
var _env_mult := 1.0
var _t := 0.0
var _mats := {}   # "front" | "rear" | "left" | "right" -> StandardMaterial3D
var _omni: OmniLight3D


func setup(p_item_id: String, width_m: float, length_m: float, p_is_player: bool, p_quality: String) -> void:
	item_id = p_item_id
	_item = Underglow.by_id(p_item_id)
	_is_player = p_is_player
	_quality = p_quality
	if _item.is_empty():
		set_process(false)
		return
	var side_len := maxf(length_m * 0.62, 1.8)
	var end_len := maxf(width_m * 0.68, 1.0)
	var side_x := maxf(width_m * 0.44, 0.72)
	var end_z := maxf(length_m * 0.42, 1.55)
	_add_strip("left", Vector3(STRIP_THICK, STRIP_H, side_len), Vector3(-side_x, STRIP_Y, 0.0))
	_add_strip("right", Vector3(STRIP_THICK, STRIP_H, side_len), Vector3(side_x, STRIP_Y, 0.0))
	_add_strip("front", Vector3(end_len, STRIP_H, STRIP_THICK), Vector3(0.0, STRIP_Y, -end_z))
	_add_strip("rear", Vector3(end_len, STRIP_H, STRIP_THICK), Vector3(0.0, STRIP_Y, end_z))
	if _is_player:
		_omni = OmniLight3D.new()
		_omni.name = "UnderglowLight"
		_omni.position = Vector3(0.0, 0.24, 0.0)
		_omni.omni_range = 4.2
		_omni.omni_attenuation = 1.6
		_omni.shadow_enabled = false
		add_child(_omni)
	set_environment(_quality, _night, _weather)
	var pat := str(_item.get("pattern", "steady"))
	set_process(pat in ["pulse", "chase", "rainbow"])


func _add_strip(slot: String, box_size: Vector3, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Strip_" + slot
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mi.material_override = mat
	add_child(mi)
	_mats[slot] = mat


func set_quality(p_quality: String) -> void:
	set_environment(p_quality, _night, _weather)


func set_environment(p_quality: String, night_amount: float, weather: String) -> void:
	_quality = p_quality
	_night = night_amount
	_weather = weather
	_env_mult = Underglow.env_boost(_quality, _night, _weather)
	if _omni != null:
		_omni.visible = Underglow.uses_omni_light(_quality, _is_player)
	_apply_frame()


func _process(dt: float) -> void:
	if _item.is_empty():
		return
	_t += dt
	_apply_frame()


func _apply_frame() -> void:
	if _item.is_empty():
		return
	var s := Underglow.sample_colours(_item, _t, UiTheme.reduced_motion)
	var e := float(s.energy) * _env_mult
	for slot: String in _mats:
		var mat := _mats[slot] as StandardMaterial3D
		var col: Color = s[slot]
		mat.albedo_color = col
		mat.emission = col
		mat.emission_energy_multiplier = e
	if _omni != null and _omni.visible:
		_omni.light_color = s.light
		_omni.light_energy = e * 0.9
