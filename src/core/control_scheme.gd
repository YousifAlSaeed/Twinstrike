class_name ControlScheme
extends RefCounted
## Which physical buttons one player uses. Each role has its own set of four, and they never overlap.
##
## Lanes go left to right. On a pad the Striker uses the face buttons (left, down, up, right, like a
## dance game) and the Warden uses the triggers and bumpers. On a keyboard the Striker is on the
## home row and the Warden is the row above, so swapping roles means moving your hand up a row.

enum Type { KEYBOARD_LEFT, KEYBOARD_RIGHT, GAMEPAD, BOT }

const KEYS := {
	Type.KEYBOARD_LEFT: [[KEY_A, KEY_S, KEY_D, KEY_F], [KEY_Q, KEY_W, KEY_E, KEY_R]],
	Type.KEYBOARD_RIGHT: [[KEY_J, KEY_K, KEY_L, KEY_SEMICOLON], [KEY_U, KEY_I, KEY_O, KEY_P]],
}
const LINK_KEYS := {
	Type.KEYBOARD_LEFT: [KEY_SPACE],
	Type.KEYBOARD_RIGHT: [KEY_ENTER, KEY_KP_ENTER],
}
const PAD_STRIKER := [JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_B]
const PAD_WARDEN := { JOY_BUTTON_LEFT_SHOULDER: 1, JOY_BUTTON_RIGHT_SHOULDER: 2 }
const PAD_WARDEN_AXES := { JOY_AXIS_TRIGGER_LEFT: 0, JOY_AXIS_TRIGGER_RIGHT: 3 }
const PAD_LINK := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

const PAD_LABELS := {
	"xbox": [["X", "A", "Y", "B"], ["LT", "LB", "RB", "RT"]],
	"playstation": [["□", "✕", "△", "○"], ["L2", "L1", "R1", "R2"]],
	"nintendo": [["Y", "B", "X", "A"], ["ZL", "L", "R", "ZR"]],
}
const KEY_SYMBOLS := {
	KEY_SEMICOLON: ";", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_APOSTROPHE: "'",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_MINUS: "-", KEY_EQUAL: "=",
}

var type: Type = Type.KEYBOARD_LEFT
var device: int = -1   ## joypad number, only for GAMEPAD


static func create(of_type: Type, joypad: int = -1) -> ControlScheme:
	var scheme := ControlScheme.new()
	scheme.type = of_type
	scheme.device = joypad
	return scheme


func is_bot() -> bool:
	return type == Type.BOT


func same_as(other: ControlScheme) -> bool:
	return type == other.type and device == other.device and type != Type.BOT


func title() -> String:
	match type:
		Type.KEYBOARD_LEFT: return "KEYBOARD, LEFT SIDE"
		Type.KEYBOARD_RIGHT: return "KEYBOARD, RIGHT SIDE"
		Type.GAMEPAD: return "GAMEPAD %d" % (device + 1)
	return "PRACTICE BOT"


func button_label(role: int, lane: int) -> String:
	match type:
		Type.GAMEPAD:
			return PAD_LABELS[_pad_family()][role][lane]
		Type.BOT:
			return ""
	return _key_label(KEYS[type][role][lane])


func link_label() -> String:
	match type:
		Type.KEYBOARD_LEFT: return "SPACE"
		Type.KEYBOARD_RIGHT: return "ENTER"
		Type.GAMEPAD: return "D-PAD"
	return ""


## Shows what is printed on the player's own keyboard. The key is still chosen by position.
func _key_label(physical: Key) -> String:
	var key := DisplayServer.keyboard_get_label_from_physical(physical) as Key
	if key == KEY_NONE:
		key = physical
	if KEY_SYMBOLS.has(key):
		return KEY_SYMBOLS[key]
	return OS.get_keycode_string(key).to_upper()


func _pad_family() -> String:
	var pad := Input.get_joy_name(device).to_lower()
	for hint: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if pad.contains(hint):
			return "playstation"
	for hint: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if pad.contains(hint):
			return "nintendo"
	return "xbox"
