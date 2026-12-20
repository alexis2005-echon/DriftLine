extends Node
## Autoload "Telemetry" (SYS-06): Telemetry.event("event", {params}). Local rotating file only; consent from Settings.
## Phase 10 plugs the remote backend in at `log_file.remote_sink` (see TelemetryLog).

var log_file := TelemetryLog.new()


func _ready() -> void:
	var t: Dictionary = Config.settings.get("telemetry", {})
	log_file.max_bytes = int(t.get("max_bytes", 262144))
	log_file.keep_files = int(t.get("keep_files", 2))
	log_file.consent = func() -> bool: return bool(Prefs.get_s("telemetry_consent"))
	event("app_start", {"version": str(ProjectSettings.get_setting("application/config/version", "0")), "os": OS.get_name()})


func event(event_name: String, params: Dictionary = {}) -> void:
	log_file.log_event(event_name, params)


func _notification(what: int) -> void:
	if what == NOTIFICATION_CRASH:
		event("crash", {})
