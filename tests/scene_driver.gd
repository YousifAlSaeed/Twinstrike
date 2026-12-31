class_name SceneDriver
extends RefCounted
## Plays the real battle scene with two bots, faster than real time.

const FRAME := 1.0 / 60.0

static var prepare: Callable      ## called with the battle before it enters the tree


## Plays up to `part` of the song (0 to 1). `on_frame` is called after every frame with the battle.
## If `wants_frame` is given and says no for a beat, that moment is played but not drawn, which is much faster.
static func play(parent: Node, jitter: float, miss_chance: float, part: float,
		on_frame: Callable = Callable(), wants_frame: Callable = Callable()) -> Battle:
	Session.last_request = ""
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	if prepare.is_valid():
		prepare.call(battle)
	parent.add_child(battle)
	for i in 2:
		if battle.sim.bots.size() <= i:  # a keyboard side: a bot plays it too, but the key labels stay
			battle.sim.add_bot(i, jitter, miss_chance)
		battle.sim.bots[i].jitter = jitter
		battle.sim.bots[i].miss_chance = miss_chance
		battle.sim.bots[i]._rng.seed = 11 + i
	await drive(parent, battle, part, on_frame, wants_frame)
	return battle


## Runs a battle that is already in the tree.
static func drive(parent: Node, battle: Battle, part: float, on_frame: Callable = Callable(), wants_frame: Callable = Callable()) -> void:
	while not battle.clock.is_running:
		await parent.get_tree().process_frame
	battle.clock.set_process(false)
	var end := battle.chart.total_beats * battle.chart.sec_per_beat
	var time := battle.chart.start_beat * battle.chart.sec_per_beat
	while battle.state == Battle.State.PLAYING and time < end * part:
		time += FRAME
		battle.clock.move_to(time)
		if wants_frame.is_valid() and not wants_frame.call(battle.clock.song_beat):
			battle._process(FRAME)
			battle.fx.clear()
			continue
		await parent.get_tree().process_frame
		if on_frame.is_valid():
			await on_frame.call(battle)
