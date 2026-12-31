extends OnlineSuite
## The pages on the way to a partner at another computer. The game's own Online is one side here, and `guest` or
## `host` from OnlineSuite is the partner. Nothing goes further than this computer.

const LEFT := ControlScheme.Type.KEYBOARD_LEFT
const RIGHT := ControlScheme.Type.KEYBOARD_RIGHT
const ONLINE := ControlScheme.Type.ONLINE


func _title() -> Title:
	Session.last_request = ""
	Session.song_path = Session.SONGS[1]
	Session.start_phase = 0
	Session.schemes = [ControlScheme.create(LEFT), ControlScheme.create(RIGHT)]
	var title: Title = (load(Session.TITLE) as PackedScene).instantiate()
	add_child(title)
	return title


func _put_away(title: Title) -> void:
	title.free()
	Online.leave()
	_hang_up()
	Session.schemes = [ControlScheme.create(LEFT), ControlScheme.create(RIGHT)]
	Session.start_phase = 0
	Settings.no_fail = false
	await _wait(0.1)


func _rows(title: Title) -> Array:
	return title._menu._rows.map(func(row: Dictionary) -> StringName: return row.id)


func _tap(code: Key, letter: String = "", with_control: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
	event.ctrl_pressed = with_control
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame


func _host_with_a_guest(title: Title) -> bool:
	port = BadLine.free_port()
	title._open_online()
	Online.host(HERE, port)
	guest = _new_online()
	guest.join(HERE, port)
	return await _until(func() -> bool: return Online.is_linked() and guest.is_linked())


func test_typing_an_address() -> void:
	Settings.last_host = "old-computer"
	var title := _title()
	title._on_chosen(&"online")
	check_equal(title._menu.selected_id(), &"join", "whoever joined before probably joins again")
	title._on_chosen(&"join")
	check_equal(title._address, "old-computer", "the last address is still there")
	await _wait(0.2)
	await _tap(KEY_BACKSPACE)
	check_equal(title._address, "old-compute", "backspace takes a letter away")
	await _tap(KEY_BACKSPACE, "", true)
	check_equal(title._address, "", "with Ctrl all of them")
	title._on_chosen(&"call")
	check_equal(Online.state, Online.State.OFF, "there is nobody to call without an address")
	for letter in "My-PC.7":
		await _tap(OS.find_keycode_from_string(letter), letter)
	check_equal(title._address, "my-pc.7", "letters, digits, dots and dashes can be typed")
	for letter in "/_:é ":
		title._type(_letter(letter))
	check_equal(title._address, "my-pc.7", "nothing else can")
	check_equal(title._page, Title.Page.JOIN, "typing does nothing else in the menu")
	title._menu.selected = 1
	title._set_address("")
	check_equal(title._menu.selected_id(), &"paste", "after pasting nothing one can try again")
	title._set_address(" 100.64.1.2\n")
	check_equal([title._address, title._menu.selected_id()], ["100.64.1.2", &"call"], "after pasting an address Enter joins")
	await _tap(KEY_ESCAPE)
	check_equal(title._page, Title.Page.ONLINE, "Escape goes back")
	Settings.last_host = ""
	await _put_away(title)


func _letter(letter: String) -> InputEventKey:
	var event := InputEventKey.new()
	event.unicode = letter.unicode_at(0)
	event.pressed = true
	return event


## The pointer is still on PASTE after a click there, and nobody holds a mouse perfectly still.
func test_a_mouse_that_trembles_after_paste() -> void:
	var title := _title()
	title._on_chosen(&"online")
	title._on_chosen(&"join")
	title._address = ""
	var paste := title._menu.global_position + Vector2(0, title._menu.row_height)
	await _wait(0.2)
	_point_at(title, paste)
	check_equal(title._menu.selected_id(), &"paste", "pointing at a row chooses it")
	title._set_address("100.64.1.2")
	_point_at(title, paste + Vector2(3, 2))
	check_equal(title._menu.selected_id(), &"call", "a small movement there doesn't take Enter away from JOIN")
	_point_at(title, paste + Vector2(0, title._menu.row_height))
	check_equal(title._menu.selected_id(), &"back", "moving to another row does")
	_point_at(title, paste + Vector2(900, 0))
	_point_at(title, paste)
	check_equal(title._menu.selected_id(), &"paste", "and so does coming back")
	await _put_away(title)


func _point_at(title: Title, at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	title._menu._unhandled_input(event)


func test_the_whole_way_in_with_the_keyboard() -> void:
	host = _new_online()
	host.host(HERE)
	if not host.state == Online.State.HOSTING:
		check(false, "the usual port is free")
		return
	var title := _title()
	title._on_chosen(&"online")
	title._on_chosen(&"join")
	title._address = ""
	await _wait(0.2)
	for letter in HERE:
		await _tap(OS.find_keycode_from_string(letter), letter)
	await _tap(KEY_ENTER)
	check_equal(title._page, Title.Page.WAIT, "Enter calls")
	check(await _until(func() -> bool: return title._page == Title.Page.LOBBY), "and then there is the lobby")
	check_equal(Settings.last_host, HERE, "the address is remembered")
	check_equal([Session.schemes[0].type, Session.schemes[1].type], [ONLINE, ControlScheme.Type.KEYBOARD_BOTH], "the guest is player 2, with the whole keyboard")
	check_equal(_rows(title), [&"waiting", &"player_2", &"back"], "the guest can't pick the level or start")

	Session.song_path = Session.SONGS[2]  # the host shares this computer's session in this test
	Session.start_phase = 3
	host.share_lobby()
	Session.start_phase = 0
	check(await _until(func() -> bool: return title._level == 2 and Session.start_phase == 3), "the guest sees what the host picks")
	Settings.last_host = ""
	host.leave()
	check(await _until(func() -> bool: return title._page == Title.Page.ONLINE), "when the host leaves, the lobby closes")
	check_equal(Online.notice, Online.MESSAGES[Online.End.LEFT], "and it says why")
	check(Session.schemes[0].is_here() and Session.schemes[1].is_here(), "nobody is left behind as an online partner")
	await _put_away(title)


func test_the_hosts_lobby() -> void:
	var title := _title()
	check(await _host_with_a_guest(title), "a guest comes in")
	check_equal(title._page, Title.Page.LOBBY, "the lobby opens")
	check_equal([Session.schemes[0].type, Session.schemes[1].type], [ControlScheme.Type.KEYBOARD_BOTH, ONLINE], "the host is player 1")
	check(await _until(func() -> bool: return guest.song == 1), "the guest hears which level it is")
	title._on_adjusted(&"level", 1)
	title._on_adjusted(&"start_at", 1)
	check(await _until(func() -> bool: return guest.song == 2 and guest.part == 1), "and about every change")
	Settings.no_fail = true
	Online.share_lobby()
	check(await _until(func() -> bool: return guest.no_fail), "no-fail is the host's choice")

	var called := [0]
	guest.fight_called.connect(func() -> void: called[0] += 1)
	title._on_chosen(&"start")
	check(await _until(func() -> bool: return called[0] == 1 and Session.last_request == Session.BATTLE), "start takes both into the fight")
	Settings.no_fail = false
	check(Session.no_fail(), "changing the setting now changes nothing: it was agreed")

	guest.leave()
	check(await _until(func() -> bool: return title._page == Title.Page.ONLINE), "when the guest leaves, the lobby closes")
	check(not Session.no_fail(), "and the own setting counts again")
	await _put_away(title)


func test_a_gamepad_takes_the_only_seat_here() -> void:
	var title := _title()
	check(await _host_with_a_guest(title), "a guest comes in")
	var event := InputEventJoypadButton.new()
	event.device = 4
	event.button_index = JOY_BUTTON_X
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	await get_tree().process_frame
	check_equal(Session.schemes[0].type, ControlScheme.Type.GAMEPAD, "pressing a button moves this person to the gamepad")
	check_equal(Session.schemes[1].type, ONLINE, "never into the partner's seat")
	for step in 8:
		title._on_adjusted(&"player_1", 1)
		check(Session.schemes[0].is_here() and not Session.schemes[0].is_cpu(), "a person stays a person (%s)" % Session.schemes[0].title())
		check_equal(Session.schemes[1].type, ONLINE, "and the partner stays the partner")
	await _put_away(title)


func test_cancelling() -> void:
	port = BadLine.free_port()
	var title := _title()
	title._open_online()
	Online.host(HERE, port)
	check_equal(title._page, Title.Page.WAIT, "a host waits")
	title._go_back()
	check_equal([title._page, Online.state], [Title.Page.ONLINE, Online.State.OFF], "and can stop waiting")
	Online.join(HERE, port)
	check_equal(title._page, Title.Page.WAIT, "a guest waits for an answer")
	title._go_back()
	check_equal([title._page, Online.state], [Title.Page.ONLINE, Online.State.OFF], "and can stop too")
	Online.host("")
	check_equal(title._page, Title.Page.ONLINE, "without Tailscale it stays where it is")
	check_equal(Online.notice, Online.MESSAGES[Online.End.NO_TAILSCALE], "and says why")
	title._go_back()
	check_equal([title._page, Online.notice], [Title.Page.MAIN, ""], "leaving the page forgets the message")
	await _put_away(title)


func test_the_page_notices_that_tailscale_was_turned_on() -> void:
	var title := _title()
	title._open_online()
	var really := title._has_tailscale
	title._has_tailscale = not really  # as if somebody had just changed it
	check(await _until(func() -> bool: return title._has_tailscale == really, Title.LOOK_EVERY + 1.0), "it looks again by itself")
	Online.host("")
	title._look_for_tailscale()
	check_equal(Online.notice.is_empty(), really, "the message that it is off goes away when it is on")
	await _put_away(title)


func _fight_with_a_guest(title: Title) -> Battle:
	check(await _host_with_a_guest(title), "a guest comes in")
	title._on_chosen(&"start")
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	return battle


func test_the_lost_screen_forgets_old_messages() -> void:
	var title := _title()
	var battle := await _fight_with_a_guest(title)
	battle.menu.show_pause()
	battle.menu.notice = "YOUR PARTNER PAUSED"
	battle.menu.show_severed(0.5, "ADVICE")
	check_equal(battle.menu.notice, "", "which is not said again when the fight is lost")
	battle.state = Battle.State.SEVERED
	Online.ready_came.emit()
	check_equal(battle.menu.notice, "", "and a late answer to the pause changes nothing")
	battle.free()
	await _put_away(title)


## The partner paused just before the end, and doesn't come back.
func test_nobody_has_to_wait_for_ever_at_the_end() -> void:
	var title := _title()
	var battle := await _fight_with_a_guest(title)
	var called := [0]
	guest.lobby_called.connect(func() -> void: called[0] += 1)
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	battle._finish()
	battle._unhandled_input(escape)
	await _wait(0.3)
	check_equal(called[0], 0, "a press at the very end doesn't throw the results away")
	await _wait(1.0)
	battle._unhandled_input(escape)
	check(await _until(func() -> bool: return called[0] == 1 and Session.last_request == Session.TITLE), "after a while Escape takes both to the lobby")
	battle.free()
	await _put_away(title)


## Changes scenes for real, so this test steps out of the way first.
func test_a_partner_who_leaves_while_the_screen_goes_dark() -> void:
	var title := _title()
	check(await _host_with_a_guest(title), "a guest comes in")
	var tests := get_tree().current_scene
	get_tree().current_scene = null  # so that the tests stay
	Session.is_pinned = false
	title._on_chosen(&"start")
	check(Session._is_changing, "the fight is on its way")
	Online._fail(Online.End.LEFT)
	title.free()
	check(await _until(func() -> bool: return get_tree().current_scene != null and not Session._is_changing), "the scene changes")
	var scene := get_tree().current_scene
	Session.is_pinned = true
	check(scene is Title and scene._page == Title.Page.ONLINE, "to the online page, not to a fight without a partner (%s)" % scene.name)
	check_equal(Online.notice, Online.MESSAGES[Online.End.LEFT], "which says what happened")
	scene.free()
	get_tree().current_scene = tests
	Online.leave()
	_hang_up()
	Session.schemes = [ControlScheme.create(LEFT), ControlScheme.create(RIGHT)]
	await _wait(Session.FADE + 0.1)


func test_results_with_and_without_the_partner() -> void:
	var title := _title()
	check(await _host_with_a_guest(title), "a guest comes in")
	var player := { "score": 1000, "best_combo": 10, "counts": [50, 4, 3, 2], "striker": 0.8, "warden": 0.7, "mastery": 0.75, "error_ms": 20.0, "is_cpu": false, "is_here": true }
	Session.result = {
		"id": "test_online", "title": "Test", "boss": "TEST", "won": true, "rank": "B", "value": 0.8, "cpu": "", "is_online": true,
		"link_score": 0.8, "parts": { "opened": 0.5, "cleared": 0.5, "twins": 0.5, "resonance": 0.5, "swaps": 0.5 },
		"best_link_combo": 20, "overkill": 0.0, "players": [player.duplicate(true), player.duplicate(true)], "no_fail": false,
	}
	Session.result.players[1].is_here = false
	Session.result.players[1].error_ms = -60.0
	var results: ResultsScreen = (load(Session.RESULTS) as PackedScene).instantiate()
	add_child(results)
	var rows := func() -> Array: return results._rows().map(func(row: Array) -> StringName: return row[0])
	check_equal(rows.call(), [&"again", &"levels", &"timing"], "they can go on together")
	Settings.press_delay_p1_ms = 0.0
	Settings.press_delay_p2_ms = 0.0
	results._on_chosen(&"timing")
	check_equal([Settings.press_delay_p1_ms, Settings.press_delay_p2_ms], [20.0, 20.0], "only this computer's player gets their timing fixed")
	Settings.press_delay_p1_ms = 0.0
	Settings.press_delay_p2_ms = 0.0

	var called := [0]
	guest.fight_called.connect(func() -> void: called[0] += 1)
	Session.last_request = ""
	results._on_chosen(&"again")
	check(await _until(func() -> bool: return called[0] == 1 and Session.last_request == Session.BATTLE), "again takes both along")
	guest.leave()
	check(await _until(func() -> bool: return not Online.is_linked()), "the partner leaves")
	check_equal(rows.call(), [&"levels"], "then the results stay, but there is no again")
	results._on_chosen(&"levels")
	check(not Session.opens_lobby, "and no lobby to go back to")
	results.free()
	await _put_away(title)
