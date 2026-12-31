extends TestSuite
## Keyboard and gamepad events turning into lanes.

var _log: Array[String] = []


func _make(scheme: ControlScheme) -> PlayerInput:
	_log.clear()
	var input := PlayerInput.new()
	input.scheme = scheme
	add_child(input)
	input.button_pressed.connect(func(_p: int, role: int, lane: int) -> void: _log.append("%s%d" % ["SWE"[role], lane + 1]))
	input.button_released.connect(func(_p: int, role: int, lane: int) -> void: _log.append("-%s%d" % ["SWE"[role], lane + 1]))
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
	for code: Key in [KEY_A, KEY_S, KEY_D, KEY_F, KEY_SPACE, KEY_J, KEY_P]:
		input._input(_key(code))
	check_equal(_log, ["E1", "E2", "E3", "E4", "LINK"] as Array[String], "and it ignores the other player's keys")


func test_right_keyboard() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT))
	for code: Key in [KEY_J, KEY_K, KEY_L, KEY_SEMICOLON, KEY_ENTER, KEY_A]:
		input._input(_key(code))
	check_equal(_log, ["E1", "E2", "E3", "E4", "LINK"] as Array[String], "right side keys")


func test_key_repeat_is_ignored() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT))
	input._input(_key(KEY_A))
	input._input(_key(KEY_A, true, true))
	input._input(_key(KEY_A, true))
	input._input(_key(KEY_A, false))
	check_equal(_log, ["E1", "-E1"] as Array[String], "one press, one release")


func test_classic_gamepad_buttons_and_triggers() -> void:
	ControlScheme.pick(ControlScheme.Type.GAMEPAD, ControlScheme.Preset.CLASSIC)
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
	_forget()


func test_modern_gamepad() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.GAMEPAD, 0))
	for button: JoyButton in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_B]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = true
		input._input(event)
	check_equal(_log, ["E1", "E2", "E3", "E4"] as Array[String], "from left to right, and nothing else")
	for axis: JoyAxis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = 1.0
		input._input(motion)
	check_equal(_log.slice(4), ["LINK", "LINK"] as Array[String], "both triggers are Link")
	check_equal(input.scheme.link_label(), "LT / RT", "and the screen says so")


func test_classic_keyboards() -> void:
	for step: Array in [
		[ControlScheme.Type.KEYBOARD_BOTH, [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_SPACE]],
		[ControlScheme.Type.KEYBOARD_LEFT, [KEY_A, KEY_S, KEY_W, KEY_D, KEY_SPACE]],
		[ControlScheme.Type.KEYBOARD_RIGHT, [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_ENTER]],
	]:
		ControlScheme.pick(step[0], ControlScheme.Preset.CLASSIC)
		var input := _make(ControlScheme.create(step[0]))
		for code: Key in step[1]:
			input._input(_key(code))
		check_equal(_log, ["E1", "E2", "E3", "E4", "LINK"] as Array[String], "left, down, up, right")
		input.free()
	_forget()


## The same button is held for both roles, so a swap doesn't let go of it.
func test_a_shared_button_is_held_for_both_roles() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH))
	input._input(_key(KEY_F))
	check(input.held[0][1] and input.held[1][1] and input.is_held(Role.EITHER, 1), "both")
	ControlScheme.pick(ControlScheme.Type.KEYBOARD_BOTH, ControlScheme.Preset.CLASSIC)
	input._input(_key(KEY_F, false))
	check(not input.held[0][1] and not input.held[1][1], "and it lets go, even if the key means nothing by now")
	check_equal(_log, ["E2", "-E2"] as Array[String], "once each")
	_forget()


func test_losing_focus_lets_go() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT))
	input._input(_key(KEY_A))
	input.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check_equal(_log, ["E1", "-E1"] as Array[String], "released")


func test_two_hands_on_one_keyboard() -> void:
	var input := _make(ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH))
	for code: Key in [KEY_D, KEY_F, KEY_J, KEY_K, KEY_SPACE, KEY_A, KEY_L]:
		input._input(_key(code))
	check_equal(_log, ["E1", "E2", "E3", "E4", "LINK"] as Array[String], "two fingers per hand")


## Two people on one keyboard never need the same key.
func test_every_layout_has_distinct_buttons() -> void:
	for preset: ControlScheme.Preset in [ControlScheme.Preset.MODERN, ControlScheme.Preset.CLASSIC]:
		for type: ControlScheme.Type in [ControlScheme.Type.KEYBOARD_LEFT, ControlScheme.Type.KEYBOARD_BOTH, ControlScheme.Type.GAMEPAD]:
			ControlScheme.pick(type, preset)
			_check_all_different(ControlScheme._together(type))
	_forget()


func _picked_keyboards() -> Array:
	return ControlScheme.KEYBOARDS.map(func(type: ControlScheme.Type) -> int: return ControlScheme.picked(type))


func test_the_keyboard_has_one_layout() -> void:
	var left := ControlScheme.Type.KEYBOARD_LEFT
	var right := ControlScheme.Type.KEYBOARD_RIGHT
	var both := ControlScheme.Type.KEYBOARD_BOTH
	ControlScheme.pick(right, ControlScheme.Preset.CLASSIC)
	check_equal(_picked_keyboards(), [1, 1, 1], "for one player and for two")
	check_equal(ControlScheme.picked(ControlScheme.Type.GAMEPAD), ControlScheme.Preset.MODERN, "gamepads have their own")
	ControlScheme.bind(both, Role.STRIKER, 0, KEY_F5)
	check_equal(_picked_keyboards(), [2, 2, 2], "one changed key makes it CUSTOM")
	check_equal([ControlScheme.inputs_of(left), ControlScheme.inputs_of(right)], [ControlScheme.PRESETS[left][1], ControlScheme.PRESETS[right][1]], "with the same keys as before everywhere else")
	_forget()
	# What older files can say:
	var mine := [[KEY_Z, KEY_S, KEY_D, KEY_F], [KEY_Q, KEY_W, KEY_E, KEY_R], [KEY_SPACE]]
	ControlScheme.load_bound({ "keyboard_left": mine })
	check_equal(_picked_keyboards(), [2, 2, 2], "someone who changed one part has CUSTOM")
	check_equal([ControlScheme.inputs_of(left), ControlScheme.inputs_of(both)], [mine, ControlScheme.PRESETS[both][0]], "with their keys, and MODERN where they changed nothing")
	ControlScheme.load_bound({ "picked": { "keyboard_left": "modern", "keyboard_right": "classic" } })
	check_equal(_picked_keyboards(), [2, 2, 2], "so has someone with different layouts")
	check_equal([ControlScheme.inputs_of(left), ControlScheme.inputs_of(right)], [ControlScheme.PRESETS[left][0], ControlScheme.PRESETS[right][1]], "and every key stays")
	_check_all_different([left, right])
	_forget()


func _forget() -> void:
	ControlScheme.load_bound({})


func _all_inputs(types: Array) -> Array:
	var all := []
	for type: ControlScheme.Type in types:
		var layout := ControlScheme.inputs_of(type)
		all += layout[0] + layout[2]
		if not ControlScheme.is_shared(type):
			all += layout[1]
	return all


func _check_all_different(types: Array) -> void:
	var all := _all_inputs(types)
	check(all.all(func(input: int) -> bool: return all.count(input) == 1), "nothing is used twice: %s" % [all])
	for type: ControlScheme.Type in types:
		var layout := ControlScheme.inputs_of(type)
		check(layout[0].size() == 4 and layout[1].size() == 4 and layout[2].size() >= 1, "and nothing is missing")


## Whatever people do, no button does two things and every place has one.
func test_buttons_trade_places() -> void:
	var left := ControlScheme.Type.KEYBOARD_LEFT
	var right := ControlScheme.Type.KEYBOARD_RIGHT
	var pad := ControlScheme.Type.GAMEPAD
	ControlScheme.bind(left, Role.STRIKER, 0, KEY_J)
	check_equal(ControlScheme.inputs_of(left)[0], [KEY_J, KEY_S, KEY_D, KEY_F], "a new key")
	check(ControlScheme.is_shared(left) and ControlScheme.is_shared(right), "for both roles")
	check_equal(ControlScheme.inputs_of(right)[1][0], KEY_A, "a key from the other half of the keyboard is traded too")
	ControlScheme.bind(left, ControlScheme.LINK, 0, KEY_S)
	check_equal(ControlScheme.inputs_of(left)[1][1], KEY_SPACE, "Link trades as well")
	ControlScheme.bind(left, Role.WARDEN, 3, KEY_ENTER)
	check_equal(ControlScheme.inputs_of(right)[2], [KEY_F], "and never ends up without a key")
	ControlScheme.bind(left, Role.WARDEN, 3, KEY_ESCAPE)
	check_equal(ControlScheme.inputs_of(left)[1][3], KEY_ENTER, "Esc stays what it is")
	ControlScheme.bind(pad, Role.WARDEN, 0, ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_LEFT)
	check_equal(ControlScheme.inputs_of(pad)[2], [ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_RIGHT], "Link still has the other trigger")
	ControlScheme.pick(pad, ControlScheme.Preset.CLASSIC)
	ControlScheme.bind(pad, Role.WARDEN, 0, JOY_BUTTON_DPAD_UP)
	check_equal(ControlScheme.inputs_of(pad)[2].size(), 3, "the D-pad has three more for Link")
	check_equal(ControlScheme.inputs_of(pad)[0], ControlScheme.PRESETS[pad][ControlScheme.Preset.CLASSIC][0], "two sets of four: the other one doesn't change")
	for step in 900:
		var type: ControlScheme.Type = ControlScheme.NAMES.keys()[step % 4]
		var codes := range(0, 15) + [ControlScheme.TRIGGER + 4, ControlScheme.TRIGGER + 5] if type == pad else range(KEY_A, KEY_Z) + [KEY_SPACE, KEY_ENTER, KEY_SHIFT, KEY_KP_4, KEY_LEFT]
		ControlScheme.bind(type, step % 3, (step * 7) % 4, codes[(step * 31) % codes.size()])
		if step % 11 == 0:
			ControlScheme.share(type, step % 2 == 0)
		if step % 37 == 0:
			ControlScheme.pick(type, step % 3 as ControlScheme.Preset)
		_check_all_different([left, right])
		_check_all_different([ControlScheme.Type.KEYBOARD_BOTH])
		_check_all_different([pad])
	_forget()


func test_changing_a_button_makes_it_custom() -> void:
	for type: ControlScheme.Type in ControlScheme.PRESETS:
		var is_pad := type == ControlScheme.Type.GAMEPAD
		var button: int = JOY_BUTTON_LEFT_STICK if is_pad else KEY_F5
		for preset: ControlScheme.Preset in [ControlScheme.Preset.MODERN, ControlScheme.Preset.CLASSIC]:
			var before: Array = ControlScheme.PRESETS[type][preset].duplicate(true)
			ControlScheme.pick(type, preset)
			ControlScheme.bind(type, Role.STRIKER, 1, button)
			check_equal(ControlScheme.picked(type), ControlScheme.Preset.CUSTOM, "it is their own now")
			var after := before.duplicate(true)
			after[0][1] = button
			if before[0] == before[1]:
				after[1][1] = button
			check_equal(ControlScheme.inputs_of(type), after, "it started from what was picked")
			ControlScheme.pick(type, preset)
			check_equal(ControlScheme.inputs_of(type), before, "and that one is still the same")
			ControlScheme.pick(type, ControlScheme.Preset.CUSTOM)
			check_equal(ControlScheme.inputs_of(type), after, "their own one is kept")
	_forget()


func test_same_or_other_buttons_after_a_swap() -> void:
	var both := ControlScheme.Type.KEYBOARD_BOTH
	ControlScheme.share(both, false)
	check_equal(ControlScheme.inputs_of(both), [[KEY_D, KEY_F, KEY_J, KEY_K], [KEY_E, KEY_R, KEY_U, KEY_I], [KEY_SPACE]], "the way it was before there were layouts")
	ControlScheme.share(both, true)
	check(ControlScheme.is_shared(both), "and back")
	for type: ControlScheme.Type in ControlScheme.PRESETS:
		for preset: ControlScheme.Preset in [ControlScheme.Preset.MODERN, ControlScheme.Preset.CLASSIC]:
			ControlScheme.pick(type, preset)
			ControlScheme.share(type, not ControlScheme.is_shared(type))
			_check_all_different(ControlScheme._together(type))
	_forget()


func test_layouts_survive_the_settings_file() -> void:
	var pad := ControlScheme.Type.GAMEPAD
	var both := ControlScheme.Type.KEYBOARD_BOTH
	check(ControlScheme.bound_to_save().is_empty(), "nothing is saved until somebody changes something")
	ControlScheme.pick(both, ControlScheme.Preset.CLASSIC)
	ControlScheme.bind(pad, Role.STRIKER, 0, JOY_BUTTON_LEFT_STICK)
	ControlScheme.pick(pad, ControlScheme.Preset.MODERN)
	var saved := ControlScheme.bound_to_save()
	_forget()
	ControlScheme.load_bound(saved)
	check_equal([ControlScheme.picked(both), ControlScheme.picked(pad)], [ControlScheme.Preset.CLASSIC, ControlScheme.Preset.MODERN], "what was picked")
	ControlScheme.pick(pad, ControlScheme.Preset.CUSTOM)
	check_equal(ControlScheme.inputs_of(pad)[1][0], JOY_BUTTON_LEFT_STICK, "and their own one, although it wasn't in use")
	_forget()


## A file from before there were layouts only has the buttons that people had changed.
func test_old_changed_buttons_are_kept() -> void:
	var old := [[JOY_BUTTON_LEFT_STICK, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_B],
			[ControlScheme.TRIGGER + 4, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, ControlScheme.TRIGGER + 5], [JOY_BUTTON_DPAD_UP]]
	ControlScheme.load_bound({ "gamepad": old })
	check_equal(ControlScheme.picked(ControlScheme.Type.GAMEPAD), ControlScheme.Preset.CUSTOM, "as CUSTOM")
	check_equal(ControlScheme.inputs_of(ControlScheme.Type.GAMEPAD), old, "exactly as they were")
	check_equal(ControlScheme.picked(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.Preset.MODERN, "what nobody changed is MODERN")
	_forget()


func test_damaged_layouts_are_forgotten() -> void:
	var twice := [[0, 0, 2, 3], [9, 10, 7, 8], [11]]
	var overlap := [[0, 1, 2, 3], [3, 10, 7, 8], [11]]
	for rubbish: Dictionary in [
		{ "gamepad": twice }, { "gamepad": overlap }, { "gamepad": [[0, 1, 2, 3], [0, 1, 2, 3], [3]] }, { "gamepad": "x", "picked": 7 },
		{ "picked": { "gamepad": "custom" } }, { "picked": { "gamepad": 3, "keyboard_left": "fancy" } }, { "gamepad": [[0, 1, 2, "3"], [], []], "picked": [] },
		{ "keyboard_left": [[KEY_J, KEY_S, KEY_D, KEY_F], [KEY_J, KEY_S, KEY_D, KEY_F], [KEY_SPACE]] },
	]:
		ControlScheme.load_bound(rubbish)
		for type: ControlScheme.Type in ControlScheme.PRESETS:
			check_equal(ControlScheme.inputs_of(type), ControlScheme.PRESETS[type][ControlScheme.Preset.MODERN], "%s gives MODERN" % rubbish)
	_forget()


## Every button of every layout is on the picture, and can be told apart from its neighbours.
func test_the_picture_has_every_button() -> void:
	for family: String in ControlScheme.PAD_LABELS:
		var places := DeviceArt.pad_places(family)
		for input: int in range(0, 15) + [ControlScheme.TRIGGER + 4, ControlScheme.TRIGGER + 5]:
			check(places.has(input) or input in ControlScheme.RESERVED_BUTTONS, "%s: button %d" % [family, input])
		for a: int in places:
			for b: int in places:
				check(a == b or places[a][0].distance_to(places[b][0]) >= 44.0, "%s: %d and %d" % [family, a, b])
	var hands := ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH)
	ControlScheme.bind(hands.type, Role.STRIKER, 0, KEY_F5)
	for input: int in hands.inputs()[0] + hands.inputs()[2]:
		check(DeviceArt.key_places(hands).any(func(key: Array) -> bool: return key[0] == input), "key %d, even one that is nowhere else" % input)
	check_equal(DeviceArt.color_of(hands, KEY_F), Palette.TEXT, "white, because both roles use it")
	check_equal(DeviceArt.color_of(hands, KEY_D), Color.TRANSPARENT, "a key that isn't used any more doesn't glow")
	ControlScheme.pick(hands.type, ControlScheme.Preset.CLASSIC)
	ControlScheme.share(hands.type, false)
	check_equal([DeviceArt.color_of(hands, hands.inputs()[0][0]), DeviceArt.color_of(hands, hands.inputs()[1][0])], [Palette.STRIKER, Palette.WARDEN], "otherwise it has the colour of its role")
	_forget()


func test_the_picture_lights_up() -> void:
	var pad := ControlScheme.create(ControlScheme.Type.GAMEPAD, 0)
	for input: int in pad.inputs()[0] + pad.inputs()[2]:
		check(not DeviceArt.is_down(pad, input), "off")
		for down: bool in [true, false]:
			InputRobot.send_input(pad, input, down)
			Input.flush_buffered_events()
			check_equal(DeviceArt.is_down(pad, input), down, "button %d" % input)


func test_every_maker_has_its_own_names() -> void:
	var pad := ControlScheme.create(ControlScheme.Type.GAMEPAD, 0)
	for step: Array in [["Xbox Series Controller", "LB → X RB"], ["PS5 Controller", "L1 → □ R1"], ["Nintendo Switch Pro Controller", "L → Y R"]]:
		ControlScheme.pretend_pad = step[0]
		check_equal(" ".join(range(4).map(func(lane: int) -> String: return pad.button_label(Role.WARDEN, lane))), step[1], step[0])
	ControlScheme.pretend_pad = ""


func test_changed_buttons_play() -> void:
	var pad := ControlScheme.Type.GAMEPAD
	ControlScheme.pick(pad, ControlScheme.Preset.CLASSIC)
	ControlScheme.bind(pad, Role.STRIKER, 0, ControlScheme.TRIGGER + JOY_AXIS_TRIGGER_RIGHT)
	ControlScheme.bind(pad, ControlScheme.LINK, 0, JOY_BUTTON_LEFT_STICK)
	var input := _make(ControlScheme.create(pad, 0))
	for value: float in [0.5, 0.9, 0.1]:
		var motion := InputEventJoypadMotion.new()
		motion.device = 0
		motion.axis = JOY_AXIS_TRIGGER_RIGHT
		motion.axis_value = value
		input._input(motion)
	for button: JoyButton in [JOY_BUTTON_X, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_DPAD_UP]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = true
		input._input(event)
	check_equal(_log, ["S1", "-S1", "W4", "LINK"] as Array[String], "a trigger strikes, X guards, and the stick calls Link")
	check_equal([input.scheme.button_label(Role.STRIKER, 0), input.scheme.link_label()], ["RT", "LS"], "and the screen says so")
	_forget()


func test_every_button_has_a_name_that_can_be_drawn() -> void:
	var keyboard := ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH)
	var pad := ControlScheme.create(ControlScheme.Type.GAMEPAD, 0)
	for input: int in [KEY_SHIFT, KEY_CTRL, KEY_TAB, KEY_LEFT, KEY_F5, KEY_KP_4, KEY_PAGEDOWN, KEY_CAPSLOCK, KEY_1, KEY_COMMA, KEY_BACKSLASH, KEY_QUOTELEFT]:
		_check_name(keyboard.input_label(input))
	for input: int in range(0, 21) + [ControlScheme.TRIGGER + 4, ControlScheme.TRIGGER + 5]:
		_check_name(pad.input_label(input))


func _check_name(label: String) -> void:
	check(not label.is_empty() and label.length() <= 5, "'%s' is short" % label)
	for letter in label:
		check(letter == " " or VectorFont.SHAPES.has(letter), "'%s' can be drawn" % label)


func test_key_labels_fall_back_to_latin_letters() -> void:
	var arabic_teh := 1578 as Key
	check_equal(ControlScheme.latin_label([arabic_teh, KEY_J, KEY_J]), "J", "an Arabic layout shows the Latin letter")
	check_equal(ControlScheme.latin_label([KEY_Q, KEY_Q, KEY_A]), "Q", "a French layout shows its own letter")
	check_equal(ControlScheme.latin_label([214 as Key, KEY_SEMICOLON, KEY_SEMICOLON]), "Ö", "a German one too")
	check_equal(ControlScheme.latin_label([1603 as Key, KEY_SEMICOLON, KEY_SEMICOLON]), ";", "symbols work too")
	for type: ControlScheme.Type in ControlScheme.KEYBOARDS:
		for role in 2:
			for lane in 4:
				var label := ControlScheme.create(type).button_label(role, lane)
				check(VectorFont.SHAPES.has(label), "the lettering can draw '%s'" % label)
