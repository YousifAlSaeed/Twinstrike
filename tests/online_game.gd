extends Node
## One of the two games in test_two_games.gd. Goes through the real menus into an online fight, plays its side with
## real key presses, and writes down how it went. Started by the test, with:
##   godot --headless --path . res://tests/online_game.tscn -- role=host port=28000 out=<file> level=1 part=5
## Other options: pause=<beat> (Esc there, and carry on), link=<beat>, spread=<seconds>, again=1 (a second fight),
## stutter=<beat> (the sound gets stuck for a moment), retry=<number of a fight> (START AGAIN instead of carrying on
## after its pause), idle=<number of a fight> (nobody plays in it. Once it is lost, the host tries again).
## Beats count from where the fight begins if there is a retry.

const HERE := "127.0.0.1"
const PATIENCE := 170.0          ## seconds, or the option patience=<seconds>

var _options := {}
var _told := {
	"samples": [], "pauses": 0, "fights": 0, "severed": 0, "result": {}, "fingerprint": 0, "stopped": "", "notices": [], "worst_lag": 0.0, "end": "",
}
var _battle: Battle
var _robot: InputRobot
var _age: float = 0.0
var _next_sample: float = 0.0
var _has_paused: bool = false
var _has_stuttered: bool = false
var _is_ready: bool = false
var _was: String = ""
var _seen_results: Node


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_options[argument.get_slice("=", 0)] = argument.get_slice("=", 1)
	Engine.max_fps = 120
	AudioServer.set_bus_mute(0, true)
	Records.path = "user://test_records_%s_%s.cfg" % [_options.role, _options.port]
	get_tree().node_added.connect(_on_node_added)
	await get_tree().process_frame
	get_tree().current_scene = null    # so that this stays when the scene changes
	get_tree().change_scene_to_file(Session.TITLE)
	await get_tree().create_timer(0.3).timeout
	var title := get_tree().current_scene as Title
	if _options.role == "host":
		title._choose_level(_options.get("level", "1").to_int())
		Session.start_phase = _options.get("part", "0").to_int()
		Online.host(HERE, _options.port.to_int())
	else:
		Online.join(HERE, _options.port.to_int())
	while not Online.is_linked():
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	if _options.role == "host":
		title._on_chosen(&"start")


func _on_node_added(node: Node) -> void:
	if node is Battle:
		node.pause_on_focus_loss = false    # two games on one screen can't both have it
		_battle = node
		_has_paused = false
		_told.fights += 1
		_robot = InputRobot.new(node)
		_robot.players.assign([] if _options.get("idle", "0").to_int() == _told.fights else [Online.me()])
		_robot.spread = _options.get("spread", "0.03").to_float()
		if _options.has("link"):
			_robot.link_beats = [_options.link.to_float()]
		add_child(_robot)


func _process(delta: float) -> void:
	_age += delta
	var now := "%s %s" % [Online.State.find_key(Online.state), Battle.State.find_key(_battle.state) if is_instance_valid(_battle) else "no fight"]
	if is_instance_valid(_battle):
		now += " %s menu %s" % ["running" if _battle.clock.is_running else "still", "open" if _battle.menu.visible else "shut"]
	if now != _was:
		_was = now
		print("%.2f %s" % [_age, now])  # for the log
	if _age > _options.get("patience", str(PATIENCE)).to_float():
		_finish("too slow")
		return
	if is_instance_valid(_battle):
		_watch_fight()
	var scene := get_tree().current_scene
	if scene is ResultsScreen and scene != _seen_results:
		_seen_results = scene
		_told.result = Session.result
		if _options.has("again") and _told.fights == 1:
			if _options.role == "guest":
				await get_tree().create_timer(1.0).timeout
				scene._on_chosen(&"again")
			return
		await get_tree().create_timer(1.5).timeout  # the other one may still need my last words
		_finish("results")


func _watch_fight() -> void:
	var clock := _battle.clock
	if _battle.fight != null:
		_told.fingerprint = _battle.fight.truth.fingerprint()
	if _battle.state == Battle.State.PLAYING and clock.is_running:
		_is_ready = false
		if clock.song_beat > _battle.chart.start_beat + 4.0:  # the truth starts from a second before the song
			_told.worst_lag = maxf(_told.worst_lag, clock.song_time - _battle.fight.truth.time)
		if _age >= _next_sample:
			_next_sample = _age + 0.5
			_told.samples.append([Time.get_unix_time_from_system(), clock.song_time, _told.pauses])
		if _options.has("stutter") and not _has_stuttered and clock.song_beat >= _options.stutter.to_float():
			_has_stuttered = true
			_battle.music.seek(_battle.music.get_playback_position() - 0.2)
		var pause_from := _battle.chart.start_beat if _options.has("retry") else 0.0
		if _options.has("pause") and not _has_paused and clock.song_beat >= pause_from + _options.pause.to_float() and _robot.players.size() > 0:
			_has_paused = true
			var escape := InputEventAction.new()
			escape.action = &"ui_cancel"
			escape.pressed = true
			_battle._unhandled_input(escape)
	elif _battle.state == Battle.State.PAUSED and _battle.menu.visible and not _is_ready:
		_is_ready = true
		_told.pauses += 1
		_told.notices.append(_battle.menu.notice)
		await get_tree().create_timer(0.5 if _options.role == "host" else 0.9).timeout
		if is_instance_valid(_battle) and _battle.state == Battle.State.PAUSED:
			_battle.menu._on_chosen(&"retry" if _options.get("retry", "0").to_int() == _told.fights else &"resume")
	elif _battle.state == Battle.State.SEVERED and _battle.menu.visible and not _is_ready:
		_is_ready = true
		_told.severed += 1
		await get_tree().create_timer(1.0).timeout
		if is_instance_valid(_battle) and _options.role == "host":
			_battle.menu._on_chosen(&"retry")
	elif _battle.state == Battle.State.OVER and _battle.menu.visible:
		_told.stopped = _battle.menu.notice
		_battle.menu._on_chosen(&"quit")
		_battle = null
		await get_tree().create_timer(1.0).timeout
		_told.end_page = (get_tree().current_scene as Title)._page if get_tree().current_scene is Title else -1
		_finish("stopped")


func _finish(end: String) -> void:
	_told.end = end
	set_process(false)
	var file := FileAccess.open(_options.out, FileAccess.WRITE)
	file.store_string(var_to_str(_told))
	file.close()
	for ending: String in ["", Records.COPY]:
		DirAccess.remove_absolute(Records.path + ending)
	Online.leave()
	for voice: AudioStreamPlayer in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
		voice.stop()  # Godot reports sounds that are still ringing at exit as errors
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
