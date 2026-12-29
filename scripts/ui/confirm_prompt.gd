class_name ConfirmPrompt
extends CanvasLayer
## UI-20: "are you sure" before the player loses something: leaving or restarting a race, skipping the tutorial, closing the
## game. The safe choice is the large orange button; the other one is in the warning colour. Pauses the race while it is
## open. Android back means the safe choice (main.gd asks close_top() first).

signal closed(accepted: bool)

static var current: ConfirmPrompt

var _was_paused := false


## Asks on top of `owner`; on_yes runs when the player accepts. A second prompt while one is open is ignored.
static func ask(owner: Node, title: String, text: String, yes: String, no: String, on_yes: Callable) -> ConfirmPrompt:
	if current != null:
		return current
	var p := ConfirmPrompt.new()
	current = p
	p._build(owner, title, text, yes, no)
	p.closed.connect(func(accepted: bool) -> void:
		if accepted:
			on_yes.call())
	return p


## Android back. False when no prompt is open.
static func close_top() -> bool:
	if current == null:
		return false
	current.close(false)
	return true


func _init() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _build(owner: Node, title: String, text: String, yes: String, no: String) -> void:
	owner.add_child(self)
	_was_paused = get_tree().paused
	get_tree().paused = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = UiTheme.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 72 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 72 + int(inset.z))
	root.add_child(margin)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)
	var panel := UiWidgets.panel()
	panel.theme_type_variation = &"DialogPanel"
	box.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 32)
	panel.add_child(col)
	var t := UiWidgets.label(title, 48, &"Heading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	var l := UiWidgets.label(text, 32, &"Muted")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var stay := UiWidgets.button(no, "primary", UiTheme.BTN_PRIMARY, 40)
	stay.name = "No"
	stay.pressed.connect(close.bind(false))
	col.add_child(stay)
	var go := UiWidgets.button(yes, "secondary", UiTheme.BTN_SECONDARY, 32)
	go.name = "Yes"
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		go.add_theme_color_override(c, UiTheme.WARN_TEXT)
	go.pressed.connect(close.bind(true))
	col.add_child(go)
	root.theme = UiTheme.get_theme()
	UiTheme.finalize(root)


func close(accepted: bool) -> void:
	if current != self:
		return
	current = null
	get_tree().paused = _was_paused
	queue_free()
	closed.emit(accepted)
	GameDialog._next.call_deferred()


func _exit_tree() -> void:
	if current == self:
		current = null
