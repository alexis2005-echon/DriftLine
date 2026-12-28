class_name GhostCodec
extends RefCounted
## GDM-18 ghost files (user://ghosts/*.dlg, and the medal ghosts in data/ghosts). Path: 10 samples a second, x and y as int16
## at 0.05 m, heading as int16. Inputs: one steer byte and one flag byte per tick, from GO to the end of the lap, so the run
## can be driven again. The whole body is compressed. Pure except for save() and load_file().

const MAGIC := "DLG1"
const STEP := 0.05
const TURN := 32767.0 / PI
const HANDBRAKE := 1
const BOOST := 2
const BRAKE := 4
const DIR := "user://ghosts/"


## head: {hash, board, car, steer_strength, steer_rate (wheel and tilt; 0 = arrows), time, ticks, splits}. inputs may be empty (medal ghosts, runs with a respawn).
static func encode(head: Dictionary, points: PackedVector2Array, headings: PackedFloat32Array, inputs: PackedByteArray) -> PackedByteArray:
	var body := StreamPeerBuffer.new()
	body.put_utf8_string(JSON.stringify(head))
	body.put_u32(points.size())
	for i in points.size():
		body.put_16(clampi(roundi(points[i].x / STEP), -32768, 32767))
		body.put_16(clampi(roundi(points[i].y / STEP), -32768, 32767))
		body.put_16(roundi(wrapf(headings[i], -PI, PI) * TURN))
	body.put_u32(inputs.size())
	body.put_data(inputs)
	var raw := body.data_array
	var out := StreamPeerBuffer.new()
	out.put_data(MAGIC.to_ascii_buffer())
	var small := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	out.put_u32(raw.size())
	out.put_u32(hash(small))   # a cut or damaged file is refused before anything is unpacked
	out.put_data(small)
	return out.data_array


## {head, points, headings, inputs}, or {} for anything that is not a whole ghost.
static func decode(data: PackedByteArray) -> Dictionary:
	if data.size() < 16 or data.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {}
	var size := data.decode_u32(4)
	var small := data.slice(12)
	if size < 8 or size > 4_000_000 or hash(small) != data.decode_u32(8):
		return {}
	var raw := small.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return {}
	var s := StreamPeerBuffer.new()
	s.data_array = raw
	var js := JSON.new()
	if js.parse(s.get_utf8_string()) != OK or not js.data is Dictionary:
		return {}
	var n := s.get_u32()
	if n * 6 > s.get_available_bytes():
		return {}
	var pts := PackedVector2Array()
	var hs := PackedFloat32Array()
	for i in n:
		pts.append(Vector2(s.get_16(), s.get_16()) * STEP)
		hs.append(s.get_16() / TURN)
	var k := s.get_u32()
	if k > s.get_available_bytes():
		return {}
	var got: Array = s.get_data(k) if k > 0 else [OK, PackedByteArray()]
	return {"head": js.data, "points": pts, "headings": hs, "inputs": got[1]}


## user://ghosts/city_bridge_run_C.dlg
static func path_of(board: String, dir: String = DIR) -> String:
	return dir + board.replace(":", "_").replace("|", "_") + ".dlg"


## Written next to the old file, then moved over it.
static func save(path: String, data: PackedByteArray) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


static func load_file(path: String) -> Dictionary:
	return decode(FileAccess.get_file_as_bytes(path)) if FileAccess.file_exists(path) else {}


# --- driving a run again ----------------------------------------------------------------------------------------

static func pack_input(steer: float, handbrake: bool, boost: bool, brake: bool = false) -> PackedByteArray:
	return PackedByteArray([clampi(roundi(steer * 127.0), -127, 127) & 0xFF, (HANDBRAKE if handbrake else 0) | (BOOST if boost else 0) | (BRAKE if brake else 0)])


## Runs the inputs through the car's simulation alone and returns the lap time in ticks, 0 when the lap is not finished.
static func replay_ticks(inputs: PackedByteArray, car: CarStats, track: Track, steer_strength: float, gate_half: float, physics: Dictionary, surfaces: Dictionary, steer_rate: float = 0.0) -> int:
	var sim := VehicleSim.new()
	sim.configure(car, physics, surfaces)
	sim.model.steer_strength = steer_strength
	sim.model.steer_rate = steer_rate
	sim.attach(track)
	var pose := track.grid_pose(track.player_slot)
	sim.place(pose.pos, pose.heading)
	var rp := RaceProgress.new()
	rp.configure(track.main.length, track.closed, track.checkpoints_s, 99, gate_half)
	var s0 := float(track.grid_slots[track.player_slot][0])
	rp.reset(fposmod(s0, track.main.length) if track.closed else s0)
	var from := 0
	var armed := not track.closed
	for i in inputs.size() / 2:
		var flags := inputs[i * 2 + 1]
		sim.drive_player(inputs.decode_s8(i * 2) / 127.0, flags & HANDBRAKE != 0, flags & BOOST != 0, 1.0 / 60.0, flags & BRAKE != 0)
		var ev := rp.update(track.main.s_of(sim.main_idx), sim.main_lat)
		if not armed and rp.armed:
			armed = true
			from = i + 1
		if i == inputs.size() / 2 - 1:
			return i + 1 - from if ev in ["lap", "finish"] else 0
		if ev in ["lap", "lap_invalid"]:
			from = i + 1
	return 0
