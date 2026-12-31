class_name Chart
extends RefCounted
## A song and its boss fight, loaded from a JSON file in res://songs.
## The file format is explained in docs/CHARTING.md.
##
## Bars and beats count from 1 in the file, like in any music program.
## In code a beat is a plain number that starts at 0, so bar 2 beat 1 is beat 4.0.

const STRIKER_KINDS := {
	"s": ChartNote.Kind.STRIKE,
	"h": ChartNote.Kind.HEAVY,
	"d": ChartNote.Kind.DRILL,
	"f": ChartNote.Kind.FINISHER,
	"c": ChartNote.Kind.COVER,
	"R": ChartNote.Kind.RESONANCE,
	"T": ChartNote.Kind.TWIN_FINISHER,
}
const WARDEN_KINDS := {
	"b": ChartNote.Kind.BLOCK,
	"p": ChartNote.Kind.PARRY,
	"r": ChartNote.Kind.CATCH,
	"g": ChartNote.Kind.BRACE,
	"c": ChartNote.Kind.COVER,
	"R": ChartNote.Kind.RESONANCE,
	"T": ChartNote.Kind.TWIN_FINISHER,
}
const LONG_KINDS := [ChartNote.Kind.DRILL, ChartNote.Kind.BRACE, ChartNote.Kind.RESONANCE, ChartNote.Kind.PARRY]   ## written with a length
const THROW_DELAY := 0.5  ## beats between catching a Redirect and throwing it back
const PRACTICE_LEAD_IN := 8.0
const HALLS := ["cathedral", "fairground", "storm"]   ## in the order backdrop.gdshader counts them
const SAME_BEAT := 0.01

var id: String
var title: String
var boss_name: String
var bpm: float = 120.0
var beats_per_bar: int = 4
var total_beats: float = 0.0
var start_beat: float = 0.0               ## where the song comes in: later than 0 only for practice
var is_practice: bool = false             ## started so late that notes were left out
var boss_hp: float = 1000.0
var is_lesson: bool = false              ## teaches the game: it can't be lost, and its hints are always shown
var hall: int = 0                         ## which room the fight is in: a number from HALLS
var stems: Dictionary = {}                ## "backing", "striker", "warden" -> audio path
var notes: Array[ChartNote] = []          ## both roles, sorted by beat
var swaps: Array[RoleSwap] = []
var phases: Array[Dictionary] = []        ## { beat, name }
var hints: Array[Dictionary] = []         ## { beat, until, roles, text }
var errors: PackedStringArray = []        ## empty when the file is fine

var sec_per_beat: float:
	get:
		return 60.0 / bpm


static func load_from(path: String) -> Chart:
	var chart := Chart.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		chart._read(data as Dictionary)
	else:
		chart.errors.append("%s is missing or is not valid JSON" % path)
	for message in chart.errors:
		push_error("Chart: " + message)
	return chart


## What the level select shows, without building the whole chart.
static func peek(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		return {}
	var beats: float = data.get("bars", 1) * data.get("beats_per_bar", 4)
	return {
		"path": path, "id": data.get("id", ""), "title": str(data.get("title", "")).to_upper(), "boss": data.get("boss", ""),
		"bpm": float(data.get("bpm", 120)), "seconds": beats * 60.0 / float(data.get("bpm", 120)),
		"difficulty": int(data.get("difficulty", 1)), "is_lesson": bool(data.get("lesson", false)), "about": data.get("about", ""),
		"music": data.get("stems", {}).get("backing", ""),
		"hall": maxi(0, HALLS.find(data.get("hall", HALLS[0]))), "beats_per_bar": int(data.get("beats_per_bar", 4)),
		"phases": data.get("phases", []).map(func(phase: Dictionary) -> String: return phase.get("name", "")),
		"swaps_before": data.get("phases", []).map(func(phase: Dictionary) -> int:   # per phase, counting one that lands on its first beat
			return data.get("swaps", []).filter(func(swap: Dictionary) -> bool:
				return swap.bar < phase.bar or (swap.bar == phase.bar and swap.get("beat", 1) <= 1)).size()),
	}


func beat_of(bar: float, beat_in_bar: float = 1.0) -> float:
	return (bar - 1.0) * beats_per_bar + beat_in_bar - 1.0


## For practice: leaves out everything before a phase, and the boss has already taken its share of the damage.
## The song comes in a little earlier, so hands have time to find their place.
func start_at_phase(index: int) -> void:
	if index <= 0 or index >= phases.size():
		return
	var first: float = phases[index].beat - SAME_BEAT
	start_beat = maxf(0.0, phases[index].beat - PRACTICE_LEAD_IN)
	var strikes := func(sum: int, note: ChartNote) -> int: return sum + int(note.role == Role.STRIKER)
	var before: int = notes.reduce(strikes, 0)
	is_practice = has_notes_before(index)
	notes.assign(notes.filter(func(note: ChartNote) -> bool:
		return note.beat >= first and (note.linked == null or note.linked.beat >= first)))
	# A Finisher is no use when the Parry that opens its Window was left out.
	notes.assign(notes.filter(func(note: ChartNote) -> bool:
		return note.kind != ChartNote.Kind.FINISHER or notes.any(func(n: ChartNote) -> bool:
			return n.kind == ChartNote.Kind.PARRY and n.beat <= note.beat and n.beat + n.length > note.beat)))
	var share: float = float(notes.reduce(strikes, 0)) / maxi(1, before)
	boss_hp *= share * lerpf(0.7, 1.0, share)  # a little less than fair, because the Charge starts out empty
	for swap in swaps:
		if swap.beat <= start_beat + SAME_BEAT:
			swap.warned = true
			swap.done = true


func has_notes_before(phase: int) -> bool:
	return notes.any(func(note: ChartNote) -> bool: return note.beat < phases[phase].beat - SAME_BEAT)


func phase_index_at(beat: float) -> int:
	var found := 0
	for i in phases.size():
		if phases[i].beat <= beat:
			found = i
	return found


func _read(data: Dictionary) -> void:
	id = data.get("id", "")
	title = data.get("title", "Untitled")
	boss_name = data.get("boss", "BOSS")
	bpm = _number(data, "bpm", 120.0)
	beats_per_bar = int(_number(data, "beats_per_bar", 4.0))
	var bars := _number(data, "bars", 1.0)
	total_beats = bars * beats_per_bar
	boss_hp = _number(data, "boss_hp", 1000.0)
	is_lesson = data.get("lesson", false)
	hall = maxi(0, HALLS.find(data.get("hall", HALLS[0])))
	stems = data.get("stems", {})

	for entry: Dictionary in _entries(data, "phases", ["bar", "name"]):
		phases.append({ "beat": beat_of(entry.bar), "name": entry.name })
	for entry: Dictionary in _entries(data, "swaps", ["bar"]):
		var kind_name: String = entry.get("kind", "scheduled")
		if not RoleSwap.KIND_NAMES.has(kind_name):
			errors.append("bar %d: unknown swap kind '%s'" % [entry.bar, kind_name])
			continue
		swaps.append(RoleSwap.create(beat_of(entry.bar, entry.get("beat", 1.0)), RoleSwap.KIND_NAMES[kind_name], entry.get("warn", 4.0)))
	for entry: Dictionary in _entries(data, "hints", ["bar", "text"]):
		var from := beat_of(entry.bar, entry.get("beat", 1.0))
		var roles: Array[int] = []
		match entry.get("for", "both"):
			"S": roles = [Role.STRIKER]
			"W": roles = [Role.WARDEN]
			_: roles = [Role.STRIKER, Role.WARDEN]
		hints.append({ "beat": from, "until": from + float(entry.get("beats", 4.0)), "roles": roles, "text": entry.text })

	var seen: Dictionary[int, bool] = {}
	for row: Dictionary in _entries(data, "track", ["bar"]):
		if row.bar < 1 or row.bar > bars or seen.has(int(row.bar)):
			errors.append("bar %d: %s" % [row.bar, "it is in the track twice" if seen.has(int(row.bar)) else "the song only has bars 1 to %d" % bars])
			continue
		seen[int(row.bar)] = true
		_read_bar(int(row.bar), row.get("S", ""), Role.STRIKER)
		_read_bar(int(row.bar), row.get("W", ""), Role.WARDEN)

	notes.sort_custom(func(a: ChartNote, b: ChartNote) -> bool:
		if absf(a.beat - b.beat) > 0.001:
			return a.beat < b.beat
		return a.role * 10 + a.lane < b.role * 10 + b.lane)
	for i in notes.size():
		notes[i].id = i
	_link_partners()


## A number above zero from the file. Anything else is reported, and the fallback is used instead.
func _number(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	if (value is float or value is int) and value > 0:
		return value
	errors.append("'%s' has to be a number above 0, not '%s'" % [key, value])
	return fallback


## The entries of a list that have everything they need. The others are reported and left out.
func _entries(data: Dictionary, list: String, needs: Array[String]) -> Array:
	return data.get(list, []).filter(func(entry: Variant) -> bool:
		if entry is Dictionary and entry.has_all(needs) and (entry.bar is float or entry.bar is int):
			return true
		errors.append("%s: %s needs %s" % [list, entry, " and ".join(needs)])
		return false)


## One bar of one role is a string of cells separated by spaces. The number of cells sets the
## grid: 4 cells are quarter notes, 8 are eighths, 16 are sixteenths, 12 are triplets.
func _read_bar(bar: int, text: String, role: int) -> void:
	var cells := text.split(" ", false)
	if not cells.is_empty() and cells.size() % beats_per_bar != 0 and beats_per_bar % cells.size() != 0:
		errors.append("bar %d, %s: %d cells don't fit into %d beats" % [bar, Role.title(role), cells.size(), beats_per_bar])
		return
	for i in cells.size():
		if cells[i] == ".":
			continue
		var beat := beat_of(bar) + float(i) * beats_per_bar / cells.size()
		for token in cells[i].split("+"):
			_read_token(token, beat, role, bar)


## A token is a lane, a kind letter, and sometimes a length: "2s", "3p:7", "1d:3", "2r>3".
func _read_token(token: String, beat: float, role: int, bar: int) -> void:
	var kinds: Dictionary = STRIKER_KINDS if role == Role.STRIKER else WARDEN_KINDS
	var lane := token.substr(0, 1).to_int() - 1
	var letter := token.substr(1, 1)
	var rest := token.substr(2)
	if lane < 0 or lane > 3 or not kinds.has(letter):
		errors.append("bar %d, %s: can't read '%s'" % [bar, Role.title(role), token])
		return
	var throw_lane := rest.substr(1).to_int() - 1
	if kinds[letter] == ChartNote.Kind.CATCH and (not rest.begins_with(">") or throw_lane < 0 or throw_lane > 3):
		errors.append("bar %d: a Redirect needs a lane to throw to, like '2r>3', not '%s'" % [bar, token])
		return
	var kind: ChartNote.Kind = kinds[letter]
	var length := rest.substr(1).to_float() if rest.begins_with(":") else 0.0
	if kind in LONG_KINDS:
		if length <= 0.0:
			errors.append("bar %d, %s: '%s' needs a length in beats, like '%s:4'" % [bar, Role.title(role), token, token.substr(0, 2)])
			return
	elif kind != ChartNote.Kind.CATCH and not rest.is_empty():
		errors.append("bar %d, %s: '%s' has something after the note that doesn't belong there" % [bar, Role.title(role), token])
		return
	var note := _add(kind, role, lane, beat)
	note.length = length
	if kind == ChartNote.Kind.CATCH:
		var throw := _add(ChartNote.Kind.THROW, role, throw_lane, beat + THROW_DELAY)
		note.linked = throw
		throw.linked = note


func _add(kind: ChartNote.Kind, role: int, lane: int, beat: float) -> ChartNote:
	var note := ChartNote.new()
	note.kind = kind
	note.role = role
	note.lane = lane
	note.beat = beat
	note.time = beat * sec_per_beat
	note.place = "bar %d beat %s" % [floori(beat / beats_per_bar) + 1, String.num(fmod(beat, beats_per_bar) + 1.0, 2)]
	notes.append(note)
	return note


## Finds notes that both roles play on the same beat, and joins the halves of shared notes.
func _link_partners() -> void:
	for i in notes.size():
		var a := notes[i]
		var j := i + 1
		while j < notes.size() and notes[j].beat - a.beat < SAME_BEAT:
			var b := notes[j]
			if a.role != b.role:
				a.twin = true
				b.twin = true
				if a.is_shared() and a.kind == b.kind:
					a.linked = b
					b.linked = a
			j += 1
	for note: ChartNote in notes.duplicate():
		if note.is_shared() and note.linked == null:
			errors.append("%s has no matching note on the other role's track" % note)
			notes.erase(note)
