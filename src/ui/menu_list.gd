class_name MenuList
extends Node2D
## A vertical menu in the game's own lettering. Works with the arrow keys, any gamepad and the mouse.
## (0, 0) is the middle of the first row.

signal chosen(id: StringName)
signal adjusted(id: StringName, direction: int)   ## left or right on a row that has a value

## NORMAL: a value repeats while left or right is held. ONE_BY_ONE: it doesn't, because every step is a big one.
## PICK: the value is only shown, and choosing the row works like on a row without one.
enum Kind { NORMAL, ONE_BY_ONE, PICK }

const REPEAT_DELAY := 0.38
const REPEAT_EVERY := 0.07
const HOLD_TIME := 0.4
const LONG_LOCK := 0.5     ## a lock from here on means "after a fight", when people may still be pressing buttons...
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
		selected = posmod(selected + down, _rows.size())
		Sfx.play("ui_move")
	var sideways := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if sideways == 0:
		_waits_for_release = false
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
	var row := floori(mouse.y / row_height + 0.5)
	var is_new := row != _pointed_at  # a mouse that only trembles must not undo what the keyboard chose
	_pointed_at = row
	if absf(mouse.x) > width * 0.5 or row < 0 or row >= _rows.size():
		_pointed_at = -1
		return
	if event is InputEventMouseMotion and is_new and row != selected:
		selected = row
		Sfx.play("ui_move")
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and _no_clicks_for <= 0.0:
		selected = row
		if _can_adjust(row):
			var between_arrows := width * 0.5 - 56.0 - VectorFont.width(_rows[row].value.call(), text_size * 0.82) * 0.5
			_adjust(1 if mouse.x > between_arrows else -1)
		else:
			_choose()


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
	Sfx.play("ui_move", 1.0 + 0.08 * direction)
	adjusted.emit(_rows[selected].id, direction)


func _draw() -> void:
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
