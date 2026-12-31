class_name NoteSpawner
extends Node
## Feeds notes from the chart into play. `live` holds every note that is on screen or still matters,
## sorted by beat. The Judge matches presses against it and the highways draw it.

const LOOK_AHEAD := 7.0  ## beats before a note is due
const LINGER := 2.0      ## beats a finished note stays, so it can fade out

var live: Array[ChartNote] = []

var _notes: Array[ChartNote] = []
var _next: int = 0
var _first: int = 0      ## every note before this one is finished and gone


func setup(chart: Chart) -> void:
	_notes = chart.notes
	_next = 0
	_first = 0
	live.clear()


func update(beat: float) -> void:
	while _next < _notes.size() and _notes[_next].beat <= beat + LOOK_AHEAD:
		live.append(_notes[_next])
		_next += 1
	for i in range(live.size() - 1, -1, -1):
		if live[i].is_settled() and live[i].end_beat() < beat - LINGER:
			live.remove_at(i)
	while _first < _next and (live.is_empty() or _notes[_first] != live[0]):
		_first += 1


## Only the notes around the present are copied: the ones before them can't change any more, and nobody has
## touched the ones after them. A tactical swap can reach a little further than the look-ahead.
func copy_from(other: NoteSpawner, beat: float) -> void:
	var from := mini(_first, other._first)
	var end := maxi(_next, other._next)
	while end < _notes.size() and _notes[end].beat <= beat + LOOK_AHEAD * 2.0:
		end += 1
	for i in range(from, end):
		_notes[i].copy_from(other._notes[i])
	_next = other._next
	_first = other._first
	live.clear()
	var there := 0
	for i in range(_first, _next):
		if there < other.live.size() and other.live[there] == other._notes[i]:
			live.append(_notes[i])
			there += 1


func is_finished() -> bool:
	return _next >= _notes.size() and live.all(func(note: ChartNote) -> bool: return note.is_settled())
