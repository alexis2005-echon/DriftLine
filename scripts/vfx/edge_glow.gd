class_name EdgeGlow
extends ColorRect
## GDM-15 / GDM-19: screen edges for the slingshot and for driving without headlights. Both values arrive eased.
## Reduced motion shows neither. Not drawn at all while both are 0.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/edge_glow.gdshader")
	material = m
	visible = false


func show_amounts(sling: float, dark: float, slow: float = 0.0) -> void:
	visible = (sling > 0.001 or dark > 0.001 or slow > 0.001) and not UiTheme.reduced_motion
	if visible:
		(material as ShaderMaterial).set_shader_parameter("sling", sling)
		(material as ShaderMaterial).set_shader_parameter("dark", dark)
		(material as ShaderMaterial).set_shader_parameter("slow", slow)
