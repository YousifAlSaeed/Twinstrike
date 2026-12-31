extends Node2D
## Measures how late sound, picture and button presses are on this computer, and saves it for every
## fight to come. First everybody taps to a beat they can only hear, then on notes they can only see.
## One or two people can do it at the same time. See TapTest for what the numbers mean.

enum Step { INTRO, HEAR, SEE, RESULT }

const BPM := 98.0                 ## at 100, a beat is a whole number of frames on a 60 Hz screen, and rounding would add up
const LAST_BEAT := 46.0           ## give up waiting for taps here
const FIRST_NOTE := 3             ## in the second part the notes need time to come down
const KEYBOARD := -1
const NOBODY := -2
const IN_STEP_MS := 8.0           ## smaller differences between sound and picture aren't worth mentioning

const CARD := Vector2(500, 560)
const CARD_AT: Array[Vector2] = [Vector2(48, 230), Vector2(1372, 230)]
const LINE_Y := 640.0
const PIXELS_PER_BEAT := 190.0

var _step: Step = Step.INTRO
var _tests: Array[TapTest] = [TapTest.new(), TapTest.new()]
var _devices: Array[int] = [NOBODY, NOBODY]       ## per player: KEYBOARD, a gamepad's number, or NOBODY
var _guests: Dictionary[int, int] = {}            ## devices nobody had, and the player who picked them up
var _pulled: Dictionary = {}                      ## triggers that are down, so that one pull is one tap
var _flash: Array[float] = [0.0, 0.0]
var _next_step_in: float = -1.0
var _time: float = 0.0
var _chart := Chart.new()

@onready var _menu: MenuList = $Menu
@onready var _clock: BeatManager = $BeatManager
@onready var _music: AudioStreamPlayer = $Music
@onready var _backdrop: ShaderMaterial = ($Backdrop as ColorRect).material


func _ready() -> void:
	_chart.bpm = BPM
	_clock.is_raw = true
	for player in 2:
		var scheme := Session.schemes[player]
		if not scheme.is_cpu():
			_devices[player] = KEYBOARD if scheme.is_keyboard() else scheme.device
	_menu.chosen.connect(_on_chosen)
	_show_intro()


# --- steps

func _show_intro() -> void:
	_step = Step.INTRO
	_stop()
	var rows := [[&"start", "START"]]
	if Settings.sound_delay_ms != 0.0 or Settings.press_delay_p1_ms != 0.0 or Settings.press_delay_p2_ms != 0.0:
		rows.append([&"reset", "BACK TO ZERO"])
	rows.append([&"back", "BACK"])
	_menu.show()
	_menu.position = Vector2(960, 800)
	_menu.open(rows)


func _begin(step: Step) -> void:
	_step = step
	_next_step_in = -1.0
	_menu.hide()
	if step == Step.HEAR:
		_tests = [TapTest.new(), TapTest.new()]
		_guests.clear()
	_music.volume_db = 0.0 if step == Step.HEAR else -80.0  # silent, but it still drives the clock
	_clock.start(_music, _chart)


func _stop() -> void:
	_clock.stop()
	_music.stop()


func _show_result() -> void:
	_step = Step.RESULT
	_stop()
	var rows := [[&"start", "TRY AGAIN"], [&"back", "BACK"]]
	if not _usable().is_empty():
		rows = [[&"save", "SAVE"], [&"start", "TRY AGAIN"], [&"intro", "CANCEL"]]
	_menu.show()
	_menu.position = Vector2(960, 860)
	_menu.open(rows, 1.0)  # people may still be tapping


func _usable() -> Array[TapTest]:
	return _tests.filter(func(test: TapTest) -> bool: return test.is_usable())


func _sound_delay_ms() -> float:
	var usable := _usable()
	return usable.reduce(func(sum: float, test: TapTest) -> float: return sum + test.sound_delay_ms(), 0.0) / maxi(1, usable.size())


func _save() -> void:
	var usable := _usable()
	Settings.sound_delay_ms = 0.0
	Settings.nudge("sound_delay_ms", roundf(_sound_delay_ms()))
	for player in 2:
		var test := _tests[player]
		if not test.is_usable():
			if not test.is_untouched():
				continue  # they took part, but too unevenly to tell: they keep what they had
			test = usable[0]  # nobody was here, and the one person there is may play on either side
		var key := "press_delay_p%d_ms" % (player + 1)
		Settings.set(key, 0.0)
		Settings.nudge(key, roundf(test.press_delay_ms()))
	Settings.calibrated_on = Time.get_date_string_from_system()
	Settings.commit()


func _on_chosen(id: StringName) -> void:
	match id:
		&"start": _begin(Step.HEAR)
		&"save":
			_save()
			Session.go_to(Session.TITLE)
		&"reset":
			Settings.sound_delay_ms = 0.0
			Settings.press_delay_p1_ms = 0.0
			Settings.press_delay_p2_ms = 0.0
			Settings.calibrated_on = ""
			Settings.commit()
			_show_intro()
		&"intro": _show_intro()
		&"back": Session.go_to(Session.TITLE)


func _process(delta: float) -> void:
	_time += delta
	for player in 2:
		_flash[player] = maxf(0.0, _flash[player] - delta * 6.0)
	_backdrop.set_shader_parameter("beat", _time * 0.5)  # nothing on screen may give the beat away
	_backdrop.set_shader_parameter("energy", 0.25)
	if _is_testing():
		if _next_step_in >= 0.0:
			_next_step_in -= delta
			if _next_step_in < 0.0:
				_advance()
		elif _is_row_complete() or _clock.song_beat >= LAST_BEAT or not _clock.is_running:
			_next_step_in = 1.4 if _step == Step.HEAR else 0.5
			_stop()
	queue_redraw()


func _advance() -> void:
	if _step == Step.HEAR and _tests.any(func(test: TapTest) -> bool: return test.count(TapTest.Row.HEARD) > TapTest.WARM_UP):
		_begin(Step.SEE)
	else:
		_show_result()


func _is_testing() -> bool:
	return _step == Step.HEAR or _step == Step.SEE


func _row() -> TapTest.Row:
	return TapTest.Row.HEARD if _step == Step.HEAR else TapTest.Row.SEEN


## Done when everybody who takes part has tapped often enough.
func _is_row_complete() -> bool:
	var taking_part := _tests.filter(func(test: TapTest) -> bool: return not test.is_untouched())
	return not taking_part.is_empty() and taking_part.all(func(test: TapTest) -> bool: return test.is_done(_row()))


# --- taps

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		if _is_new_pull(event as InputEventJoypadMotion):
			_tap(event)
		return
	if not event.is_pressed() or event.is_echo() or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if event.is_action("ui_cancel") and (event is InputEventKey or _is_menu_open()) or _is_pad_menu_button(event):
		get_viewport().set_input_as_handled()
		if _is_testing() or _step == Step.RESULT:
			_show_intro()
		elif not _is_pad_menu_button(event):
			Session.go_to(Session.TITLE)
		return
	_tap(event)


## The two triggers are the Warden's outer buttons, but they arrive as positions, not as presses.
func _is_new_pull(event: InputEventJoypadMotion) -> bool:
	if not ControlScheme.PAD_WARDEN_AXES.has(event.axis):
		return false
	var trigger := Vector2i(event.device, event.axis)
	var was_down: bool = _pulled.get(trigger, false)
	_pulled[trigger] = event.axis_value >= (PlayerInput.TRIGGER_OFF if was_down else PlayerInput.TRIGGER_ON)
	return _pulled[trigger] and not was_down


func _tap(event: InputEvent) -> void:
	if not _is_testing() or not _clock.is_running:
		return
	var player := _player_of(event)
	if player < 0 or _tests[player].is_done(_row()):
		return
	_flash[player] = 1.0
	_tests[player].add(_row(), TapTest.after_beat_ms(_clock.input_time(player), _chart.sec_per_beat))


## B is one of the buttons people tap with, so it only goes back while a menu is there and listening.
func _is_menu_open() -> bool:
	return not _is_testing() and not _menu.is_locked()


func _is_pad_menu_button(event: InputEvent) -> bool:
	return event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]


## Whose tap is this? Two people on one keyboard have half each, otherwise a whole device is one person's.
func _player_of(event: InputEvent) -> int:
	var device := KEYBOARD if event is InputEventKey else event.device
	if _guests.has(device):
		return _guests[device]
	var owners := [0, 1].filter(func(p: int) -> bool: return _devices[p] == device)
	if owners.size() == 1:
		return owners[0]
	for player: int in owners:
		var type := Session.schemes[player].type
		if (event as InputEventKey).physical_keycode in ControlScheme.KEYS[type][0] + ControlScheme.KEYS[type][1] + ControlScheme.LINK_KEYS[type]:
			return player
	if owners.is_empty():
		for player in 2:  # someone picked up something nobody had: it's theirs if a side is still free
			if _tests[player].is_untouched():
				_guests[device] = player   # next to the device this side already has, not instead of it
				return player
	return -1


# --- drawing

func _draw() -> void:
	VectorFont.draw(self, "CALIBRATE", Vector2(960, 92), 62.0, Palette.hot(Palette.TEXT, 1.2))
	match _step:
		Step.INTRO: _draw_intro()
		Step.HEAR: _draw_step("1  LISTEN", ["PRESS ANY OF YOUR BUTTONS", "ON EVERY BEAT YOU HEAR"], Palette.STRIKER)
		Step.SEE: _draw_step("2  LOOK", ["PRESS WHEN THE NOTE TOUCHES THE LINE.", "THERE IS NO SOUND THIS TIME"], Palette.WARDEN)
		Step.RESULT: _draw_result()
	for player in 2:
		_draw_card(player)


func _text(line: String, y: float, size: float, color: Color) -> void:
	VectorFont.draw(self, line, Vector2(960, y), size, color, HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_intro() -> void:
	_text("EVERY SCREEN, SPEAKER AND GAMEPAD IS A LITTLE LATE.", 190.0, 22.0, Palette.TEXT)
	for i in 4:
		_text([
			"THIS MEASURES HOW MUCH ON YOURS,", "AND THE GAME REMEMBERS IT.",
			"USE THE SCREEN, SPEAKERS OR HEADPHONES", "AND BUTTONS YOU WILL PLAY WITH."][i], 300.0 + i * 44.0 + (16.0 if i > 1 else 0.0), 19.0, Palette.DIM.lightened(0.25))
	_text("SOUND DELAY %+d MS" % roundi(Settings.sound_delay_ms), 566.0, 24.0, Palette.hot(Palette.WINDOW, 1.2))
	if Settings.calibrated_on.is_empty():
		_text("NOT CALIBRATED YET", 616.0, 17.0, Palette.DIM.lightened(0.2))
	else:
		_text("LAST DONE ON %s" % Settings.calibrated_on, 616.0, 17.0, Palette.DIM.lightened(0.2))
		_text("DO IT AGAIN IF YOU CHANGE ANY OF THEM", 652.0, 17.0, Palette.DIM.lightened(0.2))


func _draw_step(title: String, lines: Array, color: Color) -> void:
	_text(title, 330.0, 54.0, Palette.hot(color, 1.4))
	for i in lines.size():
		_text(lines[i], 430.0 + i * 46.0, 22.0, Palette.TEXT)
	if _next_step_in >= 0.0:
		_text("GOOD. NOW WITH YOUR EYES" if _step == Step.HEAR else "DONE", 620.0, 26.0, Palette.hot(Palette.SAFE, 1.2))
	else:
		_text("THE FIRST %d ARE FOR WARMING UP" % TapTest.WARM_UP, 560.0, 17.0, Palette.DIM.lightened(0.2))
	_text("ESC OR START: STOP", 1010.0, 16.0, Palette.DIM)


func _draw_result() -> void:
	if _usable().is_empty():
		_text("THAT WAS TOO UNEVEN TO BE SURE", 330.0, 30.0, Palette.hot(Palette.DANGER, 1.2))
		_text("TAKE YOUR TIME: PRESS ONCE ON EVERY BEAT,", 420.0, 20.0, Palette.TEXT)
		_text("AND ONCE FOR EVERY NOTE", 462.0, 20.0, Palette.TEXT)
		return
	var sound := roundi(_sound_delay_ms())
	_text("SOUND DELAY", 300.0, 22.0, Palette.DIM.lightened(0.25))
	_text("%+d MS" % sound, 370.0, 62.0, Palette.hot(Palette.WINDOW, 1.3))
	var meaning := "SOUND AND PICTURE ARE IN STEP"
	if absi(sound) >= IN_STEP_MS:
		meaning = "THE SOUND COMES AFTER THE PICTURE" if sound > 0 else "THE PICTURE COMES AFTER THE SOUND"
	_text(meaning, 450.0, 19.0, Palette.TEXT)
	_text("SAVE IT, AND THE GAME LINES EVERYTHING UP", 560.0, 18.0, Palette.DIM.lightened(0.25))
	_text("YOU CAN FINE-TUNE IT UNDER OPTIONS", 600.0, 18.0, Palette.DIM.lightened(0.25))


func _draw_card(player: int) -> void:
	var area := Rect2(CARD_AT[player], CARD)
	var middle := area.get_center().x
	var top := area.position.y
	var test := _tests[player]
	var is_free := _devices[player] == NOBODY
	UiArt.panel(self, area, Palette.DIM if is_free else Palette.TEXT)
	VectorFont.draw(self, "PLAYER %d" % (player + 1), Vector2(middle, top + 46), 32.0, Palette.DIM if is_free else Palette.TEXT)
	var on_what := "KEYBOARD" if _devices[player] == KEYBOARD else "GAMEPAD %d" % (_devices[player] + 1)
	if is_free:
		on_what = "SOMEONE ELSE? TAP ALONG"
	elif _devices[0] == KEYBOARD and _devices[1] == KEYBOARD:
		on_what = Session.schemes[player].title()
	VectorFont.draw(self, on_what, Vector2(middle, top + 88), 17.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	match _step:
		Step.INTRO:
			VectorFont.draw(self, "PRESS DELAY", Vector2(middle, top + 240), 18.0, Palette.DIM.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
			VectorFont.draw(self, "%+d MS" % roundi(Settings.press_delay_ms(player)), Vector2(middle, top + 296), 44.0, Palette.hot(Palette.WINDOW, 1.2))
			VectorFont.draw(self, "BOTH OF YOU CAN DO THIS", Vector2(middle, top + 420), 16.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
			VectorFont.draw(self, "AT THE SAME TIME", Vector2(middle, top + 454), 16.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		Step.HEAR: _draw_pips(test, Vector2(middle, top + 320.0), _flash[player])
		Step.SEE:
			_draw_lane(area, middle, player)
			_draw_pips(test, Vector2(middle, area.end.y - 42.0), _flash[player])
		Step.RESULT: _draw_taps(test, area)


## One light for every tap that is wanted. The warm-up is the short row in front.
func _draw_pips(test: TapTest, at: Vector2, flash: float) -> void:
	var done := test.count(_row())
	var total := TapTest.WARM_UP + TapTest.WANTED
	for i in total:
		var x := at.x + (i - (total - 1) * 0.5) * 22.0 + (-7.0 if i < TapTest.WARM_UP else 7.0)
		var color := Color(Palette.STEEL, 0.9)
		if i < done:
			color = Palette.hot(Palette.DIM if i < TapTest.WARM_UP else Palette.SAFE, 1.2 + (flash if i == done - 1 else 0.0))
		draw_rect(Rect2(x - 7.0, at.y - 13.0, 14.0, 26.0), color)


## A single lane, as plain as possible. It moves at the same steady pace as the notes in a fight.
func _draw_lane(area: Rect2, middle: float, player: int) -> void:
	var top := area.position.y + 122.0
	draw_rect(Rect2(middle - 70.0, top, 140.0, LINE_Y + 46.0 - top), Color(Palette.INK.lerp(Palette.WARDEN, 0.08), 0.95))
	draw_line(Vector2(middle - 92.0, LINE_Y), Vector2(middle + 92.0, LINE_Y), Palette.hot(Color.WHITE, 1.3 + _flash[player]), 5.0)
	if not _clock.is_running:
		return
	for beat in range(maxi(FIRST_NOTE, floori(_clock.song_beat)), floori(_clock.song_beat) + 4):
		var y := LINE_Y - (beat - _clock.song_beat) * PIXELS_PER_BEAT
		if y > top + 24.0 and y < LINE_Y + 34.0:
			draw_set_transform(Vector2(middle, y))
			draw_rect(Rect2(-54.0, -7.0, 108.0, 14.0), Palette.hot(Palette.WARDEN, 1.5))
			draw_set_transform(Vector2.ZERO)


func _draw_taps(test: TapTest, area: Rect2) -> void:
	var middle := area.get_center().x
	var top := area.position.y
	if test.is_untouched():
		VectorFont.draw(self, "DIDN'T TAKE PART", Vector2(middle, top + 260), 19.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		return
	if test.is_usable():
		VectorFont.draw(self, "PRESS DELAY", Vector2(middle, top + 150), 18.0, Palette.DIM.lightened(0.25), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		VectorFont.draw(self, "%+d MS" % roundi(test.press_delay_ms()), Vector2(middle, top + 200), 44.0, Palette.hot(Palette.WINDOW, 1.3))
	else:
		VectorFont.draw(self, "TOO UNEVEN", Vector2(middle, top + 180), 26.0, Palette.hot(Palette.DANGER, 1.2))
	for row: TapTest.Row in [TapTest.Row.HEARD, TapTest.Row.SEEN]:
		var y := top + 320.0 + row * 130.0
		var color := Palette.STRIKER if row == TapTest.Row.HEARD else Palette.WARDEN
		VectorFont.draw(self, "WHAT YOU HEARD" if row == TapTest.Row.HEARD else "WHAT YOU SAW", Vector2(area.position.x + 40.0, y - 44.0), 14.0, Palette.role(Role.STRIKER if row == TapTest.Row.HEARD else Role.WARDEN), HORIZONTAL_ALIGNMENT_LEFT, 0.13)
		if test.counted(row).is_empty():
			continue
		VectorFont.draw(self, "GIVE OR TAKE %d MS" % roundi(test.spread_ms(row)), Vector2(area.end.x - 40.0, y - 44.0), 14.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_RIGHT, 0.13)
		# Every tap is a tick, the bright one is the answer. The long line in the middle is the beat itself.
		draw_rect(Rect2(area.position.x + 40.0, y - 2.0, area.size.x - 80.0, 4.0), Color(Palette.STEEL, 0.9))
		draw_line(Vector2(_tick_x(area, 0.0), y - 24.0), Vector2(_tick_x(area, 0.0), y + 24.0), Palette.DIM, 3.0)
		for tap: float in test.counted(row):
			draw_line(Vector2(_tick_x(area, tap), y - 13.0), Vector2(_tick_x(area, tap), y + 13.0), Color(color, 0.55), 3.0)
		draw_line(Vector2(_tick_x(area, test.delay_ms(row)), y - 24.0), Vector2(_tick_x(area, test.delay_ms(row)), y + 24.0), Palette.hot(color, 1.7), 5.0)


## Where a tap this many milliseconds after the beat goes on the ruler, which runs from -120 to 300.
func _tick_x(area: Rect2, after_ms: float) -> float:
	return area.position.x + 40.0 + (area.size.x - 80.0) * clampf((after_ms + 120.0) / 420.0, 0.0, 1.0)
