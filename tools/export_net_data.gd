extends Node
## NET-06 writes what the room server must know of the game: every road's length and checkpoints, every car's best speed.
## Run again whenever roads, cars, parts or physics change (and redeploy), because the online hash will have changed too:
##   godot --headless --path . res://tools/export_net_data.tscn

func _ready() -> void:
	var roads := {}
	for r: Dictionary in MapPack.all_routes():
		var spec := "%s:%s" % [r.map, r.route]
		var d := NetRoads.of(spec)
		if not d.is_empty():
			roads[spec] = d
	var cars := {}
	for c: CarStats in Config.roster:
		var info := NetCars.info(c.id)
		if not info.is_empty():
			info["pr"] = snappedf(float(info.pr), 0.1)
			info["top_speed"] = snappedf(float(info.top_speed), 0.01)
			cars[str(c.id)] = info
	_write("res://backend/relay/src/data/net_roads.json", roads)
	_write("res://backend/relay/src/data/net_cars.json", cars)
	print("EXPORT roads %d, cars %d, online hash %s" % [roads.size(), cars.size(), NetHash.online()])
	get_tree().quit()


func _write(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "", true, true))
	f.close()
