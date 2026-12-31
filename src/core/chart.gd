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
var boss_hp: float = 1000.0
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
		"difficulty": int(data.get("difficulty", 1)), "about": data.get("about", ""),
		"music": data.get("stems", {}).get("backing", ""),
		"hall": maxi(0, HALLS.find(data.get("hall", HALLS[0]))), "beats_per_bar": int(data.get("beats_per_bar", 4)),
		"phases": data.get("phases", []).map(func(phase: Dictionary) -> String: return phase.get("name", "")),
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
	notes.assign(notes.filter(func(note: ChartNote) -> bool:
		return note.beat >= first and (note.linked == null or note.linked.beat >= first)))
	var share: float = float(notes.reduce(strikes, 0)) / maxi(1, before)
	boss_hp *= share * lerpf(0.7, 1.0, share)  # a little less than fair, because the Charge starts out empty
	for swap in swaps:
		if swap.beat <= start_beat + SAME_BEAT:
			swap.warned = true
			swap.done = true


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
	bpm = data.get("bpm", 120.0)
	beats_per_bar = int(data.get("beats_per_bar", 4))
	total_beats = float(data.get("bars", 1)) * beats_per_bar
	boss_hp = data.get("boss_hp", 1000.0)
	hall = maxi(0, HALLS.find(data.get("hall", HALLS[0])))
	stems = data.get("stems", {})

	for entry: Dictionary in data.get("phases", []):
		phases.append({ "beat": beat_of(entry.bar), "name": entry.name })
	for entry: Dictionary in data.get("swaps", []):
		var kind_name: String = entry.get("kind", "scheduled")
		if not RoleSwap.KIND_NAMES.has(kind_name):
			errors.append("bar %d: unknown swap kind '%s'" % [entry.bar, kind_name])
			continue
		swaps.append(RoleSwap.create(beat_of(entry.bar, entry.get("beat", 1.0)), RoleSwap.KIND_NAMES[kind_name], entry.get("warn", 4.0)))
	for entry: Dictionary in data.get("hints", []):
		var from := beat_of(entry.bar, entry.get("beat", 1.0))
		var roles: Array[int] = []
		match entry.get("for", "both"):
			"S": roles = [Role.STRIKER]
			"W": roles = [Role.WARDEN]
			_: roles = [Role.STRIKER, Role.WARDEN]
		hints.append({ "beat": from, "until": from + float(entry.get("beats", 4.0)), "roles": roles, "text": entry.text })

	for row: Dictionary in data.get("track", []):
		_read_bar(int(row.bar), row.get("S", ""), Role.STRIKER)
		_read_bar(int(row.bar), row.get("W", ""), Role.WARDEN)

	notes.sort_custom(func(a: ChartNote, b: ChartNote) -> bool:
		if absf(a.beat - b.beat) > 0.001:
			return a.beat < b.beat
		return a.role * 10 + a.lane < b.role * 10 + b.lane)
	for i in notes.size():
		notes[i].id = i
	_link_partners()


## One bar of one role is a string of cells separated by spaces. The number of cells sets the
## grid: 4 cells are quarter notes, 8 are eighths, 16 are sixteenths, 12 are triplets.
func _read_bar(bar: int, text: String, role: int) -> void:
	var cells := text.split(" ", false)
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
	var note := _add(kinds[letter], role, lane, beat)
	if rest.begins_with(":"):
		note.length = rest.substr(1).to_float()
	if note.kind == ChartNote.Kind.CATCH:
		var throw := _add(ChartNote.Kind.THROW, role, throw_lane, beat + THROW_DELAY)
		note.linked = throw
		throw.linked = note
	elif (note.is_hold() or note.kind == ChartNote.Kind.PARRY) and note.length <= 0.0:
		errors.append("bar %d, %s: '%s' needs a length in beats, like '%s:4'" % [bar, Role.title(role), token, token])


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
