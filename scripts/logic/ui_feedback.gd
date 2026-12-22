class_name UiFeedback
extends RefCounted
## UI-07: which sound and haptic a button press gets. Every press makes a sound and a haptic tick; back actions use their
## own sound and pattern, so confirm and back are told apart. Pure; AudioManager calls it for every button in the game, so a
## new screen gets sound and haptics just by using a Button.

const BACK_TEXTS: Array[String] = ["BACK", "RESUME", "SKIP", "CLOSE", "CANCEL"]


## {sound, haptic} for a button with this text. primary = the highlighted main action.
static func for_button(text: String, primary: bool) -> Dictionary:
	if text.strip_edges().to_upper() in BACK_TEXTS:
		return {"sound": "ui_back", "haptic": "ui_back"}
	if primary:
		return {"sound": "ui_confirm", "haptic": "ui_confirm"}
	return {"sound": "ui_click", "haptic": "ui_confirm"}
