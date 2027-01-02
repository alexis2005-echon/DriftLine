class_name NetCodec
extends RefCounted
## NET-03 the message format, the same bytes on ENet (nearby) and WebSocket (internet). The first byte is the type. Control
## messages carry a JSON dictionary after it; car states are a packed binary block. Pure, and the Durable Object's
## server (backend/relay/codec.js) reads the same layout. Anything that does not fit gives {} / [] and never an error.

const HELLO := 1       # client -> authority: {v, hash, name, car, tier, pr, ...}
const WELCOME := 2     # authority -> client: {seat, room, owner, ...}
const ROOM := 3        # authority -> all: the room as it is now
const SET := 4         # client -> authority: {ready, car}
const SETTINGS := 5    # owner -> authority: the room's rules
const START := 6       # owner -> authority
const RACE := 7        # authority -> all: the race to load
const LOADED := 8      # client -> authority
const GO := 9          # authority -> all: {at}: the start in authority time
const PING := 10
const PONG := 11
const CP := 12         # client -> authority: {cp, lap, t}
const FINISH := 13     # client -> authority: {t, points}
const RESULTS := 14    # authority -> all
const MSG := 15        # a preset message: {id}
const LEAVE := 16
const ERROR := 17      # authority -> client: {code, text}
const SMACK := 18      # a knocked thing: {i, dx, dy, v}
const STATE := 19      # client -> authority: one car
const STATES := 20     # authority -> client: all cars
const REMATCH := 21    # owner -> authority
const KICK := 22
const CHAT := 23       # room lobby / results free-text + emoji chat
const TAUNT := 24      # in-race preset or custom taunt
const CAR_UPDATE := 25 # live car/PR/parts update from Garage while Not Ready

const STATE_BYTES := 28
const F_RESPAWN := 64
const F_FINISHED := 128
const F_LIGHTS_OFF := 256
const F_REVERSE := 512
const F_SIREN := 1024
const F_IMMOBILIZED := 2048
const F_SPIKED := 4096
## DRIFT 1, BRAKE 2, BOOST 4, AWAY 8, GUTTER_R 16, GUTTER_L 32 are RaceRecording's flags.

const MAX_BYTES := 4096


static func ctl(type: int, d: Dictionary = {}) -> PackedByteArray:
	var b := PackedByteArray()
	b.append(type)
	b.append_array(JSON.stringify(d).to_utf8_buffer())
	return b


## The type of a packet, 0 when it is empty.
static func type_of(b: PackedByteArray) -> int:
	return 0 if b.is_empty() else b[0]


## The dictionary of a control message; {} when it is not valid JSON, not a dictionary or too long.
static func body(b: PackedByteArray) -> Dictionary:
	if b.size() < 2 or b.size() > MAX_BYTES:
		return {}
	var j := JSON.new()   # parse() reports a bad packet as a code; parse_string() would log an engine error
	if j.parse(b.slice(1).get_string_from_utf8()) != OK:
		return {}
	return j.data if j.data is Dictionary else {}


static func is_ctl(type: int) -> bool:
	return type >= HELLO and type <= CAR_UPDATE and type != STATE and type != STATES


## One car: {seat, t (ms), x, y, h (rad), vx, vy, steer (-1..1), flags, s (m along the road), lap, hp (0..255)}.
static func put_state(buf: StreamPeerBuffer, s: Dictionary) -> void:
	buf.put_u8(int(s.seat))
	buf.put_u32(int(s.t) & 0xFFFFFFFF)
	buf.put_float(float(s.x))
	buf.put_float(float(s.y))
	buf.put_16(clampi(roundi(wrapf(float(s.h), -PI, PI) / PI * 32767.0), -32767, 32767))
	buf.put_16(clampi(roundi(float(s.vx) * 100.0), -32767, 32767))
	buf.put_16(clampi(roundi(float(s.vy) * 100.0), -32767, 32767))
	buf.put_8(clampi(roundi(float(s.steer) * 127.0), -127, 127))
	buf.put_u16(int(s.flags) & 0xFFFF)
	buf.put_u32(clampi(roundi(float(s.s) * 10.0), 0, 0x7FFFFFFF))
	buf.put_u8(clampi(int(s.lap), 0, 255))
	buf.put_u8(clampi(int(s.hp), 0, 255))


static func get_state(buf: StreamPeerBuffer) -> Dictionary:
	var out := {}
	out["seat"] = buf.get_u8()
	out["t"] = buf.get_u32()
	out["x"] = buf.get_float()
	out["y"] = buf.get_float()
	out["h"] = buf.get_16() / 32767.0 * PI
	out["vx"] = buf.get_16() / 100.0
	out["vy"] = buf.get_16() / 100.0
	out["steer"] = buf.get_8() / 127.0
	out["flags"] = buf.get_u16()
	out["s"] = buf.get_u32() / 10.0
	out["lap"] = buf.get_u8()
	out["hp"] = buf.get_u8()
	return out


static func pack_state(s: Dictionary) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_u8(STATE)
	put_state(buf, s)
	return buf.data_array


static func unpack_state(b: PackedByteArray) -> Dictionary:
	if b.size() != 1 + STATE_BYTES or b[0] != STATE:
		return {}
	var buf := StreamPeerBuffer.new()
	buf.data_array = b.slice(1)
	return get_state(buf)


static func pack_states(list: Array) -> PackedByteArray:
	var buf := StreamPeerBuffer.new()
	buf.put_u8(STATES)
	buf.put_u8(mini(list.size(), 255))
	for i in mini(list.size(), 255):
		put_state(buf, list[i])
	return buf.data_array


static func unpack_states(b: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if b.size() < 2 or b[0] != STATES:
		return out
	var n := b[1]
	if b.size() != 2 + n * STATE_BYTES:
		return out
	var buf := StreamPeerBuffer.new()
	buf.data_array = b.slice(2)
	for i in n:
		out.append(get_state(buf))
	return out
