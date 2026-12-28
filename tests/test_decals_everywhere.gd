extends GutTest
## Decals plan 6.1: the player's decals are on the car in the garage, the race, the own ghost and the cutscenes. Replay,
## photo mode and results show the race car itself, and the driver view hides the whole body (test_rival_decals).

const Garage := preload("res://scripts/cutscenes/cutscene_garage.gd")

var _profile: Profile


func before_each() -> void:
	_profile = GameState.profile
	GameState.profile = Profile.new_game(1)
	GameState.profile.owned.assign([1])
	DecalSet.put(GameState.profile, 1, [DecalSet.entry("door", "vorno")])


func after_each() -> void:
	GameState.profile = _profile
	get_tree().paused = false


func _wears(node: Node) -> bool:
	return not node.find_children("Decals", "MeshInstance3D", true, false).is_empty()


func test_garage_and_shop_previews() -> void:
	assert_true(_wears(autofree(CarTurntable.player_model(1))))
	assert_false(_wears(autofree(CarTurntable.player_model(2))), "a car they do not own stays stock")


func test_race_car_and_own_ghost() -> void:
	var d := RaceDirector.new()
	d.bot_enabled = true
	add_child_autofree(d)
	await d.setup("testdrive", 1)
	assert_true(_wears(d.player))
	assert_true(_wears(d.add_ghost_car(1, true)))
	assert_false(_wears(d.add_ghost_car(1)), "the developer's ghost wears none")


func test_cutscene_garage() -> void:
	var g: Node3D = Garage.new()
	add_child_autofree(g)
	g.call("build", {})
	assert_true(_wears(g.get("car")))
