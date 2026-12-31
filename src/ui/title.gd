class_name Title
extends Node2D
## The title screen and the pages behind it: the lobby (which level, who plays on what, a live test of
## every button), the options and changing buttons, a guide to the notes, and the way to a partner on another computer.

enum Page { MAIN, LOBBY, GUIDE, OPTIONS, BUTTONS, WARNING, ONLINE, JOIN, WAIT }

const CARD := Vector2(500, 424)
const CARD_AT: Array[Vector2] = [Vector2(48, 340), Vector2(1372, 340)]
const PICTURE := Rect2(110, 270, 800, 500)   ## of the gamepad or keyboard, on the page for changing buttons
const LEVEL_CARD := Rect2(615, 176, 690, 262)
const LOBBY_HELP := 800.0          ## how wide a line of help can be in the lobby
const TAB_SIZE := Vector2(236, 56)
const TABS_AT := Vector2(960, 330)  ## the middle of the row of tabs
const TAB_KEYS := { KEY_Q: -1, KEY_E: 1 }
const TAB_BUTTONS := { JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1 }
const KEYBOARD := -1               ## stands for the keyboard and mouse where a gamepad's number is expected
const LOOK_EVERY := 1.0             ## seconds between two looks whether Tailscale is on
const ASK_SECONDS := 5.0           ## how long the page for changing buttons waits for the new one
const RANK_COLORS := { "S": Palette.WINDOW, "A": Palette.SAFE, "B": Palette.WARDEN, "C": Palette.RESONANCE, "D": Palette.STATIC }

const LOOP := [
	["parry", "1  THE WARDEN PARRIES", "A WINDOW OPENS"],
	["window", "2  THE STRIKER'S LANES TURN GOLD", "HITS COUNT X2, X3, X4"],
	["finisher", "3  A FINISHER CASHES IT IN", "MISS, AND IT IS LOST"],
	["heavy", "4  A CHARGED HEAVY IS A BREAKER", "NOW EVERY BLOCK IS A PARRY"],
]

## [what to draw, name, what to do]. See _draw_guide().
const GUIDE_STRIKER := [
	["strike", "STRIKE", "HIT IT ON THE BEAT"],
	["heavy", "HEAVY", "A BIG HIT IN GOLD. FULL CHARGE: BREAKER"],
	["finisher", "FINISHER", "CASHES IN THE WINDOW FOR ITS FULL WORTH"],
	["drill", "DRILL", "HOLD IT DOWN TO THE END"],
]
const GUIDE_WARDEN := [
	["block", "BLOCK", "STOP THE ATTACK"],
	["parry", "PARRY", "HIT IT CLEAN: THE STRIKER GETS A WINDOW"],
	["redirect", "REDIRECT", "CATCH IT, THEN THROW IT BACK"],
	["brace", "BRACE", "HOLD THE BEAM BACK TO THE END"],
]
const GUIDE_BOTH := [
	["cover", "COVER", "THE RIM IS YOUR PARTNER'S COLOUR: SAVE THEM"],
	["resonance", "RESONANCE", "BOTH HOLD TO THE END. SCORE AND DAMAGE GO UP"],
	["swap", "ROLE SWAP", "YOU TRADE JOBS ON THIS LINE. %s"],
	["link", "LINK%s", "BOTH PRESS IT ON BEAT 1 TO SWAP EARLY"],
]

const HELP := {
	&"duo": "TWO PEOPLE ON ONE COMPUTER: GAMEPADS, OR HALF THE KEYBOARD EACH",
	&"solo": "NOBODY AROUND? THE COMPUTER TAKES THE OTHER SIDE",
	&"online": "WITH SOMEONE AT ANOTHER COMPUTER. YOU BOTH NEED TAILSCALE",
	&"host": "YOUR COMPUTER WAITS, YOUR PARTNER JOINS. YOU PICK THE LEVEL",
	&"join": "YOUR PARTNER HOSTS. YOU NEED THEIR ADDRESS OR COMPUTER NAME",
	&"copy": "THEN PASTE IT INTO A MESSAGE TO YOUR PARTNER",
	&"waiting": "TRY YOUR BUTTONS. THE HOST PICKS THE LEVEL AND STARTS",
	&"guide": "THE RULES AND EVERY NOTE ON ONE PAGE",
	&"options": "GAME, DISPLAY, AUDIO, CONTROLS AND CALIBRATION",
	&"warn_calibrate": "TAP TO A BEAT YOU HEAR, THEN ON NOTES YOU SEE. AFTER THAT YOU GO ON TO PLAY",
	&"warn_skip": "THE GAME ASKS AGAIN WHEN YOU START IT NEXT TIME",
	&"warn_never": "CALIBRATION IS IN THE OPTIONS WHENEVER YOU WANT IT",
	&"quit": "SEE YOU NEXT TIME",
	&"start": "HOLD IT DOWN. A SHORT TAP ONLY TESTS YOUR BUTTON",
	&"start_at": "START LATER IN THE SONG TO PRACTISE. THAT GIVES NO RANK AND NO RECORD",
	&"player_1": "WHAT PLAYER 1 PLAYS ON. LEFT AND RIGHT TO CHANGE",
	&"player_2": "WHAT PLAYER 2 PLAYS ON. LEFT AND RIGHT TO CHANGE",
	&"side": "TRADE PLACES WITH THE CPU. THE SONG SWAPS YOU ANYWAY",
}

var _page: Page = Page.MAIN
var _tab: OptionsList.Tab = OptionsList.Tab.GAME             ## which part of the options is open
var _pointed_tab: int = -1           ## the tab under the mouse, or -1
var _layout: StringName = &"gamepad" ## whose buttons are being changed, see OptionsList.LAYOUTS
var _asking: StringName = &""        ## the row that waits for its new button, or empty
var _ask_time: float = 0.0           ## seconds until it stops waiting
var _wanted: StringName = &""        ## what they chose before the warning about calibration came up
var _time: float = 0.0
var _beat: float = 0.0
var _device: int = KEYBOARD          ## what was used last
var _levels: Array[Dictionary] = []  ## see Chart.peek()
var _best: Dictionary = {}          ## the record of the chosen level, empty if there is none
var _level: int = 0
var _address: String = ""            ## what is typed on the join page
var _has_tailscale: bool = false
var _next_look: float = 0.0         ## when to look again whether Tailscale is on
var _copied_for: float = 0.0        ## seconds that COPIED is still shown

@onready var _menu: MenuList = $Menu
@onready var _inputs: Array[PlayerInput] = [$Input1, $Input2]
@onready var _backdrop: ShaderMaterial = ($Backdrop as ColorRect).material
@onready var _music: AudioStreamPlayer = $Music


func _ready() -> void:
	_menu.chosen.connect(_on_chosen)
	_menu.adjusted.connect(_on_adjusted)
	for path: String in Session.SONGS:
		_levels.append(Chart.peek(path))
	_level = maxi(0, Session.SONGS.find(Session.song_path))
	Online.changed.connect(_on_online_changed)
	if Online.is_linked():
		_take_hosts_level()
	elif not Online.notice.is_empty():
		_open_online()
	if _page == Page.MAIN:
		_open(Page.LOBBY if Session.opens_lobby or Online.is_linked() else Page.MAIN)
	Session.opens_lobby = false
	if Session.opens_online and _page == Page.MAIN:
		_open_online()
	Session.opens_online = false
	if Session.opens_calibration and _page == Page.MAIN:
		_open_tab(OptionsList.Tab.CALIBRATION)
	Session.opens_calibration = false
	_music.finished.connect(_music.play)
	_play_music()


## The chosen level's own music, heard through a wall.
func _play_music() -> void:
	_backdrop.set_shader_parameter("hall", _levels[_level].hall)
	_music.stream = load(_levels[_level].music)
	_music.play()


func _open(page: Page, start_at: int = 0) -> void:
	_page = page
	_menu.width = 900.0 if page == Page.OPTIONS else 690.0  # sound cards have long names
	match page:
		Page.MAIN:
			_menu.position = Vector2(960, 490)
			_menu.open([
				[&"duo", "TWO PLAYERS"],
				[&"solo", "PLAY WITH CPU"],
				[&"online", "PLAY ONLINE"],
				[&"guide", "HOW TO PLAY"],
				[&"options", "OPTIONS"],
				[&"quit", "QUIT"],
			], 0.15, start_at)
		Page.LOBBY:
			_best = Records.best(_levels[_level].id, Session.is_solo())
			if Online.is_linked() and not Online.is_host:
				_menu.position = Vector2(960, 506)
				_menu.open([
					[&"waiting", "WAITING FOR THE HOST"],
					[&"player_2", "YOU PLAY ON", func() -> String: return Session.schemes[1].title()],
					[&"back", "LEAVE"],
				], 0.15, start_at)
				_menu.hold_row = &"waiting"  # people try their buttons here
				return
			var rows := [
				[&"start", "HOLD TO START"],
				[&"level", "LEVEL", func() -> String: return _levels[_level].boss],
				[&"start_at", "START AT", func() -> String: return _levels[_level].phases[Session.start_phase] if Session.start_phase > 0 else "THE BEGINNING"],
			]
			if Session.is_solo():
				var me := 1 if Session.schemes[0].is_cpu() else 0
				rows.append([&"player_%d" % (me + 1), "YOU PLAY ON", func() -> String: return Session.schemes[me].title()])
				rows.append([&"side", "YOU START AS", func() -> String: return Role.title(_first_role(me))])
				rows.append([&"skill", "CPU PARTNER", func() -> String: return BotPlayer.SKILLS[Settings.cpu_skill].title])
			elif Online.is_linked():
				rows.append([&"player_1", "YOU PLAY ON", func() -> String: return Session.schemes[0].title()])
			else:
				for player in 2:
					rows.append([&"player_%d" % (player + 1), "PLAYER %d" % (player + 1), func() -> String: return Session.schemes[player].title()])
			rows.append([&"back", "LEAVE" if Online.is_linked() else "BACK"])
			_menu.position = Vector2(960, 506)
			_menu.open(rows, 0.15, start_at)
			_menu.hold_row = &"start"
		Page.GUIDE:
			_menu.position = Vector2(960, 1018)
			_menu.open([[&"back", "BACK"]])
		Page.ONLINE:
			_menu.position = Vector2(960, 560)
			_menu.open([[&"host", "HOST A GAME"], [&"join", "JOIN A GAME"], [&"back", "BACK"]], 0.15, start_at)
		Page.JOIN:
			_menu.position = Vector2(960, 640)
			_menu.open([[&"call", "JOIN"], [&"paste", "PASTE"], [&"back", "BACK"]], 0.15, start_at)
		Page.WAIT:
			_menu.position = Vector2(960, 720)
			_menu.open([[&"copy", "COPY THE ADDRESS"], [&"back", "CANCEL"]] if Online.is_host else [[&"back", "CANCEL"]])
		Page.OPTIONS:
			_menu.position = Vector2(960, 430)
			_menu.open(OptionsList.rows(_tab) + [[&"back", "BACK"]], 0.15, start_at)
		Page.BUTTONS:
			_menu.position = Vector2(1410, 236)
			_menu.open(_button_rows(), 0.15, start_at)
			_menu.wait_for_release()
		Page.WARNING:
			_menu.position = Vector2(960, 620)
			_menu.open([[&"warn_calibrate", "CALIBRATE NOW"], [&"warn_skip", "NOT NOW"], [&"warn_never", "DON'T ASK AGAIN"]])


func _open_tab(tab: OptionsList.Tab, start_at: int = 0) -> void:
	_tab = tab
	_open(Page.OPTIONS, start_at)
	_menu.wait_for_release()  # whoever still holds left or right meant the tab before


func _process(delta: float) -> void:
	_time += delta
	_copied_for = maxf(0.0, _copied_for - delta)
	for i in 2:
		if _inputs[i].scheme != Session.schemes[i]:
			_inputs[i].release_all()
			_inputs[i].scheme = Session.schemes[i]
	_beat = (_music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * _levels[_level].bpm / 60.0
	_backdrop.set_shader_parameter("beat", _beat)
	_backdrop.set_shader_parameter("pulse", _pulse() * 0.6 * Settings.flash_scale())
	_backdrop.set_shader_parameter("flash", Settings.flash_scale())
	_backdrop.set_shader_parameter("energy", 0.45)
	if _page == Page.ONLINE and _time >= _next_look:
		_look_for_tailscale()
	if not _asking.is_empty():
		_ask_time -= delta
		if _ask_time <= 0.0:
			_stop_asking()
	queue_redraw()


func _pulse() -> float:
	return pow(1.0 - fposmod(_beat, 1.0), 2.0)


func _input(event: InputEvent) -> void:
	var is_trigger: bool = event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value >= PlayerInput.TRIGGER_ON
	if (event is InputEventJoypadButton and event.is_pressed()) or is_trigger:
		_device = event.device
		# In the lobby, a pad that nobody is using joins by pressing any button.
		var before := Session.schemes.duplicate()
		if _page == Page.LOBBY and Session.claim_pad(event.device) >= 0 and Session.schemes != before:
			Sfx.play("ui_ok")
			_open(Page.LOBBY, _menu.selected)
			_menu.lock(0.3)  # that press meant "I'm in", nothing else
	elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
		_device = KEYBOARD
	if not _asking.is_empty():
		_read_new_button(event)
	if _page == Page.JOIN and event is InputEventKey and event.is_pressed():
		_type(event as InputEventKey)


## B goes back, except in the lobby: there it is one of the buttons people are trying out.
func _unhandled_input(event: InputEvent) -> void:
	if _page == Page.OPTIONS:
		_read_tabs(event)
	if _page == Page.MAIN or not event.is_action_pressed("ui_cancel"):
		return
	if _page == Page.LOBBY and event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	Sfx.play("ui_move")
	_go_back()


## The two buttons next to the tabs, or a click on one. Left and right are taken: they change a value.
func _read_tabs(event: InputEvent) -> void:
	var tab: int = _tab
	if event is InputEventMouse:
		_pointed_tab = _tab_at((make_input_local(event) as InputEventMouse).position)
		if event is InputEventMouseButton and event.is_pressed() and event.button_index == MOUSE_BUTTON_LEFT and _pointed_tab >= 0:
			tab = _pointed_tab
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		tab += TAB_KEYS.get(event.physical_keycode, 0)
	elif event is InputEventJoypadButton and event.is_pressed():
		tab += TAB_BUTTONS.get(event.button_index, 0)
	if tab != _tab:
		get_viewport().set_input_as_handled()
		Sfx.play("ui_move")
		_open_tab(posmod(tab, OptionsList.Tab.size()) as OptionsList.Tab)


func _tab_area(tab: int) -> Rect2:
	return Rect2(TABS_AT + Vector2((tab - OptionsList.Tab.size() * 0.5) * TAB_SIZE.x, -TAB_SIZE.y * 0.5), TAB_SIZE)


func _tab_at(point: Vector2) -> int:
	for tab: int in OptionsList.Tab.values():
		if _tab_area(tab).has_point(point):
			return tab
	return -1


func _on_chosen(id: StringName) -> void:
	if id in [&"duo", &"solo", &"online"] and _should_warn():
		_wanted = id
		_open(Page.WARNING)
		return
	if id.begins_with("bind_"):
		_asking = id
		_ask_time = ASK_SECONDS
		_menu.lock(ASK_SECONDS + 1.0)
		return
	if OptionsList.LAYOUTS.has(id):
		_layout = id
		_open(Page.BUTTONS)
		return
	match id:
		&"warn_calibrate":
			Session.has_warned = true
			_go_on_after_calibration()
			Session.go_to(Session.CALIBRATE)
		&"warn_skip", &"warn_never":
			Session.has_warned = true
			Settings.skip_calibration_warning = id == &"warn_never"
			Settings.commit()
			_on_chosen(_wanted)
		&"duo":
			Session.start_duo()
			_open(Page.LOBBY)
		&"solo":
			Session.start_solo(_device)
			_open(Page.LOBBY)
		&"start":
			Settings.last_song = Session.song_path
			Settings.commit()
			if Online.is_linked():
				Online.call_fight(Session.start_phase)
			else:
				Session.go_to(Session.BATTLE)
		&"online": _open_online()
		&"host": Online.host()
		&"join":
			_address = Online.clean(Settings.last_host)
			_open(Page.JOIN)
		&"paste": _set_address(DisplayServer.clipboard_get())
		&"call":
			if not _address.is_empty():
				Settings.last_host = _address
				Settings.commit()
				Online.join(_address)
		&"copy":
			DisplayServer.clipboard_set(Online.address)
			_copied_for = 2.0
		&"guide": _open(Page.GUIDE)
		&"calibrate":
			Session.opens_calibration = _page == Page.OPTIONS  # come back to where it was started
			Session.go_to(Session.CALIBRATE)
		&"options": _open_tab(OptionsList.Tab.GAME)
		&"back": _go_back()
		&"quit":
			_music.stop()
			await get_tree().create_timer(0.15).timeout  # lets the sound card finish, or Godot logs an error on the way out
			get_tree().quit()


func _go_back() -> void:
	match _page:
		Page.LOBBY when Online.is_linked(): Online.leave()  # and _on_online_changed() opens the page before
		Page.LOBBY: _open(Page.MAIN, 1 if Session.is_solo() else 0)
		Page.ONLINE:
			Online.notice = ""
			_open(Page.MAIN, 2)
		Page.JOIN: _open(Page.ONLINE, 1)
		Page.WAIT: Online.leave()
		Page.GUIDE: _open(Page.MAIN, 3)
		Page.OPTIONS: _open(Page.MAIN, 4)
		Page.BUTTONS: _open_tab(OptionsList.Tab.CONTROLS, OptionsList.LAYOUTS.keys().find(_layout))
		Page.WARNING: _open(Page.MAIN, [&"duo", &"solo", &"online"].find(_wanted))


func _on_adjusted(id: StringName, direction: int) -> void:
	match id:
		&"level": _choose_level(posmod(_level + direction, _levels.size()))
		&"start_at": Session.start_phase = posmod(Session.start_phase + direction, _levels[_level].phases.size())
		&"player_1": Session.cycle_scheme(0, direction)
		&"player_2": Session.cycle_scheme(1, direction)
		&"side":
			Session.schemes.reverse()
			_open(Page.LOBBY, _menu.selected)
		&"layout":
			ControlScheme.pick(_layout_type(), posmod(ControlScheme.picked(_layout_type()) + direction, ControlScheme.Preset.size()) as ControlScheme.Preset)
			_open(Page.BUTTONS, _menu.selected)
		&"shared":
			ControlScheme.share(_layout_type(), not ControlScheme.is_shared(_layout_type()))
			_open(Page.BUTTONS)
			_menu.selected = _menu.find(&"shared")
		&"skill": Settings.cpu_skill = posmod(Settings.cpu_skill + direction, BotPlayer.SKILLS.size())
		_: OptionsList.adjust(id, direction, _device)
	Settings.commit()
	if Online.is_linked():
		Online.share_lobby()


# --- calibrated yet?

func _should_warn() -> bool:
	return Settings.calibrated_on.is_empty() and not Settings.skip_calibration_warning and not Session.has_warned


## Whoever calibrates because of the warning wanted to play, so that is where they come back to.
func _go_on_after_calibration() -> void:
	match _wanted:
		&"duo": Session.start_duo()
		&"solo": Session.start_solo(_device)
	Session.opens_lobby = _wanted != &"online"
	Session.opens_online = _wanted == &"online"


# --- changing buttons

func _layout_type() -> ControlScheme.Type:
	return OptionsList.LAYOUTS[_layout][0]


## The scheme that knows how the buttons of this page are called. For a gamepad that depends on whose it is.
func _hands(type: ControlScheme.Type) -> ControlScheme:
	var pads := Input.get_connected_joypads()
	return ControlScheme.create(type, _device if _device != KEYBOARD else pads[0] if not pads.is_empty() else 0)


func _button_rows() -> Array:
	var is_shared := ControlScheme.is_shared(_layout_type())
	var rows := [[&"layout", "LAYOUT", OptionsList.preset_name.bind(_layout_type()), MenuList.Kind.ONE_BY_ONE]]
	for part: int in [Role.STRIKER, ControlScheme.LINK] if is_shared else [Role.STRIKER, Role.WARDEN, ControlScheme.LINK]:
		for lane in 4 if part != ControlScheme.LINK else 1:
			var id := StringName("bind_%d_%d" % [part, lane])
			var label := "LINK" if part == ControlScheme.LINK else "%s %d" % ["LANE" if is_shared else Role.title(part), lane + 1]
			rows.append([id, label, _button_name.bind(id, part, lane), MenuList.Kind.PICK])
	rows.append([&"shared", "AFTER A SWAP", func() -> String: return "SAME BUTTONS" if ControlScheme.is_shared(_layout_type()) else "OTHER BUTTONS", MenuList.Kind.ONE_BY_ONE])
	return rows + [[&"back", "BACK"]]


func _button_name(id: StringName, part: int, lane: int) -> String:
	if id == _asking:
		return "PRESS A BUTTON  %d" % ceili(_ask_time) if _layout == &"gamepad" else "PRESS A KEY  %d" % ceili(_ask_time)
	var hands := _hands(_layout_type())
	return hands.link_label() if part == ControlScheme.LINK else hands.button_label(part, lane)


## The next press goes to the row that was chosen. Esc, Start or a click changes nothing, and while the page
## waits no press does what it normally does in a menu.
func _read_new_button(event: InputEvent) -> void:
	var input := -1
	if event is InputEventKey:
		if event.keycode == KEY_F11:
			return
		if event.is_pressed() and not event.is_echo():
			input = event.physical_keycode
	elif event is InputEventJoypadButton:
		if event.is_pressed():
			input = event.button_index
	elif event is InputEventJoypadMotion:
		if event.axis in ControlScheme.TRIGGER_AXES and event.axis_value >= PlayerInput.TRIGGER_ON:
			input = ControlScheme.TRIGGER + event.axis
	elif event is InputEventMouseButton:
		input = KEY_ESCAPE if event.is_pressed() else -1
	else:
		return
	get_viewport().set_input_as_handled()
	if input < 0:
		return
	var is_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if event is InputEventMouseButton or (event is InputEventKey and event.physical_keycode == KEY_ESCAPE) or (is_pad and input in ControlScheme.RESERVED_BUTTONS):
		_stop_asking()
	elif is_pad == (_layout == &"gamepad") and ControlScheme.is_allowed(_layout_type(), input):
		var place := _asking.split("_")
		ControlScheme.bind(_layout_type(), place[1].to_int(), place[2].to_int(), input)
		Settings.commit()
		Sfx.play("ui_ok")
		_stop_asking()


func _stop_asking() -> void:
	_asking = &""
	_open(Page.BUTTONS, _menu.selected)


# --- online

func _open_online() -> void:
	_look_for_tailscale()
	Session.start_duo()  # whoever was the partner before is not here any more
	_open(Page.ONLINE, 0 if Online.is_host or Settings.last_host.is_empty() else 1)


## Again and again while the page is open: people read here that it is off, and go and turn it on.
func _look_for_tailscale() -> void:
	_next_look = _time + LOOK_EVERY
	_has_tailscale = not Online.tailscale_address().is_empty()
	if _has_tailscale and Online.notice == Online.MESSAGES[Online.End.NO_TAILSCALE]:
		Online.notice = ""


func _on_online_changed() -> void:
	match Online.state:
		Online.State.HOSTING, Online.State.JOINING:
			_open(Page.WAIT)
		Online.State.LINKED:
			if _page != Page.LOBBY:
				Session.start_online(Online.me(), _device)
				_take_hosts_level()
				_open(Page.LOBBY)
				Sfx.play("ui_ok")
			else:
				_take_hosts_level()
		Online.State.OFF:
			if _page == Page.WAIT or _page == Page.LOBBY or _page == Page.JOIN:
				_open_online()


func _take_hosts_level() -> void:
	if not Online.is_host:
		_choose_level(Online.song)
		Session.start_phase = Online.part


## The keyboard writes into the address. A gamepad can only pick the one that was used last time.
func _type(key: InputEventKey) -> void:
	if key.keycode == KEY_BACKSPACE:
		_set_address("" if key.ctrl_pressed else _address.left(-1))
	elif key.keycode == KEY_V and key.is_command_or_control_pressed():
		_set_address(DisplayServer.clipboard_get())
	elif key.unicode > 32:
		_set_address(_address + String.chr(key.unicode))


## Whatever row was chosen before, Enter joins now, as it says at the bottom of the page.
func _set_address(text: String) -> void:
	_address = Online.clean(text)
	if not _address.is_empty():
		_menu.selected = 0


func _choose_level(index: int) -> void:
	if index == _level:
		return
	_level = index
	Session.song_path = Session.SONGS[index]
	Session.start_phase = 0
	_best = Records.best(_levels[_level].id, Session.is_solo())
	_play_music()


# --- drawing

func _draw() -> void:
	match _page:
		Page.MAIN:
			_draw_logo(Vector2(960, 210), 150.0)
			VectorFont.draw(self, "ONE STRIKES. ONE GUARDS. THEN YOU SWAP.", Vector2(960, 366), 24.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.12)
			_draw_help(980.0)
		Page.LOBBY:
			_draw_logo(Vector2(960, 84), 64.0)
			_draw_level(LEVEL_CARD)
			for player in 2:
				_draw_card(player)
			_draw_help(924.0)
			VectorFont.draw(self, "GOT A GAMEPAD? PRESS ANY BUTTON TO JOIN", Vector2(960, 1010), 17.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		Page.ONLINE: _draw_online()
		Page.JOIN: _draw_join()
		Page.WAIT: _draw_wait()
		Page.GUIDE:
			_draw_guide()
		Page.OPTIONS:
			_draw_logo(Vector2(960, 160), 110.0)
			_draw_tabs()
			_draw_help(980.0)
		Page.BUTTONS: _draw_buttons()
		Page.WARNING: _draw_warning()


## The open tab stands on the line, the others hang back. The buttons that switch are at both ends, by the
## name they have on whatever was used last.
func _draw_tabs() -> void:
	var line := TABS_AT.y + TAB_SIZE.y * 0.5
	var half := OptionsList.Tab.size() * TAB_SIZE.x * 0.5
	for tab: int in OptionsList.Tab.values():
		var area := _tab_area(tab).grow_individual(-4.0, 0.0, -4.0, 0.0)
		var is_open := tab == _tab
		draw_rect(area, Color(Palette.INK.lerp(Palette.WARDEN, 0.20), 0.94) if is_open else Color(Palette.PANEL, 0.90))
		if is_open:
			draw_line(area.position, area.position + Vector2(area.size.x, 0), Palette.hot(Palette.TEXT, 1.2), 5.0)
		VectorFont.draw(self, OptionsList.Tab.keys()[tab], area.get_center(), 19.0, Palette.TEXT if is_open or tab == _pointed_tab else Palette.DIM)
	draw_line(Vector2(TABS_AT.x - half, line), Vector2(TABS_AT.x + half, line), Palette.hot(Palette.TEXT, 1.0), 3.0)
	var hands := _hands(ControlScheme.Type.KEYBOARD_LEFT if _device == KEYBOARD else ControlScheme.Type.GAMEPAD)
	var buttons := TAB_KEYS.keys() if _device == KEYBOARD else TAB_BUTTONS.keys()
	for side in 2:
		var at := TABS_AT + Vector2((half + 48.0) * (side * 2 - 1), 0)
		var cap := Rect2(at - Vector2(30, 23), Vector2(60, 46))
		draw_rect(cap, Color(Palette.PANEL, 0.90))
		draw_rect(cap, Palette.DIM, false, 2.0)
		VectorFont.draw(self, hands.input_label(buttons[side]), at, 19.0, Palette.TEXT)


func _draw_buttons() -> void:
	_line(OptionsList.LAYOUTS[_layout][1], 110.0, 54.0, Palette.hot(Palette.TEXT, 1.2))
	var hands := _hands(_layout_type())
	DeviceArt.draw(self, hands, PICTURE.get_center(), PICTURE.size)
	var legend := Vector2(PICTURE.get_center().x, PICTURE.end.y + 70.0)
	if hands.keeps_hands():
		VectorFont.draw(self, "1 TO 4 ARE YOUR LANES, IN BOTH ROLES", legend, 19.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	else:
		for role in 2:
			VectorFont.draw(self, "LANES AS %s" % Role.title(role), legend + Vector2(-200.0 + 400.0 * role, 0), 19.0, Palette.hot(Palette.role(role), 1.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	VectorFont.draw(self, "LINK: %s" % hands.link_label(), legend + Vector2(0, 44), 19.0, Palette.hot(Palette.RESONANCE, 1.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	if not _asking.is_empty():
		_line("ESC OR START: LEAVE IT AS IT IS", 980.0, 19.0)
	elif _menu.selected_id().begins_with("bind_"):
		_line("A BUTTON THAT IS IN USE TRADES PLACES WITH THIS ONE", 980.0, 19.0)
	else:
		_draw_help(980.0)


func _draw_warning() -> void:
	_draw_logo(Vector2(960, 140), 100.0)
	_line("YOU HAVEN'T CALIBRATED YET", 320.0, 40.0, Palette.hot(Palette.WINDOW, 1.2))
	_line("EVERY SCREEN, SPEAKER AND GAMEPAD IS A LITTLE LATE.", 410.0, 21.0)
	_line("UNTIL THE GAME KNOWS HOW MUCH, GOOD HITS CAN COUNT AS MISSES.", 454.0, 21.0)
	_line("IT TAKES HALF A MINUTE, AND ONLY ONCE.", 498.0, 21.0)
	_draw_help(980.0)


func _draw_help(y: float) -> void:
	var id := _menu.selected_id()
	var text: String = HELP.get(id, OptionsList.HELP.get(id, ""))
	match id:
		&"skill": text = BotPlayer.SKILLS[Settings.cpu_skill].about
		&"level": text = _levels[_level].about
		&"layout": text = OptionsList.preset_help(_layout_type())
	var lines := _help_lines(text)
	for i in lines.size():
		_line(lines[i], y + (i - (lines.size() - 1) * 0.5) * 32.0, 19.0)


## In the lobby there is only room between the two gamepads, so a long line is broken after its first sentence.
func _help_lines(text: String) -> PackedStringArray:
	if _page != Page.LOBBY or VectorFont.width(text, 19.0) <= LOBBY_HELP or not text.contains(". "):
		return [text]
	return [text.get_slice(". ", 0) + ".", text.substr(text.find(". ") + 2)]


func _draw_level(area: Rect2) -> void:
	var level := _levels[_level]
	var middle := area.get_center().x
	var top := area.position.y
	UiArt.panel(self, area, Palette.WINDOW)
	VectorFont.draw(self, "LEVEL %d OF %d" % [_level + 1, _levels.size()], Vector2(middle, top + 34), 15.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.14)
	VectorFont.draw(self, level.boss, Vector2(middle, top + 84), 48.0, Palette.hot(Palette.TEXT, 1.2))
	VectorFont.draw(self, level.title, Vector2(middle, top + 130), 20.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	var seconds := roundi(level.seconds)
	@warning_ignore("integer_division")
	VectorFont.draw(self, "%d BPM     %d:%02d     HOW HARD" % [level.bpm, seconds / 60, seconds % 60], Vector2(middle - 70.0, top + 172), 16.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	for i in 5:
		var at := Vector2(middle + 134.0 + i * 24.0, top + 172)
		var pip := PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)])
		draw_colored_polygon(pip, Palette.hot(Palette.STRIKER, 1.3) if i < level.difficulty else Color(Palette.STEEL, 0.9))
	var best := _best
	var with := " WITH THE CPU" if Session.is_solo() else ""
	if best.is_empty():
		VectorFont.draw(self, "LEARN BOTH ROLES HERE. YOU CAN'T LOSE" if _levels[_level].is_lesson else "NOT BEATEN YET" + with, Vector2(middle, top + 220), 17.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	else:
		var line := "BEST%s: %s   LINK SCORE %d%%" % [with, best.rank, roundi(best.link_score * 100.0)]
		VectorFont.draw(self, line, Vector2(middle, top + 220), 19.0, Palette.hot(RANK_COLORS.get(best.rank, Palette.TEXT), 1.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_logo(at: Vector2, size: float) -> void:
	var twin := VectorFont.width("TWIN", size)
	var gap := size * 0.30
	var total := twin + gap + VectorFont.width("STRIKE", size)
	var left := at.x - total * 0.5
	var glow := 1.25 + 0.4 * _pulse()
	VectorFont.draw(self, "TWIN", Vector2(left, at.y), size, Palette.hot(Palette.STRIKER, glow), HORIZONTAL_ALIGNMENT_LEFT, 0.14, 6.0)
	VectorFont.draw(self, "STRIKE", Vector2(left + twin + gap, at.y), size, Palette.hot(Palette.WARDEN, glow), HORIZONTAL_ALIGNMENT_LEFT, 0.14, 6.0)
	# One cable under both words, orange meeting blue, with a pulse that runs along it every two beats.
	var y := at.y + size * 0.72
	var middle := left + twin + gap * 0.5
	draw_line(Vector2(left, y), Vector2(middle, y), Palette.hot(Palette.STRIKER, 1.2), 5.0)
	draw_line(Vector2(middle, y), Vector2(left + total, y), Palette.hot(Palette.WARDEN, 1.2), 5.0)
	var run := fposmod(_beat * 0.5, 1.0)
	draw_circle(Vector2(lerpf(left, left + total, run), y), 8.0, Palette.hot(Color.WHITE, 2.0))


func _draw_card(player: int) -> void:
	var scheme := Session.schemes[player]
	var area := Rect2(CARD_AT[player], CARD)
	var middle := area.get_center().x
	UiArt.panel(self, area, Palette.TEXT)
	if scheme.is_cpu():
		_draw_cpu_card(middle, area.position.y, player)
		return
	if not scheme.is_here():
		_draw_partner_card(middle, area.position.y, player)
		return
	VectorFont.draw(self, "YOU" if Session.is_alone() else "PLAYER %d" % (player + 1), Vector2(middle, area.position.y + 48), 34.0, Palette.TEXT)
	VectorFont.draw(self, "%s (%s)" % [scheme.title(), OptionsList.preset_name(scheme.type)], Vector2(middle, area.position.y + 94), 18.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	for role in 2:
		var y := area.position.y + (184.0 if role == Role.STRIKER else 290.0)
		VectorFont.draw(self, "WHEN YOU ARE THE %s" % Role.title(role), Vector2(middle, y - 38.0), 14.0, Palette.role(role), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		for lane in 4:
			UiArt.button(self, Vector2(middle + (lane - 1.5) * 102.0, y), role, scheme.button_label(role, lane), _inputs[player].held[role][lane])
	VectorFont.draw(self, "LINK: %s" % scheme.link_label(), Vector2(middle, area.position.y + 366), 19.0, Palette.hot(Palette.RESONANCE, 1.1), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	VectorFont.draw(self, "TRY YOUR BUTTONS NOW", Vector2(middle, area.position.y + 398), 13.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.14)
	DeviceArt.draw(self, scheme, Vector2(middle, area.end.y + 140.0), Vector2(CARD.x - 40.0, 220.0))


## Player 1 starts the song as the Striker, and every swap before the chosen part turns that around.
func _first_role(player: int) -> int:
	return player ^ (int(_levels[_level].swaps_before[Session.start_phase]) & 1)


func _draw_cpu_card(middle: float, top: float, player: int) -> void:
	VectorFont.draw(self, "CPU PARTNER", Vector2(middle, top + 48), 34.0, Palette.TEXT)
	VectorFont.draw(self, BotPlayer.SKILLS[Settings.cpu_skill].title, Vector2(middle, top + 98), 26.0, Palette.hot(Palette.RESONANCE, 1.3))
	for i in BotPlayer.SKILLS.size():
		draw_rect(Rect2(middle - 66.0 + i * 46.0, top + 122, 38, 7), Palette.hot(Palette.RESONANCE, 1.2) if i <= Settings.cpu_skill else Color(Palette.STEEL, 0.9))
	for lane in 4:
		var beat := floori(_beat) % int(_levels[_level].beats_per_bar)
		UiArt.button(self, Vector2(middle + (lane - 1.5) * 102.0, top + 206), player, "", lane == beat and _pulse() > 0.35)
	var lines := ["STARTS AS THE %s" % Role.title(_first_role(player)), "AND SWAPS ROLES WHEN YOU DO.", "WANT TO SWAP EARLY? PRESS LINK,", "IT ALWAYS AGREES"]
	for i in lines.size():
		VectorFont.draw(self, lines[i], Vector2(middle, top + 284 + i * 36), 16.0, Palette.TEXT if i == 0 else Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)


## A partner at another computer. Their buttons are their own business.
func _draw_partner_card(middle: float, top: float, player: int) -> void:
	VectorFont.draw(self, "YOUR PARTNER", Vector2(middle, top + 48), 34.0, Palette.TEXT)
	VectorFont.draw(self, "HOST" if player == 0 else "JOINED YOU", Vector2(middle, top + 98), 26.0, Palette.hot(Palette.RESONANCE, 1.3))
	for lane in 4:
		var beat := floori(_beat) % int(_levels[_level].beats_per_bar)
		UiArt.button(self, Vector2(middle + (lane - 1.5) * 102.0, top + 206), _first_role(player), "", lane == beat and _pulse() > 0.35)
	var lines := ["STARTS AS THE %s" % Role.title(_first_role(player)), "CONNECTED. MESSAGES TAKE %d MS" % roundi(Online.lag_ms())]
	if Online.no_fail and not _levels[_level].is_lesson:
		lines.append("NO-FAIL IS ON")
	for i in lines.size():
		VectorFont.draw(self, lines[i], Vector2(middle, top + 290 + i * 40), 16.0, Palette.TEXT if i == 0 else Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _line(text: String, y: float, size: float, color: Color = Palette.TEXT) -> void:
	VectorFont.draw(self, text, Vector2(960, y), size, color, HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_notice(y: float) -> void:
	_line(Online.notice, y, 20.0, Palette.hot(Palette.DANGER, 1.3))


func _draw_online() -> void:
	_draw_logo(Vector2(960, 140), 100.0)
	_line("PLAY WITH SOMEONE AT ANOTHER COMPUTER", 290.0, 28.0)
	_line("YOU BOTH NEED TAILSCALE, SIGNED IN TO THE SAME NETWORK", 344.0, 18.0, Palette.DIM.lightened(0.25))
	if _has_tailscale:
		_line("TAILSCALE IS ON", 384.0, 18.0, Palette.hot(Palette.SAFE, 1.1))
	else:
		_line("TAILSCALE IS OFF ON THIS COMPUTER", 384.0, 18.0, Palette.hot(Palette.WINDOW, 1.1))
	_draw_notice(470.0)
	_draw_help(980.0)


func _draw_join() -> void:
	_draw_logo(Vector2(960, 140), 100.0)
	_line("TYPE YOUR PARTNER'S ADDRESS OR COMPUTER NAME", 290.0, 28.0)
	_line("THEY SEE THE ADDRESS WHEN THEY HOST. IT STARTS WITH 100", 344.0, 18.0, Palette.DIM.lightened(0.25))
	var box := Rect2(460, 420, 1000, 110)
	UiArt.panel(self, box, Palette.WARDEN)
	var size := 46.0 * minf(1.0, 900.0 / maxf(1.0, VectorFont.width(_address, 46.0)))
	_line(_address, 475.0, size, Palette.hot(Palette.TEXT, 1.2))
	if fposmod(_time, 1.0) < 0.6:
		var x := 960.0 + VectorFont.width(_address, size) * 0.5 + 14.0
		draw_line(Vector2(x, 448), Vector2(x, 502), Palette.hot(Palette.WARDEN, 1.4), 4.0)
	_line("ENTER JOINS. CTRL+V PASTES", 980.0, 17.0, Palette.DIM.lightened(0.2))


func _draw_wait() -> void:
	_draw_logo(Vector2(960, 140), 100.0)
	if Online.is_host:
		_line("WAITING FOR YOUR PARTNER", 290.0, 34.0, Palette.hot(Palette.TEXT, 1.0 + 0.4 * _pulse()))
		_line("THEY CHOOSE JOIN A GAME AND TYPE THIS:", 360.0, 20.0, Palette.DIM.lightened(0.25))
		UiArt.panel(self, Rect2(460, 420, 1000, 130), Palette.WINDOW)
		_line(Online.address, 485.0, 62.0, Palette.hot(Palette.WINDOW, 1.3))
		_line("COPIED" if _copied_for > 0.0 else "THE NAME OF THIS COMPUTER IN TAILSCALE WORKS TOO", 600.0, 18.0, Palette.DIM.lightened(0.25))
	else:
		_line("CALLING", 330.0, 34.0, Palette.hot(Palette.TEXT, 1.0 + 0.4 * _pulse()))
		_line(Online.address, 440.0, 46.0 * minf(1.0, 1500.0 / maxf(1.0, VectorFont.width(Online.address, 46.0))), Palette.hot(Palette.WARDEN, 1.3))
	_draw_notice(650.0)
	_draw_help(980.0)


func _draw_guide() -> void:
	_draw_loop(Rect2(90, 36, 1740, 170))
	_draw_guide_group("STRIKER", Palette.STRIKER, GUIDE_STRIKER, Rect2(90, 232, 850, 408), Role.STRIKER)
	_draw_guide_group("WARDEN", Palette.WARDEN, GUIDE_WARDEN, Rect2(980, 232, 850, 408), Role.WARDEN)
	_draw_guide_group("BOTH OF YOU", Palette.RESONANCE, GUIDE_BOTH, Rect2(90, 666, 1740, 258), Role.STRIKER, 2)


## How a fight works, in four steps from left to right.
func _draw_loop(area: Rect2) -> void:
	UiArt.panel(self, area, Palette.WINDOW)
	var step := area.size.x / LOOP.size()
	for i in LOOP.size():
		var middle := Vector2(area.position.x + step * (i + 0.5), area.position.y + 52.0)
		_draw_guide_icon(LOOP[i][0], middle, Role.STRIKER)
		VectorFont.draw(self, LOOP[i][1], middle + Vector2(0, 56), 16.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		VectorFont.draw(self, LOOP[i][2], middle + Vector2(0, 88), 15.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		if i > 0:
			VectorFont.draw(self, ">", Vector2(area.position.x + step * i, middle.y), 26.0, Palette.DIM)


func _draw_guide_group(title: String, color: Color, rows: Array, area: Rect2, role: int, columns: int = 1) -> void:
	UiArt.panel(self, area, color)
	VectorFont.draw(self, title, area.position + Vector2(36, 42), 28.0, Palette.hot(color, 1.4), HORIZONTAL_ALIGNMENT_LEFT)
	@warning_ignore("integer_division")
	var per_column := rows.size() / columns
	for i in rows.size():
		@warning_ignore("integer_division")
		var column := i / per_column
		var y := area.position.y + 112.0 + (i % per_column) * 80.0
		var at := Vector2(area.position.x + 96.0 + column * 890.0, y)
		_draw_guide_icon(rows[i][0], at, role)
		var name: String = rows[i][1]
		var what: String = rows[i][2]
		match rows[i][0]:
			"link": name %= _link_names()
			"swap": what %= "SAME BUTTONS" if _here().all(func(scheme: ControlScheme) -> bool: return scheme.keeps_hands()) else "MOVE YOUR HANDS"
		VectorFont.draw(self, name, Vector2(at.x + 90.0, y - 14.0), 21.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		VectorFont.draw(self, what, Vector2(at.x + 90.0, y + 16.0), 17.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_LEFT, 0.13)


## What the people at this computer play on.
func _here() -> Array[ControlScheme]:
	return Session.schemes.filter(func(scheme: ControlScheme) -> bool: return scheme.is_here())


## The buttons that mean Link for them: "  SPACE, ENTER".
func _link_names() -> String:
	var names := []
	for scheme in _here():
		if scheme.link_label() not in names:
			names.append(scheme.link_label())
	return "" if names.is_empty() else "  (%s)" % ", ".join(names)


func _draw_guide_icon(icon: String, at: Vector2, role: int) -> void:
	draw_set_transform(at, 0.0, Vector2(0.92, 0.92))
	match icon:
		"strike", "block": NoteArt.tap(self, role, 1.0)
		"heavy": NoteArt.heavy(self, false, _time, 1.0)
		"finisher": NoteArt.finisher(self, true, false, _time, 1.0)
		"window":
			draw_rect(Rect2(-52, -30, 104, 60), Palette.fade(Palette.WINDOW, 0.45))
			for x: float in [-52.0, 52.0]:
				draw_line(Vector2(x, -30), Vector2(x, 30), Palette.hot(Palette.WINDOW, 1.4), 5.0)
			NoteArt.tap(self, Role.STRIKER, 1.0)
		"parry": NoteArt.parry(self, _time, 1.0)
		"redirect":
			draw_set_transform(at + Vector2(-26, 14), 0.0, Vector2(0.62, 0.62))
			NoteArt.redirect(self, false, 1.0)
			draw_set_transform(at + Vector2(26, -14), 0.0, Vector2(0.62, 0.62))
			NoteArt.redirect(self, true, 1.0)
		"drill", "brace", "resonance":
			var color := Palette.RESONANCE if icon == "resonance" else Palette.role(role)
			draw_rect(Rect2(-24, -38, 48, 46), Palette.fade(color, 0.45))
			for x: float in [-24.0, 24.0]:
				draw_line(Vector2(x, -38), Vector2(x, 8), Palette.hot(color, 1.2), 4.0)
			var note := ChartNote.new()
			note.role = role
			note.kind = { "drill": ChartNote.Kind.DRILL, "brace": ChartNote.Kind.BRACE, "resonance": ChartNote.Kind.RESONANCE }[icon]
			draw_set_transform(at + Vector2(0, 10), 0.0, Vector2(0.72, 0.72))
			NoteArt.hold_head(self, note, _time, 1.0)
		"cover":
			draw_set_transform(at + Vector2(0, -15), 0.0, Vector2(0.7, 0.7))
			NoteArt.cover(self, Role.STRIKER, 1.0)
			draw_set_transform(at + Vector2(0, 19), 0.0, Vector2(0.7, 0.7))
			NoteArt.cover(self, Role.WARDEN, 1.0)
		"swap":
			draw_rect(Rect2(-52, -26, 104, 24), Palette.fade(Palette.WARDEN, 0.4))
			draw_rect(Rect2(-52, 2, 104, 24), Palette.fade(Palette.STRIKER, 0.4))
			draw_line(Vector2(-58, 0), Vector2(58, 0), Palette.hot(Color.WHITE, 1.6), 6.0)
		"link":
			draw_circle(Vector2(-34, 0), 14.0, Palette.hot(Palette.STRIKER, 1.2))
			draw_circle(Vector2(34, 0), 14.0, Palette.hot(Palette.WARDEN, 1.2))
			draw_line(Vector2(-18, 0), Vector2(18, 0), Palette.hot(Palette.RESONANCE, 1.4), 6.0)
	draw_set_transform(Vector2.ZERO)
