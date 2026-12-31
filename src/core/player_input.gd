class_name PlayerInput
extends Node
## Turns key and gamepad events into "player pressed Striker lane 2". One node per player.
## It does not know about notes, roles in play, or timing.

signal button_pressed(player: int, role: int, lane: int)    ## Role.EITHER if both roles use this button
signal button_released(player: int, role: int, lane: int)
signal link_pressed(player: int)

const TRIGGER_ON := 0.35    ## triggers are analogue: pressed above this...
const TRIGGER_OFF := 0.22   ## ...and released below this, so they don't flutter

@export var player: int = 0

var scheme: ControlScheme
var held: Array[Array] = [[false, false, false, false], [false, false, false, false]]   ## [role][lane]
var _pulled: Dictionary = {}   ## the triggers that are down now
var _down: Dictionary = {}     ## the buttons that are down now: { input: [role, lane] }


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
	for input: int in _down.keys():
		_let_go(input)
	for role in 2:
		held[role].fill(false)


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
	if not down:
		_let_go(input)
		return
	if _down.has(input):
		return
	var inputs := scheme.inputs()
	for role in 2:
		var lane: int = inputs[role].find(input)
		if lane >= 0:
			_down[input] = [Role.EITHER if scheme.keeps_hands() else role, lane]
			show_held(_down[input][0], lane, true)
			button_pressed.emit(player, _down[input][0], lane)
			return
	if input in inputs[ControlScheme.LINK]:
		link_pressed.emit(player)


## It lets go of what it pressed, even if the button means something else by now.
func _let_go(input: int) -> void:
	if not _down.has(input):
		return
	var was: Array = _down[input]
	_down.erase(input)
	show_held(was[0], was[1], false)
	button_released.emit(player, was[0], was[1])


## A button for both roles is held for both, so it stays lit through a swap.
func show_held(role: int, lane: int, down: bool) -> void:
	for role_here in 2:
		if role == role_here or role == Role.EITHER:
			held[role_here][lane] = down


func is_held(role: int, lane: int) -> bool:
	return held[Role.STRIKER if role == Role.EITHER else role][lane]
