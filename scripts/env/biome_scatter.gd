@tool
class_name BiomeScatter
extends Node3D
## Scatters meshes (grass, rocks, trees) with MultiMeshInstance3D.
## A fixed seed means the same map always rebuilds identically.
## Mask: white = place, black = skip (red channel is read). Mapped over area_size, centred on this node.

@export var meshes: Array[Mesh] = []
@export var mask: Texture2D
@export var area_size := Vector2(200.0, 200.0)
@export_range(0.0, 5.0, 0.001) var density := 0.05 ## instances per square metre
@export var scatter_seed := 1
@export var mask_threshold := 0.5
@export var min_scale := 0.8
@export var max_scale := 1.2
@export var random_yaw := true
@export var avoid_path: Path3D ## keep clear of the road centreline
@export var avoid_distance := 8.0
@export var snap_to_ground := false ## raycast down onto physics bodies (needs colliders)
@export var cast_shadows := false
@export var rebuild := false:
	set(value):
		rebuild = false
		if is_inside_tree():
			build()


func _ready() -> void:
	build()


func build() -> void:
	for child in get_children():
		if child is MultiMeshInstance3D:
			child.queue_free()
	if meshes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	var img: Image = null
	if mask:
		img = mask.get_image()
		if img and img.is_compressed():
			img.decompress()
	var curve: Curve3D = avoid_path.curve if avoid_path else null
	var buckets: Array = []
	for i in meshes.size():
		buckets.append([])
	var count := int(area_size.x * area_size.y * density)
	var space := get_world_3d().direct_space_state if snap_to_ground else null
	for i in count:
		var p := Vector3(rng.randf_range(-area_size.x * 0.5, area_size.x * 0.5), 0.0,
				rng.randf_range(-area_size.y * 0.5, area_size.y * 0.5))
		var pick := rng.randi() % meshes.size()
		var yaw := rng.randf() * TAU if random_yaw else 0.0
		var s := rng.randf_range(min_scale, max_scale)
		if img:
			var u := int((p.x / area_size.x + 0.5) * (img.get_width() - 1))
			var v := int((p.z / area_size.y + 0.5) * (img.get_height() - 1))
			if img.get_pixel(u, v).r < mask_threshold:
				continue
		if curve:
			var local := avoid_path.to_local(to_global(p))
			if curve.get_closest_point(local).distance_to(local) < avoid_distance:
				continue
		if space:
			var from := to_global(p + Vector3.UP * 200.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 400.0))
			if hit.is_empty():
				continue
			p = to_local(hit.position)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		buckets[pick].append(Transform3D(basis, p))
	for i in meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		mm.instance_count = buckets[i].size()
		for j in buckets[i].size():
			mm.set_instance_transform(j, buckets[i][j])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
