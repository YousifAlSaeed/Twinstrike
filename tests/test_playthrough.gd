extends TestSuite
## Bots of different skill play a whole level. This is what keeps the balance honest:
## a decent pair should win, a bad pair should lose, and nobody should win without both roles.
## Each level has a suite of its own that extends this one and sets its targets.

var level: String = "res://songs/iron_cantor.json"
var average_wins := [10, 16]          ## an average pair wins this many of 16, at least and at most
var good_breakers: float = 2.0        ## a good pair fires this many Breakers
var first_timer_wins: int = 3         ## first timers win no more than this many of 8


func _play(jitter: float, miss_chance: float, seed_value: int, tweak: Callable = Callable()) -> BattleSim:
	var sim := BattleSim.new()
	add_child(sim)
	sim.setup(Chart.load_from(level))
	for player in 2:
		sim.add_bot(player, jitter, miss_chance, seed_value * 7919 + player * 104729)
	if tweak.is_valid():
		tweak.call(sim)
	var end := sim.chart.total_beats * sim.chart.sec_per_beat
	while not sim.is_over() and sim.time < end:
		sim.step(sim.time + STEP)
	return sim


## Plays the level several times and returns averages.
func _survey(label: String, jitter: float, miss_chance: float, runs: int, tweak: Callable = Callable()) -> Dictionary:
	var out := { "wins": 0, "severed": 0, "rank": 0.0, "hp": 0.0, "integrity": 0.0, "breakers": 0.0, "ranks": "", "died_at": 0.0 }
	for i in runs:
		var breakers := [0]
		var sim := _play(jitter, miss_chance, i + 1, func(s: BattleSim) -> void:
			s.link.breaker_fired.connect(func(_p: int) -> void: breakers[0] += 1)
			if tweak.is_valid():
				tweak.call(s))
		out.wins += 1 if sim.link.is_boss_dead else 0
		out.severed += 1 if sim.link.is_severed else 0
		out.died_at += sim.beat / sim.chart.beats_per_bar + 1.0 if sim.link.is_severed else 0.0
		out.rank += sim.score.rank_value() / runs
		out.hp += sim.link.boss_hp / sim.link.boss_hp_max / runs
		out.integrity += sim.link.integrity / runs
		out.breakers += float(breakers[0]) / runs
		out.ranks += sim.score.rank(sim.link.is_boss_dead)
		sim.free()
	out.died_at = out.died_at / out.severed if out.severed > 0 else 0.0
	print("    %-22s wins %d/%d  severed %d (bar %d)  ranks %-16s value %.2f  boss hp left %3d%%  integrity %3d  breakers %.1f" % [
		label, out.wins, runs, out.severed, out.died_at, out.ranks, out.rank, roundi(out.hp * 100), out.integrity, out.breakers])
	return out


func test_perfect_play_is_an_s() -> void:
	var sim := _play(0.0, 0.0, 1)
	check(sim.link.is_boss_dead, "the boss dies")
	check_equal(sim.score.rank(true), "S", "rank")
	check_near(sim.score.link_score(), 1.0, "every part of the Link Score is full: %s" % sim.score.link_parts())
	check_near(sim.link.integrity, 100.0, "no damage taken")
	for player in 2:
		check_equal(sim.score.players[player].counts[Judgement.MISS], 0, "no misses")
		check_near(sim.score.mastery(player), 1.0, "full Mastery")
	check(sim.spawner.is_finished(), "every note was dealt with")
	sim.free()


func test_good_pair_wins() -> void:
	var r := _survey("good pair", 0.028, 0.02, 6)
	check_equal(r.wins, 6, "good players always win")
	check(r.rank > 0.80, "with a good rank")
	check(r.breakers >= good_breakers, "and get to use Breakers")


func test_average_pair_usually_wins() -> void:
	var r := _survey("average pair", 0.042, 0.07, 16)
	check(r.wins >= average_wins[0] and r.wins <= average_wins[1], "average players win as often as they should (%d of 16)" % r.wins)


func test_first_timers_survive_the_first_phase() -> void:
	var r := _survey("first timers", 0.06, 0.18, 8)
	check(r.wins <= first_timer_wins, "a first attempt should not be a sure thing (%d of 8)" % r.wins)
	check(r.severed == 0 or r.died_at > _first_swap_bar(), "but they get past the first swap (bar %d)" % r.died_at)


func test_mashing_nothing_loses() -> void:
	var r := _survey("nobody playing", 0.0, 1.0, 1)
	check_equal(r.severed, 1, "the Link is severed")


func test_a_missing_role_loses() -> void:
	var r := _survey("Striker does nothing", 0.02, 0.0, 1, func(sim: BattleSim) -> void:
		for bot in sim.bots:
			bot.plays_role = [false, true])
	check_equal(r.wins, 0, "perfect defence alone can't win")
	r = _survey("Warden does nothing", 0.02, 0.0, 1, func(sim: BattleSim) -> void:
		for bot in sim.bots:
			bot.plays_role = [true, false])
	check_equal(r.wins, 0, "perfect attack alone can't win")


func test_step_size_does_not_change_the_result() -> void:
	var scores: Array[int] = []
	for fps: float in [60.0, 144.0]:
		var sim := BattleSim.new()
		add_child(sim)
		sim.setup(Chart.load_from(level))
		sim.add_bot(0, 0.02, 0.0, 5)
		sim.add_bot(1, 0.02, 0.0, 6)
		while not sim.is_over():
			sim.step(sim.time + 1.0 / fps)
		scores.append(sim.score.players[0].counts[Judgement.PERFECT] + sim.score.players[1].counts[Judgement.PERFECT])
		sim.free()
	check(absi(scores[0] - scores[1]) <= 2, "60 and 144 fps judge presses the same way (%s Perfects)" % [scores])


func _first_swap_bar() -> float:
	var chart := Chart.load_from(level)
	return chart.swaps[0].beat / chart.beats_per_bar + 1.0
