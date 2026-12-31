extends CanvasLayer
## What has to survive a scene change: who is playing on what, which song, and the last result.
## Also fades between scenes. Autoloaded as `Session`.

const TITLE := "res://scenes/title.tscn"
const BATTLE := "res://scenes/battle.tscn"
const RESULTS := "res://scenes/results.tscn"
const FADE := 0.22

var schemes: Array[ControlScheme] = [
	ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT),
	ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT),
]
var song_path: String = "res://songs/iron_cantor.json"
var result: Dictionary = {}
var is_pinned: bool = false        ## tests set this, so nothing can change the scene under them
var last_request: String = ""      ## the scene that was asked for most recently

var _curtain := ColorRect.new()
var _is_changing: bool = false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_curtain.color = Color(Palette.INK, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_curtain)
	_claim_connected_pads()
	Input.joy_connection_changed.connect(_on_pad_changed)


func go_to(scene: String) -> void:
	last_request = scene
	if _is_changing or is_pinned:
		return
	_is_changing = true
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, FADE)
	await fade.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)
	await get_tree().process_frame
	_is_changing = false
	fade = create_tween()
	fade.tween_property(_curtain, "color:a", 0.0, FADE)


## Every control scheme this player could switch to. The other player's is left out.
func available_schemes(player: int) -> Array[ControlScheme]:
	var all: Array[ControlScheme] = [
		ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT),
		ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT),
	]
	for pad in Input.get_connected_joypads():
		all.append(ControlScheme.create(ControlScheme.Type.GAMEPAD, pad))
	all.append(ControlScheme.create(ControlScheme.Type.BOT))
	return all.filter(func(s: ControlScheme) -> bool: return not s.same_as(schemes[1 - player]))


func cycle_scheme(player: int, direction: int) -> void:
	var options := available_schemes(player)
	var current := 0
	for i in options.size():
		if options[i].type == schemes[player].type and options[i].device == schemes[player].device:
			current = i
	schemes[player] = options[posmod(current + direction, options.size())]


## Gives a pad to the first player who isn't using one yet.
func claim_pad(pad: int) -> int:
	for player in 2:
		if schemes[player].type == ControlScheme.Type.GAMEPAD and schemes[player].device == pad:
			return player
	for player in 2:
		if schemes[player].type != ControlScheme.Type.GAMEPAD:
			schemes[player] = ControlScheme.create(ControlScheme.Type.GAMEPAD, pad)
			return player
	return -1


func _claim_connected_pads() -> void:
	for pad in Input.get_connected_joypads().slice(0, 2):
		claim_pad(pad)


func _on_pad_changed(pad: int, connected: bool) -> void:
	if connected:
		return
	for player in 2:
		if schemes[player].type == ControlScheme.Type.GAMEPAD and schemes[player].device == pad:
			var fallback := ControlScheme.Type.KEYBOARD_LEFT if player == 0 else ControlScheme.Type.KEYBOARD_RIGHT
			schemes[player] = ControlScheme.create(fallback)
