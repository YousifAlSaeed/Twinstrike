extends CanvasLayer
## What has to survive a scene change: who is playing on what, which song, and the last result.
## Also fades between scenes. Autoloaded as `Session`.

signal scheme_changed(player: int)     ## a gamepad was unplugged or came back, so this player has other buttons now

const TITLE := "res://scenes/title.tscn"
const CALIBRATE := "res://scenes/calibrate.tscn"
const BATTLE := "res://scenes/battle.tscn"
const RESULTS := "res://scenes/results.tscn"
const FADE := 0.22

## Every level, in the order they are offered. The first one is the lesson.
const SONGS := [
	"res://songs/metronome.json",
	"res://songs/iron_cantor.json",
	"res://songs/merry_ruin.json",
	"res://songs/janus.json",
]

var schemes: Array[ControlScheme] = [
	ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT),
	ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT),
]
var song_path: String = SONGS[0]
var start_phase: int = 0           ## which part of the song to start at. Later than 0 is practice, and doesn't count
var result: Dictionary = {}
var opens_lobby: bool = false      ## the title scene starts at the level select, for example after a fight
var opens_calibration: bool = false ## the title scene starts at the options tab that calibration was started from
var opens_online: bool = false     ## the title scene starts at the page for finding a partner
var has_warned: bool = false       ## somebody was told that they never calibrated. Once is enough until the game is started again
var is_pinned: bool = false        ## tests set this, so nothing can change the scene under them
var last_request: String = ""      ## the scene that was asked for most recently

var _curtain := ColorRect.new()
var _is_changing: bool = false
var _followed: String = ""                     ## see follow()
var _lost_pad: Array[bool] = [false, false]    ## per player: their gamepad was unplugged
var _gave_up_pad: int = 1                      ## who last changed from a pad to something else: that pad goes to the other player first


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Settings.last_song in SONGS:
		song_path = Settings.last_song
	_curtain.color = Color(Palette.INK, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_curtain)
	add_child(FpsCounter.new())
	_claim_connected_pads()
	Online.fight_called.connect(_on_online_fight)
	Online.lobby_called.connect(_on_online_lobby)
	Input.joy_connection_changed.connect(_on_pad_changed)


## `needs_partner` is for an online fight. If the partner leaves before the screen is dark, it goes to the title
## instead, which says what happened.
func go_to(scene: String, needs_partner: bool = false) -> void:
	last_request = scene
	if _is_changing or is_pinned:
		return
	_is_changing = true
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, FADE)
	await fade.finished
	if needs_partner and not Online.is_linked():
		scene = TITLE
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)
	await get_tree().process_frame
	_is_changing = false
	fade = create_tween()
	fade.tween_property(_curtain, "color:a", 0.0, FADE)


## The partner's computer has already gone to a scene, so this one has to go there too, even if it is in the
## middle of a change.
func follow(scene: String, needs_partner: bool = false) -> void:
	_followed = scene
	while _is_changing:
		await get_tree().process_frame
	if _followed == scene:
		_followed = ""
		go_to(scene, needs_partner)


func _on_online_fight() -> void:
	song_path = SONGS[Online.song]
	start_phase = Online.part
	follow(BATTLE, true)


func _on_online_lobby() -> void:
	opens_lobby = true
	follow(TITLE)


## Whether this fight can't be lost. Online the host decides that for both.
func no_fail() -> bool:
	return Online.no_fail if Online.is_linked() else Settings.no_fail


# --- who plays

## True when one person plays with the CPU.
func is_solo() -> bool:
	return schemes[0].is_cpu() != schemes[1].is_cpu()


## True when there is one person at this computer, with the CPU or with an online partner.
func is_alone() -> bool:
	return schemes[0].is_here() != schemes[1].is_here()


## The partner sits at another computer. `player` is who this person is there.
func start_online(player: int, device: int) -> void:
	var mine := schemes[0] if schemes[0].is_here() else schemes[1]
	if not is_alone() or mine.device != device:
		var type := ControlScheme.Type.KEYBOARD_BOTH if device < 0 else ControlScheme.Type.GAMEPAD
		mine = ControlScheme.create(type, device)
	schemes[player] = mine
	schemes[1 - player] = ControlScheme.create(ControlScheme.Type.ONLINE)


## Alone with the CPU, on whatever this person just used: a gamepad's number, or -1 for the keyboard.
func start_solo(device: int) -> void:
	if is_solo():
		var mine := schemes[1] if schemes[0].is_cpu() else schemes[0]
		if mine.device == device:
			return  # keep the side and the keys they picked earlier
	var type := ControlScheme.Type.KEYBOARD_BOTH if device < 0 else ControlScheme.Type.GAMEPAD
	schemes = [ControlScheme.create(type, device), ControlScheme.create(ControlScheme.Type.CPU)]


## Two people. Gamepads that are plugged in are handed out first, then the two halves of the keyboard.
func start_duo() -> void:
	if schemes[0].is_here() and schemes[1].is_here():
		return
	schemes = [ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)]
	_claim_connected_pads()


## Every control scheme this player could switch to without getting in the other player's way.
func available_schemes(player: int) -> Array[ControlScheme]:
	var all: Array[ControlScheme] = []
	for type: ControlScheme.Type in ControlScheme.KEYBOARDS:
		all.append(ControlScheme.create(type))
	for pad in Input.get_connected_joypads():
		all.append(ControlScheme.create(ControlScheme.Type.GAMEPAD, pad))
	return all.filter(func(s: ControlScheme) -> bool: return not s.conflicts_with(schemes[1 - player]))


func cycle_scheme(player: int, direction: int) -> void:
	var options := available_schemes(player)
	if options.is_empty():
		return
	if schemes[player].type == ControlScheme.Type.GAMEPAD:
		_gave_up_pad = player
	var current := 0
	for i in options.size():
		if options[i].type == schemes[player].type and options[i].device == schemes[player].device:
			current = i
	schemes[player] = options[posmod(current + direction, options.size())]


## Someone pressed a button on this pad. If nobody has it yet, it goes to the first player without a pad,
## or to the only person there is. Returns who has it now, or -1.
func claim_pad(pad: int) -> int:
	for player in 2:
		if schemes[player].type == ControlScheme.Type.GAMEPAD and schemes[player].device == pad:
			return player
	for player: int in [1 - _gave_up_pad, _gave_up_pad]:
		if not schemes[player].is_here():
			continue
		if schemes[player].type != ControlScheme.Type.GAMEPAD or is_alone():
			schemes[player] = ControlScheme.create(ControlScheme.Type.GAMEPAD, pad)
			_lost_pad[player] = false
			_gave_up_pad = 1
			return player
	return -1


func _claim_connected_pads() -> void:
	for pad in Input.get_connected_joypads().slice(0, 2):
		claim_pad(pad)


## An unplugged pad leaves its player on the keyboard. The next pad that is plugged in goes back to them.
func _on_pad_changed(pad: int, connected: bool) -> void:
	for player in 2:
		var had_it := schemes[player].type == ControlScheme.Type.GAMEPAD and schemes[player].device == pad
		if connected and _lost_pad[player] and schemes[player].is_keyboard():
			_lost_pad[player] = false
			schemes[player] = ControlScheme.create(ControlScheme.Type.GAMEPAD, pad)
			scheme_changed.emit(player)
			return
		if not connected and had_it:
			var partner := 1 - player
			if schemes[partner].type == ControlScheme.Type.KEYBOARD_BOTH:  # one keyboard for two people now
				schemes[partner] = ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT if partner == 0 else ControlScheme.Type.KEYBOARD_RIGHT)
				scheme_changed.emit(partner)
			_lost_pad[player] = true
			schemes[player] = _keyboard_for(player)
			scheme_changed.emit(player)
			return


## A pad that nobody has was pressed during a pause. If someone lost theirs, this is it: a pad that gets its
## cable is a new device, and it is there before the wireless one is gone.
func give_back(pad: int) -> void:
	if not schemes.any(func(s: ControlScheme) -> bool: return s.type == ControlScheme.Type.GAMEPAD and s.device == pad):
		_on_pad_changed(pad, true)


func _keyboard_for(player: int) -> ControlScheme:
	var own_side := ControlScheme.Type.KEYBOARD_LEFT if player == 0 else ControlScheme.Type.KEYBOARD_RIGHT
	var wanted := [ControlScheme.Type.KEYBOARD_BOTH if is_alone() else own_side, ControlScheme.Type.KEYBOARD_LEFT, ControlScheme.Type.KEYBOARD_RIGHT]
	for type: ControlScheme.Type in wanted:
		var scheme := ControlScheme.create(type)
		if not scheme.conflicts_with(schemes[1 - player]):
			return scheme
	return ControlScheme.create(own_side)
