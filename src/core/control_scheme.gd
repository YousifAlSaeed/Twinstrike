class_name ControlScheme
extends RefCounted
## Which physical buttons one player uses. Lanes go left to right.
##
## Every kind of device has three layouts to pick from. MODERN has one finger for every lane, in the same order
## as on the screen. CLASSIC is a dance game: left, down, up, right. CUSTOM is whatever people put where.
##
## A layout either has the same four buttons for both roles, so that a swap changes the job and not the hands, or it
## has four for each role. Then the two sets never overlap. See is_shared().
## Two people share the keyboard, one hand each. Someone playing alone can use all of it.

enum Type { KEYBOARD_LEFT, KEYBOARD_RIGHT, KEYBOARD_BOTH, GAMEPAD, CPU, ONLINE }   ## ONLINE: a person at another computer
enum Preset { MODERN, CLASSIC, CUSTOM }

const PAD_LINK := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]

## [the Striker's four, the Warden's four, every button that means Link]. What is really used is in `inputs()`.
## The two halves of the keyboard may never use the same key.
const PRESETS := {
	Type.KEYBOARD_LEFT: {
		Preset.MODERN: [[KEY_A, KEY_S, KEY_D, KEY_F], [KEY_A, KEY_S, KEY_D, KEY_F], [KEY_SPACE]],
		Preset.CLASSIC: [[KEY_A, KEY_S, KEY_W, KEY_D], [KEY_A, KEY_S, KEY_W, KEY_D], [KEY_SPACE]],
	},
	Type.KEYBOARD_RIGHT: {
		Preset.MODERN: [[KEY_J, KEY_K, KEY_L, KEY_SEMICOLON], [KEY_J, KEY_K, KEY_L, KEY_SEMICOLON], [KEY_ENTER, KEY_KP_ENTER]],
		Preset.CLASSIC: [[KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT], [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT], [KEY_ENTER, KEY_KP_ENTER]],
	},
	Type.KEYBOARD_BOTH: {
		Preset.MODERN: [[KEY_D, KEY_F, KEY_J, KEY_K], [KEY_D, KEY_F, KEY_J, KEY_K], [KEY_SPACE]],
		Preset.CLASSIC: [[KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT], [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT], [KEY_SPACE]],
	},
	Type.GAMEPAD: {
		Preset.MODERN: [
			[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER],
			[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER],
			[TRIGGER + JOY_AXIS_TRIGGER_LEFT, TRIGGER + JOY_AXIS_TRIGGER_RIGHT],
		],
		Preset.CLASSIC: [
			[JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_B],
			[TRIGGER + JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, TRIGGER + JOY_AXIS_TRIGGER_RIGHT],
			PAD_LINK,
		],
	},
}
## For someone who wants four other buttons for the Warden: the best ones for lanes 1 to 4, unless they are taken...
const OTHER_FOUR := {
	Type.KEYBOARD_LEFT: [[KEY_Q], [KEY_W], [KEY_E], [KEY_R]],
	Type.KEYBOARD_RIGHT: [[KEY_U], [KEY_I], [KEY_O], [KEY_P]],
	Type.KEYBOARD_BOTH: [[KEY_E], [KEY_R], [KEY_U], [KEY_I]],
	Type.GAMEPAD: [
		[TRIGGER + JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_DPAD_LEFT],
		[JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_UP],
		[JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y],
		[TRIGGER + JOY_AXIS_TRIGGER_RIGHT, JOY_BUTTON_B],
	],
}
## ...and then the first of these that is free.
const SPARE_KEYS := [
	KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K,
	KEY_L, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M,
]
const SPARE_BUTTONS := [
	JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_LEFT,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK,
]

const TRIGGER := 1000               ## a trigger is an axis and not a button, so its number is this plus the axis
const TRIGGER_AXES := [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
const LINK := 2                     ## in the place of a role, in inputs() and bind()

const PICKED := "picked"            ## in the settings file, next to the NAMES: which layout is in use
const NAMES := {   ## in the settings file
	Type.KEYBOARD_LEFT: "keyboard_left", Type.KEYBOARD_RIGHT: "keyboard_right",
	Type.KEYBOARD_BOTH: "keyboard_both", Type.GAMEPAD: "gamepad",
}
const KEYBOARDS := [Type.KEYBOARD_LEFT, Type.KEYBOARD_RIGHT, Type.KEYBOARD_BOTH]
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
const PAD_ARROWS := { JOY_BUTTON_DPAD_UP: "↑", JOY_BUTTON_DPAD_DOWN: "↓", JOY_BUTTON_DPAD_LEFT: "←", JOY_BUTTON_DPAD_RIGHT: "→" }
const KEY_SYMBOLS := {
	KEY_SEMICOLON: ";", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_APOSTROPHE: "'",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_MINUS: "-", KEY_EQUAL: "=",
}
## Keys that have a name instead of a character. All others with a long name are shortened by _key_label().
const KEY_NAMES := {
	KEY_SPACE: "SPACE", KEY_ENTER: "ENTER", KEY_KP_ENTER: "ENTER", KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT",
	KEY_TAB: "TAB", KEY_CAPSLOCK: "CAPS", KEY_BACKSPACE: "BACK", KEY_DELETE: "DEL", KEY_INSERT: "INS", KEY_HOME: "HOME",
	KEY_END: "END", KEY_PAGEUP: "PG UP", KEY_PAGEDOWN: "PG DN", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
}

static var _picked: Dictionary = {}   ## { type: Preset }. MODERN if it isn't in here
static var _own: Dictionary = {}      ## { type: the CUSTOM layout }. It is kept while another one is picked

static var pretend_pad: String = ""   ## tests and snapshots have no real gamepad: this is what it would be called

var type: Type = Type.KEYBOARD_LEFT
var device: int = -1   ## joypad number, only for GAMEPAD


static func create(of_type: Type, joypad: int = -1) -> ControlScheme:
	var scheme := ControlScheme.new()
	scheme.type = of_type
	scheme.device = joypad
	return scheme


# --- which buttons

static func picked(of_type: Type) -> Preset:
	return _picked.get(of_type, Preset.MODERN)


## For the whole gamepad or the whole keyboard, whichever part of it this is.
## CUSTOM is what somebody made of it the last time. If nobody did, it starts as a copy of what is in use.
static func pick(of_type: Type, preset: Preset) -> void:
	if preset == Preset.CUSTOM and not _own.has(of_type):
		_make_own(of_type)
	for part: Type in _device_of(of_type):
		_picked[part] = preset


## Don't write into this one: see _make_own().
static func inputs_of(of_type: Type) -> Array:
	var preset := picked(of_type)
	return _own[of_type] if preset == Preset.CUSTOM else PRESETS[of_type][preset]


func inputs() -> Array:
	return inputs_of(type)


## True if both roles have the same four buttons.
static func is_shared(of_type: Type) -> bool:
	var layout := inputs_of(of_type)
	return layout[Role.STRIKER] == layout[Role.WARDEN]


## Whether this person's hands stay where they are when the roles swap.
func keeps_hands() -> bool:
	return PRESETS.has(type) and is_shared(type)


static func is_allowed(of_type: Type, input: int) -> bool:
	return input not in (RESERVED_BUTTONS if of_type == Type.GAMEPAD else RESERVED_KEYS)


## The layout becomes CUSTOM, still with the same buttons, and can be changed. MODERN and CLASSIC stay as they are.
static func _make_own(of_type: Type) -> Array:
	if picked(of_type) != Preset.CUSTOM:
		for part: Type in _device_of(of_type):
			_own[part] = inputs_of(part).duplicate(true)
			_picked[part] = Preset.CUSTOM
	return _own[of_type]


## Puts a button in a place. If it was in use somewhere else, the two places trade, so nothing is ever left
## without a button and no button does two things. `part` is a role or LINK, and Link has only one place.
## If both roles have the same buttons, they keep having the same.
static func bind(of_type: Type, part: int, lane: int, input: int) -> void:
	if not is_allowed(of_type, input):
		return
	var place := 0 if part == LINK else lane
	var before := inputs_of(of_type)
	if before[part][place] == input and (part != LINK or before[LINK].size() == 1):
		return
	var parts := [Role.STRIKER, Role.WARDEN] if part != LINK and is_shared(of_type) else [part]
	var old: int = before[part][place]
	var mine := _make_own(of_type)
	if part != LINK or input not in mine[LINK]:
		for type_here: Type in _together(of_type):
			_trade(type_here, input, old)
	if part == LINK:
		mine[LINK] = [input]
	else:
		for part_here: int in parts:
			mine[part_here][lane] = input


## Wherever this layout uses `input`, it gets `instead`.
static func _trade(of_type: Type, input: int, instead: int) -> void:
	if not inputs_of(of_type).any(func(part: Array) -> bool: return input in part):
		return
	var layout := _make_own(of_type)
	for part in 3:
		var place: int = layout[part].find(input)
		if place < 0:
			continue
		if part == LINK and of_type == Type.GAMEPAD and layout[LINK].size() > 1:
			layout[LINK].remove_at(place)  # Link has more buttons there
		elif part == LINK:
			layout[LINK] = [instead]
		else:
			layout[part][place] = instead


## The same four buttons for both roles, or four others for the Warden.
static func share(of_type: Type, on: bool) -> void:
	if on == is_shared(of_type):
		return
	var mine := _make_own(of_type)
	if on:
		mine[Role.WARDEN] = mine[Role.STRIKER].duplicate()
		return
	var four := []
	for lane in 4:
		four.append(_free_input(of_type, OTHER_FOUR[of_type][lane], four))
	mine[Role.WARDEN] = four


## The first of `wanted` that nobody uses, or else any button that is free.
static func _free_input(of_type: Type, wanted: Array, taken: Array = []) -> int:
	var used := taken + _all_inputs(of_type)
	for input: int in wanted + (SPARE_BUTTONS if of_type == Type.GAMEPAD else SPARE_KEYS):
		if input not in used:
			return input
	return wanted[0]  # can't happen: there are more spare ones than places


## Every button in use, on both halves of the keyboard if it is one of those.
static func _all_inputs(of_type: Type) -> Array:
	var all := []
	for type_here: Type in _together(of_type):
		for part: Array in inputs_of(type_here):
			all += part
	return all


## The keyboard has one layout, with other keys for two people than for one.
static func _device_of(of_type: Type) -> Array:
	return KEYBOARDS if of_type in KEYBOARDS else [of_type]


static func _together(of_type: Type) -> Array:
	return HALVES if of_type in HALVES else [of_type]


## For the settings file: people's own layouts, and which one is picked. Empty if nobody ever changed anything.
static func bound_to_save() -> Dictionary:
	var saved := {}
	var names := {}
	for of_type: Type in NAMES:
		if _own.has(of_type):
			saved[NAMES[of_type]] = _own[of_type].duplicate(true)
		if _own.has(of_type) or picked(of_type) != Preset.MODERN:
			names[NAMES[of_type]] = Preset.keys()[picked(of_type)].to_lower()
	if not names.is_empty():
		saved[PICKED] = names
	return saved


## A layout that is damaged, or that uses a button twice, is forgotten. Files from before there was a choice only
## have the layouts that people had changed: those are CUSTOM now, and everything else is MODERN.
static func load_bound(saved: Dictionary) -> void:
	_own.clear()
	_picked.clear()
	var names: Variant = saved.get(PICKED)
	for of_type: Type in NAMES:
		var layout: Variant = saved.get(NAMES[of_type])
		if layout != null and _is_layout(of_type, layout):
			_own[of_type] = layout.duplicate(true)
		var name: Variant = names.get(NAMES[of_type]) if names is Dictionary else null
		var preset: int = Preset.keys().find(name.to_upper()) if name is String else -1
		if preset < 0:
			preset = Preset.CUSTOM
		_picked[of_type] = preset if preset != Preset.CUSTOM or _own.has(of_type) else Preset.MODERN
	_make_keyboard_one()


## An older file can say something else for every part of the keyboard. Then all of it is CUSTOM, with the same keys
## as before. If two people would need the same key, the file is damaged and the keyboard starts over.
static func _make_keyboard_one() -> void:
	var is_mixed := KEYBOARDS.any(func(part: Type) -> bool: return picked(part) != picked(KEYBOARDS[0]))
	if is_mixed or KEYBOARDS.any(func(part: Type) -> bool: return _own.has(part)):
		for part: Type in KEYBOARDS:
			if is_mixed or not _own.has(part):
				_own[part] = inputs_of(part).duplicate(true)
		for part: Type in KEYBOARDS:
			_picked[part] = Preset.CUSTOM if is_mixed else picked(part)
		var left: Array = _own[HALVES[0]][0] + _own[HALVES[0]][1] + _own[HALVES[0]][2]
		if _own[HALVES[1]].any(func(places: Array) -> bool: return places.any(func(input: int) -> bool: return input in left)):
			for part: Type in KEYBOARDS:
				_own.erase(part)
				_picked.erase(part)


static func _is_layout(of_type: Type, layout: Variant) -> bool:
	if not layout is Array or layout.size() != 3:
		return false
	for part in 3:
		if not layout[part] is Array or (layout[part].size() != 4 if part != LINK else layout[part].is_empty()):
			return false
		for input: Variant in layout[part]:
			if not input is int or not is_allowed(of_type, input):
				return false
	var all: Array = layout[Role.STRIKER] + layout[LINK]
	if layout[Role.STRIKER] != layout[Role.WARDEN]:
		all += layout[Role.WARDEN]
	return all.all(func(input: int) -> bool: return all.count(input) == 1)


# --- who and what

func is_cpu() -> bool:
	return type == Type.CPU


## A person at this computer.
func is_here() -> bool:
	return type != Type.CPU and type != Type.ONLINE


func is_keyboard() -> bool:
	return type in KEYBOARDS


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
	if inputs()[LINK] == PAD_LINK:
		return "D-PAD"
	var names := []
	for input: int in inputs()[LINK]:
		if input_label(input) not in names:  # there are two Enter keys
			names.append(input_label(input))
	return " / ".join(names) if names.size() <= 2 else names[0]


## What is written on a key, or on a button of this player's own gamepad.
func input_label(input: int) -> String:
	if type != Type.GAMEPAD:
		return KEY_NAMES.get(input, _key_label(input as Key))
	var place := PAD_ORDER.find(input)
	return PAD_LABELS[pad_family()][place] if place >= 0 else PAD_ARROWS.get(input, "B%d" % input)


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


## Whose names and places the buttons of this gamepad have.
func pad_family() -> String:
	var pad := (Input.get_joy_name(device) if pretend_pad.is_empty() else pretend_pad).to_lower()
	for hint: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if pad.contains(hint):
			return "playstation"
	for hint: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if pad.contains(hint):
			return "nintendo"
	return "xbox"
