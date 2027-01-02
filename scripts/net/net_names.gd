class_name NetNames
extends RefCounted
## NET-06 display names and room codes. A name is 3 to 12 letters, digits or spaces; a blocked or broken name becomes
## "Driver" and 4 digits. No other personal data is asked for. Pure.


## The name as it may be shown. `tag` is the 4 digits (the same for the same player, so a name stays recognisable).
static func clean(raw: String, tag: int, blocked: Array) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch == " ":
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	out = out.strip_edges()
	if out.length() > 12:
		out = out.left(12).strip_edges()
	var tag_text := "%04d" % posmod(tag, 10000)
	if out.replace(" ", "").length() < 3 or is_blocked(out, blocked):
		out = "Driver"
	return "%s %s" % [out, tag_text]


## Case and spacing do not hide a word; common look-alike digits are read as letters.
static func is_blocked(name: String, blocked: Array) -> bool:
	var flat := name.to_lower().replace(" ", "")
	for pair: Array in [["0", "o"], ["1", "i"], ["3", "e"], ["4", "a"], ["5", "s"], ["7", "t"], ["$", "s"], ["@", "a"]]:
		flat = flat.replace(str(pair[0]), str(pair[1]))
	for w: String in blocked:
		if flat.contains(w):
			return true
	return false


## A random room code: no 0, O, 1 or I.
static func make_code(rng: RandomNumberGenerator, chars: String, length: int) -> String:
	var out := ""
	for i in length:
		out += chars[rng.randi_range(0, chars.length() - 1)]
	return out


## What the player typed as a code: upper case, only the allowed characters. "" when the length is wrong.
static func clean_code(raw: String, chars: String, length: int) -> String:
	var out := ""
	for ch in raw.to_upper():
		if chars.contains(ch):
			out += ch
	return out if out.length() == length else ""


## NET-09 the 4-character code of a nearby room from the host's IPv4 address: the last two numbers in base 32.
static func nearby_code(ip: String, chars: String) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return ""
	var n := (int(p[2]) << 8) | int(p[3])
	var out := ""
	for i in 4:
		out = chars[n % chars.length()] + out
		n /= chars.length()
	return out


## The last two numbers of an address back from a nearby code; -1 when the code is not one.
static func nearby_tail(code: String, chars: String) -> int:
	if code.length() != 4:
		return -1
	var n := 0
	for ch in code:
		var i := chars.find(ch)
		if i < 0:
			return -1
		n = n * chars.length() + i
	return n if n <= 0xFFFF else -1
