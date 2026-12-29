extends Node
## Dev tool: draw calls and triangles of bot races on Low against the limits in data/settings.json. Needs a renderer:
##   godot --path . --fixed-fps 60 res://tools/perf_low.tscn -- tracks=city:downtown_loop,closed_circuit:closed_circuit_lap
## Per track: a reading at a few moments, then what each large group of nodes costs at the worst of them (split=0 skips it).

const AT_S: Array[float] = [6.0, 12.0, 20.0, 30.0]

var _shots := ""   # shots=<folder> saves a picture at each moment


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	_shots = str(args.get("shots", ""))
	GameState.profile.settings["quality"] = args.get("quality", "low")
	for k: String in ["scenery_m", "camera_far", "terrain_step", "prop_density", "parked_m", "tree_density", "opponent_detail_m"]:   # try a value without saving it
		if args.has(k):
			Config.settings.quality.low[k] = float(args[k])
	Prefs.apply_all()
	for spec: String in str(args.get("tracks", "city:downtown_loop")).split(","):
		await _track(spec, args.get("split", "1") == "1")
	get_tree().quit()


func _track(spec: String, split: bool) -> void:
	var d := RaceDirector.new()
	d.bot_enabled = true
	add_child(d)
	var closed := bool(Config.track_data(spec).get("closed", true))   # a sprint has fewer start slots, and fewer rivals
	d.setup("circuit" if closed else "sprint", GameState.profile.active_car, {}, {"track": spec, "tier": "F"})
	var clock := 0.0
	var worst := Vector2i.ZERO
	var rows := PackedStringArray()
	for at in AT_S:
		while clock < at:
			await get_tree().process_frame
			clock += 1.0 / 60.0
		var now := await _read()
		if _shots != "":
			get_viewport().get_texture().get_image().save_png("%s/low_%s_%d.png" % [_shots, spec.get_slice(":", 0), int(at)])
		worst = Vector2i(maxi(worst.x, now.x), maxi(worst.y, now.y))
		rows.append("%d/%dk" % [now.x, now.y / 1000])
	print("PERFLOW %s: max %d draw calls, %d triangles (%s)" % [spec, worst.x, worst.y, " ".join(rows)])
	if split:
		await _split(d)
	d.queue_free()
	await get_tree().process_frame


## What disappears from the reading when one group is hidden: every child of the director and of the nodes under it that
## hold the world, grouped by script or class.
func _split(d: RaceDirector) -> void:
	get_tree().paused = true
	var groups := {}
	_collect(d, groups, 0)
	var out: Array = []
	for name: String in groups:
		var base := await _read()   # read again for every group: something transient must not count against all of them
		var was: Array = []
		for n: Node in groups[name]:
			was.append(n.get("visible"))
			n.set("visible", false)
		var now := await _read()
		for i in (groups[name] as Array).size():
			(groups[name][i] as Node).set("visible", was[i])
		out.append([base.y - now.y, base.x - now.x, name, (groups[name] as Array).size()])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for row: Array in out.filter(func(r: Array) -> bool: return r[1] >= 1 or r[0] >= 3000):
		print("  %6dk tris %4d calls  %s x%d" % [int(row[0]) / 1000, row[1], row[2], row[3]])
	get_tree().paused = false


## Groups the visible 3D and 2D-layer nodes: a node with many children that is only a holder is opened up.
func _collect(node: Node, groups: Dictionary, depth: int) -> void:
	for c in node.get_children():
		if c is CanvasLayer:
			if c.visible:
				_add(groups, "HUD layers", c)
			continue
		if depth < 3 and (c.get_class() == "Node3D" or c.get_class() == "Node") and c.get_child_count() > 0:
			_collect(c, groups, depth + 1)
			continue
		if c is Node3D and c.visible:
			var key: String = c.name
			if c is MultiMeshInstance3D or c is MeshInstance3D:
				key = str(c.name).rstrip("0123456789@_").lstrip("@")
				if key == "" or key == "MeshInstance3D" or key == "MultiMeshInstance3D":
					var mesh: Mesh = c.mesh if c is MeshInstance3D else (c.multimesh.mesh if c.multimesh else null)
					var mat: Material = c.material_override
					if mat == null and mesh != null and mesh.get_surface_count() > 0:
						mat = mesh.surface_get_material(0)
					var what := "?"
					if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
						what = (mat as ShaderMaterial).shader.resource_path.get_file()
					elif mat is BaseMaterial3D:
						what = "#%s%s" % [(mat as BaseMaterial3D).albedo_color.to_html(false), " tex " + (mat as BaseMaterial3D).albedo_texture.resource_path.get_file() if (mat as BaseMaterial3D).albedo_texture else ""]
					key = "%s %s %s under %s" % ["MM" if c is MultiMeshInstance3D else "Mesh", what, mesh.get_class() if mesh else "?", c.get_parent().name]
			_add(groups, key, c)


func _add(groups: Dictionary, key: String, n: Node) -> void:
	if not groups.has(key):
		groups[key] = []
	groups[key].append(n)


func _read() -> Vector2i:
	var was := get_tree().paused
	get_tree().paused = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var out := Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	get_tree().paused = was
	return out
