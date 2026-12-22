class_name HeatHaze
extends CanvasLayer
## ENV-06 heat haze: a full-screen distortion layer under the HUD. Shown only when the map preset asks for it (Dirt Rally by
## day and dusk), the quality preset allows it (Medium and High) and Reduced motion is off.

var _rect: ColorRect


func _init() -> void:
	layer = 2
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/heat_haze.gdshader")
	_rect.material = m
	add_child(_rect)
	visible = false


## Whether the haze shows for a preset, quality flag and motion setting. Pure.
static func wanted(preset_haze: bool, quality_haze: bool, reduced_motion: bool) -> bool:
	return preset_haze and quality_haze and not reduced_motion


func apply(preset_haze: bool, quality_haze: bool) -> void:
	visible = wanted(preset_haze, quality_haze, UiTheme.reduced_motion)
