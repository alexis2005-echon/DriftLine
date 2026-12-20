class_name CloudSave
extends RefCounted
## SYS-01 cloud save: interface stub only (Play Games / Game Center later). No network code.

static func is_available() -> bool:
	return false


## Would upload the save envelope. Returns ERR_UNAVAILABLE until implemented.
static func push(_data: Dictionary) -> Error:
	return ERR_UNAVAILABLE


## Would download the remote save. Returns {} until implemented.
static func pull() -> Dictionary:
	return {}
