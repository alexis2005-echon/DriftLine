class_name MotionBlur
extends CanvasLayer
## High-graphics optional effect: mild radial edge motion blur below the HUD.
## Grows smoothly with speed, leaves the player's car, road ahead, and HUD sharp,
## and hides itself (zero GPU cost) whenever off, slow, paused, or in Reduced motion.

const MAX_STRENGTH := 0.015
const MIN_SPEED_RATIO := 0.30
const FULL_SPEED_RATIO := 1.15
const EASE_RATE := 8.0

var _rect: ColorRect
var _mat: ShaderMaterial
var _strength := 0.0


func _init() -> void:
	layer = 2
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/motion_blur.gdshader")
	_rect.material = _mat
	add_child(_rect)
	visible = false


## Pure target blur strength from car speed (m/s) and top speed (m/s). 0 when off or slow.
static func strength_for(speed_mps: float, top_speed_mps: float, enabled: bool, reduced_motion: bool) -> float:
	if not enabled or reduced_motion:
		return 0.0
	var ratio := clampf(absf(speed_mps) / maxf(top_speed_mps, 30.0), 0.0, FULL_SPEED_RATIO)
	return smoothstep(MIN_SPEED_RATIO, FULL_SPEED_RATIO, ratio) * MAX_STRENGTH


func update_speed(speed_mps: float, top_speed_mps: float, enabled: bool, dt: float) -> void:
	var target := strength_for(speed_mps, top_speed_mps, enabled, UiTheme.reduced_motion)
	if target <= 0.0 and not enabled:
		_strength = 0.0
	else:
		_strength = lerpf(_strength, target, minf(dt * EASE_RATE, 1.0)) if dt > 0.0 else target
	var show := _strength > 0.0005
	visible = show
	if show:
		_mat.set_shader_parameter("strength", _strength)


func hide_now() -> void:
	_strength = 0.0
	visible = false
