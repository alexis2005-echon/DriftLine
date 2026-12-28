extends SceneTree
## Every solid on the paved event road of every route, and whether something is drawn there.
##   godot --headless --path . --script res://tools/scan_invisible.gd [-- map=midnight_bayline]

const InvisibleScan := preload("res://tools/invisible_scan.gd")
const MAPS: Array[String] = ["midnight_bayline", "city", "closed_circuit", "coastal", "dirt_rally", "ironhook_port", "maple_switchbacks",
	"mountain_pass", "patchwork_ridge", "pinewood_ring", "prairie_junction", "suburban"]


func _init() -> void:
	await process_frame   # the main loop exists: the map build looks the autoloads up through it
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			only = a.substr(4)
	var bad := 0
	for map_id in MAPS:
		if only != "" and map_id != only:
			continue
		if not MapPack.exists(map_id):
			print("NO MAP %s" % map_id)
			continue
		for r: Dictionary in MapPack.definition(map_id).routes:
			var t := Track.new()
			root.add_child(t)
			await t.load_from(TrackGen.track_data("%s:%s" % [map_id, r.id]), true)
			var found := InvisibleScan.scan(t)
			for key: String in found:
				var f: Dictionary = found[key]
				print("SCAN %s %s | %s | %d samples, first at (%.0f, %.0f)" % [map_id, r.id, key, f.n, f.at.x, f.at.y])
				if key.ends_with("NOT DRAWN"):
					bad += 1
			print("DONE %s %s | smacks %d closures %d exits %d" % [map_id, r.id, t.smacks.size() if t.smacks else -1, t.closures.faces.size() if t.closures else -1, t.surface.exits.size() if t.surface else -1])
			t.free()
	print("SCAN TOTAL undrawn groups: %d" % bad)
	quit(0)
