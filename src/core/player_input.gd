class_name PlayerInput
extends Node
## Turns key and gamepad events into "player pressed Striker lane 2". One node per player.
## It does not know about notes, roles in play, or timing.

signal button_pressed(player: int, role: int, lane: int)
signal button_released(player: int, role: int, lane: int)
signal link_pressed(player: int)

const TRIGGER_ON := 0.35    ## triggers are analogue: pressed above this...
const TRIGGER_OFF := 0.22   ## ...and released below this, so they don't flutter

@export var player: int = 0

var scheme: ControlScheme
var held: Array[Array] = [[false, false, false, false], [false, false, false, false]]   ## [role][lane]
var _pulled: Dictionary = {}   ## the triggers that are down now


func _input(event: InputEvent) -> void:
	if scheme == null or not scheme.is_here():
		return
	if scheme.type == ControlScheme.Type.GAMEPAD:
		if event.device != scheme.device:
			return
		if event is InputEventJoypadButton:
			_read_pad_button(event as InputEventJoypadButton)
		elif event is InputEventJoypadMotion:
			_read_trigger(event as InputEventJoypadMotion)
	elif event is InputEventKey and not event.is_echo():
		_read_key(event as InputEventKey)


func _notification(what: int) -> void:
	# If the window loses focus we never hear about the release, so let go of everything.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func release_all() -> void:
	_pulled.clear()
	for role in 2:
		for lane in 4:
			_set_held(role, lane, false)


func _read_key(event: InputEventKey) -> void:
	if event.pressed and event.alt_pressed and event.physical_keycode in scheme.inputs()[ControlScheme.LINK]:
		return  # Alt+Enter is full screen
	_read(event.physical_keycode, event.pressed)


func _read_pad_button(event: InputEventJoypadButton) -> void:
	_read(event.button_index, event.pressed)


func _read_trigger(event: InputEventJoypadMotion) -> void:
	if event.axis not in ControlScheme.TRIGGER_AXES:
		return
	var was_down: bool = _pulled.get(event.axis, false)
	var is_down := event.axis_value >= TRIGGER_ON or (was_down and event.axis_value > TRIGGER_OFF)
	_pulled[event.axis] = is_down
	if is_down != was_down:
		_read(ControlScheme.TRIGGER + event.axis, is_down)


func _read(input: int, down: bool) -> void:
	var inputs := scheme.inputs()
	for role in 2:
		var lane: int = inputs[role].find(input)
		if lane >= 0:
			_set_held(role, lane, down)
			return
	if down and input in inputs[ControlScheme.LINK]:
		link_pressed.emit(player)


func _set_held(role: int, lane: int, down: bool) -> void:
	if held[role][lane] == down:
		return
	held[role][lane] = down
	if down:
		button_pressed.emit(player, role, lane)
	else:
		button_released.emit(player, role, lane)
