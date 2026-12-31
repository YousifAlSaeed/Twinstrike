extends TestSuite
## Two people of random skill press random buttons at random moments, on random charts and on the real
## song, at random frame rates. Nothing they do may break the bookkeeping, leave a note unresolved, or
## come out differently on a slower PC.
##
## Every case is a number. To repeat one that failed:
##   godot --headless --path . res://tests/test_runner.tscn -- fuzz seed=123

const S := Role.STRIKER
const W := Role.WARDEN
const LEVEL := "res://songs/iron_cantor.json"
const CHARTS := 36          ## random charts per run
const SONGS := 2            ## times the real song is played per run
const BARS := 8
const GRID := 48            ## cells per bar: fine enough for sixteenths and triplets
const TOLERANCE := 0        ## notes that may differ between frame rates (see _notes_apart)
const SETTLED := [[&"hit"], [&"missed"], [&"voided"], [&"hit", &"finished"], [&"hit", &"dropped"], [&"hit", &"voided"]]

var rng := RandomNumberGenerator.new()


## Keeps its own books from the Judge's announcements and compares them with the game's after every frame.
class Auditor:
	var sim: BattleSim
	var problems: PackedStringArray = []
	var story: Dictionary = {}                    # note -> what happened to it, in order
	var combo: Array[int] = [0, 0]
	var score: Array[int] = [0, 0]
	var points: Array[float] = [0.0, 0.0]
	var counted: Array[int] = [0, 0]
	var link_combo: int = 0
	var dealt: float = 0.0
	var last_hit: float = 0.0

	func _init(for_sim: BattleSim) -> void:
		sim = for_sim
		# Connected before setup(), so this hears everything first and sees the state each hit was made in.
		sim.judge.note_hit.connect(func(n: ChartNote) -> void: _count(n, &"hit", n.judgement))
		sim.judge.note_missed.connect(func(n: ChartNote) -> void: _count(n, &"missed", Judgement.MISS))
		sim.judge.hold_finished.connect(func(n: ChartNote) -> void: _count(n, &"finished", Judgement.PERFECT))
		sim.judge.hold_dropped.connect(func(n: ChartNote) -> void: _count(n, &"dropped", Judgement.MISS))
		sim.judge.note_voided.connect(func(n: ChartNote) -> void: _tell(n, &"voided"))
		sim.link.boss_hit.connect(_on_boss_hit)

	func _tell(note: ChartNote, what: StringName) -> void:
		if not story.has(note):
			story[note] = []
		story[note].append(what)

	func _count(note: ChartNote, what: StringName, judgement: int) -> void:
		_tell(note, what)
		var p := note.player
		expect(p == 0 or p == 1, "%s belongs to nobody" % note)
		counted[p] += 1
		points[p] += Judgement.POINTS[judgement]
		if judgement == Judgement.MISS:
			combo[p] = 0
			link_combo = 0
			return
		combo[p] += 1
		link_combo += 1
		var streak := 1.6 if combo[p] >= 50 else (1.4 if combo[p] >= 25 else (1.2 if combo[p] >= 10 else 1.0))
		score[p] += roundi(Judgement.POINTS[judgement] * streak * sim.link.score_multiplier(note))

	func _on_boss_hit(amount: float, note: ChartNote) -> void:
		if note.kind == ChartNote.Kind.TWIN_FINISHER:
			last_hit += amount
		else:
			dealt += amount

	func expect(fine: bool, message: String) -> void:
		if not fine and problems.size() < 3:
			problems.append("%s (beat %.3f)" % [message, sim.beat])

	## Runs after every frame, so messages are only put together once something is wrong.
	func after_step(_sim: BattleSim) -> void:
		var link := sim.link
		var s := sim.score
		if link.integrity < (1.0 if link.no_fail else 0.0) or link.integrity > 100.0 or link.is_severed != (link.integrity <= 0.0):
			expect(false, "Integrity %s, severed %s" % [link.integrity, link.is_severed])
		if link.charge < 0.0 or link.charge > 100.0 or link.pressure < 0 or link.pressure > 3 or link.window_tier < 0 or link.window_tier > 3:
			expect(false, "Charge %s, Pressure %d, tier %d" % [link.charge, link.pressure, link.window_tier])
		if link.boss_hp < (0.0 if last_hit > 0.0 else 1.0) or link.boss_hp > link.boss_hp_max:
			expect(false, "boss health %s" % link.boss_hp)
		if s.link_combo != link_combo or s.best_link_combo < link_combo:
			expect(false, "Link combo %d, should be %d" % [s.link_combo, link_combo])
		for p in 2:
			var player := s.players[p]
			if player.combo != combo[p] or player.best_combo < combo[p] or player.score != score[p]:
				expect(false, "P%d combo %d and score %d, should be %d and %d" % [p + 1, player.combo, player.score, combo[p], score[p]])
			if player.counts[0] + player.counts[1] + player.counts[2] + player.counts[3] != counted[p] \
					or player.points[0] + player.points[1] != points[p] or player.possible[0] + player.possible[1] != counted[p] * 100.0:
				expect(false, "P%d: %s counted, should be %d notes" % [p + 1, player.counts, counted[p]])
		# Checked before they are clamped to 0..1, or a part that is counted twice would go unnoticed.
		if s.parries_clean > s.parries or s.finishers_cleared > s.finishers or s.twins_struck > s.twins \
				or s.resonance_credit > s.resonances or s.swap_points > s.swap_possible:
			expect(false, "a part of the Link Score is over 100%")
		var before := -INF
		for note in sim.spawner.live:
			if note.beat < before - 0.002:
				expect(false, "%s is out of order" % note)
			before = note.beat
			if note.state == ChartNote.State.PENDING and sim.time > note.time + sim.judge.reach(note) + 0.001:
				expect(false, "%s is still waiting" % note)
			elif note.state == ChartNote.State.HOLDING and sim.beat > note.end_beat() + 0.001:
				expect(false, "%s is still held" % note)

	func at_the_end() -> void:
		if sim.link.is_severed:
			return
		for note in sim.chart.notes:
			expect(story.get(note, []) in SETTLED, "%s: %s" % [note, story.get(note, [])])
		var link := sim.link
		expect(absf(link.boss_hp_max - link.boss_hp + link.overkill - dealt - minf(last_hit, link.boss_hp_max)) < 0.01 or last_hit > 0.0,
				"%.2f damage dealt, but the boss lost %.2f and overkill is %.2f" % [dealt, link.boss_hp_max - link.boss_hp, link.overkill])

	func result() -> Dictionary:
		var s := sim.score
		return {
			"counts": [s.players[0].counts, s.players[1].counts], "score": score, "boss": snappedf(sim.link.boss_hp, 0.01),
			"integrity": snappedf(sim.link.integrity, 0.01), "charge": sim.link.charge, "pressure": sim.link.pressure, "severed": sim.link.is_severed, "link": snappedf(s.link_score(), 0.0001),
		}


# --- making a case

func _random_chart() -> Chart:
	var bpm: float = [90, 126, 126, 150, 180][rng.randi() % 5]
	var swaps := []
	var swap_beats: Array[float] = []
	var at := 12.0 + rng.randi() % 8
	while at < BARS * 4 - 8 and rng.randf() < 0.7:
		swaps.append({ "bar": int(at / 4) + 1, "beat": int(at) % 4 + 1, "kind": ["scheduled", "emergency", "mastery"][rng.randi() % 3], "warn": 2 + rng.randi() % 2 })
		swap_beats.append(at)
		at += 5.0 + rng.randi() % 8
	var rows := {}
	var shared := []   # stretches where both hold or both land the last hit
	if rng.randf() < 0.6:
		var start := 4.0 + 2.0 * (rng.randi() % 8)
		var length := 2.0 + rng.randi() % 3
		if _fits(start, length, swap_beats):
			shared.append([start, start + length + 0.5])
			for role in 2:
				_put(rows, start, role, "%dR:%s" % [rng.randi() % 4 + 1, length])
	if rng.randf() < 0.7:
		var last := BARS * 4 - 4.0
		shared.append([last - 1.0, last + 4.0])
		for role in 2:
			_put(rows, last, role, "1T")
	for role in 2:
		_fill_track(rows, role, swap_beats, shared)
	var track := []
	for bar: int in rows:
		track.append({ "bar": bar + 1, "S": " ".join(rows[bar][S]), "W": " ".join(rows[bar][W]) })
	var chart := Chart.new()
	chart._read({ "id": "fuzz", "bpm": bpm, "bars": BARS + 1, "boss_hp": [400, 1500, 10000][rng.randi() % 3], "swaps": swaps, "track": track })
	check(chart.errors.is_empty(), "the random chart is valid: %s" % ", ".join(chart.errors))
	return chart


func _put(rows: Dictionary, beat: float, role: int, token: String) -> void:
	var bar := int(beat / 4.0)
	if not rows.has(bar):
		var empty := []
		empty.resize(GRID)
		empty.fill(".")
		rows[bar] = [empty, empty.duplicate()]
	var cell := roundi((beat - bar * 4.0) * GRID / 4.0)
	var cells: Array = rows[bar][role]
	cells[cell] = token if cells[cell] == "." else cells[cell] + "+" + token


## The rules every chart has to follow: rest after a swap, and nothing held across one.
func _fits(beat: float, length: float, swap_beats: Array[float]) -> bool:
	for swap in swap_beats:
		if (beat >= swap - 0.01 and beat < swap + 0.99) or (beat < swap and beat + length > swap - 0.01):
			return false
	return true


func _fill_track(rows: Dictionary, role: int, swap_beats: Array[float], shared: Array) -> void:
	var lane_free := [0.0, 0.0, 0.0, 0.0]
	var hand_free := 0.0
	var beat := 2.0
	while beat < BARS * 4 - 1:
		var here := beat
		beat += [0.25, 1.0 / 3.0, 0.5, 0.5, 1.0, 1.0][rng.randi() % 6]
		if beat >= roundf(beat) - 0.01 and beat < roundf(beat) + 0.01:
			beat = roundf(beat)
		here = snappedf(here, 1.0 / 12.0)
		if here < hand_free or rng.randf() < 0.2:
			continue
		var kind: String = "sssshhdfcc"[rng.randi() % 10] if role == S else "bbbbppprgcc"[rng.randi() % 11]
		var length := 0.5 * (2 + rng.randi() % 5) if kind in "dg" else (float(2 + rng.randi() % 7) if kind == "p" else 0.0)
		var busy := length if kind in "dg" else (0.5 if kind == "r" else 0.0)
		var lane := rng.randi() % 4
		var other := (lane + 1 + rng.randi() % 3) % 4
		if here < lane_free[lane] or not _fits(here, busy, swap_beats) or (kind == "r" and here < lane_free[other] - 0.5):
			continue
		if shared.any(func(s: Array) -> bool: return here + busy > s[0] - 0.6 and here < s[1]):
			continue
		lane_free[lane] = here + busy + 0.45
		if kind == "r":
			lane_free[other] = here + 0.95
		if role == S and busy > 0.0:
			hand_free = here + busy + 0.5
		_put(rows, here, role, "%d%s%s" % [lane + 1, kind, (">%d" % (other + 1)) if kind == "r" else (":%s" % length if length > 0.0 else "")])


## Aimed presses with some spread, skipped notes, holds let go early, plus plain mashing and Link.
func _random_hands(chart: Chart) -> Array:
	var spread := rng.randf_range(0.0, 0.07)
	var skip := rng.randf_range(0.0, 0.25)
	var let_go := rng.randf_range(0.0, 0.4)
	var events := ScriptPlayer.plan(chart, func(_n: ChartNote) -> float: return rng.randfn(0.0, spread), func(_n: ChartNote) -> bool: return rng.randf() >= skip)
	for event: Array in events:
		if event[4] == ScriptPlayer.UP and rng.randf() < let_go:
			event[0] -= rng.randf_range(0.0, 1.2)
	var end := chart.total_beats * chart.sec_per_beat
	for i in int(end * rng.randf_range(0.0, 3.0)):
		var at := rng.randf_range(0.0, end)
		var button := [rng.randi() % 2, rng.randi() % 2, rng.randi() % 4]
		events.append([at, button[0], button[1], button[2], ScriptPlayer.DOWN, 0.0])
		events.append([at + rng.randf_range(0.03, 1.0), button[0], button[1], button[2], ScriptPlayer.UP, 0.0])
	for i in rng.randi() % 4:
		var strong := 2.0 * (rng.randi() % int(chart.total_beats / 2.0))
		for player in 2:
			events.append([strong * chart.sec_per_beat + rng.randfn(0.0, 0.05), player, 0, 0, ScriptPlayer.LINK, 0.0])
	ScriptPlayer.sort(events)
	return events


# --- playing it

func _play(chart_of: Callable, events: Array, no_fail: bool, frame: Callable) -> Auditor:
	var sim := BattleSim.new()
	add_child(sim)
	var auditor := Auditor.new(sim)
	sim.setup(chart_of.call(), no_fail)
	sim.step(0.0)
	ScriptPlayer.run(sim, events, frame, sim.chart.total_beats * sim.chart.sec_per_beat, 0.0, auditor.after_step)
	auditor.at_the_end()
	return auditor


## Plays one case at 120 frames a second and again with frames of 2 to 50 ms. Returns both results.
func _case(seed_value: int, song: bool) -> Array:
	var make := func() -> Chart:
		rng.seed = seed_value
		return Chart.load_from(LEVEL) if song else _random_chart()
	var events := _random_hands(make.call())
	var no_fail := song or rng.randf() < 0.5
	var results := []
	for steady: bool in [true, false]:
		var frames := RandomNumberGenerator.new()
		frames.seed = seed_value
		var auditor := _play(make, events, no_fail, func() -> float: return 1.0 / 120.0 if steady else frames.randf_range(1.0 / 500.0, 1.0 / 20.0))
		check(auditor.problems.is_empty(), "seed %d, %s frames: %s" % [seed_value, "steady" if steady else "random", "; ".join(auditor.problems)])
		results.append(auditor.result())
		auditor.sim.free()
	return results


## How many notes came out differently, in total over both players and all four judgements.
func _notes_apart(results: Array) -> int:
	var apart := 0
	for player in 2:
		for judgement in 4:
			apart += absi(results[0].counts[player][judgement] - results[1].counts[player][judgement])
	return apart


func _run_cases(count: int, first_seed: int, song: bool) -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			first_seed = arg.substr(5).to_int()
			count = 1
	var same := 0
	for i in count:
		var results := _case(first_seed + i, song)
		var apart := _notes_apart(results)
		same += 1 if apart == 0 else 0
		check(results[0].severed or results[1].severed or apart <= TOLERANCE,
				"seed %d: the frame rate changed %d notes\n        %s\n        %s" % [first_seed + i, apart, results[0], results[1]])
	print("    %s: %d of %d cases have the same notes at any frame rate" % ["real song" if song else "random charts", same, count])


func test_random_charts() -> void:
	_run_cases(CHARTS, 1, false)


func test_the_real_song() -> void:
	_run_cases(SONGS, 1001, true)
