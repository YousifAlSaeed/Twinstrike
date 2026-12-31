extends TestSuite
## Reads every chart in res://songs and checks that two people could actually play it.

const FOLDER := "res://songs/"
const REST_AFTER_SWAP := 1.0
const EMERGENCY_CLEARANCE := 4.0
const MIN_LANE_GAP := 0.45       ## beats between two notes in one lane
const MIN_ROLE_GAP := 0.2        ## beats between any two different moments on one track
const FAST := 0.19               ## seconds: a thumb can't jump to the opposite button in less than this
const READING_SPEED := 16.0      ## characters of a hint a second

## Pairs of face buttons one thumb can press together. X+B and A+Y are on opposite sides of the pad.
const THUMB_PAIRS := [[0, 1], [0, 2], [1, 3], [2, 3]]


func _charts() -> Array[Chart]:
	var found: Array[Chart] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".json"):
			found.append(Chart.load_from(FOLDER + file))
	return found


func test_charts_load() -> void:
	var charts := _charts()
	check(charts.size() > 0, "there is at least one chart")
	for chart in charts:
		check(chart.errors.is_empty(), "%s has no errors: %s" % [chart.id, ", ".join(chart.errors)])
		check(chart.notes.size() > 100, "%s has a real number of notes" % chart.id)
		for note in chart.notes:
			check(note.end_beat() < chart.total_beats, "%s is inside the song" % note)


func test_swaps_leave_time_to_move_hands() -> void:
	for chart in _charts():
		for swap in chart.swaps:
			for note in chart.notes:
				check(note.beat < swap.beat - 0.01 or note.beat >= swap.beat + maxf(REST_AFTER_SWAP, RoleManager.SWAP_REST_TIME / chart.sec_per_beat) - 0.01,
						"%s comes too soon after a swap" % note)
				check(not (note.beat < swap.beat and note.end_beat() > swap.beat), "%s is held across a swap" % note)
			for other in chart.swaps:
				if other != swap and swap.kind == RoleSwap.Kind.EMERGENCY:
					check(absf(other.beat - swap.beat) >= EMERGENCY_CLEARANCE, "emergency swap at beat %s is too close to another" % swap.beat)


func test_warnings_never_overlap() -> void:
	for chart in _charts():
		for i in range(1, chart.swaps.size()):
			check(chart.swaps[i].beat > chart.swaps[i - 1].beat, "swaps are in order")
			check(chart.swaps[i].beat - chart.swaps[i].warn >= chart.swaps[i - 1].beat - 0.01,
					"the warning for the swap at beat %s starts before the last swap is over" % chart.swaps[i].beat)


func test_hands_can_play_it() -> void:
	for chart in _charts():
		for role in 2:
			var track := chart.notes.filter(func(n: ChartNote) -> bool: return n.role == role)
			for i in track.size():
				var note: ChartNote = track[i]
				for j in range(i + 1, track.size()):
					var later: ChartNote = track[j]
					var gap := later.beat - note.beat
					if gap > note.length + 2.0:
						break
					if gap < 0.01:
						if role == Role.STRIKER:
							check([note.lane, later.lane] in THUMB_PAIRS, "%s: one thumb can't reach both buttons" % note)
						continue
					check(gap >= MIN_ROLE_GAP, "%s and %s are too close" % [note, later])
					if gap * chart.sec_per_beat < FAST and role == Role.STRIKER:
						check([mini(note.lane, later.lane), maxi(note.lane, later.lane)] in THUMB_PAIRS, "%s, then %s: too fast for one thumb" % [note, later])
					if later.lane == note.lane:
						check(later.beat - note.end_beat() >= MIN_LANE_GAP, "%s and %s share a lane and are too close" % [note, later])
					if note.is_hold() and role == Role.STRIKER:
						check(later.beat >= note.end_beat() + 0.5, "%s: the thumb is still busy with %s" % [later, note])


func test_every_cover_protects_something() -> void:
	for chart in _charts():
		for note in chart.notes.filter(func(n: ChartNote) -> bool: return n.kind == ChartNote.Kind.COVER):
			var until: float = note.beat + LinkSystem.JAM_BEATS
			for swap in chart.swaps:
				if swap.beat > note.beat:
					until = minf(until, swap.beat)
			check(chart.notes.any(func(n: ChartNote) -> bool: return n.role != note.role and n.lane == note.lane and n.beat > note.beat and n.beat < until),
					"%s: %s protects nothing" % [chart.id, note])


func test_hints_are_readable() -> void:
	for chart in _charts():
		for hint in chart.hints:
			var wide := VectorFont.width(hint.text, 19.0)
			check(wide < 520.0, "%s: '%s' fits under the lanes (%d)" % [chart.id, hint.text, wide])
			check((hint.until - hint.beat) * chart.sec_per_beat >= String(hint.text).length() / READING_SPEED, "%s: '%s' stays long enough to read" % [chart.id, hint.text])


## Whoever changes a note has to render the song again: python tools/render_audio.py <song>
func test_music_was_made_from_these_notes() -> void:
	var signs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music/rendered_from.json"))
	for path: String in Session.SONGS:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var text := "%d|%d|%d\n" % [roundi(data.bpm * 1000.0), data.beats_per_bar, data.bars]
		for row: Dictionary in data.track:
			text += "%d|%s|%s\n" % [row.bar, row.get("S", ""), row.get("W", "")]
		check_equal(signs.get(data.id, ""), text.md5_text(), "%s: the notes changed, so its music has to be rendered again" % data.id)


## A Redirect fills a tenth of the Charge. If it lands on a Heavy's own beat, whoever is faster decides
## whether that Heavy is a Breaker.
func test_no_throw_on_a_heavy() -> void:
	for chart in _charts():
		for throw in chart.notes:
			if throw.kind == ChartNote.Kind.THROW:
				check(not chart.notes.any(func(n: ChartNote) -> bool: return n.kind == ChartNote.Kind.HEAVY and absf(n.beat - throw.beat) < 0.01),
						"%s lands together with a Heavy" % throw)


func test_every_finisher_can_be_opened() -> void:
	for chart in _charts():
		for finisher in chart.notes:
			if finisher.kind != ChartNote.Kind.FINISHER:
				continue
			var reachable := chart.notes.any(func(p: ChartNote) -> bool:
				return p.kind == ChartNote.Kind.PARRY and p.beat < finisher.beat and p.beat + p.length > finisher.beat)
			check(reachable, "%s has a Window it can land in" % finisher)


func test_both_players_stay_busy() -> void:
	for chart in _charts():
		var counts := [0, 0]
		var twins := 0
		for note in chart.notes:
			counts[note.role] += 1
			twins += 1 if note.twin else 0
		var balance := float(mini(counts[0], counts[1])) / maxi(counts[0], counts[1])
		check(balance > 0.6, "%s: neither role is a passenger (Striker %d, Warden %d)" % [chart.id, counts[0], counts[1]])
		check(float(twins) / chart.notes.size() > 0.5, "%s: most notes are played together (%d of %d)" % [chart.id, twins, chart.notes.size()])
		print("    %s: %d Striker notes, %d Warden notes, %d%% played together" % [
			chart.id, counts[0], counts[1], roundi(100.0 * twins / chart.notes.size())])


func test_both_players_learn_both_roles() -> void:
	for chart in _charts():
		var sim := BattleSim.new()
		add_child(sim)
		sim.setup(chart)
		var played := [[0, 0], [0, 0]]
		for note in chart.notes:
			played[sim.roles.player_for(note.role, note.beat)][note.role] += 1
		for player in 2:
			var total: int = played[player][0] + played[player][1]
			var least := float(mini(played[player][0], played[player][1])) / total
			check(least > 0.35, "%s: player %d plays both roles a similar amount (%s)" % [chart.id, player + 1, played[player]])
		print("    %s: P1 strikes %d / guards %d, P2 strikes %d / guards %d" % [
			chart.id, played[0][0], played[0][1], played[1][0], played[1][1]])
		sim.queue_free()


func test_bad_files_explain_themselves() -> void:
	var chart := Chart.new()
	chart._read({ "bpm": 120, "bars": 4, "track": [{ "bar": 2, "S": "9s . 2z .", "W": "2r . 1g . " }] })
	check_equal(chart.errors.size(), 4, "each broken token is reported")
	check(chart.errors[0].contains("bar 2"), "errors name the bar")
	chart = Chart.new()
	chart._read({ "bpm": 120, "bars": 4, "track": [{ "bar": 1, "S": "2R:4 . . .", "W": ". . . ." }] })
	check_equal(chart.errors.size(), 1, "a Resonance Hold with no partner is reported")
	chart = Chart.new()
	chart._read({ "bpm": "fast", "bars": 4, "hints": [{ "bar": 1 }], "swaps": [{ "beat": 2 }], "track": [
		{ "S": "1s . . ." }, { "bar": 0, "S": "1s . . ." }, { "bar": 5, "S": "1s . . ." }, { "bar": 1, "S": "1s . . ." }, { "bar": 1, "S": "2s . . ." },
		{ "bar": 2, "S": "1s . . . .", "W": "2bx . 3b:2 2g:-3" }] })
	check_equal(chart.errors.size(), 11, "every kind of mistake is reported: %s" % [chart.errors])
	check_equal(chart.notes.size(), 1, "and only what can be read is played")


func test_grid_sizes() -> void:
	var chart := Chart.new()
	chart._read({ "bpm": 120, "bars": 8, "track": [
		{ "bar": 1, "S": "1s 2s 3s 4s", "W": ". . . . . . 1b ." },
		{ "bar": 2, "S": ". 1s . . . . . . . . . .", "W": "1b+2b . . ." },
	] })
	var beats := chart.notes.map(func(n: ChartNote) -> float: return snappedf(n.beat, 0.001))
	check_equal(beats, [0.0, 1.0, 2.0, 3.0, 3.0, 4.0, 4.0, 4.333], "4, 8 and 12 cell bars land on the right beats")
