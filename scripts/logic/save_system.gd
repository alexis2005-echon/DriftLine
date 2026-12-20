class_name SaveSystem
extends RefCounted
## SYS-01 local save: versioned JSON, atomic write, backup fallback, migration stub.

const VERSION := 5


## Write path.tmp, keep the old file as path.bak, then move the temp file into place.
static func save(profile: Profile, path: String) -> bool:
	var envelope := {"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "data": profile.to_dict()}
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % tmp)
		return false
	f.store_string(JSON.stringify(envelope))
	f.close()
	var abs_main := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(abs_main, ProjectSettings.globalize_path(path + ".bak"))
	return DirAccess.rename_absolute(abs_tmp, abs_main) == OK


## Returns {"profile": Profile, "source": "main" | "backup" | "new"}.
static func load_profile(path: String, starter_id: int) -> Dictionary:
	var p := _read(path)
	if p != null:
		return {"profile": p, "source": "main"}
	p = _read(path + ".bak")
	if p != null:
		return {"profile": p, "source": "backup"}
	return {"profile": Profile.new_game(starter_id), "source": "new"}


static func _read(path: String) -> Profile:
	if not FileAccess.file_exists(path):
		return null
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(path)) != OK:
		return null   # corrupt: caller falls back to the backup
	var parsed: Variant = js.data
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed.get("version") is float or parsed.get("version") is int):
		return null
	var data: Variant = parsed.get("data")
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var version := int(parsed.version)
	if version > VERSION:
		return null   # written by a newer game: do not guess
	return Profile.from_dict(migrate(data, version))


## Migration stub: add `if from_version < N:` steps that upgrade `data` one version at a time.
static func migrate(data: Dictionary, from_version: int) -> Dictionary:
	var d := data
	if from_version < 5:
		# v4 -> v5 (Phase 9): tutorial flags and settings. Profile.from_dict defaults them.
		for k in ["tutorial_done", "tutorial_skipped", "first_run_measured"]:
			if not d.has(k):
				d[k] = false
	if from_version < 4:
		# v3 -> v4 (Phase 8): quests, unlocked vehicles, liveries. Profile.from_dict defaults them.
		for k in ["quests", "unlocked_vehicles", "liveries"]:
			if not d.has(k):
				d[k] = {} if k == "quests" else []
	if from_version < 3:
		# v2 -> v3 (Phase 6): kits. Profile.from_dict defaults them.
		if not d.has("owned_kits"):
			d["owned_kits"] = []
		if not d.has("equipped"):
			d["equipped"] = {}
	if from_version < 2:
		# v1 -> v2 (Phase 5): parts, roulette and kit fields. Profile.from_dict defaults them,
		# so the data only needs to exist; nothing is converted.
		for k in ["part_tokens", "installed", "kit_tokens", "pity", "spins", "xp_boost_races", "roulette_log"]:
			if not d.has(k):
				d[k] = [] if k in ["part_tokens", "roulette_log"] else ({} if k == "installed" else 0)
	if from_version < 1:
		pass   # pre-release saves: nothing to convert yet
	return d
