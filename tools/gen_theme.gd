extends SceneTree
## Dev tool: saves the shared UI theme (built in scripts/ui/ui_theme.gd) as assets/ui/driftline_theme.tres
## so artists can open and tweak it in the editor. The game builds the same theme in code.
## Run: godot --headless --path . --script res://tools/gen_theme.gd

func _init() -> void:
	var err := ResourceSaver.save(UiTheme.get_theme(), "res://assets/ui/driftline_theme.tres")
	print("saved theme: ", error_string(err))
	quit()
