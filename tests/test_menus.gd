extends TestSuite
## The title screen and its lobby, playing alone with the CPU, results, saved settings and records.

const LEFT := ControlScheme.Type.KEYBOARD_LEFT
const RIGHT := ControlScheme.Type.KEYBOARD_RIGHT
const BOTH := ControlScheme.Type.KEYBOARD_BOTH
const PAD := ControlScheme.Type.GAMEPAD
const CPU := ControlScheme.Type.CPU


func _use(first: ControlScheme.Type, second: ControlScheme.Type) -> void:
	Session.schemes = [ControlScheme.create(first, 0 if first == PAD else -1), ControlScheme.create(second, 1 if second == PAD else -1)]


func _title() -> Title:
	var title: Title = (load(Session.TITLE) as PackedScene).instantiate()
	add_child(title)
	return title


func _key(code: Key, down: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	return event


func _pad_button(button: JoyButton, down: bool = true, device: int = 0) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	return event


## Holds a key or button for a number of frames, the way a person would.
func _hold(event: InputEvent, frames: int) -> void:
	await get_tree().process_frame
	Input.parse_input_event(event)
	for i in frames:
		await get_tree().process_frame
	var up := event.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


# --- playing alone

func test_solo_gives_one_side_to_the_cpu() -> void:
	_use(LEFT, RIGHT)
	Session.start_solo(-1)
	check(Session.is_solo(), "one person, one CPU")
	check_equal(Session.schemes[0].type, BOTH, "the keyboard is all theirs")
	Session.schemes.reverse()
	Session.start_solo(-1)
	check_equal(Session.schemes[1].type, BOTH, "coming back keeps the side they picked")
	Session.start_solo(2)
	check_equal(Session.schemes[0].type, PAD, "picking it with a gamepad means playing on that gamepad")
	check_equal(Session.schemes[0].device, 2, "the right one")
	Session.start_duo()
	check(not Session.schemes[0].is_cpu() and not Session.schemes[1].is_cpu(), "two players means no CPU")


func test_two_people_never_share_keys() -> void:
	_use(LEFT, RIGHT)
	for step in 12:
		for player in 2:
			Session.cycle_scheme(player, 1 if step % 3 else -1)
			check(not Session.schemes[0].conflicts_with(Session.schemes[1]), "%s and %s" % [Session.schemes[0].title(), Session.schemes[1].title()])
	_use(CPU, CPU)
	check(not Session.schemes[0].conflicts_with(Session.schemes[1]), "two CPUs are fine, the tests do that")


func test_cpu_partner_plays_in_a_real_fight() -> void:
	_use(BOTH, CPU)
	for skill in BotPlayer.SKILLS.size():
		Settings.cpu_skill = skill
		var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
		battle.pause_on_focus_loss = false
		add_child(battle)
		check_equal(battle.sim.bots.size(), 1, "one bot")
		check_equal(battle.sim.bots[0].player, 1, "on the right side")
		check_near(battle.sim.bots[0].jitter, BotPlayer.SKILLS[skill].jitter, "with the chosen skill")
		if skill == 1:
			await SceneDriver.drive(self, battle, 0.25)
			var cpu := battle.sim.score.players[1].counts
			check(cpu[0] + cpu[1] + cpu[2] > 20, "it plays its notes (%s)" % [cpu])
			check_equal(battle.sim.score.players[0].counts[0], 0, "and leaves the person's alone")
		battle.free()
	Settings.cpu_skill = 1


func test_cpu_agrees_to_every_swap() -> void:
	var sim := make_sim([[1, "1s 2s 3s 4s", "1b 2b 3b 4b"], [2, "1s . . .", "1b . . ."], [12, "1s . . .", "1b . . ."]])
	sim.add_bot(1, 0.0, 0.0)
	run_to(sim, 2.0)
	sim.press_link(0, 1.0)
	check_equal(sim.score.tactical_swaps, 1, "the swap was agreed at once")
	check_equal(sim.roles.role_at(0, 5.0), Role.WARDEN, "and roles change at the next bar")


# --- the title screen

func test_pages_open_and_go_back() -> void:
	_use(LEFT, RIGHT)
	var title := _title()
	for step: Array in [[&"online", Title.Page.ONLINE, 0], [&"duo", Title.Page.LOBBY, 1], [&"solo", Title.Page.LOBBY, 2], [&"guide", Title.Page.GUIDE, 3], [&"options", Title.Page.OPTIONS, 4]]:
		title._on_chosen(step[0])
		check_equal(title._page, step[1], "%s opens" % step[0])
		title._go_back()
		check_equal(title._page, Title.Page.MAIN, "and closes")
		check_equal(title._menu.selected, step[2], "with the cursor where it was")
	title.free()
	Session.opens_lobby = true
	title = _title()
	check_equal(title._page, Title.Page.LOBBY, "after a fight it opens at the level select")
	check(not Session.opens_lobby, "once")
	title.free()


func test_every_option_has_one_tab() -> void:
	var title := _title()
	var found: Array[StringName] = []
	for tab: int in OptionsList.Tab.values():
		title._open_tab(tab)
		var rows := title._menu._rows
		check_equal(rows[-1].id, &"back", "%s ends with BACK" % OptionsList.Tab.keys()[tab])
		for row: Dictionary in rows.slice(0, -1).filter(func(any: Dictionary) -> bool: return not any.id.begins_with("bind_")):
			check(not row.id in found, "%s is there once" % row.id)
			check(OptionsList.HELP.has(row.id), "%s is explained" % row.id)
			found.append(row.id)
	for id: StringName in [&"no_fail", &"note_speed", &"hints", &"display_mode", &"resolution", &"flashing", &"output", &"music", &"sfx", &"device", &"layout", &"rumble", &"calibrate", &"sound_delay", &"press_delay_1", &"press_delay_2"]:
		check(id in found, "%s can be reached" % id)
	title.free()


func test_tabs_with_keys_and_gamepad() -> void:
	_use(LEFT, RIGHT)
	var title := _title()
	title._on_chosen(&"options")
	check_equal(title._tab, OptionsList.Tab.GAME, "it opens on the first tab")
	for step: Array in [
		[_key(KEY_E), OptionsList.Tab.DISPLAY], [_key(KEY_E), OptionsList.Tab.AUDIO], [_key(KEY_Q), OptionsList.Tab.DISPLAY],
		[_pad_button(JOY_BUTTON_RIGHT_SHOULDER), OptionsList.Tab.AUDIO], [_pad_button(JOY_BUTTON_RIGHT_SHOULDER), OptionsList.Tab.CONTROLS],
		[_pad_button(JOY_BUTTON_RIGHT_SHOULDER), OptionsList.Tab.CALIBRATION],
		[_pad_button(JOY_BUTTON_RIGHT_SHOULDER), OptionsList.Tab.GAME], [_pad_button(JOY_BUTTON_LEFT_SHOULDER), OptionsList.Tab.CALIBRATION],
	]:
		await _hold(step[0], 1)
		check_equal(title._tab, step[1], "%s opens %s" % [step[0].as_text(), OptionsList.Tab.keys()[step[1]]])
	await _hold(_pad_button(JOY_BUTTON_B), 1)
	check_equal(title._page, Title.Page.MAIN, "B leaves from any tab")
	await _hold(_key(KEY_E), 1)
	check_equal(title._page, Title.Page.MAIN, "and E does nothing on other pages")
	title.free()


func test_tabs_with_the_mouse() -> void:
	var title := _title()
	title._on_chosen(&"options")
	for tab: int in [OptionsList.Tab.AUDIO, OptionsList.Tab.GAME, OptionsList.Tab.CALIBRATION, OptionsList.Tab.DISPLAY]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = title._tab_area(tab).get_center()
		get_viewport().push_input(click, true)
		check_equal(title._tab, tab, "a click opens %s" % OptionsList.Tab.keys()[tab])
	title.free()


## Left and right change a value and never the tab. And a value never changes because someone was still holding
## left or right when the tab changed.
func test_tabs_and_values_do_not_mix() -> void:
	var speed := Settings.note_speed
	var music := Settings.music_volume
	var title := _title()
	title._on_chosen(&"options")
	title._menu.selected = 1
	await _wait(0.2)
	Input.action_press("ui_right")
	await _wait(0.1)
	check(Settings.note_speed > speed, "right makes the notes faster")
	check_equal(title._tab, OptionsList.Tab.GAME, "on the same tab")
	title._open_tab(OptionsList.Tab.AUDIO, 2)
	check_equal(title._menu.selected_id(), &"music", "on the music")
	await _wait(0.2 + MenuList.REPEAT_DELAY + 0.2)
	check_near(Settings.music_volume, music, "still holding it leaves the music alone")
	Input.action_release("ui_right")
	await _wait(0.05)
	Input.action_press("ui_left")
	await _wait(0.1)
	Input.action_release("ui_left")
	check(Settings.music_volume < music, "a new press counts")
	Settings.note_speed = speed
	Settings.music_volume = music
	Settings.apply()
	title.free()


func test_calibration_comes_back_to_where_it_was_started() -> void:
	var title := _title()
	title._open_tab(OptionsList.Tab.CALIBRATION)
	title._on_chosen(&"calibrate")
	check_equal(Session.last_request, Session.CALIBRATE, "it can be started from its tab")
	title.free()
	title = _title()
	check_equal(title._page, Title.Page.OPTIONS, "and then the options are open again")
	check_equal(title._tab, OptionsList.Tab.CALIBRATION, "with the new values")
	title.free()
	title = _title()
	check_equal(title._page, Title.Page.MAIN, "but only once")
	title.free()


func test_the_warning_about_calibration() -> void:
	_use(LEFT, RIGHT)
	Session.has_warned = false
	for id: StringName in [&"duo", &"solo", &"online"]:
		var title := _title()
		check(not title._menu._rows.any(func(row: Dictionary) -> bool: return row.id == &"calibrate"), "calibration isn't on the main menu")
		title._on_chosen(id)
		check_equal(title._page, Title.Page.WARNING, "%s warns first" % id)
		title._go_back()
		check_equal(title._menu.selected_id(), id, "going back changes nothing")
		title._on_chosen(id)
		title._on_chosen(&"warn_calibrate")
		check_equal(Session.last_request, Session.CALIBRATE, "it can be done right away")
		title.free()
		title = _title()
		check_equal(title._page, Title.Page.ONLINE if id == &"online" else Title.Page.LOBBY, "and then they are where they wanted to go")
		if id != &"online":
			check_equal(Session.is_solo(), id == &"solo", "with the right partner")
		title._go_back()
		title._on_chosen(id)
		check(title._page != Title.Page.WARNING, "one warning is enough")
		title.free()
		Session.has_warned = false
	var last := _title()
	last._on_chosen(&"duo")
	last._on_chosen(&"warn_skip")
	check_equal(last._page, Title.Page.LOBBY, "NOT NOW goes on")
	check(not Settings.skip_calibration_warning, "and asks again next time")
	Session.has_warned = false
	last._go_back()
	last._on_chosen(&"duo")
	last._on_chosen(&"warn_never")
	check_equal(last._page, Title.Page.LOBBY, "DON'T ASK AGAIN goes on too")
	Session.has_warned = false
	last._go_back()
	last._on_chosen(&"solo")
	check_equal(last._page, Title.Page.LOBBY, "and never comes back")
	Settings.skip_calibration_warning = false
	Settings.calibrated_on = "2026-12-31"
	last._go_back()
	last._on_chosen(&"duo")
	check_equal(last._page, Title.Page.LOBBY, "nobody is warned after a calibration")
	Settings.calibrated_on = ""
	Session.has_warned = true
	last.free()


# --- changing buttons

func _controls(is_pad: bool) -> Title:
	var title := _title()
	title._shows_pad = is_pad
	title._open_tab(OptionsList.Tab.CONTROLS)
	return title


func test_changing_a_gamepad_button() -> void:
	var pad := ControlScheme.create(PAD, 0)
	ControlScheme.pick(PAD, ControlScheme.Preset.CLASSIC)
	ControlScheme.pick(PAD, ControlScheme.Preset.CUSTOM)
	var title := _controls(true)
	title._menu.selected = title._menu.find(&"bind_0_0")
	await _wait(0.2)
	await _hold(_pad_button(JOY_BUTTON_A), 1)
	check_equal(title._asking, &"bind_0_0", "A picks the first box")
	await _hold(_pad_button(JOY_BUTTON_B), 1)
	check_equal(pad.inputs()[0], [JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_X], "the next press is its button, and the two trade places")
	check_equal([title._page, title._menu.selected_id()], [Title.Page.OPTIONS, &"bind_0_0"], "that B didn't also go back")
	await _wait(0.2)
	title._on_chosen(&"bind_0_0")
	await _hold(_pad_button(JOY_BUTTON_RIGHT_SHOULDER), 1)
	check_equal([pad.inputs()[0][0], title._tab], [JOY_BUTTON_RIGHT_SHOULDER, OptionsList.Tab.CONTROLS], "RB is a button like any other, and doesn't open the next tab")
	await _wait(0.2)
	title._on_chosen(&"bind_0_0")
	for event: InputEvent in [_key(KEY_G), _pad_button(JOY_BUTTON_START)]:
		await _hold(event, 1)
	check_equal(title._asking, &"", "a key is nothing for a gamepad, and Start stops waiting")
	check_equal(pad.inputs()[0][0], JOY_BUTTON_RIGHT_SHOULDER, "with nothing changed")
	title._on_chosen(&"bind_0_1")
	title._process(Title.ASK_SECONDS + 0.1)
	check_equal(title._asking, &"", "it doesn't wait forever")
	await _wait(0.2)
	check(not title._menu.is_locked(), "and the menu works again")
	ControlScheme.load_bound({})
	title._go_back()
	check_equal([title._page, title._menu.selected_id()], [Title.Page.MAIN, &"options"], "back is the main menu, as on every tab")
	title.free()


func test_changing_a_key() -> void:
	ControlScheme.share(BOTH, false)
	var title := _controls(false)
	title._on_chosen(&"bind_1_2")
	await _hold(_key(KEY_ENTER), 1)
	check_equal(ControlScheme.inputs_of(BOTH)[1][2], KEY_ENTER, "even a key that means something in menus")
	check_equal(title._asking, &"", "and there it only did this")
	title._on_chosen(&"bind_1_2")
	await _hold(_key(KEY_ESCAPE), 1)
	check_equal([title._page, title._asking], [Title.Page.OPTIONS, &""], "Esc only stops waiting")
	check_equal(ControlScheme.inputs_of(BOTH)[1][2], KEY_ENTER, "and changes nothing")
	ControlScheme.load_bound({})
	title.free()


func _values(title: Title) -> Array:
	return title._menu._rows.filter(func(row: Dictionary) -> bool: return row.value.is_valid()).map(func(row: Dictionary) -> String: return row.value.call())


## With the keyboard, a gamepad and the mouse.
func test_picking_a_layout() -> void:
	var rumble := "%d%%" % roundi(Settings.rumble * 100.0)
	var title := _controls(true)
	check_equal(_values(title), ["GAMEPAD", "MODERN", rumble, "LB", "→", "X", "RB", "LT / RT"], "every lane has one button")
	title._menu.selected = 1
	await _wait(0.2)
	await _hold(_key(KEY_RIGHT), 1)
	check_equal(_values(title), ["GAMEPAD", "CLASSIC", rumble, "X", "A", "Y", "B", "LT", "LB", "RB", "RT", "D-PAD"], "right: the next one, with what was there before")
	check_equal(title._menu.selected_id(), &"layout", "still on the same row")
	await _wait(0.2)
	await _hold(_pad_button(JOY_BUTTON_DPAD_LEFT), 1)
	check_equal(ControlScheme.picked(PAD), ControlScheme.Preset.MODERN, "the D-pad goes back")
	await _wait(0.6)
	for preset: ControlScheme.Preset in [ControlScheme.Preset.CUSTOM, ControlScheme.Preset.MODERN, ControlScheme.Preset.CLASSIC, ControlScheme.Preset.CLASSIC]:
		var tabs: Rect2 = title._menu._rows[1].area
		title._menu._no_clicks_for = 0.0
		title._menu._locked_for = 0.0
		_click_at(title._menu, tabs.position + Vector2((preset + 0.5) / 3.0, 0.5) * tabs.size)
		check_equal(ControlScheme.picked(PAD), preset, "a click goes straight to a layout")
	ControlScheme.pick(PAD, ControlScheme.Preset.CUSTOM)
	title._open_tab(OptionsList.Tab.CONTROLS)
	title._menu.selected = title._menu.find(&"shared")
	title._on_adjusted(&"shared", 1)
	check_equal([ControlScheme.is_shared(PAD), title._menu.selected_id()], [false, &"shared"], "CUSTOM can have four more buttons for the other role")
	title._on_adjusted(&"device", 1)
	check_equal(_values(title).slice(0, 2), ["KEYBOARD", "MODERN"], "the keyboard has a layout of its own")
	check(not title._menu.has(&"rumble"), "and doesn't rumble")
	ControlScheme.load_bound({})
	title.free()


## MODERN and CLASSIC can only be looked at. Neither the keys nor the mouse get to their buttons.
func test_only_custom_can_be_changed() -> void:
	var title := _controls(true)
	for is_pad: bool in [true, false]:
		for preset: ControlScheme.Preset in ControlScheme.Preset.values():
			title._shows_pad = is_pad
			ControlScheme.pick(title._layout_type(), preset)
			title._open_tab(OptionsList.Tab.CONTROLS)
			var menu := title._menu
			var is_own := preset == ControlScheme.Preset.CUSTOM
			check_equal(menu.has(&"shared"), is_own, "AFTER A SWAP changes buttons too")
			var seen := {}
			for step in 20:
				menu.selected = menu._row_below(1)
				seen[menu.selected_id()] = true
			check_equal(seen.keys().any(func(id: StringName) -> bool: return id.begins_with("bind_")), is_own, "with the keys")
			for row: Dictionary in menu._rows.filter(func(any: Dictionary) -> bool: return any.id.begins_with("bind_")):
				check_equal(menu._row_at(row.area.get_center()) >= 0, is_own, "with the mouse")
	ControlScheme.load_bound({})
	title.free()


## The layout is for everybody at the keyboard, the keys are for whoever is picked.
func test_whose_keys() -> void:
	var title := _controls(false)
	title._menu.selected = title._menu.find(&"keys_for")
	var keys: Array = []
	for i in 3:
		keys.append(_values(title).slice(3, 8))
		title._on_adjusted(&"keys_for", 1)
		check_equal(title._menu.selected_id(), &"keys_for", "the cursor stays")
	check_equal(keys, [["D", "F", "J", "K", "SPACE"], ["A", "S", "D", "F", "SPACE"], ["J", "K", "L", ";", "ENTER"]], "one player, or the left or right one of two")
	check_equal(_values(title)[2], "ONE PLAYER", "and around")
	title._on_adjusted(&"layout", 1)
	title._on_adjusted(&"keys_for", -1)
	check_equal(_values(title).slice(1), ["CLASSIC", "RIGHT PLAYER", "←", "↓", "↑", "→", "ENTER"], "a layout is for everybody")
	ControlScheme.load_bound({})
	title.free()


func test_a_lane_is_changed_for_both_roles() -> void:
	ControlScheme.pick(PAD, ControlScheme.Preset.CUSTOM)
	var title := _controls(true)
	title._on_chosen(&"bind_0_1")
	await _hold(_pad_button(JOY_BUTTON_LEFT_STICK), 1)
	check_equal(_values(title).slice(-5), ["LB", "LS", "X", "RB", "LT / RT"], "lane 2 is the stick")
	check(ControlScheme.is_shared(PAD), "whoever they are")
	ControlScheme.load_bound({})
	title.free()


func test_help_in_the_lobby_fits() -> void:
	var texts: Array = [&"start", &"start_at", &"player_1", &"player_2", &"side", &"waiting"].map(func(id: StringName) -> String: return Title.HELP[id])
	texts += Session.SONGS.map(func(path: String) -> String: return Chart.peek(path).about) + BotPlayer.SKILLS.map(func(skill: Dictionary) -> String: return skill.about)
	for text: String in texts:
		var lines := Title._wrapped(text, 17.0, Title.LOBBY_HELP)
		check(lines.size() <= 3, "'%s' needs %d lines" % [text, lines.size()])
		check_equal(" ".join(lines), text, "nothing is lost")
		for line in lines:
			check(VectorFont.width(line, 17.0) <= Title.LOBBY_HELP, "'%s' (%d)" % [line, VectorFont.width(line, 17.0)])


## The rows of these pages have places of their own. All of them have to be on the screen, and none on another.
func test_rows_with_their_own_places() -> void:
	var title := _title()
	for is_pad: bool in [true, false]:
		title._shows_pad = is_pad
		for preset: String in ["MODERN", "CLASSIC", "CUSTOM", "CUSTOM, OTHER BUTTONS"]:
			ControlScheme.pick(title._layout_type(), mini(ControlScheme.Preset.keys().find(preset.get_slice(",", 0)), 2) as ControlScheme.Preset)
			if preset.contains("OTHER"):
				ControlScheme.share(title._layout_type(), false)
			title._open_tab(OptionsList.Tab.CONTROLS)
			_check_places(title, "%s, %s" % ["gamepad" if is_pad else "keyboard", preset])
			for row in title._menu._rows:
				check(not row.area.intersects(Title.PICTURE), "%s isn't on the picture" % row.id)
	for id: StringName in [&"device", &"layout", &"keys_for", &"shared", &"rumble"]:
		check(VectorFont.width(OptionsList.HELP[id], 19.0) * 0.5 < Title.LANES.end.x - 280.0 - 960.0, "the help for %s ends before BACK" % id)
	_use(LEFT, RIGHT)
	title._open(Title.Page.LOBBY)
	_check_places(title, "two players")
	Session.start_solo(-1)
	title._open(Title.Page.LOBBY)
	_check_places(title, "with the CPU")
	ControlScheme.load_bound({})
	title.free()


func _check_places(title: Title, where: String) -> void:
	var rows: Array[Dictionary] = title._menu._rows
	for row in rows:
		check(row.has("area") and Rect2(0, 0, 1920, 1080).encloses(row.area), "%s: %s is on the screen" % [where, row.id])
		for other in rows:
			check(row == other or Geometry2D.intersect_polygons(row.shape, other.shape).is_empty(), "%s: %s and %s" % [where, row.id, other.id])
	for i: int in range(rows.size()).filter(func(row: int) -> bool: return rows[row].line != MenuList.ONLY_SHOWN):
		title._menu._pointed_at = -1
		var event := InputEventMouseMotion.new()
		event.position = rows[i].area.get_center()
		title._menu._locked_for = 0.0
		title._menu._unhandled_input(event)
		check_equal(title._menu.selected, i, "%s: the mouse finds %s" % [where, rows[i].id])
	for down: int in [1, -1]:
		var seen := {}
		title._menu.selected = 0
		for step in 20:
			title._menu.selected = title._menu._row_below(down)
			seen[title._menu._rows[title._menu.selected].line] = true
		check_equal(seen.size(), rows.filter(func(row: Dictionary) -> bool: return row.line != MenuList.ONLY_SHOWN).map(func(row: Dictionary) -> int: return row.line).reduce(func(all: Dictionary, line: int) -> Dictionary: return all.merged({ line: true }), {}).size(), "%s: up and down reach every line" % where)


func test_walking_through_the_controls() -> void:
	ControlScheme.pick(PAD, ControlScheme.Preset.CUSTOM)
	var before := ControlScheme.inputs_of(PAD).duplicate(true)
	var title := _controls(true)
	await _wait(0.2)
	var menu := title._menu
	for step: Array in [[KEY_DOWN, &"layout"], [KEY_DOWN, &"shared"], [KEY_DOWN, &"rumble"], [KEY_DOWN, &"bind_0_0"], [KEY_RIGHT, &"bind_0_1"], [KEY_RIGHT, &"bind_0_2"], [KEY_RIGHT, &"bind_0_3"], [KEY_RIGHT, &"bind_2_0"], [KEY_RIGHT, &"bind_2_0"], [KEY_LEFT, &"bind_0_3"], [KEY_DOWN, &"back"], [KEY_DOWN, &"device"]]:
		await _hold(_key(step[0]), 3)
		check_equal(menu.selected_id(), step[1], "%s goes to %s" % [OS.get_keycode_string(step[0]), step[1]])
	check_equal(ControlScheme.inputs_of(PAD), before, "and none of it changed a button")
	ControlScheme.load_bound({})
	title.free()


func test_menus_work_with_a_gamepad() -> void:
	_use(LEFT, RIGHT)
	check(InputMap.event_is_action(_pad_button(JOY_BUTTON_A), "ui_accept"), "A picks")
	check(InputMap.event_is_action(_pad_button(JOY_BUTTON_B), "ui_cancel"), "B goes back")
	var title := _title()
	await _wait(0.2)
	for i in 2:
		await _hold(_pad_button(JOY_BUTTON_DPAD_DOWN), 1)
	await _hold(_pad_button(JOY_BUTTON_A), 1)
	check_equal(title._page, Title.Page.LOBBY, "down twice and A open the CPU lobby")
	check_equal(Session.schemes[0].type, PAD, "and whoever pressed A plays on that gamepad")
	title.free()


## In the lobby people try their buttons. Some of them also mean "accept".
func test_trying_buttons_does_not_start_the_fight() -> void:
	_use(LEFT, RIGHT)
	Session.last_request = ""
	var title := _title()
	title._on_chosen(&"duo")
	await _wait(0.2)
	for event: InputEvent in [_key(KEY_ENTER), _key(KEY_SPACE), _key(KEY_A)]:
		await _hold(event, 1)
	check_equal(Session.last_request, "", "short taps do nothing")
	Input.parse_input_event(_key(KEY_ENTER))
	await _wait(MenuList.HOLD_TIME + 0.15)
	Input.parse_input_event(_key(KEY_ENTER, false))
	check_equal(Session.last_request, Session.BATTLE, "holding it starts the fight")
	title.free()


func test_a_new_gamepad_joins_in_the_lobby() -> void:
	_use(LEFT, RIGHT)
	Session.last_request = ""
	var title := _title()
	title._on_chosen(&"duo")
	await _wait(0.2)
	await _hold(_pad_button(JOY_BUTTON_A, true, 5), 1)
	check_equal(Session.schemes[0].type, PAD, "player 1 has it")
	check_equal(Session.schemes[0].device, 5, "the one that was pressed")
	check_equal(title._page, Title.Page.LOBBY, "and that press did nothing else")
	check_equal(Session.last_request, "", "not even start")
	title.free()


# --- losing a gamepad

func test_unplugged_gamepad_pauses_the_fight() -> void:
	_use(PAD, RIGHT)
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	await SceneDriver.drive(self, battle, 0.08)
	battle.inputs[0]._input(_pad_button(JOY_BUTTON_X))
	Session._on_pad_changed(0, false)
	check_equal(battle.state, Battle.State.PAUSED, "the fight stops")
	check_equal(battle.inputs[0].scheme.type, LEFT, "player 1 can carry on with the keyboard")
	check(not battle.inputs[0].held[0][0], "nothing stays held down")
	check(not battle.menu.notice.is_empty(), "and the game says why")
	Session._on_pad_changed(3, true)
	check_equal(battle.inputs[0].scheme.device, 3, "the pad works again when it comes back, whatever number it gets")
	battle.free()
	check_equal(Session.schemes[1].type, RIGHT, "player 2 never noticed")


func test_start_ends_a_pause() -> void:
	_use(PAD, RIGHT)
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	await SceneDriver.drive(self, battle, 0.08)
	await _hold(_pad_button(JOY_BUTTON_START), 1)
	check(battle.menu.visible, "Start pauses")
	await _hold(_pad_button(JOY_BUTTON_START), 1)
	check(battle.menu.visible, "a second press right away is ignored, like every other button")
	await _wait(MenuList.LONG_LOCK + MenuList.QUIET_TIME + 0.1)
	await _hold(_pad_button(JOY_BUTTON_START), 1)
	check(not battle.menu.visible, "later it carries on")
	Session.last_request = ""
	battle.menu.show_severed(0.5, "")
	await _wait(0.8)
	battle.menu.carry_on()
	check(battle.menu.visible and Session.last_request.is_empty(), "after a lost fight it does nothing")
	battle.free()


func test_a_gamepad_in_the_background_is_ignored() -> void:
	check(Input.ignore_joypad_on_unfocused_application, "it is playing another game")


func test_unplugged_gamepad_never_takes_the_partners_keys() -> void:
	_use(PAD, LEFT)
	Session._on_pad_changed(0, false)
	check(not Session.schemes[0].conflicts_with(Session.schemes[1]), "%s and %s" % [Session.schemes[0].title(), Session.schemes[1].title()])
	Session._lost_pad = [false, false]


# --- settings, records and results

func test_damaged_settings_are_survived() -> void:
	var path := "user://test_settings_%d.cfg" % OS.get_process_id()
	var normal := { "note_speed": Settings.note_speed, "cpu_skill": Settings.cpu_skill, "music_volume": Settings.music_volume, "no_fail": Settings.no_fail, "sound_delay_ms": Settings.sound_delay_ms }
	for text: String in ["", "not a settings file", "[settings]\nnote_speed=\"fast\"\ncpu_skill=99\nmusic_volume=inf\nno_fail=3\nsound_delay_ms=-9999.0\n", "[settings]\nnote_speed=9e99\ncpu_skill=-4\nmusic_volume=nan\n"]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		Settings.load_from(path)
		check(Settings.note_speed >= 110.0 and Settings.note_speed <= 320.0, "note speed stays playable (%s)" % Settings.note_speed)
		check(Settings.cpu_skill >= 0 and Settings.cpu_skill < BotPlayer.SKILLS.size(), "CPU skill exists")
		check(is_finite(Settings.music_volume) and Settings.music_volume <= 1.0, "volume is a volume")
		check(Settings.sound_delay_ms >= -200.0, "the delay is limited")
		for key: String in normal:
			Settings.set(key, normal[key])
	Settings.note_speed = 200.0
	Settings.save_to(path)
	Settings.note_speed = 175.0
	Settings.load_from(path)
	check_near(Settings.note_speed, 200.0, "a good file loads")
	Settings.note_speed = 175.0
	DirAccess.remove_absolute(path)


## Settings from before there were this many must mean the same as they did.
func test_old_settings_still_work() -> void:
	var path := "user://test_old_settings_%d.cfg" % OS.get_process_id()
	_write(path, "[settings]\nfullscreen=true\nmusic_volume=0.4\n")
	Settings.load_from(path)
	check_equal(OptionsList.display_mode(), 1, "full screen was the borderless kind")
	check_near(Settings.music_volume, 0.4, "the volume is the same")
	Settings.fullscreen = false
	Settings.music_volume = 0.9
	DirAccess.remove_absolute(path)


func test_new_settings_are_saved_and_checked() -> void:
	var path := "user://test_new_settings_%d.cfg" % OS.get_process_id()
	ControlScheme.bind(PAD, Role.STRIKER, 0, JOY_BUTTON_LEFT_STICK)
	Settings.max_fps = 144
	Settings.save_to(path)
	Settings.max_fps = 0
	ControlScheme.load_bound({})
	Settings.load_from(path)
	check_equal(Settings.max_fps, 144, "the limit")
	check_equal(ControlScheme.inputs_of(PAD)[0][0], JOY_BUTTON_LEFT_STICK, "and the buttons come back")
	_write(path, "[settings]\nwindow_height=-5\nmax_fps=-1\nrumble=7.0\nshake_strength=nan\noutput_device=3\nbuttons={ \"gamepad\": [[1, 2], \"x\"] }\n")
	Settings.load_from(path)
	check(Settings.window_height >= 720 and Settings.max_fps >= 0 and Settings.rumble <= 1.0 and is_finite(Settings.shake_strength), "nonsense is refused")
	check_equal(ControlScheme.inputs_of(PAD), ControlScheme.PRESETS[PAD][ControlScheme.Preset.MODERN], "also for buttons")
	Settings.window_height = 900
	Settings.max_fps = 0
	Settings.rumble = 1.0
	DirAccess.remove_absolute(path)


func test_rows_go_through_their_values() -> void:
	for step: Array in [[1, 1, true], [1, 2, true], [1, 0, false]]:
		OptionsList.adjust(&"display_mode", step[0])
		check_equal([OptionsList.display_mode(), Settings.fullscreen], [step[1], step[2]], "window, borderless, full screen")
	OptionsList.adjust(&"display_mode", -1)
	OptionsList.adjust(&"display_mode", 1)
	check_equal(OptionsList.display_mode(), 0, "and the other way")
	Settings.borderless = true
	for limit: int in Settings.FRAME_LIMITS.slice(1) + [0]:
		OptionsList.adjust(&"max_fps", 1)
		check_equal(Settings.max_fps, limit, "every limit, around the end")
	for id: StringName in [&"rumble", &"shake", &"master"]:
		var key: String = { &"rumble": "rumble", &"shake": "shake_strength", &"master": "master_volume" }[id]
		for i in 25:
			OptionsList.adjust(id, -1)
		check_near(Settings.get(key), 0.0, "%s can be off" % id)
		for i in 25:
			OptionsList.adjust(id, 1)
		check_near(Settings.get(key), 1.0, "and full again")
	check_equal(Settings.window_heights(Vector2i(1920, 1040)), [720, 900], "only windows that fit the screen")
	check_equal(Settings.window_heights(Vector2i(800, 600)), [720], "and always at least one")


func test_names_of_sound_cards_can_be_drawn() -> void:
	check_equal(OptionsList.device_label("Default"), "SAME AS THE COMPUTER", "the system's choice")
	check_equal(OptionsList.device_label("Headphones (2- Arctis 7+)"), "HEADPHONES (2- ARCTIS 7+)", "a short name is whole")
	check_equal(OptionsList.device_label("SteelSeries Sonar - Gaming (SteelSeries Sonar Virtual Audio Device)"), "STEELSERIES SONAR - GAMING", "a long one loses its brackets")
	check(OptionsList.device_label("x".repeat(90)).length() <= 30, "and then its end")
	check(OptionsList.device_label("سماعات").begins_with("DEVICE"), "letters that the lettering doesn't have")


## A held stick must not race through sound cards or window sizes.
func test_big_steps_do_not_repeat() -> void:
	var count := [0]
	var menu := _list([&"size", "SIZE", func() -> String: return str(count[0]), MenuList.Kind.ONE_BY_ONE], count)
	Input.action_press("ui_right")
	for i in 40:
		menu._process(0.05)
	Input.action_release("ui_right")
	check_equal(count[0], 1, "one press, one step")
	menu.free()


func _result(value: float, won: bool = true) -> Dictionary:
	var player := { "score": 1000, "best_combo": 10, "counts": [5, 4, 3, 2], "striker": 0.8, "warden": 0.7, "mastery": 0.75, "error_ms": 0.0, "is_cpu": false }
	return {
		"id": "test_level", "title": "Test", "boss": "TEST", "won": won, "rank": "B" if won else "D", "value": value, "cpu": "",
		"link_score": 0.8, "parts": { "opened": 0.5, "cleared": 0.5, "twins": 0.5, "resonance": 0.5, "swaps": 0.5 },
		"best_link_combo": 20, "overkill": 0.0, "players": [player.duplicate(true), player.duplicate(true)], "no_fail": false,
	}


func test_records_keep_the_best_win() -> void:
	check(Records.path != "user://records.cfg", "the tests leave the player's own records alone")
	_forget_records()
	check(Records.best("test_level", false).is_empty(), "nothing yet")
	check(not Records.submit("test_level", false, _result(0.9, false)), "a loss is no record")
	check(Records.submit("test_level", false, _result(0.8)), "a win is")
	check(not Records.submit("test_level", false, _result(0.7)), "a worse one isn't")
	check_near(Records.best("test_level", false).value, 0.8, "the best one stays")
	check(Records.best("test_level", true).is_empty(), "playing with the CPU is counted separately")
	var no_fail := _result(0.99)
	no_fail.no_fail = true
	check(not Records.submit("test_level", false, no_fail), "no-fail doesn't count")
	var only_cpus := _result(0.99)
	for player: Dictionary in only_cpus.players:
		player.is_cpu = true
	check(not Records.submit("test_level", false, only_cpus), "and neither do two CPUs")
	_forget_records()


func _write(to: String, text: String) -> void:
	var file := FileAccess.open(to, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _forget_records() -> void:
	for ending: String in ["", Records.COPY, Records.DAMAGED]:
		DirAccess.remove_absolute(Records.path + ending)


func test_a_damaged_file_does_not_cost_the_records() -> void:
	Engine.print_error_messages = false  # Godot complains about the damage, and the test script counts that as a failure
	for damage: String in ["", "[best]\n\nlevel_a={\n\"rank\": \"S\", \"val", "not a records file"]:
		_forget_records()
		Records.submit("level_a", false, _result(0.9))
		Records.submit("level_b", false, _result(0.8))
		_write(Records.path, damage)
		check_near(Records.best("level_a", false).get("value", 0.0), 0.9, "the copy steps in for '%s'" % damage.left(8))
		check(not Records.submit("level_a", false, _result(0.5)), "a worse result still isn't a record")
		check(Records.submit("level_c", false, _result(0.7)), "and a new one can be saved")
		check_near(Records.best("level_b", false).get("value", 0.0), 0.8, "without losing the others")
		check(Records._is_whole(Records.path), "the file is whole again")
		check_equal(FileAccess.get_file_as_string(Records.path + Records.DAMAGED), damage, "the damaged one is kept")
	_forget_records()
	Engine.print_error_messages = true


func test_without_a_copy_the_readable_part_is_kept() -> void:
	_forget_records()
	Engine.print_error_messages = false
	Records.submit("level_a", false, _result(0.9))
	_write(Records.path, FileAccess.get_file_as_string(Records.path) + "\nlevel_b={ \"rank")
	DirAccess.remove_absolute(Records.path + Records.COPY)  # as with records from before there were copies
	check_near(Records.best("level_a", false).get("value", 0.0), 0.9, "what comes before the damage counts")
	Records.submit("level_c", false, _result(0.7))
	check_near(Records.best("level_a", false).get("value", 0.0), 0.9, "also after the next win")
	_forget_records()
	Engine.print_error_messages = true


func test_deleting_the_records_starts_over() -> void:
	_forget_records()
	Records.submit("level_a", false, _result(0.9))
	DirAccess.remove_absolute(Records.path)
	check(Records.best("level_a", false).is_empty(), "the copy doesn't bring them back")
	_forget_records()


func test_results_fix_each_players_timing_once() -> void:
	var result := _result(0.8)
	result.players[0].error_ms = 21.0
	result.players[1].error_ms = -13.0
	for player: Dictionary in result.players:
		player.counts = [ResultsScreen.ENOUGH_HITS, 0, 0, 0]
	Session.result = result
	var results: Node2D = (load(Session.RESULTS) as PackedScene).instantiate()
	add_child(results)
	check_equal(results._rows().size(), 3, "it offers to fix the timing")
	for i in 2:
		results._on_chosen(&"timing")
	check_near(Settings.press_delay_p1_ms, 21.0, "player 1 pressed late, so their presses are moved earlier")
	check_near(Settings.press_delay_p2_ms, -13.0, "player 2 the other way, and only once")
	check_equal(results._rows().size(), 2, "then there is nothing left to fix")
	Settings.press_delay_p1_ms = 0.0
	Settings.press_delay_p2_ms = 0.0
	results.free()
	_forget_records()


func test_one_press_says_nothing_about_timing() -> void:
	var result := _result(0.8)
	result.players[1].error_ms = 150.0
	result.players[1].counts = [0, 0, 1, 90]
	Session.result = result
	var results: Node2D = (load(Session.RESULTS) as PackedScene).instantiate()
	add_child(results)
	check_equal(results._rows().size(), 2, "no offer to fix it")
	results.free()
	_forget_records()


func test_a_win_cannot_be_thrown_away() -> void:
	_use(CPU, CPU)
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	await SceneDriver.drive(self, battle, 0.05)
	check(battle._can_pause(), "a fight can be paused")
	battle.sim.link.is_boss_dead = true
	check(not battle._can_pause(), "but not once the boss is beaten, because LEAVE would skip the results")
	battle.free()


## For every part of every level: does the lobby name the role that really comes first?
func test_the_lobby_knows_who_starts() -> void:
	_use(LEFT, CPU)
	var title := _title()
	for level in Session.SONGS.size():
		title._choose_level(level)
		for part in title._levels[level].phases.size():
			var chart := Chart.load_from(Session.SONGS[level])
			var is_whole: bool = part == 0 or not chart.has_notes_before(part)
			chart.start_at_phase(part)
			Session.start_phase = part
			var turns := chart.swaps.filter(func(swap: RoleSwap) -> bool: return swap.beat <= chart.notes[0].beat).size()
			check_equal(title._first_role(0), turns % 2, "%s from %s" % [chart.boss_name, title._levels[level].phases[part]])
			check_equal(chart.is_practice, not is_whole, "it is only practice if notes are left out")
	title.free()
	Session.start_phase = 0
	Session.song_path = Session.SONGS[1]


## The press delay really moves the judgement, and by the right amount.
func test_press_delay_is_per_player() -> void:
	var clock := BeatManager.new()
	add_child(clock)
	clock.set_process(false)
	clock.move_to(10.0)
	Settings.press_delay_p1_ms = 50.0
	check_near(clock.input_time(1) - clock.input_time(0), 0.05, "player 1's presses count 50 ms earlier", 0.002)
	clock.is_raw = true
	check_near(clock.input_time(1), clock.input_time(0), "calibration ignores it", 0.002)
	Settings.press_delay_p1_ms = 0.0
	clock.free()


## A fight ends and somebody is still pressing buttons. The menu waits for them, but not forever.
func test_menus_after_a_fight_wait_for_quiet() -> void:
	var menu := MenuList.new()
	add_child(menu)
	menu.set_process(false)
	var press := InputEventKey.new()
	press.pressed = true
	menu.open([[&"again", "PLAY AGAIN"]], 0.8)
	for i in 6:
		menu._process(0.2)
		menu._input(press)
	check(menu.is_locked(), "still locked after 1.2 seconds of mashing")
	menu._process(MenuList.QUIET_TIME + 0.01)
	check(not menu.is_locked(), "open once it was quiet for a moment")
	menu.open([[&"again", "PLAY AGAIN"]], 0.8)
	for i in 40:
		menu._process(0.1)
		menu._input(press)
	check(not menu.is_locked(), "open after four seconds, whatever happens")
	menu.open([[&"again", "PLAY AGAIN"]])
	menu._process(0.1)
	menu._input(press)
	menu._process(0.1)
	check(not menu.is_locked(), "other menus open at once")
	menu.free()


# --- several people, one menu

## A menu with one row, and a counter of how often that row was chosen.
func _list(row: Array, count: Array) -> MenuList:
	var menu := MenuList.new()
	add_child(menu)
	menu.set_process(false)
	menu.chosen.connect(func(_id: StringName) -> void: count[0] += 1)
	menu.adjusted.connect(func(_id: StringName, direction: int) -> void: count[0] += direction)
	menu.open([row])
	menu._process(0.2)
	return menu


func _click(menu: MenuList, x: float) -> void:
	_click_at(menu, Vector2(x, 0))


func _click_at(menu: MenuList, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = at
	menu._unhandled_input(event)


func test_a_double_click_stays_on_its_page() -> void:
	var count := [0]
	var menu := _list([&"go", "GO"], count)
	_click(menu, 0.0)
	check_equal(count[0], 0, "the second click of a double click does nothing on the next page")
	menu._process(0.4)
	_click(menu, 0.0)
	check_equal(count[0], 1, "a click after that works")
	menu.free()


func test_arrows_do_what_they_show() -> void:
	var count := [5]
	var menu := _list([&"speed", "SPEED", func() -> String: return str(count[0])], count)
	menu._process(0.4)
	_click(menu, menu.width * 0.5 - 30.0)
	check_equal(count[0], 6, "the right arrow raises it")
	_click(menu, menu.width * 0.5 - 70.0 - VectorFont.width("6", menu.text_size * 0.82))
	check_equal(count[0], 5, "the left arrow lowers it")
	menu.free()


func test_accept_belongs_to_whoever_pressed_it() -> void:
	var count := [0]
	var menu := _list([&"go", "GO"], count)
	var enter := _key(KEY_ENTER)
	enter.alt_pressed = true
	menu._input(enter)
	menu._process(0.02)
	check_equal(count[0], 0, "Alt+Enter only switches full screen")
	for pad in 2:
		menu._input(_pad_button(JOY_BUTTON_A, true, pad))
		menu._process(0.02)
	check_equal(count[0], 2, "one person holding A down doesn't block the other")
	menu.free()


func test_the_partners_next_note_does_not_end_a_pause() -> void:
	_use(LEFT, PAD)
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	await SceneDriver.drive(self, battle, 0.08)
	battle._pause()
	await _wait(0.3)
	await _hold(_pad_button(JOY_BUTTON_A, true, 1), 1)
	check(battle.state == Battle.State.PAUSED and battle.menu.visible, "still paused")
	battle.free()


func test_a_returning_gamepad_never_replaces_the_cpu() -> void:
	_use(PAD, PAD)
	Session._on_pad_changed(1, false)
	Session.schemes[1] = ControlScheme.create(CPU)
	Session._on_pad_changed(1, true)
	check(Session.schemes[1].is_cpu(), "the CPU keeps its place")
	Session._lost_pad = [false, false]


func test_one_keyboard_is_shared_when_a_gamepad_is_gone() -> void:
	_use(PAD, BOTH)
	Session._on_pad_changed(0, false)
	check(not Session.schemes[0].conflicts_with(Session.schemes[1]), "%s and %s" % [Session.schemes[0].title(), Session.schemes[1].title()])
	Session.cycle_scheme(0, 1)
	Session._lost_pad = [false, false]


func test_a_gamepad_can_move_to_the_other_player() -> void:
	_use(PAD, RIGHT)
	while Session.schemes[0].type == PAD:
		Session.cycle_scheme(0, 1)
	check_equal(Session.claim_pad(0), 1, "player 1 put it down, so player 2 gets it")
