extends TestSuite
## Keyboard and gamepad events turning into lanes.

var _log: Array[String] = []


func _make(scheme: ControlScheme) -> PlayerInput:
	_log.clear()
	var input := PlayerInput.new()
	input.scheme = scheme
	add_child(input)
	input.button_pressed.connect(func(_p: int, role: int, lane: int) -> void: _log.append("%s%d" % ["S" if role == 0 else "W", lane + 1]))
	input.button_released.connect(func(_p: int, role: int, lane: int) -> void: _log.append("-%s%d" % ["S" if role == 0 else "W", lane + 1]))
	input.link_pressed.connect(func(_p: int) -> void: _log.append("LINK"))
	return input


func _key(code: Key, down: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	return event


func test_left_keyboard() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT))
	for code: Key in [KEY_A, KEY_S, KEY_D, KEY_F, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_SPACE, KEY_J, KEY_P]:
		input._input(_key(code))
	check_equal(_log, ["S1", "S2", "S3", "S4", "W1", "W2", "W3", "W4", "LINK"] as Array[String], "and it ignores the other player's keys")


func test_right_keyboard() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT))
	for code: Key in [KEY_J, KEY_K, KEY_L, KEY_SEMICOLON, KEY_U, KEY_I, KEY_O, KEY_P, KEY_ENTER, KEY_A]:
		input._input(_key(code))
	check_equal(_log, ["S1", "S2", "S3", "S4", "W1", "W2", "W3", "W4", "LINK"] as Array[String], "right side keys")


func test_key_repeat_is_ignored() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT))
	input._input(_key(KEY_A))
	input._input(_key(KEY_A, true, true))
	input._input(_key(KEY_A, true))
	input._input(_key(KEY_A, false))
	check_equal(_log, ["S1", "-S1"] as Array[String], "one press, one release")


func test_gamepad_buttons_and_triggers() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.GAMEPAD, 1))
	for button: JoyButton in [JOY_BUTTON_X, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_UP]:
		var event := InputEventJoypadButton.new()
		event.device = 1
		event.button_index = button
		event.pressed = true
		input._input(event)
		event.device = 0
		input._input(event)
	check_equal(_log, ["S1", "S2", "S3", "S4", "W2", "W3", "LINK"] as Array[String], "only from this player's pad")
	_log.clear()
	for value: float in [0.1, 0.3, 0.5, 0.9, 0.3, 0.1]:
		var motion := InputEventJoypadMotion.new()
		motion.device = 1
		motion.axis = JOY_AXIS_TRIGGER_RIGHT
		motion.axis_value = value
		input._input(motion)
	check_equal(_log, ["W4", "-W4"] as Array[String], "a trigger pull is one press")


func test_losing_focus_lets_go() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT))
	input._input(_key(KEY_A))
	input.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check_equal(_log, ["S1", "-S1"] as Array[String], "released")


func test_two_hands_on_one_keyboard() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH))
	for code: Key in [KEY_D, KEY_F, KEY_J, KEY_K, KEY_E, KEY_R, KEY_U, KEY_I, KEY_SPACE, KEY_A, KEY_L]:
		input._input(_key(code))
	check_equal(_log, ["S1", "S2", "S3", "S4", "W1", "W2", "W3", "W4", "LINK"] as Array[String], "two fingers per hand")


func test_every_scheme_has_distinct_buttons() -> void:
	for type: ControlScheme.Type in ControlScheme.KEYS:
		var all: Array = ControlScheme.KEYS[type][0] + ControlScheme.KEYS[type][1] + ControlScheme.LINK_KEYS[type]
		for other: ControlScheme.Type in ControlScheme.KEYS:
			if other != type and not ControlScheme.create(type).conflicts_with(ControlScheme.create(other)):
				all += ControlScheme.KEYS[other][0] + ControlScheme.KEYS[other][1] + ControlScheme.LINK_KEYS[other]
		var unique := {}
		for code: Key in all:
			unique[code] = true
		check_equal(unique.size(), all.size(), "no key is used twice on a shared keyboard")


func test_key_labels_fall_back_to_latin_letters() -> void:
	var arabic_teh := 1578 as Key
	check_equal(ControlScheme.latin_label([arabic_teh, KEY_J, KEY_J]), "J", "an Arabic layout shows the Latin letter")
	check_equal(ControlScheme.latin_label([KEY_Q, KEY_Q, KEY_A]), "Q", "a French layout shows its own letter")
	check_equal(ControlScheme.latin_label([214 as Key, KEY_SEMICOLON, KEY_SEMICOLON]), "Ö", "a German one too")
	check_equal(ControlScheme.latin_label([1603 as Key, KEY_SEMICOLON, KEY_SEMICOLON]), ";", "symbols work too")
	for type: ControlScheme.Type in ControlScheme.KEYS:
		for role in 2:
			for lane in 4:
				var label := ControlScheme.create(type).button_label(role, lane)
				check(VectorFont.SHAPES.has(label), "the lettering can draw '%s'" % label)
