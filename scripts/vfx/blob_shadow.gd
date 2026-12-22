class_name BlobShadow
extends MeshInstance3D
## ENV-01: cheap soft shadow under a car for the Medium and Low presets (real shadows are High only).
## One flat quad with a radial alpha gradient: one draw call, no shadow pass.

static var _mat: StandardMaterial3D


static func _material() -> StandardMaterial3D:
	if _mat == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_texture = tex
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.disable_receive_shadows = true
	return _mat


## car_length: metres, the quad is a little longer and wider than the car.
func setup(car_length: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(car_length * 0.62, car_length * 1.25)   # width, length (the quad lies flat, long side along the car)
	mesh = q
	material_override = _material()
	rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	position = Vector3(0.0, 0.24, 0.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
