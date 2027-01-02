@tool
extends EditorPlugin
## Adds the DriftlinePush Android plugin to Gradle exports of a package that android/google-services.json lists.

var _export: PushExport


func _enter_tree() -> void:
	_export = PushExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class PushExport extends EditorExportPlugin:
	const CONFIG := "res://android/google-services.json"

	func _get_name() -> String:
		return "DriftlinePush"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if _firebase().is_empty():
			return PackedStringArray()
		return PackedStringArray(["driftline_push/driftline-push.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		if _firebase().is_empty():
			return PackedStringArray()
		return PackedStringArray(["com.google.firebase:firebase-messaging:24.1.0"])

	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		var out := ""
		var values := _firebase()
		for key: String in values:
			out += "<meta-data android:name=\"driftline.firebase.%s\" android:value=\"s:%s\" />\n" % [key, str(values[key]).xml_escape(true)]
		return out

	## {} when this export has no push: no Gradle build, no config file, or a package the file does not list.
	func _firebase() -> Dictionary:
		if not bool(get_option("gradle_build/use_gradle_build")) or not FileAccess.file_exists(CONFIG):
			return {}
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if not data is Dictionary:
			return {}
		var package := str(get_option("package/unique_name"))
		for client: Dictionary in data.get("client", []):
			if str(client.client_info.android_client_info.package_name) == package:
				return {
					"app_id": client.client_info.mobilesdk_app_id,
					"api_key": client.api_key[0].current_key,
					"project_id": data.project_info.project_id,
					"sender_id": data.project_info.project_number,
				}
		return {}
