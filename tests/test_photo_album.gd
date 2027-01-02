extends GutTest
## PhotoStore (in-game album + device export) and AlbumScreen (from Driver room).

const TEST_ALBUM := "user://test_photo_album_dir"
const TEST_DEVICE := "user://test_photo_device_dir"


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(f)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))


func before_each() -> void:
	_wipe(TEST_ALBUM)
	_wipe(TEST_DEVICE)


func after_each() -> void:
	_wipe(TEST_ALBUM)
	_wipe(TEST_DEVICE)


func _img() -> Image:
	var im := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.2, 0.5, 0.8, 1.0))
	return im


func test_save_keeps_album_copy_and_exports_to_device() -> void:
	var r := PhotoStore.save(_img(), TEST_DEVICE, TEST_ALBUM)
	assert_true(r.ok)
	assert_true(r.saved_to_device)
	assert_false(r.in_game)
	assert_true(FileAccess.file_exists(r.album_path))
	assert_true(FileAccess.file_exists(r.device_path))
	assert_eq(PhotoStore.count(TEST_ALBUM), 1)


func test_save_falls_back_to_album_when_device_dir_is_empty() -> void:
	var r := PhotoStore.save(_img(), "", TEST_ALBUM)
	assert_true(r.ok)
	assert_false(r.saved_to_device)
	assert_true(r.in_game)
	assert_true(FileAccess.file_exists(r.album_path))
	assert_eq(r.path, r.album_path)


func test_export_file_to_device_and_delete_photo() -> void:
	var r := PhotoStore.save(_img(), "", TEST_ALBUM)
	var exp := PhotoStore.export_file_to_device(r.album_path, TEST_DEVICE)
	assert_true(exp.ok)
	assert_true(FileAccess.file_exists(exp.path))
	assert_false(PhotoStore.delete_photo("user://save.json", TEST_ALBUM), "refuses files outside album")
	assert_true(PhotoStore.delete_photo(r.album_path, TEST_ALBUM))
	assert_eq(PhotoStore.count(TEST_ALBUM), 0)


func test_album_screen_empty_and_with_photos() -> void:
	var empty := AlbumScreen.new()
	empty.album_dir = TEST_ALBUM
	empty.device_dir = TEST_DEVICE
	add_child_autofree(empty)
	await wait_process_frames(2)
	assert_not_null(empty.find_child("Empty", true, false))
	assert_false(empty.step_back())

	PhotoStore.save(_img(), "", TEST_ALBUM)
	var full := AlbumScreen.new()
	full.album_dir = TEST_ALBUM
	full.device_dir = TEST_DEVICE
	add_child_autofree(full)
	await wait_process_frames(2)
	var btn := full.find_child("Photo_0", true, false) as Button
	assert_not_null(btn)
	assert_not_null(btn.icon, "the grid shows a small copy")
	assert_lte(btn.icon.get_width(), AlbumScreen.THUMB_W)
	btn.pressed.emit()
	await wait_process_frames(1)
	assert_not_null(full.find_child("PhotoViewer", true, false))
	var save_btn := full.find_child("SaveToDevice", true, false) as Button
	assert_not_null(save_btn)
	save_btn.pressed.emit()
	assert_eq(DirAccess.get_files_at(TEST_DEVICE).size(), 1)
	assert_true(full.step_back())
	await wait_process_frames(1)
	assert_null(full.find_child("PhotoViewer", true, false))


func test_driver_room_has_album_button() -> void:
	var hub := HubScreen.new()
	hub.room = "driver"
	add_child_autofree(hub)
	await wait_process_frames(2)
	var album_btn := hub.find_child("Album", true, false) as Button
	assert_not_null(album_btn)
	var opened := []
	hub.open.connect(func(target: String, _args: Dictionary) -> void: opened.append(target))
	album_btn.pressed.emit()
	assert_eq(opened, ["album"])
