class_name AlbumScreen
extends CanvasLayer
## Photo album, opened from the Driver room: shows every picture captured in Photo mode (newest first), opens any photo
## full-screen, exports it to the device's Pictures/DriftLine folder, or deletes it from the in-game album.

signal back

const THUMB_W := 640        # the grid keeps a small copy of each picture; the full one is read when it is opened
const THUMBS_PER_FRAME := 3

var album_dir := PhotoStore.ALBUM
var device_dir := ""   # empty = PhotoStore.pictures_dir()

var _shell: Control
var _count: PanelContainer
var _scroll: ScrollContainer
var _content: VBoxContainer
var _viewer: Control
var _status: Label


func _ready() -> void:
	layer = 20
	_count = UiWidgets.chip("0 photos", UiTheme.INK, UiTheme.WHITE, 30, "camera")
	_count.name = "Count"
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := UiWidgets.shell(self, "Album", go_back, [_count])
	_shell = get_node("Shell") as Control
	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	UiWidgets.prepare_scroll(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 20)
	_scroll.add_child(_content)
	_shell.theme = UiTheme.get_theme()
	_fill()


func go_back() -> void:
	if not step_back():
		back.emit()


## Android back: close the full-screen viewer first, then the album itself.
func step_back() -> bool:
	if _viewer == null:
		return false
	_close_viewer()
	return true


func _fill() -> void:
	for ch in _content.get_children():
		_content.remove_child(ch)
		ch.queue_free()
	var paths := PhotoStore.album(album_dir)
	_set_count(paths.size())
	if paths.is_empty():
		var card := UiWidgets.panel()
		card.name = "Empty"
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 16)
		card.add_child(v)
		var icon := UiWidgets.icon_rect("camera", UiTheme.MUTED, 84)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(icon)
		var head := UiWidgets.label("No photos yet", 48, &"Heading")
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(head)
		var sub := UiWidgets.label("Open Photo mode in the Garage or during a race Replay to take shots. They appear here and save to Pictures, DriftLine.", 32, &"Muted")
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sub)
		_content.add_child(card)
		UiTheme.finalize(self)
		return
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 20)
	_content.add_child(grid)
	var buttons: Array[Button] = []
	for i in paths.size():
		var b := Button.new()
		b.name = "Photo_%d" % i
		b.focus_mode = Control.FOCUS_NONE
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 330
		b.pressed.connect(_open_viewer.bind(paths[i]))
		grid.add_child(b)
		buttons.append(b)
	UiTheme.finalize(self)
	_load_thumbs(paths, buttons)


## Fills the grid a few pictures a frame, each as a small copy: 50 full pictures at once would be hundreds of MB.
func _load_thumbs(paths: Array[String], buttons: Array[Button]) -> void:
	for i in paths.size():
		if not is_instance_valid(buttons[i]):
			return   # the grid was rebuilt
		var img := Image.load_from_file(paths[i])
		if img == null:
			buttons[i].queue_free()
		else:
			if img.get_width() > THUMB_W:
				img.resize(THUMB_W, maxi(roundi(float(img.get_height()) * THUMB_W / img.get_width()), 1), Image.INTERPOLATE_BILINEAR)
			buttons[i].icon = ImageTexture.create_from_image(img)
		if i % THUMBS_PER_FRAME == THUMBS_PER_FRAME - 1:
			await get_tree().process_frame
			if not is_inside_tree():
				return


func _set_count(n: int) -> void:
	for lbl in _count.find_children("*", "Label", true, false):
		(lbl as Label).text = "%d photo%s" % [n, "" if n == 1 else "s"]


func _open_viewer(path: String) -> void:
	var full := Image.load_from_file(path)
	if full == null:
		return
	_close_viewer()
	var back_rect := ColorRect.new()
	back_rect.name = "PhotoViewer"
	back_rect.color = UiTheme.ASPHALT
	back_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shell.add_child(back_rect)
	_viewer = back_rect

	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 40 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 28 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 28 + int(inset.w))
	back_rect.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	margin.add_child(col)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 16)
	col.add_child(bar)

	var close_btn := UiWidgets.icon_btn("back")
	close_btn.name = "ViewerBack"
	close_btn.pressed.connect(_close_viewer)
	bar.add_child(close_btn)

	_status = UiWidgets.label(path.get_file().get_basename(), 32, &"Muted")
	_status.name = "Status"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(_status)

	var save_btn := UiWidgets.button("Save to device", "primary", UiTheme.BTN_SECONDARY, 32)
	save_btn.name = "SaveToDevice"
	save_btn.pressed.connect(_save_to_device.bind(path))
	bar.add_child(save_btn)

	var del_btn := UiWidgets.button("Delete", "danger", UiTheme.BTN_SECONDARY, 32)
	del_btn.name = "DeletePhoto"
	del_btn.pressed.connect(_ask_delete.bind(path))
	bar.add_child(del_btn)

	var pic := TextureRect.new()
	pic.name = "Picture"
	pic.texture = ImageTexture.create_from_image(full)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(pic)
	UiTheme.finalize(back_rect)


func _save_to_device(path: String) -> void:
	var target := device_dir if device_dir != "" else PhotoStore.pictures_dir()
	var r := PhotoStore.export_file_to_device(path, target)
	if _status != null:
		_status.text = "Saved to Pictures, DriftLine" if r.ok else "Could not save to device."


func _ask_delete(path: String) -> void:
	ConfirmPrompt.ask(self, "Delete photo?", "Removes this photo from the in-game album.", "Delete", "Keep", func() -> void:
		if PhotoStore.delete_photo(path, album_dir):
			_close_viewer()
			_fill())


func _close_viewer() -> void:
	if _viewer != null:
		_viewer.queue_free()
		_viewer = null
		_status = null
