extends TestSuite
## The arithmetic behind the calibration screen, and the screen itself with a robot tapping.

const SPB := 60.0 / 98.0


## Taps by someone whose sound, picture and button are late by this many milliseconds, and who
## presses `habit` ms after what they notice.
func _person(sound: float, picture: float, button: float, habit: float, scatter: float = 8.0, seed_value: int = 3) -> TapTest:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var test := TapTest.new()
	for i in TapTest.WARM_UP + TapTest.WANTED:
		for row: TapTest.Row in [TapTest.Row.HEARD, TapTest.Row.SEEN]:
			var late := (sound if row == TapTest.Row.HEARD else picture) + button + habit + rng.randfn(0.0, scatter)
			test.add(row, TapTest.after_beat_ms(i * SPB + late / 1000.0, SPB))
	return test


func test_delays_are_told_apart() -> void:
	for setup: Array in [[0, 0, 0, 0], [180, 15, 8, -12], [20, 90, 12, 10], [300, 30, 20, -40], [5, 20, 5, -25]]:
		var test := _person(setup[0], setup[1], setup[2], setup[3])
		check(test.is_usable(), "steady taps are enough")
		check_near(test.sound_delay_ms(), setup[0] - setup[1], "sound behind picture, for %s" % [setup], 6.0)
		check_near(test.press_delay_ms(), setup[1] + setup[2] + setup[3], "press delay, for %s" % [setup], 6.0)


## The point of it all: with the measured values in the settings, someone who plays by ear and someone
## who plays by eye are both judged as being right on the beat, and the picture matches the sound.
func test_measured_values_put_everything_on_the_beat() -> void:
	for setup: Array in [[180.0, 15.0, 8.0, -12.0], [10.0, 90.0, 12.0, 10.0], [40.0, 40.0, 0.0, 0.0]]:
		var sound: float = setup[0]
		var picture: float = setup[1]
		var late: float = setup[2] + setup[3]
		var test := _person(sound, picture, setup[2], setup[3], 0.0)
		var sound_delay := test.sound_delay_ms()
		var press_delay := test.press_delay_ms()
		# The clock shows (what the sound card plays) - sound_delay. A beat reaches the ears `sound` ms after
		# the sound card played it, and the eyes `picture` ms after the clock showed it.
		var by_ear := sound + late - sound_delay - press_delay
		var by_eye := picture + late - press_delay
		check_near(by_ear, 0.0, "playing by ear, for %s" % [setup], 0.01)
		check_near(by_eye, 0.0, "playing by eye, for %s" % [setup], 0.01)
		check_near(picture + sound_delay, sound, "picture and sound arrive together, for %s" % [setup], 0.01)


func test_wild_taps_give_no_answer() -> void:
	check(not _person(0, 0, 0, 0, 120.0).is_usable(), "taps all over the place are refused")
	var few := TapTest.new()
	for i in 8:
		few.add(TapTest.Row.HEARD, 10.0)
		few.add(TapTest.Row.SEEN, 10.0)
	check(not few.is_usable(), "so are too few of them")
	var slips := _person(50.0, 10.0, 0.0, 0.0, 4.0)
	slips._taps[0][6] = 400.0
	slips._taps[0][9] = -100.0
	check(slips.is_usable(), "two slips are forgiven")
	check_near(slips.sound_delay_ms(), 40.0, "and don't move the answer", 5.0)


func test_robot_calibrates_both_players() -> void:
	var saved := await _run_screen({ 0: 34.0, 1: -20.0 }, 150.0)
	check_near(saved[0], 150.0, "sound delay", 4.0)
	check_near(saved[1], 34.0, "press delay of player 1", 4.0)
	check_near(saved[2], -20.0, "press delay of player 2", 4.0)


func test_one_person_sets_both_sides() -> void:
	var saved := await _run_screen({ 1: 25.0 }, 60.0)
	check_near(saved[0], 60.0, "sound delay", 4.0)
	check_near(saved[1], 25.0, "the side nobody used gets it too", 4.0)
	check_near(saved[2], 25.0, "press delay of the side that was used", 4.0)


## Two people took part and one of them was all over the place. They must not get the other one's value.
func test_an_uneven_player_keeps_their_value() -> void:
	Settings.press_delay_p1_ms = 12.0
	var screen := _open_screen()
	screen._tests = [_person(60.0, 0.0, 90.0, 0.0, 120.0), _person(60.0, 0.0, 25.0, 0.0)] as Array[TapTest]
	screen._save()
	check_near(Settings.press_delay_p1_ms, 12.0, "too uneven to tell")
	check_near(Settings.press_delay_p2_ms, 25.0, "the steady one is saved", 5.0)
	check_near(Settings.sound_delay_ms, 60.0, "and so is the sound delay", 6.0)
	Settings.sound_delay_ms = 0.0
	Settings.press_delay_p1_ms = 0.0
	Settings.press_delay_p2_ms = 0.0
	Settings.calibrated_on = ""
	screen.free()


func test_a_trigger_pull_is_one_tap() -> void:
	var screen := _open_screen()
	screen._devices = [0, 1] as Array[int]
	screen._on_chosen(&"start")
	for pull: float in [0.1, 0.7, 0.9, 1.0, 0.6, 0.0, 0.8]:
		var event := InputEventJoypadMotion.new()
		event.device = 1
		event.axis = JOY_AXIS_TRIGGER_RIGHT
		event.axis_value = pull
		screen._input(event)
	check_equal(screen._tests[1].count(TapTest.Row.HEARD), 2, "two pulls")
	check(screen._tests[0].is_untouched(), "and only for the player who has that gamepad")
	screen.free()


func test_stopping_changes_nothing() -> void:
	Settings.sound_delay_ms = 33.0
	var screen := _open_screen()
	screen._on_chosen(&"start")
	screen._input(_key(KEY_A))
	screen._input(_key(KEY_ESCAPE))
	check_equal(screen._step, 0, "Esc goes back to the start")
	check_near(Settings.sound_delay_ms, 33.0, "nothing was saved")
	Settings.sound_delay_ms = 0.0
	screen.free()


func test_b_goes_back_but_not_while_tapping() -> void:
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	Session.last_request = ""
	var screen := _open_screen()
	screen._devices = [0, 1] as Array[int]
	screen._on_chosen(&"start")
	screen._input(b)
	check_equal(screen._step, 1, "here it is a tap")
	check_equal(screen._tests[0].count(TapTest.Row.HEARD), 1, "and it counts")
	screen._show_result()
	screen._input(b)
	check_equal(screen._step, 3, "one tap too many doesn't close the result")
	screen._menu._locked_for = 0.0
	screen._input(b)
	check_equal(screen._step, 0, "a later one does")
	check_equal(Session.last_request, "", "one page at a time")
	screen._menu._locked_for = 0.0
	screen._input(b)
	check_equal(Session.last_request, Session.TITLE, "then it leaves")
	screen.free()


func _open_screen() -> Node2D:
	Session.schemes = [ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)]
	Session.is_pinned = true
	var screen: Node2D = (load(Session.CALIBRATE) as PackedScene).instantiate()
	add_child(screen)
	screen._clock.set_process(false)
	return screen


## Taps through the whole screen. `late` is each player's press delay. Returns the three saved settings.
func _run_screen(late: Dictionary, sound: float) -> Array[float]:
	var screen := _open_screen()
	screen._on_chosen(&"start")
	var keys := [KEY_S, KEY_K]
	for row in 2:
		var hearing := row == 0
		for beat in range(3, 26):
			var taps: Array = late.keys()
			taps.sort_custom(func(a: int, b: int) -> bool: return late[a] < late[b])
			for player: int in taps:
				screen._clock.move_to(beat * SPB + (late[player] + (sound if hearing else 0.0)) / 1000.0)
				screen._input(_key(keys[player]))
		screen._process(0.01)
		screen._process(2.0)
		screen._clock.set_process(false)
	check_equal(screen._step, 3, "it ends with a result")
	screen._on_chosen(&"save")
	var saved: Array[float] = [Settings.sound_delay_ms, Settings.press_delay_p1_ms, Settings.press_delay_p2_ms]
	check(not Settings.calibrated_on.is_empty(), "it remembers the date")
	Settings.sound_delay_ms = 0.0
	Settings.press_delay_p1_ms = 0.0
	Settings.press_delay_p2_ms = 0.0
	Settings.calibrated_on = ""
	screen.free()
	return saved


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event
