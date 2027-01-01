extends Node
## Plays the level with two bots, as fast as it can, and saves a picture at every beat you ask for:
##   godot --path . --position 4000,0 res://tests/snapshots.tscn -- out=<folder> beats=8,16.5,80 jitter=0.012 miss=0
## Beats count from 0, so beat 80 is the start of bar 21. Other options:
##   letters=1                     with BUTTON LETTERS on, for board=shared
##   ball=1                        with TIMING BALL on, for board=shared
##   try=bars                      ideas for the shared board that nobody has decided on yet, see board_ideas.gd
##   alone=1                       player 1 has the whole keyboard and player 2 is the CPU
##   labels=keys                   show keyboard labels instead of blank bot buttons (labels=pads: gamepad labels)
##   preset=classic                which buttons everybody has: modern, classic or custom (which is a changed MODERN)
##   pad=ps5                       what the gamepads are called, for the names of their buttons: xbox, ps5, switch
##   layout=keyboard_both          whose buttons are on the CONTROLS tab, see ControlScheme.NAMES
##   hold=1                        with the buttons for lanes 1 and 3 held down
##   calm=1                        with LESS FLASHING on
##   screens=title,lobby,solo,guide,options,display,audio,controls,calibration (the tabs of the options),warning,calibrate,hear,see,measured,results,pause,severed,
##           online,join,calling,hosting,hostlobby,guestlobby,stopped (with a made-up partner and address)
##   level=1                       which level, counted from 0
##   board=shared                  one board for both players, as in the options
##   real=1                        draw at 60 frames per second, so that big words are gone as soon as in the real game
##   part=2                        start at this part of the song, as in practice, counted from 0
##   film=76.6,82.2                30 pictures a second from this beat to that one. Also needs --fixed-fps 60 before the --,
##                                 or everything that fades does it at the speed of the computer
##   height=1080                   how big the pictures are, whatever window the player has chosen. Smaller is quicker

const WARM_UP := 6.0   ## beats drawn before each picture, so every animation is in its real state

var _out: String = "user://snapshots"
var _beats: Array[float] = []
var _film: Array[float] = []        ## from beat, to beat
var _frames: int = 0
var _jitter: float = 0.012
var _miss: float = 0.0
var _screens: PackedStringArray = []
var _layout: String = "gamepad"
var _darkroom := SubViewport.new()


func _ready() -> void:
	Settings._can_save = false  # a real window saves, and these are the player's own settings
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)  # nobody may move the cursor while the pictures are taken
	_set_up_darkroom()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	AudioServer.set_bus_mute(0, true)
	Session.is_pinned = true
	Records.path = "user://snapshot_records.cfg"
	var is_alone := false
	var seats := ""
	var holds := false
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		match parts[0]:
			"out": _out = parts[1]
			"beats": _beats.assign(Array(parts[1].split(",")).map(func(b: String) -> float: return b.to_float()))
			"film":
				_film.assign(Array(parts[1].split(",")).map(func(b: String) -> float: return b.to_float()))
				_beats.assign(range(ceili(_film[0]), ceili(_film[1]) + 1))
			"jitter": _jitter = parts[1].to_float()
			"miss": _miss = parts[1].to_float()
			"screens": _screens = parts[1].split(",")
			"labels": seats = parts[1]
			"preset": _pick(ControlScheme.Preset.keys().find(parts[1].to_upper()) as ControlScheme.Preset)
			"pad": ControlScheme.pretend_pad = parts[1]
			"layout": _layout = parts[1]
			"hold": holds = parts[1] == "1"
			"calm": Settings.reduced_flashing = parts[1] == "1"
			"level": Session.song_path = Session.SONGS[parts[1].to_int()]
			"board": Settings.one_board = parts[1] == "shared"
			"letters": Settings.board_letters = parts[1] == "1"
			"ball": Settings.timing_ball = parts[1] == "1"
			"try":
				BoardIdeas.ideas = parts[1].split(",")
				SharedBoard.trial = load("res://tests/board_ideas.gd")
			"alone": is_alone = parts[1] == "1"
			"real": Engine.max_fps = 60 if parts[1] == "1" else 0
			"part": Session.start_phase = parts[1].to_int()
			"height":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(Vector2i(parts[1].to_int() * 16 / 9, parts[1].to_int()))
	DirAccess.make_dir_recursive_absolute(_out)
	Session.schemes = [ControlScheme.create(ControlScheme.Type.CPU), ControlScheme.create(ControlScheme.Type.CPU)]
	if seats == "pads":
		Session.schemes = [ControlScheme.create(ControlScheme.Type.GAMEPAD, 0), ControlScheme.create(ControlScheme.Type.GAMEPAD, 1)]
	elif not seats.is_empty():
		Session.schemes = [ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)]
	if is_alone:
		Session.schemes = [ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH), ControlScheme.create(ControlScheme.Type.CPU)]
	if holds:
		_hold_buttons()
	for screen in _screens:
		await _take_screen(screen)
	if not _beats.is_empty():
		await _take_beats()
	for voice: AudioStreamPlayer in Sfx.get_children():
		voice.stop()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _pick(preset: ControlScheme.Preset) -> void:
	for type: ControlScheme.Type in ControlScheme.PRESETS:
		ControlScheme.pick(type, preset)
	if preset == ControlScheme.Preset.CUSTOM:
		ControlScheme.bind(ControlScheme.Type.GAMEPAD, Role.STRIKER, 3, JOY_BUTTON_B)
		ControlScheme.bind(ControlScheme.Type.KEYBOARD_BOTH, Role.STRIKER, 3, KEY_F5)
		ControlScheme.share(ControlScheme.Type.KEYBOARD_BOTH, false)


func _hold_buttons() -> void:
	for type: ControlScheme.Type in ControlScheme.PRESETS:
		for lane: int in [0, 2]:
			InputRobot.send_input(ControlScheme.create(type, 0), ControlScheme.inputs_of(type)[Role.STRIKER][lane], true)


func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _take_beats() -> void:
	var last: float = _beats.max()
	var chart := Chart.load_from(Session.song_path)
	var is_near := func(beat: float) -> bool: return _beats.any(func(b: float) -> bool: return beat > b - WARM_UP and beat < b + 0.1)
	await SceneDriver.play(self, _jitter, _miss, minf(1.0, (last + 0.5) / chart.total_beats), _take, is_near)


func _take(battle: Battle) -> void:
	if not _film.is_empty():
		if battle.clock.song_beat >= _film[0] and battle.clock.song_beat <= _film[1]:
			if _frames % 2 == 0:
				await _save("film_%03d" % (_frames / 2))
			_frames += 1
		return
	if not _beats.is_empty() and battle.clock.song_beat >= _beats[0]:
		await _save("beat_%06.2f" % _beats.pop_front())


func _take_screen(screen: String) -> void:
	var node: Node
	match screen:
		"pause":
			node = await SceneDriver.play(self, _jitter, _miss, 0.12)
			node._pause()
		"severed":
			node = await SceneDriver.play(self, 0.03, 0.4, 1.0, Callable(), func(_beat: float) -> bool: return false)
			await get_tree().create_timer(1.6).timeout
		"results":
			var battle := await SceneDriver.play(self, _jitter, _miss, 1.0, Callable(), func(_beat: float) -> bool: return false)
			battle.free()
			node = (load(Session.RESULTS) as PackedScene).instantiate()
			add_child(node)
		"calibrate", "hear", "see", "measured":
			node = (load(Session.CALIBRATE) as PackedScene).instantiate()
			add_child(node)
			_pose_calibration(node, screen)
		"online", "join", "calling", "hosting", "hostlobby", "guestlobby":
			node = (load(Session.TITLE) as PackedScene).instantiate()
			add_child(node)
			_pose_online(node, screen)
		"stopped":
			node = await SceneDriver.play(self, _jitter, _miss, 0.12)
			node.state = Battle.State.OVER
			node.clock.set_paused(true)
			node.menu.show_stopped("STOPPED", Online.MESSAGES[Online.End.LOST])
		"solo":
			Session.schemes = [ControlScheme.create(ControlScheme.Type.KEYBOARD_BOTH), ControlScheme.create(ControlScheme.Type.CPU)]
			node = (load(Session.TITLE) as PackedScene).instantiate()
			add_child(node)
			node._open(Title.Page.LOBBY, 4)
		"options", "display", "audio", "controls", "calibration":
			node = (load(Session.TITLE) as PackedScene).instantiate()
			add_child(node)
			node._shows_pad = _layout == "gamepad"
			if _layout != "gamepad":
				node._part = ControlScheme.NAMES.find_key(_layout)
			node._open_tab({ "options": OptionsList.Tab.GAME, "display": OptionsList.Tab.DISPLAY, "audio": OptionsList.Tab.AUDIO, "controls": OptionsList.Tab.CONTROLS, "calibration": OptionsList.Tab.CALIBRATION }[screen])
		_:
			node = (load(Session.TITLE) as PackedScene).instantiate()
			add_child(node)
			node._open({ "title": Title.Page.MAIN, "lobby": Title.Page.LOBBY, "guide": Title.Page.GUIDE, "warning": Title.Page.WARNING }[screen])
	await get_tree().create_timer(1.5).timeout
	await _save(screen)
	node.queue_free()
	Online.leave()
	await get_tree().process_frame


## Pretends that there is a partner. Nothing is sent anywhere.
func _pose_online(title: Title, screen: String) -> void:
	Settings.last_host = "100.101.102.103"
	Online.is_host = screen.begins_with("host")
	Online.address = "100.101.102.103"
	title._open_online()
	match screen:
		"join": title._on_chosen(&"join")
		"calling": Online._enter(Online.State.JOINING)
		"hosting": Online._enter(Online.State.HOSTING)
		"hostlobby", "guestlobby":
			Online.no_fail = screen == "guestlobby"
			Online._enter(Online.State.LINKED)
		_: Online.notice = Online.MESSAGES[Online.End.UNREACHABLE]


## Fills the calibration screen with believable taps.
func _pose_calibration(node: Node, screen: String) -> void:
	if screen == "calibrate":
		return
	node._begin(1 if screen == "hear" else 2)
	node._devices.assign([-1, 0])
	for player in 2:
		for i in 20 if screen == "measured" else 9 + 3 * player:
			node._tests[player].add(TapTest.Row.HEARD, 96.0 + randfn(0.0, 11.0))
			node._tests[player].add(TapTest.Row.SEEN, 31.0 + randfn(0.0, 9.0) - 40.0 * player)
	if screen == "measured":
		node._show_result()


func _save(picture: String) -> void:
	await RenderingServer.frame_post_draw
	Engine.time_scale = 0.0  # nothing may go on while the picture is developed
	_darkroom.size = get_viewport().get_texture().get_size()  # the window may have changed its size since
	_darkroom.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	Engine.time_scale = 1.0
	var path := _out.path_join(picture + ".png")
	_darkroom.get_texture().get_image().save_png(path)
	print("saved ", path)


## The game renders in linear light, so a picture taken straight from it looks far too dark.
## This second viewport converts it to what the screen really shows.
func _set_up_darkroom() -> void:
	_darkroom.size = get_viewport().get_texture().get_size()
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	vec3 c = clamp(texture(TEXTURE, UV).rgb, 0.0, 1.0);
	COLOR = vec4(mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)), 1.0);
}"""
	var print_out := TextureRect.new()
	print_out.texture = get_viewport().get_texture()
	print_out.material = ShaderMaterial.new()
	(print_out.material as ShaderMaterial).shader = shader
	_darkroom.add_child(print_out)
	add_child(_darkroom)
