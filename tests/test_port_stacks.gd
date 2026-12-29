extends GutTest
## Ironhook Port, part one: containers as walls and instances, the stacks under the raised roads, drop signs.

var _track: Track


func before_all() -> void:
	_track = Track.new()
	_track.load_from(Config.track_data("ironhook_port:steps_loop"), false, true)


func after_all() -> void:
	_track.free()


func test_every_container_is_drawn_near_and_far() -> void:
	var groups := PortBuilder.containers(_track.map_def, _track.terrain)
	var near := 0
	var far := 0
	for key in groups.near:
		near += groups.near[key].size()
	for key in groups.far:
		far += groups.far[key].size()
	assert_gt(near, 9000)
	assert_between(far, 900, 1200, "one plain box per stack")


func test_stacks_are_walls_and_leave_the_roads_free() -> void:
	var stack: Array = PortBuilder.walls(_track.map_def)[0][0]
	assert_true(_track.terrain.is_building(stack[0] + stack[2] * 0.5, stack[1] + stack[3] * 0.5))
	var blocked := 0
	for path: PathSamples in _track.world_roads:
		for i in path.count:
			if _track.terrain.is_building(path.points[i].x, path.points[i].y):
				blocked += 1
	assert_eq(blocked, 0, "no container on a road centre")


func test_the_port_builds_with_its_decks_and_signs() -> void:
	var t := Track.new()
	add_child(t)
	await t.load_from(Config.track_data("ironhook_port:steps_loop"), true, true)
	var names := {}
	for n in t.world_root.get_children():
		names[String(n.name).rstrip("0123456789@")] = true
	for want in ["Containers", "Deck", "DropStrip", "JumpSign", "Ramp"]:
		assert_true(t.world_root.find_children(want + "*", "", false, false).size() > 0 or names.has(want), want)
	assert_eq(t.world_root.find_children("ContainersFar*", "", false, false).size(), 0, "no separate far-LOD container swap")
	assert_eq(t.world_root.find_children("*", "Label3D", false, false).filter(func(n: Node) -> bool: return n.text == "JUMP").size(), 8, "a JUMP board on both sides of four drops")
	t.queue_free()
