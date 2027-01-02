class_name NetHash
extends RefCounted
## NET-01 the online hash: the same hash and the same app version race together. It covers the ranked files of SYS-08 plus
## the files that change what a race feels like online, and the protocol number. The ranked hash itself stays as it is.

const EXTRA := ["smackables", "gutters", "health", "weather", "seasons", "setup", "net_rules"]
static var _cached := ""


static func online() -> String:
	if _cached != "":
		return _cached
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	var files: Array = (Ruleset.config().files as Array).duplicate()
	for f: String in EXTRA:
		if FileAccess.file_exists("res://data/%s.json" % f):
			files.append(f)
	files.sort()
	for f: String in files:
		h.update(JSON.stringify(Ruleset._strip(JsonData.load_file("res://data/%s.json" % f)), "", true).to_utf8_buffer())
	h.update(str(int(JsonData.load_file("res://data/net.json").protocol)).to_utf8_buffer())
	_cached = h.finish().hex_encode().left(8)
	return _cached


static func app_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))
