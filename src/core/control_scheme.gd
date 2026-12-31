class_name ControlScheme
extends RefCounted
## Which physical buttons one player uses. Each role has its own set of four, and they never overlap.
##
## Lanes go left to right. On a pad the Striker uses the face buttons (left, down, up, right, like a
## dance game) and the Warden uses the triggers and bumpers. On a keyboard the Striker is on the
## home row and the Warden is the row above, so swapping roles means moving your hand up a row.
## Two people share the keyboard, half each. Someone playing alone can use both hands instead.
## That is how it starts out. In the options people can put anything anywhere, see bind().

enum Type { KEYBOARD_LEFT, KEYBOARD_RIGHT, KEYBOARD_BOTH, GAMEPAD, CPU, ONLINE }   ## ONLINE: a person at another computer

## The normal buttons. What is really used is in `inputs()`.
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
const PAD_WARDEN := [TRIGGER + JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, TRIGGER + JOY_AXIS_TRIGGER_RIGHT]
const PAD_LINK := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

const TRIGGER := 1000               ## a trigger is an axis and not a button, so its number is this plus the axis
const TRIGGER_AXES := [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
const LINK := 2                     ## in the place of a role, in inputs() and bind()

const NAMES := {   ## in the settings file
	Type.KEYBOARD_LEFT: "keyboard_left", Type.KEYBOARD_RIGHT: "keyboard_right",
	Type.KEYBOARD_BOTH: "keyboard_both", Type.GAMEPAD: "gamepad",
}
const HALVES := [Type.KEYBOARD_LEFT, Type.KEYBOARD_RIGHT]   ## used at the same time, so they can't share a key
## These always do the same thing, or people could lock themselves out.
const RESERVED_KEYS := [KEY_NONE, KEY_ESCAPE, KEY_F11, KEY_META, KEY_PRINT]
const RESERVED_BUTTONS := [JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_GUIDE]

const PAD_LABELS := {
	"xbox": ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "LS", "RS"],
	"playstation": ["✕", "○", "□", "△", "L1", "R1", "L2", "R2", "L3", "R3"],
	"nintendo": ["B", "A", "Y", "X", "L", "R", "ZL", "ZR", "LS", "RS"],
}
const PAD_ORDER := [
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	TRIGGER + JOY_AXIS_TRIGGER_LEFT, TRIGGER + JOY_AXIS_TRIGGER_RIGHT, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK,
]
const PAD_ARROWS := { JOY_BUTTON_DPAD_UP: "UP", JOY_BUTTON_DPAD_DOWN: "DOWN", JOY_BUTTON_DPAD_LEFT: "LEFT", JOY_BUTTON_DPAD_RIGHT: "RIGHT" }
const KEY_SYMBOLS := {
	KEY_SEMICOLON: ";", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_APOSTROPHE: "'",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_MINUS: "-", KEY_EQUAL: "=",
}
## Keys that have a name instead of a character. All others with a long name are shortened by _key_label().
const KEY_NAMES := {
	KEY_SPACE: "SPACE", KEY_ENTER: "ENTER", KEY_KP_ENTER: "ENTER", KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT",
	KEY_TAB: "TAB", KEY_CAPSLOCK: "CAPS", KEY_BACKSPACE: "BACK", KEY_DELETE: "DEL", KEY_INSERT: "INS", KEY_HOME: "HOME",
	KEY_END: "END", KEY_PAGEUP: "PG UP", KEY_PAGEDOWN: "PG DN", KEY_UP: "UP", KEY_DOWN: "DOWN", KEY_LEFT: "LEFT", KEY_RIGHT: "RIGHT",
}

## What every layout uses now: { type: [the Striker's four, the Warden's four, every button that means Link] }.
## Keys are physical key codes, gamepad buttons are button numbers, triggers start at TRIGGER.
static var _bound: Dictionary = {}

var type: Type = Type.KEYBOARD_LEFT
var device: int = -1   ## joypad number, only for GAMEPAD


static func create(of_type: Type, joypad: int = -1) -> ControlScheme:
	var scheme := ControlScheme.new()
	scheme.type = of_type
	scheme.device = joypad
	return scheme


# --- which buttons

static func normal_inputs(of_type: Type) -> Array:
	if of_type == Type.GAMEPAD:
		return [PAD_STRIKER.duplicate(), PAD_WARDEN.duplicate(), PAD_LINK.duplicate()]
	return [KEYS[of_type][0].duplicate(), KEYS[of_type][1].duplicate(), LINK_KEYS[of_type].duplicate()]


static func inputs_of(of_type: Type) -> Array:
	if not _bound.has(of_type):
		_bound[of_type] = normal_inputs(of_type)
	return _bound[of_type]


func inputs() -> Array:
	return inputs_of(type)


static func is_allowed(of_type: Type, input: int) -> bool:
	return input not in (RESERVED_BUTTONS if of_type == Type.GAMEPAD else RESERVED_KEYS)


## Puts a button in a place. If it was in use somewhere else, the two places trade, so nothing is ever left
## without a button and no button does two things. `part` is a role or LINK, and Link has only one place.
static func bind(of_type: Type, part: int, lane: int, input: int) -> void:
	if not is_allowed(of_type, input):
		return
	var mine := inputs_of(of_type)
	if input in mine[part] and (part == LINK or mine[part][lane] == input):
		if part == LINK:
			mine[LINK] = [input]
		return
	var old: int = mine[part][0 if part == LINK else lane]
	for type_here: Type in _together(of_type):
		var other := inputs_of(type_here)
		for part_here in 3:
			var place: int = other[part_here].find(input)
			if place < 0:
				continue
			if part_here == LINK and of_type == Type.GAMEPAD and other[LINK].size() > 1:
				other[LINK].remove_at(place)  # the D-pad has three more
			elif part_here == LINK:
				other[LINK] = [old]
			else:
				other[part_here][place] = old
	if part == LINK:
		mine[LINK] = [input]
	else:
		mine[part][lane] = input


## Back to the normal buttons. Both halves of the keyboard at once, because they may have traded.
static func reset(of_type: Type) -> void:
	for type_here: Type in _together(of_type):
		_bound.erase(type_here)


static func _together(of_type: Type) -> Array:
	return HALVES if of_type in HALVES else [of_type]


## For the settings file: only the layouts that aren't the normal ones.
static func bound_to_save() -> Dictionary:
	var saved := {}
	for of_type: Type in NAMES:
		if inputs_of(of_type) != normal_inputs(of_type):
			saved[NAMES[of_type]] = inputs_of(of_type).duplicate(true)
	return saved


## A layout that is damaged, or that uses a button twice, is the normal one again.
static func load_bound(saved: Dictionary) -> void:
	_bound.clear()
	for of_type: Type in NAMES:
		var layout: Variant = saved.get(NAMES[of_type])
		if layout != null and _is_layout(of_type, layout):
			_bound[of_type] = layout.duplicate(true)
	for of_type: Type in NAMES:
		var all := []
		for type_here: Type in _together(of_type):
			for part: Array in inputs_of(type_here):
				all += part
		for input: int in all:
			if all.count(input) > 1:
				reset(of_type)
				break


static func _is_layout(of_type: Type, layout: Variant) -> bool:
	if not layout is Array or layout.size() != 3:
		return false
	for part in 3:
		if not layout[part] is Array or (layout[part].size() != 4 if part != LINK else layout[part].is_empty()):
			return false
		for input: Variant in layout[part]:
			if not input is int or not is_allowed(of_type, input):
				return false
	return true


# --- who and what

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
	return "" if type == Type.CPU or type == Type.ONLINE else input_label(inputs()[role][lane])


func link_label() -> String:
	if type == Type.CPU or type == Type.ONLINE:
		return ""
	return "D-PAD" if inputs()[LINK] == PAD_LINK else input_label(inputs()[LINK][0])


## What is written on a key, or on a button of this player's own gamepad.
func input_label(input: int) -> String:
	if type != Type.GAMEPAD:
		return KEY_NAMES.get(input, _key_label(input as Key))
	var place := PAD_ORDER.find(input)
	return PAD_LABELS[_pad_family()][place] if place >= 0 else PAD_ARROWS.get(input, "B%d" % input)


## Shows what is printed on the player's own keyboard. The key is still chosen by position.
## On Arabic, Russian, Greek and similar layouts it falls back to the Latin letter on the same key,
## because the game's lettering only has Latin letters.
func _key_label(physical: Key) -> String:
	var name := OS.get_keycode_string(physical).to_upper()
	if name.length() > 1 and not KEY_SYMBOLS.has(physical):
		return name.replace("KP ", "N").left(5)  # F5, or N4 for the 4 on the number pad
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
