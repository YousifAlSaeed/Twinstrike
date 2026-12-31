class_name MenuList
extends Node2D
## A vertical menu in the game's own lettering. Works with the arrow keys, any gamepad and the mouse.
## (0, 0) is the middle of the first row. A page can also give every row a place of its own, see place().

signal chosen(id: StringName)
signal adjusted(id: StringName, direction: int)   ## left or right on a row that has a value

## NORMAL: a value repeats while left or right is held. ONE_BY_ONE: it doesn't, because every step is a big one.
## PICK: the value is only shown, and choosing the row works like on a row without one.
enum Kind { NORMAL, ONE_BY_ONE, PICK }

## How a row with a place of its own looks.
## LINE: a line of a list. BUTTON: one big word. CELL: a small box, the value big. TABS: all its values next to each other.
## FRAME: only an edge and two arrows, the page itself draws what is inside.
enum Look { LINE, BUTTON, CELL, TABS, FRAME }

const ONLY_SHOWN := -1     ## the `line` of a row that nobody can go to
const REPEAT_DELAY := 0.38
const REPEAT_EVERY := 0.07
const HOLD_TIME := 0.4
const LONG_LOCK := 0.5     ## a lock from here on means "after a fight", when people may still be pressing buttons...
const LINE_SIZE := 20.0    ## of the letters in a LINE
const QUIET_TIME := 0.5    ## ...so it lasts until nobody has pressed anything for this long...
const PATIENCE := 2.5      ## ...but at most this much longer

@export var row_height: float = 60.0
@export var width: float = 600.0
@export var text_size: float = 26.0

var selected: int = 0
## Keys and gamepad buttons have to hold this row down to choose it. For a menu that is open while people
## try their buttons, because some of those also mean "accept". A mouse click is always enough.
var hold_row: StringName = &""

var _rows: Array[Dictionary] = []   ## { id, label, value } where value is a Callable returning text, or empty
var _locked_for: float = 0.0
var _patience: float = 0.0
var _no_clicks_for: float = 0.0     ## the second half of a double click must not land on the next page
var _pointed_at: int = -1           ## the row under the mouse, or -1
var _held_for: float = 0.0
var _waits_for_release: bool = false   ## left or right is held, but it was meant for other rows
var _accept_for: float = -1.0       ## how long accept has been held on `hold_row`, below 0 when it isn't
var _time: float = 0.0
var _accepted: bool = false         ## someone pressed accept since the last frame
var _holder: String = ""            ## the key or pad that did, until it lets go


## Each entry is [id, label], [id, label, value_callable] or [id, label, value_callable, kind].
## Input is ignored for `lock` seconds, so buttons still being mashed in a fight don't pick something.
func open(rows: Array, lock: float = 0.15, start_at: int = 0) -> void:
	_rows.clear()
	for row: Array in rows:
		_rows.append({ "id": row[0], "label": row[1], "value": row[2] if row.size() > 2 else Callable(), "kind": row[3] if row.size() > 3 else Kind.NORMAL })
	selected = clampi(start_at, 0, _rows.size() - 1)
	hold_row = &""
	_accept_for = -1.0
	_locked_for = lock
	_no_clicks_for = 0.5
	_pointed_at = -1
	_patience = PATIENCE if lock >= LONG_LOCK else 0.0
	queue_redraw()


## Puts a row somewhere else, in a leaning box. Do it for all rows or for none, right after open().
## Up and down go from one `line` to the next (but never to ONLY_SHOWN), left and right to the row before or after if that is a CELL too.
## `extra` can have an "accent" (a colour), a "lean", and for TABS the "names" and a "picked" callable.
func place(id: StringName, area: Rect2, line: int, look: Look, extra: Dictionary = {}) -> void:
	var row := _rows[find(id)]
	row.merge({ "line": line, "look": look, "accent": Palette.TEXT, "lean": UiArt.LEAN }, true)
	row.merge(extra, true)
	row.area = area
	row.shape = UiArt.leaning(area, row.lean)


## Ignores input for a moment, for example after a button press that meant something else.
func lock(seconds: float) -> void:
	_locked_for = maxf(_locked_for, seconds)


## Left or right, if someone is holding it right now, does nothing until they let go.
func wait_for_release() -> void:
	_waits_for_release = true


func is_locked() -> bool:
	return _locked_for > 0.0


func selected_id() -> StringName:
	return _rows[selected].id if selected < _rows.size() else &""


func has(id: StringName) -> bool:
	return _rows.any(func(row: Dictionary) -> bool: return row.id == id)


## Which row this is, or the first one if there is no such row.
func find(id: StringName) -> int:
	return maxi(0, _rows.find_custom(func(row: Dictionary) -> bool: return row.id == id))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_holder = ""


## Asking for the action itself would mix up everybody's buttons: while one person holds A down, the action
## stays pressed and nobody else can press it.
func _read_accept(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton) or event.is_echo() or not event.is_action("ui_accept"):
		return
	var who := "pad %d" % event.device
	if event is InputEventKey:
		who = "key %d" % (event as InputEventKey).physical_keycode
		if (event as InputEventKey).alt_pressed and event.is_pressed():
			return  # Alt+Enter is full screen
	if event.is_pressed():
		_accepted = true
		_holder = who
	elif _holder == who:
		_holder = ""


func _input(event: InputEvent) -> void:
	_read_accept(event)
	if _locked_for <= 0.0 or _patience <= 0.0 or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		var longer := clampf(QUIET_TIME - _locked_for, 0.0, _patience)
		_locked_for += longer
		_patience -= longer


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _rows.is_empty():
		return
	_time += delta
	_locked_for = maxf(0.0, _locked_for - delta)
	_no_clicks_for = maxf(0.0, _no_clicks_for - delta)
	self_modulate.a = 0.4 if is_locked() and _patience > 0.0 else 1.0
	if _locked_for <= 0.0:
		_read_buttons(delta)
	_accepted = false
	queue_redraw()


func _read_buttons(delta: float) -> void:
	var down := int(Input.is_action_just_pressed("ui_down")) - int(Input.is_action_just_pressed("ui_up"))
	if down != 0:
		selected = _row_below(down) if _is_placed() else posmod(selected + down, _rows.size())
		Sfx.play("ui_move")
	var sideways := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if sideways == 0:
		_waits_for_release = false
	elif not _waits_for_release and _is_cell(selected) and _is_cell(selected + sideways):
		selected += sideways
		_waits_for_release = true  # one step for every press
		Sfx.play("ui_move")
	if sideways == 0 or _waits_for_release or not _can_adjust(selected):
		_held_for = 0.0
	else:
		if _held_for == 0.0 or (_held_for > REPEAT_DELAY + REPEAT_EVERY and _rows[selected].kind == Kind.NORMAL and not _rows[selected].value.call() in ["ON", "OFF"]):
			_held_for = minf(_held_for, REPEAT_DELAY)
			_adjust(sideways)
		_held_for += delta
	if selected_id() == hold_row:
		_read_hold(delta)
	elif _accepted:
		_choose()


func _is_placed() -> bool:
	return not _rows.is_empty() and _rows[0].has("area")


func _is_cell(row: int) -> bool:
	return row >= 0 and row < _rows.size() and _rows[row].get("look", -1) == Look.CELL


## The row in the next line that is closest to this one, or the first one there when this row has its line for itself.
func _row_below(down: int) -> int:
	var lines: Array = []
	for row in _rows:
		if row.line != ONLY_SHOWN and not lines.has(row.line):
			lines.append(row.line)
	lines.sort()
	var next: int = lines[posmod(lines.find(_rows[selected].line) + down, lines.size())]
	var here: Array = range(_rows.size()).filter(func(i: int) -> bool: return _rows[i].line == _rows[selected].line)
	var there: Array = range(_rows.size()).filter(func(i: int) -> bool: return _rows[i].line == next)
	if here.size() > 1:
		var x: float = _rows[selected].area.get_center().x
		there.sort_custom(func(a: int, b: int) -> bool: return absf(_rows[a].area.get_center().x - x) < absf(_rows[b].area.get_center().x - x))
	return there[0]


func _read_hold(delta: float) -> void:
	if _accepted:
		_accept_for = 0.0
	elif _holder.is_empty():
		_accept_for = -1.0
	elif _accept_for >= 0.0:
		_accept_for += delta
		if _accept_for >= HOLD_TIME:
			_accept_for = -1.0
			_choose()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _locked_for > 0.0 or not event is InputEventMouse:
		return
	var mouse: Vector2 = (make_input_local(event) as InputEventMouse).position
	var row := _row_at(mouse)
	var is_new := row != _pointed_at  # a mouse that only trembles must not undo what the keyboard chose
	_pointed_at = row
	if row < 0:
		return
	if event is InputEventMouseMotion and is_new and row != selected:
		selected = row
		Sfx.play("ui_move")
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _no_clicks_for <= 0.0:
		selected = row
		if _can_adjust(row):
			_adjust(_steps_at(row, mouse))
		else:
			_choose()


func _row_at(mouse: Vector2) -> int:
	if _is_placed():
		return _rows.find_custom(func(row: Dictionary) -> bool: return row.line != ONLY_SHOWN and Geometry2D.is_point_in_polygon(mouse, row.shape))
	var row := floori(mouse.y / row_height + 0.5)
	return row if absf(mouse.x) <= width * 0.5 and row >= 0 and row < _rows.size() else -1


## Which way a click on a row with a value goes: to the left or right arrow, whichever is closer, or straight to a tab.
func _steps_at(row: int, mouse: Vector2) -> int:
	var middle := width * 0.5 - 56.0 - VectorFont.width(_rows[row].value.call(), text_size * 0.82) * 0.5
	if _is_placed():
		var area: Rect2 = _rows[row].area
		match _rows[row].look:
			Look.TABS:
				var names: Array = _rows[row].names
				return clampi(floori((mouse.x - area.position.x) / area.size.x * names.size()), 0, names.size() - 1) - int(_rows[row].picked.call())
			Look.FRAME: middle = area.get_center().x
			_: middle = area.end.x - 50.0 - VectorFont.width(_rows[row].value.call(), LINE_SIZE) * 0.5
	return 1 if mouse.x > middle else -1


func _can_adjust(row: int) -> bool:
	return _rows[row].value.is_valid() and _rows[row].kind != Kind.PICK


func _choose() -> void:
	var row := _rows[selected]
	if _can_adjust(selected):
		_adjust(1)
		return
	Sfx.play("ui_ok")
	chosen.emit(row.id)


func _adjust(direction: int) -> void:
	if direction == 0:
		return  # a click on the tab that is open
	Sfx.play("ui_move", 1.0 + 0.08 * direction)
	adjusted.emit(_rows[selected].id, direction)


func _draw() -> void:
	if _is_placed():
		for i in _rows.size():
			_draw_placed(_rows[i], i == selected)
		return
	for i in _rows.size():
		var row := _rows[i]
		var y := i * row_height
		var is_on := i == selected
		var half := width * 0.5
		var tall := row_height * 0.42
		var plate := PackedVector2Array([Vector2(-half, -tall), Vector2(half - 14.0, -tall), Vector2(half, 0), Vector2(half - 14.0, tall), Vector2(-half, tall), Vector2(-half + 14.0, 0)])
		for corner in plate.size():
			plate[corner].y += y
		draw_colored_polygon(plate, Color(Palette.INK.lerp(Palette.WARDEN, 0.20), 0.94) if is_on else Color(Palette.PANEL, 0.90))
		if is_on:
			if row.id == hold_row and _accept_for > 0.0:
				draw_rect(Rect2(-half + 14.0, y - tall + 3.0, (width - 28.0) * _accept_for / HOLD_TIME, tall * 2.0 - 6.0), Palette.fade(Palette.WARDEN, 0.55))
			NoteArt.outline(self, plate, Palette.hot(Palette.TEXT, 1.05 + 0.2 * sin(_time * 6.0)), 3.0)
		var color := Palette.TEXT if is_on else Palette.DIM
		if not row.value.is_valid():
			VectorFont.draw(self, row.label, Vector2(0, y), text_size, color)
			continue
		VectorFont.draw(self, row.label, Vector2(-half + 34.0, y), text_size * 0.82, color, HORIZONTAL_ALIGNMENT_LEFT)
		var value: String = row.value.call()
		VectorFont.draw(self, value, Vector2(half - 56.0, y), text_size * 0.82, color, HORIZONTAL_ALIGNMENT_RIGHT)
		if is_on and _can_adjust(i):
			VectorFont.draw(self, ">", Vector2(half - 34.0, y), text_size * 0.8, color)
			VectorFont.draw(self, "<", Vector2(half - 78.0 - VectorFont.width(value, text_size * 0.82), y), text_size * 0.8, color)


func _draw_placed(row: Dictionary, is_on: bool) -> void:
	var area: Rect2 = row.area
	var at := area.get_center()
	var over: float = area.size.y * row.lean
	var value: String = row.value.call() if row.value.is_valid() else ""
	match row.look:
		Look.FRAME:
			if is_on:
				NoteArt.outline(self, row.shape, _edge(), 3.0)
			for side in 2:
				var x: float = area.end.x - 40.0 if side == 1 else area.position.x + over + 40.0
				VectorFont.draw(self, "<>"[side], Vector2(x, area.position.y + 32.0), 30.0, Palette.hot(row.accent, 1.3), HORIZONTAL_ALIGNMENT_CENTER, 0.18)
		Look.TABS:
			var wide: float = area.size.x / row.names.size()
			for i: int in row.names.size():
				var is_picked: bool = i == row.picked.call()
				var tab := Rect2(area.position.x + i * wide, area.position.y, wide - 10.0, area.size.y)
				_draw_box(UiArt.leaning(tab), is_picked, is_on and is_picked, Palette.LINE)
				UiArt.slanted(self, row.names[i], tab.get_center(), minf(30.0, area.size.y * 0.42), Palette.hot(Palette.TEXT, 1.15) if is_picked and is_on else Palette.TEXT if is_picked else Palette.DIM.lightened(0.2))
		Look.BUTTON:
			_draw_box(row.shape, true, is_on, Palette.LINE)
			if row.id == hold_row and _accept_for > 0.0:
				var done := area
				done.size.x = lerpf(over, area.size.x, _accept_for / HOLD_TIME)
				draw_colored_polygon(UiArt.leaning(done, row.lean), Palette.fade(Palette.WARDEN, 0.55))
			var size := VectorFont.fitting(row.label, minf(area.size.y * 0.36, 38.0), area.size.x - 80.0)
			UiArt.slanted(self, row.label, at, size, Palette.hot(Palette.TEXT, 1.15) if is_on else Palette.DIM.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, 0.16)
		Look.CELL:
			if row.line == ONLY_SHOWN:
				draw_colored_polygon(row.shape, Color(Palette.PANEL, 0.90))  # without an edge it doesn't look like a button
			else:
				_draw_box(row.shape, is_on, is_on, row.accent if row.accent != Palette.TEXT else Palette.LINE)
			var color: Color = Palette.TEXT if is_on else row.accent
			var label_size := minf(area.size.y * 0.25, 23.0)
			var left := area.position.x + over * 0.5 + 24.0
			var right := area.end.x - over * 0.5 - 24.0
			VectorFont.draw(self, row.label, Vector2(left, at.y), label_size, color, HORIZONTAL_ALIGNMENT_LEFT, 0.14)
			var room := right - left - VectorFont.width(row.label, label_size) - 26.0
			VectorFont.draw(self, value, Vector2(right, at.y), VectorFont.fitting(value, area.size.y * 0.42, room), Palette.hot(color, 1.2), HORIZONTAL_ALIGNMENT_RIGHT, 0.16)
		Look.LINE:
			if is_on:
				_draw_box(row.shape, true, true, Palette.TEXT)
			else:
				draw_line(row.shape[0], row.shape[1], Color(Palette.LINE, 0.8), 2.0)
			var left := area.position.x + 24.0
			var label_width := VectorFont.width(row.label, LINE_SIZE)
			VectorFont.draw(self, row.label, Vector2(left, at.y), LINE_SIZE, Palette.TEXT if is_on else Palette.DIM.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, 0.13)
			var size := VectorFont.fitting(value, LINE_SIZE, area.size.x - label_width - 124.0)
			VectorFont.draw(self, value, Vector2(area.end.x - 50.0, at.y), size, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 0.13)
			if is_on:
				VectorFont.draw(self, ">", Vector2(area.end.x - 30.0, at.y), LINE_SIZE, Palette.TEXT)
				VectorFont.draw(self, "<", Vector2(area.end.x - 70.0 - VectorFont.width(value, size), at.y), LINE_SIZE, Palette.TEXT)


func _draw_box(shape: PackedVector2Array, is_lit: bool, is_on: bool, edge: Color) -> void:
	draw_colored_polygon(shape, Color(Palette.INK.lerp(Palette.WARDEN, 0.20), 0.94) if is_lit else Color(Palette.PANEL, 0.90))
	NoteArt.outline(self, shape, _edge() if is_on else Color(edge, 0.8), 3.0)


func _edge() -> Color:
	return Palette.hot(Palette.TEXT, 1.05 + 0.2 * sin(_time * 6.0))
