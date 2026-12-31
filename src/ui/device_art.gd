class_name DeviceArt
extends RefCounted
## A picture of a gamepad or a keyboard. The buttons a player uses glow, and whatever is pressed right now lights up.
##
## White means that both roles use a button. Otherwise it has the colour of its role, and violet is Link.
## The gamepad itself is a drawing in src/ui/art. Everything that changes is drawn on top of it here.

const PADS := {
	"xbox": preload("res://src/ui/art/gamepad.svg"),
	"playstation": preload("res://src/ui/art/gamepad_playstation.svg"),
	"nintendo": preload("res://src/ui/art/gamepad.svg"),
}
const PAD := Rect2(0, -24, 800, 594)      ## the part of the drawing that the picture shows. All places below are in it
const FACE := Vector2(568, 212)           ## the middle of the four round buttons...
const FACE_GAP := 42.0                    ## ...and how far away they are
const HIGH_LEFT := Vector2(232, 212)      ## the D-pad and the left stick change places between the makers
const LOW_LEFT := Vector2(312, 318)
const LOW_RIGHT := Vector2(488, 318)

## Outlines, as in the drawing: where it starts, then two handles and the next point for every bend. The right side is
## the mirror image of these.
const BUMPER := [112, 182, 115, 165, 118, 148, 122, 130, 136, 84, 176, 58, 240, 56, 276, 55, 306, 58, 322, 64, 332, 68, 334, 78, 334, 109, 318, 107, 308, 105, 300, 104, 255, 94, 205, 92, 170, 108, 142, 121, 124, 148, 112, 182]
const PULL := [168, 72, 164, 30, 176, -2, 214, -6, 252, -10, 278, 4, 286, 24, 291, 36, 292, 46, 291, 58, 276, 56, 258, 55, 240, 56, 210, 58, 186, 63, 168, 72]
const GRIP := [170, 108, 135, 124, 118, 160, 104, 205, 80, 280, 48, 370, 44, 440, 41, 500, 66, 532, 104, 532, 142, 532, 168, 500, 196, 462, 220, 430, 244, 412, 290, 408, 326, 408, 363, 408, 400, 408]
const ARM: PackedVector2Array = [Vector2(6, 0), Vector2(17, -14), Vector2(48, -14), Vector2(48, 14), Vector2(17, 14)]   ## of the D-pad, to the right

const KEYBOARD_SIZE := Vector2(18.5, 5)   ## in keys
## [key, how many normal keys wide] from left to right. KEY_NONE is only there to look right.
const KEY_ROWS := [
	[[KEY_QUOTELEFT, 1], [KEY_1, 1], [KEY_2, 1], [KEY_3, 1], [KEY_4, 1], [KEY_5, 1], [KEY_6, 1], [KEY_7, 1], [KEY_8, 1], [KEY_9, 1], [KEY_0, 1], [KEY_MINUS, 1], [KEY_EQUAL, 1], [KEY_BACKSPACE, 2]],
	[[KEY_TAB, 1.5], [KEY_Q, 1], [KEY_W, 1], [KEY_E, 1], [KEY_R, 1], [KEY_T, 1], [KEY_Y, 1], [KEY_U, 1], [KEY_I, 1], [KEY_O, 1], [KEY_P, 1], [KEY_BRACKETLEFT, 1], [KEY_BRACKETRIGHT, 1], [KEY_BACKSLASH, 1.5]],
	[[KEY_CAPSLOCK, 1.75], [KEY_A, 1], [KEY_S, 1], [KEY_D, 1], [KEY_F, 1], [KEY_G, 1], [KEY_H, 1], [KEY_J, 1], [KEY_K, 1], [KEY_L, 1], [KEY_SEMICOLON, 1], [KEY_APOSTROPHE, 1], [KEY_ENTER, 2.25]],
	[[KEY_SHIFT, 2.25], [KEY_Z, 1], [KEY_X, 1], [KEY_C, 1], [KEY_V, 1], [KEY_B, 1], [KEY_N, 1], [KEY_M, 1], [KEY_COMMA, 1], [KEY_PERIOD, 1], [KEY_SLASH, 1], [KEY_NONE, 2.75]],
	[[KEY_CTRL, 1.25], [KEY_NONE, 1.25], [KEY_ALT, 1.25], [KEY_SPACE, 6.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25]],
]
const ARROW_KEYS := { KEY_UP: Vector2(16.5, 3), KEY_LEFT: Vector2(15.5, 4), KEY_DOWN: Vector2(16.5, 4), KEY_RIGHT: Vector2(17.5, 4) }
const CASE := Color(0.115, 0.125, 0.15)
const CASE_SIDE := Color(0.02, 0.024, 0.032)
const CAP := Color(0.23, 0.247, 0.287)
const CAP_SIDE := Color(0.09, 0.098, 0.118)

static var _lines: Dictionary = {}     ## { the numbers of an outline: the line they make }
static var _keys: Array[Array] = []    ## [key, its place in keys]


## The picture that belongs to this player's device, at most this big, around `middle`. The buttons in `chosen` stand out.
static func draw(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, room: Vector2, chosen: Array = []) -> void:
	if scheme.type == ControlScheme.Type.GAMEPAD:
		_draw_pad(canvas, scheme, middle, minf(room.x / PAD.size.x, room.y / PAD.size.y), chosen)
	elif scheme.is_keyboard():
		_draw_keyboard(canvas, scheme, middle, minf(room.x / KEYBOARD_SIZE.x, room.y / KEYBOARD_SIZE.y), chosen)


## The colour of what a button is for, or no colour if this player doesn't use it.
static func color_of(scheme: ControlScheme, input: int) -> Color:
	var inputs := scheme.inputs()
	for role in 2:
		if input in inputs[role]:
			return Palette.TEXT if scheme.keeps_hands() else Palette.role(role)
	return Palette.RESONANCE if input in inputs[ControlScheme.LINK] else Color.TRANSPARENT


static func is_down(scheme: ControlScheme, input: int) -> bool:
	if scheme.type != ControlScheme.Type.GAMEPAD:
		return input != KEY_NONE and Input.is_physical_key_pressed(input as Key)
	if input >= ControlScheme.TRIGGER:
		return Input.get_joy_axis(scheme.device, (input - ControlScheme.TRIGGER) as JoyAxis) >= PlayerInput.TRIGGER_ON
	return Input.is_joy_button_pressed(scheme.device, input as JoyButton)


# --- gamepad

## Every button that can be used in a fight: { button: [where its name goes, how high its letters are] }.
static func pad_places(family: String) -> Dictionary:
	var cross := HIGH_LEFT if family == "playstation" else LOW_LEFT
	return {
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_LEFT: [Vector2(228, 27), 24.0],
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_RIGHT: [Vector2(572, 27), 24.0],
		JOY_BUTTON_LEFT_SHOULDER: [Vector2(238, 79), 19.0],
		JOY_BUTTON_RIGHT_SHOULDER: [Vector2(562, 79), 19.0],
		JOY_BUTTON_DPAD_UP: [cross + Vector2(0, -34), 0.0],
		JOY_BUTTON_DPAD_DOWN: [cross + Vector2(0, 34), 0.0],
		JOY_BUTTON_DPAD_LEFT: [cross + Vector2(-34, 0), 0.0],
		JOY_BUTTON_DPAD_RIGHT: [cross + Vector2(34, 0), 0.0],
		JOY_BUTTON_Y: [FACE + Vector2(0, -FACE_GAP), 21.0],
		JOY_BUTTON_A: [FACE + Vector2(0, FACE_GAP), 21.0],
		JOY_BUTTON_X: [FACE + Vector2(-FACE_GAP, 0), 21.0],
		JOY_BUTTON_B: [FACE + Vector2(FACE_GAP, 0), 21.0],
		JOY_BUTTON_LEFT_STICK: [LOW_LEFT if family == "playstation" else HIGH_LEFT, 22.0],
		JOY_BUTTON_RIGHT_STICK: [LOW_RIGHT, 22.0],
	}


static func _draw_pad(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, size: float, chosen: Array) -> void:
	var family := scheme.pad_family()
	var places := pad_places(family)
	canvas.draw_set_transform(middle - PAD.get_center() * size, 0.0, Vector2(size, size))
	var edge := _bent(GRIP)
	canvas.draw_polyline(edge, Palette.hot(Palette.STRIKER, 1.4), 5.0, true)
	canvas.draw_polyline(_mirrored(edge), Palette.hot(Palette.WARDEN, 1.4), 5.0, true)
	canvas.draw_texture_rect(PADS[family], PAD, false)
	for input: int in places:
		_draw_pad_button(canvas, scheme, input, places[input], input in chosen)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_pad_button(canvas: CanvasItem, scheme: ControlScheme, input: int, place: Array, is_chosen: bool) -> void:
	var at: Vector2 = place[0]
	var color := color_of(scheme, input)
	var is_used := color.a > 0.0
	var down := is_down(scheme, input)
	var is_stick := input in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]
	if is_used or down:
		var shape := _button_shape(input, at)
		canvas.draw_colored_polygon(shape, _fill(color, down, is_chosen))
		if is_used:
			NoteArt.outline(canvas, shape, Palette.hot(color, 1.35), 4.0)
	if place[1] > 0.0 and (is_used or not is_stick):
		var letters := Palette.INK if down or is_chosen else Palette.hot(color, 1.1) if is_used else Palette.DIM
		VectorFont.draw(canvas, scheme.input_label(input), at, place[1], letters, HORIZONTAL_ALIGNMENT_CENTER, 0.16)
	elif is_used:  # the small arrow on the D-pad is under the light, so it is drawn again
		var out := (at - (HIGH_LEFT if scheme.pad_family() == "playstation" else LOW_LEFT)).normalized()
		var side := out.orthogonal() * 7.0
		canvas.draw_colored_polygon(PackedVector2Array([at + out * 7.0, at + side - out * 5.0, at - side - out * 5.0]), Palette.INK if down or is_chosen else Palette.hot(color, 1.1))


static func _button_shape(input: int, at: Vector2) -> PackedVector2Array:
	match input:
		JOY_BUTTON_LEFT_SHOULDER: return _bent(BUMPER)
		JOY_BUTTON_RIGHT_SHOULDER: return _mirrored(_bent(BUMPER))
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_LEFT: return _bent(PULL)
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_RIGHT: return _mirrored(_bent(PULL))
		JOY_BUTTON_DPAD_RIGHT: return Transform2D(0.0, at - Vector2(34, 0)) * ARM
		JOY_BUTTON_DPAD_DOWN: return Transform2D(PI / 2.0, at - Vector2(0, 34)) * ARM
		JOY_BUTTON_DPAD_LEFT: return Transform2D(PI, at + Vector2(34, 0)) * ARM
		JOY_BUTTON_DPAD_UP: return Transform2D(-PI / 2.0, at + Vector2(0, 34)) * ARM
	var circle := PackedVector2Array()
	for i in 40:
		circle.append(at + Vector2.from_angle(i * TAU / 40.0) * (41.0 if input in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK] else 22.0))
	return circle


## Turns the numbers of an outline into a line. If it ends where it started, the last point is left out.
static func _bent(numbers: Array) -> PackedVector2Array:
	if not _lines.has(numbers):
		var line := PackedVector2Array([Vector2(numbers[0], numbers[1])])
		for i in range(2, numbers.size(), 6):
			var from := line[-1]
			for step in range(1, 9):
				line.append(from.bezier_interpolate(Vector2(numbers[i], numbers[i + 1]), Vector2(numbers[i + 2], numbers[i + 3]), Vector2(numbers[i + 4], numbers[i + 5]), step / 8.0))
		if line[0].is_equal_approx(line[-1]):
			line.remove_at(line.size() - 1)
		_lines[numbers] = line
	return _lines[numbers]


static func _mirrored(line: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(PAD.size.x, 0)) * line


# --- keyboard

## Where every key is. Keys that this picture doesn't have, like F5, are put below it.
static func key_places(scheme: ControlScheme) -> Array[Array]:
	if _keys.is_empty():
		for row in KEY_ROWS.size():
			var x := 0.0
			for key: Array in KEY_ROWS[row]:
				_keys.append([key[0], Rect2(x, row, key[1], 1)])
				x += key[1]
		for key: Key in ARROW_KEYS:
			_keys.append([key, Rect2(ARROW_KEYS[key], Vector2.ONE)])
	var all := _keys.duplicate()
	var loose := 0.0
	for part: Array in scheme.inputs():
		for input: int in part:
			if input != KEY_KP_ENTER and not all.any(func(key: Array) -> bool: return key[0] == input):
				all.append([input, Rect2(loose, 5.5, 1.4, 1)])
				loose += 1.5
	return all


static func _draw_keyboard(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, unit: float, chosen: Array) -> void:
	var corner := middle - KEYBOARD_SIZE * 0.5 * unit
	var case := Rect2(corner, KEYBOARD_SIZE * unit).grow(unit * 0.28)
	_box(canvas, Rect2(case.position + Vector2(0, unit * 0.18), case.size), CASE_SIDE, unit * 0.32)
	_box(canvas, case, CASE, unit * 0.32)
	for key: Array in key_places(scheme):
		var area := Rect2(corner + key[1].position * unit, key[1].size * unit).grow(-unit * 0.05)
		var color := color_of(scheme, key[0])
		var is_used := color.a > 0.0
		var down := is_down(scheme, key[0])
		var top := Rect2(area.position + Vector2(unit * 0.06, unit * (0.1 if down else 0.02)), area.size - Vector2(unit * 0.12, unit * 0.18))
		_box(canvas, area, CAP_SIDE.lerp(color, 0.35) if is_used else CAP_SIDE, unit * 0.15)
		_box(canvas, top, CAP, unit * 0.12)
		if is_used or down:
			_box(canvas, top, _fill(color, down, key[0] in chosen), unit * 0.12, Palette.hot(color, 1.35) if is_used else Color.TRANSPARENT)
		var label := scheme.input_label(key[0]) if key[0] != KEY_NONE else ""
		if not is_used and label.length() > 1:
			continue
		var letters := Palette.INK if down or key[0] in chosen else Palette.hot(color, 1.1) if is_used else Palette.DIM
		VectorFont.draw(canvas, label, top.get_center(), VectorFont.fitting(label, unit * (0.42 if is_used else 0.34), top.size.x * 0.8), letters, HORIZONTAL_ALIGNMENT_CENTER, 0.16)


## A rectangle with round corners.
static func _box(canvas: CanvasItem, area: Rect2, color: Color, corner: float, edge: Color = Color.TRANSPARENT) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(roundi(corner))
	if edge.a > 0.0:
		box.border_color = edge
		box.set_border_width_all(2)
	canvas.draw_style_box(box, area)


# --- both

static func _fill(color: Color, down: bool, is_chosen: bool) -> Color:
	if color.a <= 0.0:
		return Palette.DIM
	return Palette.hot(color, 1.05) if down else Color(color, 0.85) if is_chosen else Color(color, 0.2)
