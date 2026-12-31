class_name NoteSpawner
extends Node
## Feeds notes from the chart into play. `live` holds every note that is on screen or still matters,
## sorted by beat. The Judge matches presses against it and the highways draw it.

const LOOK_AHEAD := 7.0  ## beats before a note is due
const LINGER := 2.0      ## beats a finished note stays, so it can fade out

var live: Array[ChartNote] = []

var _notes: Array[ChartNote] = []
var _next: int = 0


func setup(chart: Chart) -> void:
	_notes = chart.notes
	_next = 0
	live.clear()


func update(beat: float) -> void:
	while _next < _notes.size() and _notes[_next].beat <= beat + LOOK_AHEAD:
		live.append(_notes[_next])
		_next += 1
	for i in range(live.size() - 1, -1, -1):
		if live[i].is_settled() and live[i].end_beat() < beat - LINGER:
			live.remove_at(i)


func is_finished() -> bool:
	return _next >= _notes.size() and live.all(func(note: ChartNote) -> bool: return note.is_settled())
