extends TestSuite
## Whole fights on two computers, in pretend time and over pretend lines of every quality. Does everybody end up
## with the same result, and is it the one that a single computer would have come to?
## The other levels extend this suite.

var level: String = "res://songs/iron_cantor.json"

var rng := RandomNumberGenerator.new()


## Two people of some skill, who also mash, let go early and call swaps.
func _hands(seed_value: int, spread: float, skip: float) -> Array:
	rng.seed = seed_value
	var chart := Chart.load_from(level)
	var events := ScriptPlayer.plan(chart, func(_n: ChartNote) -> float: return rng.randfn(0.0, spread), func(_n: ChartNote) -> bool: return rng.randf() >= skip)
	for event: Array in events:
		if event[4] == ScriptPlayer.UP and rng.randf() < skip:
			event[0] -= rng.randf_range(0.0, 1.0)
		event[1] = chart_player(chart, event)
	var end := chart.total_beats * chart.sec_per_beat
	for i in 60:
		var at := rng.randf_range(0.0, end)
		var button := [rng.randi() % 2, rng.randi() % 2, rng.randi() % 4]
		events.append([at, button[0], button[1], button[2], ScriptPlayer.DOWN, 0.0])
		events.append([at + 0.1, button[0], button[1], button[2], ScriptPlayer.UP, 0.0])
	for i in 6:
		var strong := float(chart.beats_per_bar) * (rng.randi() % int(chart.total_beats / chart.beats_per_bar))
		for player in 2:
			events.append([strong * chart.sec_per_beat + rng.randfn(0.0, 0.05), player, 0, 0, ScriptPlayer.LINK, 0.0])
	ScriptPlayer.sort(events)
	var held := {}
	return events.filter(func(e: Array) -> bool:   # a button that is down can't go down again
		var button: int = e[1] * 8 + e[2] * 4 + e[3]
		if e[4] == ScriptPlayer.LINK:
			return true
		var is_new: bool = held.get(button, false) != (e[4] == ScriptPlayer.DOWN)
		held[button] = e[4] == ScriptPlayer.DOWN
		return is_new)


## Who plays a note if nobody calls a swap. After a tactical swap these hands are on the wrong side, which is
## just what a test like this needs: many misses, jams and lost Windows.
func chart_player(chart: Chart, event: Array) -> int:
	var flips := chart.swaps.filter(func(swap: RoleSwap) -> bool: return swap.beat <= event[5] + 0.001).size()
	return (event[2] + flips) % 2


## `lines` are the way from player 1 to 2 and back. `apart` is how much later player 2's song starts.
func _play(sides: Array, events: Array, lines: Array, apart: float, on_frame: Callable = Callable()) -> void:
	var next := [0, 0]
	var mine := [0, 1].map(func(p: int) -> Array: return events.filter(func(e: Array) -> bool: return e[1] == p))
	var starts := [0.0, apart]
	var time := -0.05
	var frames := RandomNumberGenerator.new()
	frames.seed = events.size()
	var finished := [false, false]
	while time < sides[0].end() + 20.0 and not (sides[0].fight.is_complete() and sides[1].fight.is_complete()):
		time += frames.randf_range(1.0 / 240.0, 1.0 / 50.0)
		for i in 2:
			var fight: SharedFight = sides[i].fight
			var now: float = time - starts[i]
			for bytes: PackedByteArray in lines[1 - i].receive(time):
				if not fight.receive(Wire.unpack_input(bytes)):
					check(false, "an honest packet was refused")
			while next[i] < mine[i].size() and mine[i][next[i]][0] + fight.press_delay <= now and not finished[i]:
				var e: Array = mine[i][next[i]]
				next[i] += 1
				match e[4]:
					ScriptPlayer.DOWN: fight.press(e[2], e[3], e[0])
					ScriptPlayer.UP: fight.release(e[2], e[3], e[0])
					ScriptPlayer.LINK: fight.press_link(e[0])
			if now >= sides[i].end() and not finished[i]:
				finished[i] = true
				fight.finish()
			fight.advance(now)
			lines[i].send(time, Wire.pack_input(1, fight.packet()))
		if on_frame.is_valid():
			on_frame.call(time)


## The same presses on one computer, in ticks and in song order.
func _alone(events: Array, no_fail: bool) -> BattleSim:
	var sim := BattleSim.new()
	add_child(sim)
	sim.setup(Chart.load_from(level), no_fail)
	sim.step(-1.0)
	ScriptPlayer.run(sim, events, func() -> float: return SharedFight.TICK, (sim.chart.total_beats - 1.0) * sim.chart.sec_per_beat)
	return sim


func _summary(sim: BattleSim) -> Array:
	var out := [sim.link.is_boss_dead, sim.link.is_severed, snappedf(sim.link.integrity, 0.01), snappedf(sim.link.boss_hp, 0.01), snappedf(sim.score.link_score(), 0.0001)]
	for p in sim.score.players:
		out.append_array([p.score, p.best_combo, p.counts])
	return out


func _check_case(label: String, seed_value: int, spread: float, skip: float, no_fail: bool, lag: Array, apart: float) -> void:
	var events := _hands(seed_value, spread, skip)
	var sides := [Seat.new(self, 0, level, no_fail, 0.02), Seat.new(self, 1, level, no_fail, -0.03)]
	var told := [[0, 0], [0, 0]]
	for i in 2:
		sides[i].stage.link.severed.connect(func() -> void: told[i][0] += 1)
		sides[i].stage.link.boss_killed.connect(func() -> void: told[i][1] += 1)
	_play(sides, events, [LagLine.new(seed_value, lag[0], lag[1], lag[2]), LagLine.new(seed_value + 1, lag[0], lag[1], lag[2])], apart)
	var alone := _alone(events, no_fail)
	check(sides[0].fight.is_complete() and sides[1].fight.is_complete(), "%s: both reached the end" % label)
	check(not sides[0].fight.is_apart and not sides[1].fight.is_apart, "%s: no comparison failed" % label)
	check_equal(sides[1].fight.truth.fingerprint(), sides[0].fight.truth.fingerprint(), "%s: both have the same result" % label)
	check_equal(_summary(sides[0].fight.truth), _summary(alone), "%s: it is what one computer would say" % label)
	for i in 2:
		check_equal(told[i], [int(alone.link.is_severed), int(alone.link.is_boss_dead)], "%s: the end is announced once" % label)
	for side: Seat in sides:
		check_equal(_summary(side.stage), _summary(side.fight.truth), "%s: and it is what the screen says" % label)
		side.free_all()
	alone.free()


func test_a_good_line() -> void:
	_check_case("good line", 10, 0.025, 0.02, false, [0.015, 0.005, 0.0], 0.01)


func test_a_bad_line() -> void:
	_check_case("bad line", 21, 0.045, 0.1, true, [0.09, 0.08, 0.2], 0.03)


func test_a_terrible_line() -> void:
	_check_case("terrible line", 32, 0.05, 0.15, true, [0.3, 0.3, 0.4], -0.4)


func test_a_lost_fight_is_lost_for_both() -> void:
	_check_case("lost", 43, 0.05, 0.6, false, [0.06, 0.05, 0.1], 0.02)


## The line is dead for a while in the middle. Afterwards both know everything again.
func test_a_hole_in_the_line() -> void:
	var events := _hands(54, 0.03, 0.05)
	var sides := [Seat.new(self, 0, level, true), Seat.new(self, 1, level, true)]
	var lines := [LagLine.new(1, 0.04, 0.02, 0.05), LagLine.new(2, 0.04, 0.02, 0.05)]
	var worst := [0.0]
	_play(sides, events, lines, 0.0, func(time: float) -> void:
		for line: LagLine in lines:
			line.is_cut = time > 40.0 and time < 43.0
		if time < 60.0:
			worst[0] = maxf(worst[0], time - sides[0].fight.truth.time))
	check(worst[0] > 2.9 and worst[0] < 3.5, "the truth waited for the partner (%.2f s)" % worst[0])
	check_equal(sides[1].fight.truth.fingerprint(), sides[0].fight.truth.fingerprint(), "both have the same result")
	var alone := _alone(events, true)
	check_equal(_summary(sides[0].fight.truth), _summary(alone), "and nothing was lost")
	alone.free()
	for side: Seat in sides:
		side.free_all()


## Both have to press Link on the same beat. The second one may hear of the first one late.
func test_a_swap_over_a_slow_line() -> void:
	var sides := [Seat.new(self, 0, level, true), Seat.new(self, 1, level, true)]
	var beat: float = sides[0].stage.chart.sec_per_beat
	var strong := 40.0 if sides[0].stage.chart.beats_per_bar == 4 else 39.0
	var landing: float = sides[0].stage.roles._landing(strong)
	var events := [[strong * beat, 0, 0, 0, ScriptPlayer.LINK, 0.0], [strong * beat + 0.05, 1, 0, 0, ScriptPlayer.LINK, 0.0]]
	_play(sides, events, [LagLine.new(1, 0.25, 0.05, 0.1), LagLine.new(2, 0.25, 0.05, 0.1)], 0.02)
	for side: Seat in sides:
		check_equal(side.fight.truth.score.tactical_swaps, 1, "one swap")
		check_equal(side.stage.score.tactical_swaps, 1, "on the screen too")
		check(side.stage.roles.swaps.any(func(s: RoleSwap) -> bool: return s.kind == RoleSwap.Kind.TACTICAL and is_equal_approx(s.beat, landing)), "at the same bar line")
		side.free_all()
