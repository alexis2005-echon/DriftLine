class_name DebugMarker
extends Node3D
## Attach to dev marker instances (spawn, AI waypoint, camera zone, checkpoint gizmo).
## Visible in the editor and debug builds; removed in release builds, like the dev overlay.

@export var marker_kind := "waypoint" ## spawn / waypoint / camera_zone / checkpoint


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
