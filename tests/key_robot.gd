class_name KeyRobot
extends Node
## Plays the battle scene by sending real keyboard events for both players, so the whole path from
## a key to a judged note is tested: PlayerInput, the button layout of both roles, and the clock.

var battle: Battle
var link_beats: Array[float] = []     ## both players press Link on these beats

var _pressed: Dictionary = {}         # note id -> true
var _releases: Array[Dictionary] = []


func _init(for_battle: Battle) -> void:
	battle = for_battle


func _process(_delta: float) -> void:
	if battle.state != Battle.State.PLAYING or not battle.clock.is_running:
		return
	var now := battle.clock.song_time
	for i in range(_releases.size() - 1, -1, -1):
		if now >= _releases[i].at:
			_send(_releases[i].key, false)
			_releases.remove_at(i)
	for note: ChartNote in battle.sim.spawner.live.duplicate():
		if note.state != ChartNote.State.PENDING or _pressed.has(note.id) or now < note.time:
			continue
		_pressed[note.id] = true
		var player := battle.sim.roles.player_for(note.role, note.beat)
		var key: Key = ControlScheme.KEYS[battle.inputs[player].scheme.type][note.role][note.lane]
		_send(key, true)
		var hold := note.length * battle.clock.sec_per_beat if note.is_hold() else 0.0
		_releases.append({ "at": note.time + maxf(hold, 0.06), "key": key })
	if not link_beats.is_empty() and battle.clock.song_beat >= link_beats[0]:
		link_beats.pop_front()
		for player in 2:
			var link_key: Key = ControlScheme.LINK_KEYS[battle.inputs[player].scheme.type][0]
			_send(link_key, true)
			_releases.append({ "at": now + 0.06, "key": link_key })


func _send(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
