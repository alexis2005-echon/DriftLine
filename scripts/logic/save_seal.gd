class_name SaveSeal
extends RefCounted
## SYS-09: an HMAC over the exact save text. It stops a text editor, not an expert: the key can be dug out of the app, so no
## online rule may depend on it. Pure.

const SALT := "driftline/six-plates/1"


static func make(text: String, uid: String) -> String:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, (SALT + uid).to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()


static func valid(text: String, uid: String, sig: String) -> bool:
	return sig != "" and make(text, uid) == sig


static func new_uid() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()
