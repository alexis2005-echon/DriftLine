class_name TelemetryLog
extends RefCounted
## SYS-06 local event log: JSON lines in a size-capped rotating file. No network code.
## With consent off nothing is written. `consent` is a Callable returning bool.

var path := "user://telemetry.log"
var max_bytes := 262144
var keep_files := 2        # rotated copies kept (path.1, path.2, ...)
var consent: Callable = Callable()
var remote_sink: Callable = Callable()   # PHASE 10 HOOK: set to a function(event: Dictionary) that uploads; null = local only
var written := 0


func has_consent() -> bool:
	return consent.is_valid() and bool(consent.call())


## Returns true if the event was written.
func log_event(event_name: String, params: Dictionary = {}) -> bool:
	if not has_consent():
		return false
	var ev := {"t": snappedf(Time.get_unix_time_from_system(), 0.001), "e": event_name, "p": params}
	_rotate_if_needed()
	var f := FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.seek_end()
	f.store_line(JSON.stringify(ev))
	f.close()
	written += 1
	if remote_sink.is_valid():
		remote_sink.call(ev)   # Phase 10: remote backend plugs in here (also covers remote config sync)
	return true


func _rotate_if_needed() -> void:
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open(path, FileAccess.READ)
	var size := f.get_length() if f else 0
	if f:
		f.close()
	if size < max_bytes:
		return
	var abs_base := ProjectSettings.globalize_path(path)
	for i in range(keep_files, 0, -1):
		var src := abs_base if i == 1 else "%s.%d" % [abs_base, i - 1]
		var dst := "%s.%d" % [abs_base, i]
		if FileAccess.file_exists(src):
			if FileAccess.file_exists(dst):
				DirAccess.remove_absolute(dst)
			DirAccess.rename_absolute(src, dst)


func clear_all() -> void:
	var abs_base := ProjectSettings.globalize_path(path)
	for p in [abs_base] + range(1, keep_files + 2).map(func(i: int) -> String: return "%s.%d" % [abs_base, i]):
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
