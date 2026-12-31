class_name BotPlayer
extends Node
## Plays one side of the fight. This is the CPU partner when someone plays alone, and the tests use
## it to play whole levels.

## How good the CPU partner can be. `jitter` is the spread of its timing in seconds, `miss` how often
## it doesn't press at all.
const SKILLS := [
	{ "title": "ROOKIE", "jitter": 0.045, "miss": 0.07, "about": "MAKES MISTAKES. YOU CARRY THE FIGHT" },
	{ "title": "SOLID", "jitter": 0.027, "miss": 0.02, "about": "A GOOD PARTNER WHO SLIPS NOW AND THEN" },
	{ "title": "ACE", "jitter": 0.012, "miss": 0.0, "about": "NEVER MISSES. THE REST IS UP TO YOU" },
]
const PLAN_AHEAD := 0.3    ## seconds before a note when the bot decides how it will hit it
const TAP_LENGTH := 0.07

var player: int = 1
var jitter: float = 0.018      ## spread of its timing, in seconds
var miss_chance: float = 0.0
var plays_role: Array[bool] = [true, true]   ## tests can switch a role off to see what breaks

var _sim: BattleSim
var _rng := RandomNumberGenerator.new()
var _plans: Dictionary = {}        # note id -> when it will press
var _releases: Array[Dictionary] = []


func setup(sim: BattleSim, for_player: int, timing_spread: float, chance_to_miss: float, seed_value: int = 1) -> void:
	_sim = sim
	player = for_player
	jitter = timing_spread
	miss_chance = chance_to_miss
	_rng.seed = seed_value
	sim.roles.link_called.connect(_on_link_called)


## A bot always agrees to a tactical swap.
func _on_link_called(caller: int, at_beat: float) -> void:
	if caller != player:
		_sim.press_link(player, at_beat * _sim.chart.sec_per_beat)


func update(now: float) -> void:
	for i in range(_releases.size() - 1, -1, -1):
		var plan: Dictionary = _releases[i]
		if now >= plan.at:
			_releases.remove_at(i)
			_sim.release(player, plan.role, plan.lane, plan.at)

	for note: ChartNote in _sim.spawner.live.duplicate():
		if note.state != ChartNote.State.PENDING or note.jammed or note.time - now > PLAN_AHEAD:
			continue
		if _sim.roles.player_for(note.role, note.beat) != player or not plays_role[note.role]:
			continue
		if not _plans.has(note.id):
			var skips := _rng.randf() < miss_chance
			_plans[note.id] = INF if skips else note.time + _rng.randfn(0.0, jitter)
		var at: float = _plans[note.id]
		if now >= at:
			_sim.press(player, note.role, note.lane, at)
			var hold_for := note.length * _sim.chart.sec_per_beat + 0.04 if note.is_hold() else TAP_LENGTH
			_releases.append({ "at": maxf(at, note.time) + hold_for, "role": note.role, "lane": note.lane })
