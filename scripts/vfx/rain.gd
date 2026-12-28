class_name Rain
extends MeshInstance3D
## GDM-25 rain streaks round the camera: one mesh, one draw call, moved by the shader. Reduced motion keeps it: it is
## weather, not an effect.

var _mat := ShaderMaterial.new()
var _t := 0.0


func _init() -> void:
	_mat.shader = load("res://assets/shaders/rain.gdshader")
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 2000, 10000))


func setup(streaks: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in streaks:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(at)
			uv.append(c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = m


## camera_vel: m/s. dt 0 holds the rain still.
func tick(camera_vel: Vector3, dt: float) -> void:
	_t = fposmod(_t + dt, 1000.0)
	_mat.set_shader_parameter("t", _t)
	_mat.set_shader_parameter("wind", camera_vel)
