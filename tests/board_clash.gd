extends SceneTree
## Counts how often the Striker and the Warden would be in each other's way if both used the same four lanes:
##   godot --headless --path . --script res://tests/board_clash.gd
## Only for the idea of one shared board, see docs/ONE_BOARD.md. The game doesn't use it.

const SPEED := 175.0            ## pixels per beat, the normal note speed
const SAME := 0.01


func _init() -> void:
	var sum := {}
	for song: String in ["metronome", "iron_cantor", "merry_ruin", "janus"]:
		var chart := Chart.load_from("res://songs/%s.json" % song)
		var found := count(chart)
		print("%s: %s" % [song, found])
		for key: String in found:
			sum[key] = sum.get(key, 0) + found[key]
	print("all: %s" % sum)
	quit()


## How far a note reaches above and below its beat, in pixels at the buttons.
static func reach(note: ChartNote) -> Vector2:
	match note.kind:
		ChartNote.Kind.HEAVY: return Vector2(34, 24)
		ChartNote.Kind.PARRY, ChartNote.Kind.FINISHER: return Vector2(31, 31)
	return Vector2(22, 16) if note.role == Role.STRIKER else Vector2(16, 22)


## `pairs` are beats where both roles have something. A Resonance Hold or a Twin Strike in the same lane is one note
## for two people, so it is counted apart from the real clashes.
static func count(chart: Chart) -> Dictionary:
	var found := { "notes": chart.notes.size(), "striker": 0, "warden": 0, "twin_notes": 0, "same_beat_same_lane": 0, "shared_same_lane": 0,
			"touching": 0, "in_a_hold": 0, "notes_in_trouble": 0, "beats_with_both": 0, "beats_with_a_clash": 0 }
	var trouble := {}
	var both := {}
	var clash := {}
	for note in chart.notes:
		found["striker" if note.role == Role.STRIKER else "warden"] += 1
		found.twin_notes += int(note.twin)
	for s in chart.notes:
		if s.role != Role.STRIKER:
			continue
		for w in chart.notes:
			if w.role != Role.WARDEN:
				continue
			var apart := absf(s.beat - w.beat)
			if apart < SAME:
				both[roundi(s.beat * 100)] = true
			if s.lane != w.lane:
				continue
			if apart < SAME and s.is_shared() and w.is_shared():
				found.shared_same_lane += 1
				continue
			var upper := s if s.beat > w.beat else w
			var lower := w if s.beat > w.beat else s
			var gap := (upper.beat - lower.beat) * SPEED - reach(upper).y - reach(lower).x
			if apart < SAME:
				found.same_beat_same_lane += 1
				clash[roundi(s.beat * 100)] = true
			elif gap < 0.0:
				found.touching += 1
			elif lower.is_hold() and upper.beat < lower.end_beat() + SAME:
				found.in_a_hold += 1
			else:
				continue
			trouble[s.id] = true
			trouble[w.id] = true
	found.notes_in_trouble = trouble.size()
	found.beats_with_both = both.size()
	found.beats_with_a_clash = clash.size()
	return found
