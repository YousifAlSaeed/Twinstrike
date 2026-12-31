class_name BattleSim
extends Node
## The whole fight with no graphics, no audio and no clock of its own.
##
## battle.gd calls step() with the song time every frame. The tests call it from a loop and play
## the full level in under a second. If a rule can be decided without looking at pixels, it
## belongs in here or in one of the five parts below.

signal button_pressed(player: int, role: int, lane: int)    ## the role can be Role.EITHER
signal button_released(player: int, role: int, lane: int)
signal tactical_swap_agreed(swap: RoleSwap)

var chart: Chart
var time: float = 0.0
var beat: float = 0.0
var bots: Array[BotPlayer] = []
var press_delays: Array[float] = [0.0, 0.0]   ## seconds each player's presses need to get here
var known_until: float = INF                  ## online: the partner's presses are only known up to here, so nothing later is settled

var roles := RoleManager.new()
var spawner := NoteSpawner.new()
var judge := Judge.new()
var link := LinkSystem.new()
var score := ScoreKeeper.new()

var _settled: float = -INF


func _init() -> void:
	roles.name = "RoleManager"
	spawner.name = "NoteSpawner"
	judge.name = "Judge"
	link.name = "LinkSystem"
	score.name = "ScoreKeeper"
	for part: Node in [roles, spawner, judge, link, score]:
		add_child(part)


func setup(with_chart: Chart, no_fail: bool = false) -> void:
	chart = with_chart
	roles.setup(chart)
	spawner.setup(chart)
	judge.setup(chart, spawner, roles, link)
	# Score listens first: a Finisher closes its own Window, and its points should still get the multiplier.
	score.setup(chart, judge, roles, link)
	link.no_fail = no_fail or chart.is_lesson
	if chart.is_lesson:
		link.last_hit_share = 1.0  # a lesson ends well for everybody who joins in
	link.setup(chart, judge, spawner, roles)


func add_bot(player: int, jitter: float, miss_chance: float, seed_value: int = 1) -> BotPlayer:
	var bot := BotPlayer.new()
	bot.name = "Bot%d" % (player + 1)
	bot.setup(self, player, jitter, miss_chance, seed_value)
	bots.append(bot)
	add_child(bot)
	return bot


func step(now: float) -> void:
	time = now
	beat = now / chart.sec_per_beat
	spawner.update(beat)
	roles.update(beat)
	for bot in bots:
		bot.update(now)
	_settle(now - _slowest())


## A press takes this long at most. Nothing is settled sooner, or a note would count as missed while
## a press that hits it is still on its way.
func _slowest() -> float:
	return maxf(0.0, maxf(press_delays[0], press_delays[1]))


## Misses, holds and Windows up to this moment.
func _settle(until: float) -> void:
	until = minf(until, known_until)
	if until > _settled:
		_settled = until
		judge.update(until)
		link.update(until / chart.sec_per_beat)


func press(player: int, role: int, lane: int, at: float) -> void:
	_settle_before(player, at)
	button_pressed.emit(player, role, lane)
	judge.press(player, role, lane, at)


func release(player: int, role: int, lane: int, at: float) -> void:
	_settle_before(player, at)
	button_released.emit(player, role, lane)
	judge.release(player, role, lane, at)


## Whatever was due before a press comes first, whatever the frame rate. The partner's presses may
## need longer to get here, so their notes stay open for that much longer.
func _settle_before(player: int, at: float) -> void:
	if not bots.any(func(bot: BotPlayer) -> bool: return bot.player == player):
		_settle(at + press_delays[player] - _slowest())


func press_link(player: int, at: float) -> void:
	if judge.is_last_hit_due(player, at):  # any button lands the last hit
		press(player, roles.role_at(player, at / chart.sec_per_beat), 0, at)
		return
	var swap := roles.press_link(player, at / chart.sec_per_beat)
	if swap != null:
		link.on_tactical_swap(swap)
		score.tactical_swaps += 1
		tactical_swap_agreed.emit(swap)


## Becomes an exact copy of another fight on the same chart, without announcing anything. See SharedFight.
func copy_from(other: BattleSim) -> void:
	spawner.copy_from(other.spawner, maxf(beat, other.beat))
	time = other.time
	beat = other.beat
	known_until = other.known_until
	_settled = other._settled
	roles.copy_from(other.roles)
	judge.copy_from(other.judge)
	link.copy_from(other.link, chart.notes)
	score.copy_from(other.score)


## A number that is the same for two fights exactly when they stand the same.
func fingerprint() -> int:
	var parts := [beat, link.boss_hp, link.overkill, link.integrity, link.pressure, link.charge, link.window_tier, link.window_end,
			link.stagger_until, link.resonance_until, link.is_boss_dead, link.is_severed, roles.swaps.size(), score.link_combo, score.best_link_combo,
			score.twins_struck, score.parries_clean, score.finishers_cleared, score.resonance_credit, score.swap_points]
	for p in score.players:
		parts.append_array([p.score, p.combo, p.best_combo, p.counts, p.points, p.error_sum])
	return hash(parts)


func is_over() -> bool:
	return link.is_severed or beat >= chart.total_beats
