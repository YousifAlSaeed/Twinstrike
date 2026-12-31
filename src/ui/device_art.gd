class_name DeviceArt
extends RefCounted
## A picture of a gamepad or a keyboard with a player's buttons marked on it. Whatever is pressed right now lights up.
##
## White means that both roles use a button. Otherwise it has the colour of its role. The small number is the lane,
## and violet is Link.

const PAD_SIZE := Vector2(310, 210)       ## at scale 1
const KEYBOARD_SIZE := Vector2(18.5, 5)   ## in keys
const FACE := 18.0                        ## from the middle of the four round buttons, or of the D-pad, to one of them
const BADGE := 7.5                        ## half as wide as the circle with the number of the lane

## The outline: where it starts, then a bend and where it goes for every stretch. (0, 0) is the top left corner.
const BODY := [70, 50, 155, 38, 240, 50, 280, 56, 295, 130, 308, 195, 280, 205, 258, 210, 232, 165, 155, 155, 78, 165, 52, 210, 30, 205, 2, 195, 15, 130, 30, 56, 70, 50]
## The left bumper and trigger. Their lower ends are behind the body, and the right ones are their mirror image.
const BUMPER: PackedVector2Array = [Vector2(46, 56), Vector2(50, 40), Vector2(60, 31), Vector2(78, 27), Vector2(124, 24), Vector2(131, 30), Vector2(131, 48), Vector2(90, 52)]
const PULL: PackedVector2Array = [Vector2(64, 28), Vector2(66, 12), Vector2(73, 4), Vector2(86, 1), Vector2(102, 2), Vector2(110, 8), Vector2(113, 23)]
const HIGH_LEFT := Vector2(75, 95)        ## sticks and D-pads change places between the makers
const LOW_LEFT := Vector2(115, 132)
const LOW_RIGHT := Vector2(195, 132)
const HIGH_RIGHT := Vector2(235, 95)

## [key, how many normal keys wide] from left to right. KEY_NONE is only there to look right.
const KEY_ROWS := [
	[[KEY_QUOTELEFT, 1], [KEY_1, 1], [KEY_2, 1], [KEY_3, 1], [KEY_4, 1], [KEY_5, 1], [KEY_6, 1], [KEY_7, 1], [KEY_8, 1], [KEY_9, 1], [KEY_0, 1], [KEY_MINUS, 1], [KEY_EQUAL, 1], [KEY_BACKSPACE, 2]],
	[[KEY_TAB, 1.5], [KEY_Q, 1], [KEY_W, 1], [KEY_E, 1], [KEY_R, 1], [KEY_T, 1], [KEY_Y, 1], [KEY_U, 1], [KEY_I, 1], [KEY_O, 1], [KEY_P, 1], [KEY_BRACKETLEFT, 1], [KEY_BRACKETRIGHT, 1], [KEY_BACKSLASH, 1.5]],
	[[KEY_CAPSLOCK, 1.75], [KEY_A, 1], [KEY_S, 1], [KEY_D, 1], [KEY_F, 1], [KEY_G, 1], [KEY_H, 1], [KEY_J, 1], [KEY_K, 1], [KEY_L, 1], [KEY_SEMICOLON, 1], [KEY_APOSTROPHE, 1], [KEY_ENTER, 2.25]],
	[[KEY_SHIFT, 2.25], [KEY_Z, 1], [KEY_X, 1], [KEY_C, 1], [KEY_V, 1], [KEY_B, 1], [KEY_N, 1], [KEY_M, 1], [KEY_COMMA, 1], [KEY_PERIOD, 1], [KEY_SLASH, 1], [KEY_NONE, 2.75]],
	[[KEY_CTRL, 1.25], [KEY_NONE, 1.25], [KEY_ALT, 1.25], [KEY_SPACE, 6.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25], [KEY_NONE, 1.25]],
]
const ARROW_KEYS := { KEY_UP: Vector2(16.5, 3), KEY_LEFT: Vector2(15.5, 4), KEY_DOWN: Vector2(16.5, 4), KEY_RIGHT: Vector2(17.5, 4) }

static var _body: PackedVector2Array = []
static var _keys: Array[Array] = []    ## [key, its place in keys]


## The picture that belongs to this player's device, at most this big, around `middle`.
static func draw(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, room: Vector2) -> void:
	if scheme.type == ControlScheme.Type.GAMEPAD:
		_draw_pad(canvas, scheme, middle, minf(room.x / PAD_SIZE.x, room.y / PAD_SIZE.y))
	elif scheme.is_keyboard():
		_draw_keyboard(canvas, scheme, middle, minf(room.x / KEYBOARD_SIZE.x, room.y / KEYBOARD_SIZE.y))


## What a button is for: [colour, number of the lane or 0]. Empty if this player doesn't use it.
static func mark(scheme: ControlScheme, input: int) -> Array:
	var inputs := scheme.inputs()
	for role in 2:
		var lane: int = inputs[role].find(input)
		if lane >= 0:
			return [Palette.TEXT if scheme.keeps_hands() else Palette.role(role), lane + 1]
	return [Palette.RESONANCE, 0] if input in inputs[ControlScheme.LINK] else []


static func is_down(scheme: ControlScheme, input: int) -> bool:
	if scheme.type != ControlScheme.Type.GAMEPAD:
		return input != KEY_NONE and Input.is_physical_key_pressed(input as Key)
	if input >= ControlScheme.TRIGGER:
		return Input.get_joy_axis(scheme.device, (input - ControlScheme.TRIGGER) as JoyAxis) >= PlayerInput.TRIGGER_ON
	return Input.is_joy_button_pressed(scheme.device, input as JoyButton)


# --- gamepad

## Every button that can be used in a fight: { button: [its middle, half its size, which way its number goes] }.
static func pad_places(family: String) -> Dictionary:
	var is_playstation := family == "playstation"
	var cross := HIGH_LEFT if is_playstation else LOW_LEFT
	var stick := LOW_LEFT if is_playstation else HIGH_LEFT
	var round_one := Vector2(9.5, 9.5)
	var arm := Vector2(8, 8)
	return {
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_LEFT: [Vector2(89, 13), Vector2(25, 11), Vector2.LEFT],
		ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_RIGHT: [Vector2(221, 13), Vector2(25, 11), Vector2.RIGHT],
		JOY_BUTTON_LEFT_SHOULDER: [Vector2(91, 36), Vector2(43, 10), Vector2.LEFT],
		JOY_BUTTON_RIGHT_SHOULDER: [Vector2(219, 36), Vector2(43, 10), Vector2.RIGHT],
		JOY_BUTTON_DPAD_UP: [cross + Vector2(0, -16), arm, Vector2.UP],
		JOY_BUTTON_DPAD_DOWN: [cross + Vector2(0, 16), arm, Vector2.DOWN],
		JOY_BUTTON_DPAD_LEFT: [cross + Vector2(-16, 0), arm, Vector2.LEFT],
		JOY_BUTTON_DPAD_RIGHT: [cross + Vector2(16, 0), arm, Vector2.RIGHT],
		JOY_BUTTON_Y: [HIGH_RIGHT + Vector2(0, -FACE), round_one, Vector2.UP],
		JOY_BUTTON_A: [HIGH_RIGHT + Vector2(0, FACE), round_one, Vector2.DOWN],
		JOY_BUTTON_X: [HIGH_RIGHT + Vector2(-FACE, 0), round_one, Vector2.LEFT],
		JOY_BUTTON_B: [HIGH_RIGHT + Vector2(FACE, 0), round_one, Vector2.RIGHT],
		JOY_BUTTON_LEFT_STICK: [stick, Vector2(17, 17), Vector2.LEFT],
		JOY_BUTTON_RIGHT_STICK: [LOW_RIGHT, Vector2(17, 17), Vector2.RIGHT],
	}


static func _draw_pad(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, size: float) -> void:
	var places := pad_places(scheme.pad_family())
	canvas.draw_set_transform(middle - PAD_SIZE * 0.5 * size, 0.0, Vector2(size, size))
	for input: int in places:  # the shoulders look out from behind the body
		if places[input][0].y < 40.0:
			_draw_pad_button(canvas, scheme, input, places[input])
	if _body.is_empty():
		_body = _bend(BODY)
	canvas.draw_colored_polygon(_body, Palette.PANEL.lerp(Palette.STEEL, 0.5))
	var edge := _body.duplicate()
	edge.append(_body[0])
	canvas.draw_polyline(edge, Palette.LINE, 2.0, true)
	for x: float in [141.0, 169.0]:
		canvas.draw_circle(Vector2(x, 82), 3.5, Palette.LINE)
	var cross: Vector2 = places[JOY_BUTTON_DPAD_UP][0] + Vector2(0, 16)
	canvas.draw_circle(cross, 28.0, Palette.INK.lerp(Palette.STEEL, 0.5), true, -1.0, true)
	canvas.draw_rect(Rect2(cross - Vector2(8, 8), Vector2(16, 16)), Palette.INK)
	for input: int in places:
		if places[input][0].y >= 40.0:
			_draw_pad_button(canvas, scheme, input, places[input])
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_pad_button(canvas: CanvasItem, scheme: ControlScheme, input: int, place: Array) -> void:
	var at: Vector2 = place[0]
	var half: Vector2 = place[1]
	var away: Vector2 = place[2]
	var use := mark(scheme, input)
	var color: Color = Palette.LINE if use.is_empty() else use[0]
	var down := is_down(scheme, input)
	var fill := _fill(use, down)
	if at.y < 40.0:
		var shape := BUMPER if input < ControlScheme.TRIGGER else PULL
		if away.x > 0.0:
			shape = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(PAD_SIZE.x, 0)) * shape
		canvas.draw_colored_polygon(shape, fill)
		NoteArt.outline(canvas, shape, _edge(use), 1.5 if use.is_empty() else 2.5)
	elif half.x > 8.0:
		if half.x > 12.0:  # a stick: the rim it stands in, and the cap
			canvas.draw_circle(at, half.x + 3.5, Palette.INK.lerp(Palette.STEEL, 0.5), true, -1.0, true)
			canvas.draw_arc(at, half.x + 3.5, 0.0, TAU, 40, Color(Palette.LINE, 0.5), 1.0, true)
		canvas.draw_circle(at, half.x, fill, true, -1.0, true)
		canvas.draw_arc(at, half.x, 0.0, TAU, 32, _edge(use), 1.0 if use.is_empty() else 2.0, true)
	else:
		canvas.draw_rect(Rect2(at - half, half * 2.0), fill)
		canvas.draw_rect(Rect2(at - half, half * 2.0), _edge(use), false, 1.0 if use.is_empty() else 2.0)
	var label := scheme.input_label(input)
	var letters := Palette.INK if down else Palette.DIM if use.is_empty() else color
	VectorFont.draw(canvas, label, at, VectorFont.fitting(label, 9.0, half.x * 1.5), letters, HORIZONTAL_ALIGNMENT_CENTER, 0.15)
	if not use.is_empty() and use[1] > 0:
		_draw_badge(canvas, at + away * ((half * away).length() + BADGE + 2.5), BADGE, color, use[1])


## Turns the numbers of BODY into a line with bends.
static func _bend(numbers: Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	var from := Vector2(numbers[0], numbers[1])
	for i in range(2, numbers.size(), 4):
		var over := Vector2(numbers[i], numbers[i + 1])
		var to := Vector2(numbers[i + 2], numbers[i + 3])
		for step in 12:
			var t := step / 12.0
			line.append(from.lerp(over, t).lerp(over.lerp(to, t), t))
		from = to
	return line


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
				all.append([input, Rect2(loose, 5.3, 1.4, 1)])
				loose += 1.5
	return all


static func _draw_keyboard(canvas: CanvasItem, scheme: ControlScheme, middle: Vector2, unit: float) -> void:
	var corner := middle - KEYBOARD_SIZE * 0.5 * unit
	var badges := []
	canvas.draw_rect(Rect2(corner, KEYBOARD_SIZE * unit).grow(unit * 0.25), Palette.PANEL.lerp(Palette.STEEL, 0.5))
	canvas.draw_rect(Rect2(corner, KEYBOARD_SIZE * unit).grow(unit * 0.25), Palette.LINE, false, 2.0)
	for key: Array in key_places(scheme):
		var area := Rect2(corner + key[1].position * unit, key[1].size * unit).grow(-unit * 0.06)
		var use := mark(scheme, key[0])
		var down := is_down(scheme, key[0])
		canvas.draw_rect(area, _fill(use, down))
		canvas.draw_rect(area, _edge(use), false, 1.0 if use.is_empty() else 2.5)
		var label := scheme.input_label(key[0]) if key[0] != KEY_NONE else ""
		if use.is_empty() and label.length() > 1:
			continue
		var letters: Color = Palette.INK if down else Palette.DIM.darkened(0.2) if use.is_empty() else use[0]
		VectorFont.draw(canvas, label, area.get_center(), VectorFont.fitting(label, unit * (0.32 if use.is_empty() else 0.42), area.size.x * 0.8), letters, HORIZONTAL_ALIGNMENT_CENTER, 0.15)
		if not use.is_empty() and use[1] > 0:
			badges.append([area.position + Vector2(unit * 0.08, unit * 0.04), use])
	for badge: Array in badges:  # last, because they reach over the next key
		_draw_badge(canvas, badge[0], unit * 0.22, badge[1][0], badge[1][1])


# --- both

static func _fill(use: Array, down: bool) -> Color:
	if down:
		return Palette.DIM if use.is_empty() else Palette.hot(use[0], 1.2)
	return Palette.INK if use.is_empty() else Palette.INK.lerp(use[0], 0.16)


static func _edge(use: Array) -> Color:
	return Color(Palette.LINE, 0.7) if use.is_empty() else Palette.hot(use[0], 1.0)


static func _draw_badge(canvas: CanvasItem, at: Vector2, radius: float, color: Color, lane: int) -> void:
	canvas.draw_circle(at, radius, color, true, -1.0, true)
	VectorFont.draw(canvas, str(lane), at, radius * 1.15, Palette.INK, HORIZONTAL_ALIGNMENT_CENTER, 0.2)
