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
	for role in 2:
		for lane in 4:
			_set_held(role, lane, false)


func _read_key(event: InputEventKey) -> void:
	for role in 2:
		var lane: int = ControlScheme.KEYS[scheme.type][role].find(event.physical_keycode)
		if lane >= 0:
			_set_held(role, lane, event.pressed)
			return
	if event.pressed and not event.alt_pressed and event.physical_keycode in ControlScheme.LINK_KEYS[scheme.type]:
		link_pressed.emit(player)


func _read_pad_button(event: InputEventJoypadButton) -> void:
	var lane := ControlScheme.PAD_STRIKER.find(event.button_index)
	if lane >= 0:
		_set_held(Role.STRIKER, lane, event.pressed)
	elif ControlScheme.PAD_WARDEN.has(event.button_index):
		_set_held(Role.WARDEN, ControlScheme.PAD_WARDEN[event.button_index], event.pressed)
	elif event.pressed and event.button_index in ControlScheme.PAD_LINK:
		link_pressed.emit(player)


func _read_trigger(event: InputEventJoypadMotion) -> void:
	if not ControlScheme.PAD_WARDEN_AXES.has(event.axis):
		return
	var lane: int = ControlScheme.PAD_WARDEN_AXES[event.axis]
	if event.axis_value >= TRIGGER_ON:
		_set_held(Role.WARDEN, lane, true)
	elif event.axis_value <= TRIGGER_OFF:
		_set_held(Role.WARDEN, lane, false)


func _set_held(role: int, lane: int, down: bool) -> void:
	if held[role][lane] == down:
		return
	held[role][lane] = down
	if down:
		button_pressed.emit(player, role, lane)
	else:
		button_released.emit(player, role, lane)
