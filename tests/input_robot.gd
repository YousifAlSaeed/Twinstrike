class_name InputRobot
extends Node
## Plays the battle scene by sending real keyboard or gamepad events for both players. This tests the
## whole path from a button to a judged note: PlayerInput, the layout of both roles, and the clock.

const LINK := -1    ## used in place of a lane

var battle: Battle
var link_beats: Array[float] = []     ## both players press Link on these beats
var players: Array[int] = [0, 1]      ## who it plays for
var spread: float = 0.0               ## how uneven its timing is, in seconds

var _pressed: Dictionary = {}         # note id -> true
var _releases: Array[Dictionary] = []


func _init(for_battle: Battle) -> void:
	battle = for_battle


func _process(_delta: float) -> void:
	if not is_instance_valid(battle):
		queue_free()
		return
	if battle.state != Battle.State.PLAYING or not battle.clock.is_running:
		return
	var now := battle.clock.song_time
	for i in range(_releases.size() - 1, -1, -1):
		if now >= _releases[i].at:
			_send(_releases[i].scheme, _releases[i].role, _releases[i].lane, false)
			_releases.remove_at(i)
	for note: ChartNote in battle.sim.spawner.live.duplicate():
		if note.state != ChartNote.State.PENDING or _pressed.has(note.id) or now < note.time + _error(note):
			continue
		_pressed[note.id] = true
		var player := battle.sim.roles.player_for(note.role, note.beat)
		if player not in players:
			continue
		var hold := note.length * battle.clock.sec_per_beat if note.is_hold() else 0.0
		_tap(player, note.role, note.lane, note.time + maxf(hold, 0.06))
	if not link_beats.is_empty() and battle.clock.song_beat >= link_beats[0]:
		link_beats.pop_front()
		for player in players:
			_tap(player, Role.STRIKER, LINK, now + 0.06)


## The same every time for the same note.
func _error(note: ChartNote) -> float:
	return sin(note.id * 12.9898) * spread


func _tap(player: int, role: int, lane: int, until: float) -> void:
	var scheme := battle.inputs[player].scheme
	_send(scheme, role, lane, true)
	_releases.append({ "at": until, "scheme": scheme, "role": role, "lane": lane })


func _send(scheme: ControlScheme, role: int, lane: int, down: bool) -> void:
	if scheme.type != ControlScheme.Type.GAMEPAD:
		var key := InputEventKey.new()
		key.physical_keycode = ControlScheme.LINK_KEYS[scheme.type][0] if lane == LINK else ControlScheme.KEYS[scheme.type][role][lane]
		key.keycode = key.physical_keycode
		key.pressed = down
		Input.parse_input_event(key)
	elif role == Role.WARDEN and lane in ControlScheme.PAD_WARDEN_AXES.values():
		var trigger := InputEventJoypadMotion.new()
		trigger.device = scheme.device
		trigger.axis = ControlScheme.PAD_WARDEN_AXES.find_key(lane)
		trigger.axis_value = 1.0 if down else 0.0
		Input.parse_input_event(trigger)
	else:
		var button := InputEventJoypadButton.new()
		button.device = scheme.device
		button.pressed = down
		if lane == LINK:
			button.button_index = ControlScheme.PAD_LINK[0]
		elif role == Role.STRIKER:
			button.button_index = ControlScheme.PAD_STRIKER[lane]
		else:
			button.button_index = ControlScheme.PAD_WARDEN.find_key(lane)
		Input.parse_input_event(button)


## Plays the whole level with these two schemes and checks that nothing got lost on the way.
static func check_full_song(suite: TestSuite, schemes: Array[ControlScheme]) -> void:
	Session.schemes = schemes
	Session.last_request = ""
	var level: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	level.pause_on_focus_loss = false
	suite.add_child(level)
	var robot := InputRobot.new(level)
	robot.link_beats = [40.0]
	suite.add_child(robot)
	await SceneDriver.drive(suite, level, 1.0)
	suite.check(level.sim.link.is_boss_dead, "the boss dies")
	suite.check_equal(level.sim.score.tactical_swaps, 1, "both Link buttons on the same beat trigger a tactical swap")
	for player in 2:
		var counts := level.sim.score.players[player].counts
		suite.check(counts[Judgement.MISS] <= 4, "player %d misses almost nothing (%s)" % [player + 1, counts])
	robot.free()
	level.queue_free()
