class_name SeasonFall
extends CPUParticles3D
## ENV-16: petals, leaves or snow drifting down round the camera. One draw call.

const KINDS := {
	"petals": {"n": 60, "size": 0.09, "fall": 1.1, "colors": ["#F8C4D8", "#FBE0EA"]},
	"leaves": {"n": 50, "size": 0.15, "fall": 1.5, "colors": ["#E07A29", "#C4521F", "#E8B53B"]},
	"snow": {"n": 200, "size": 0.07, "fall": 2.6, "colors": ["#FFFFFF", "#EAF2FF"]},
	"snowfall": {"n": 700, "size": 0.09, "fall": 5.0, "colors": ["#FFFFFF", "#EAF2FF"]},
}


func setup(id: String, quality: String) -> void:
	var k: Dictionary = KINDS[id]
	amount = maxi(int(float(k.n) * float({"low": 0.35, "medium": 0.7}.get(quality, 1.0))), 8)
	lifetime = 4.5
	preprocess = 4.5
	local_coords = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(20, 6, 20)
	direction = Vector3(0.3, -1, 0.15)
	spread = 25.0
	gravity = Vector3.ZERO
	initial_velocity_min = float(k.fall) * 0.7
	initial_velocity_max = float(k.fall) * 1.3
	angular_velocity_min = -160.0
	angular_velocity_max = 160.0
	var g := Gradient.new()
	g.colors = PackedColorArray((k.colors as Array).map(func(c: String) -> Color: return Color.html(c)))
	g.offsets = PackedFloat32Array(range(g.colors.size()).map(func(i: int) -> float: return float(i) / maxi(g.colors.size() - 1, 1)))
	color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * float(k.size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if id.begins_with("snow") else BaseMaterial3D.BILLBOARD_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # nothing right in front of the lens
	m.distance_fade_min_distance = 2.0
	m.distance_fade_max_distance = 5.0
	q.material = m
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Emits ahead of a moving camera, so the air is full where it is going.
func follow(eye: Vector3, vel: Vector3) -> void:
	global_position = eye + Vector3(vel.x, 0.0, vel.z) * 1.6 + Vector3.UP * 5.0
