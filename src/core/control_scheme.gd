class_name ControlScheme
extends RefCounted
## Which physical buttons one player uses. Each role has its own set of four, and they never overlap.
##
## Lanes go left to right. On a pad the Striker uses the face buttons (left, down, up, right, like a
## dance game) and the Warden uses the triggers and bumpers. On a keyboard the Striker is on the
## home row and the Warden is the row above, so swapping roles means moving your hand up a row.
## Two people share the keyboard, half each. Someone playing alone can use both hands instead.

enum Type { KEYBOARD_LEFT, KEYBOARD_RIGHT, KEYBOARD_BOTH, GAMEPAD, CPU, ONLINE }   ## ONLINE: a person at another computer

const KEYS := {
	Type.KEYBOARD_LEFT: [[KEY_A, KEY_S, KEY_D, KEY_F], [KEY_Q, KEY_W, KEY_E, KEY_R]],
	Type.KEYBOARD_RIGHT: [[KEY_J, KEY_K, KEY_L, KEY_SEMICOLON], [KEY_U, KEY_I, KEY_O, KEY_P]],
	Type.KEYBOARD_BOTH: [[KEY_D, KEY_F, KEY_J, KEY_K], [KEY_E, KEY_R, KEY_U, KEY_I]],
}
const LINK_KEYS := {
	Type.KEYBOARD_LEFT: [KEY_SPACE],
	Type.KEYBOARD_RIGHT: [KEY_ENTER, KEY_KP_ENTER],
	Type.KEYBOARD_BOTH: [KEY_SPACE],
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


func is_cpu() -> bool:
	return type == Type.CPU


## A person at this computer.
func is_here() -> bool:
	return type != Type.CPU and type != Type.ONLINE


func is_keyboard() -> bool:
	return KEYS.has(type)


## True if two players can't use these at the same time.
func conflicts_with(other: ControlScheme) -> bool:
	if type == Type.KEYBOARD_BOTH or other.type == Type.KEYBOARD_BOTH:
		return is_keyboard() and other.is_keyboard()
	return type == other.type and device == other.device and is_here()


func title() -> String:
	match type:
		Type.KEYBOARD_LEFT: return "KEYBOARD, LEFT SIDE"
		Type.KEYBOARD_RIGHT: return "KEYBOARD, RIGHT SIDE"
		Type.KEYBOARD_BOTH: return "KEYBOARD, TWO HANDS"
		Type.GAMEPAD: return "GAMEPAD %d" % (device + 1)
		Type.ONLINE: return "ONLINE"
	return "CPU"


## What to call this player on screen.
func player_name(player: int) -> String:
	return title() if is_cpu() else "PARTNER" if type == Type.ONLINE else "PLAYER %d" % (player + 1)


func short_name(player: int) -> String:
	return title() if is_cpu() else "PARTNER" if type == Type.ONLINE else "P%d" % (player + 1)


func button_label(role: int, lane: int) -> String:
	match type:
		Type.GAMEPAD:
			return PAD_LABELS[_pad_family()][role][lane]
		Type.CPU, Type.ONLINE:
			return ""
	return _key_label(KEYS[type][role][lane])


func link_label() -> String:
	match type:
		Type.KEYBOARD_LEFT, Type.KEYBOARD_BOTH: return "SPACE"
		Type.KEYBOARD_RIGHT: return "ENTER"
		Type.GAMEPAD: return "D-PAD"
	return ""


## Shows what is printed on the player's own keyboard. The key is still chosen by position.
## On Arabic, Russian, Greek and similar layouts it falls back to the Latin letter on the same key,
## because the game's lettering only has Latin letters.
func _key_label(physical: Key) -> String:
	if DisplayServer.get_name() == "headless":
		return latin_label([physical])  # there is no keyboard to ask about in the tests
	return latin_label([
		DisplayServer.keyboard_get_label_from_physical(physical),
		DisplayServer.keyboard_get_keycode_from_physical(physical),
		physical,
	])


## The first of these keys whose name is a single character that the lettering has.
static func latin_label(keys: Array) -> String:
	for key: Key in keys:
		var text: String = KEY_SYMBOLS.get(key, OS.get_keycode_string(key).to_upper())
		if text.length() == 1 and VectorFont.SHAPES.has(text):
			return text
	return "?"


func _pad_family() -> String:
	var pad := Input.get_joy_name(device).to_lower()
	for hint: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if pad.contains(hint):
			return "playstation"
	for hint: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if pad.contains(hint):
			return "nintendo"
	return "xbox"
