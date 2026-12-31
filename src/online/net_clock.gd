class_name NetClock
extends RefCounted
## Finds out what time it is on the partner's computer. "What does your clock say?" takes a moment there and a
## moment back. The quickest answer had the least waiting in it, so it is the one to believe.

const KEEP := 32          ## answers to choose from

var _trips: PackedInt64Array = []     ## how long each answer took, there and back
var _offsets: PackedInt64Array = []   ## what it said about the difference between the clocks


## All in microseconds: when I asked and when the answer came by my clock, and their clock in between.
func add(asked: int, theirs: int, now: int) -> void:
	var trip := now - asked
	if trip < 0 or trip > 10_000_000:
		return
	if _offsets.size() >= KEEP:
		_trips.remove_at(0)
		_offsets.remove_at(0)
	@warning_ignore("integer_division")
	_offsets.append(theirs + trip / 2 - now)
	_trips.append(trip)


func count() -> int:
	return _trips.size()


## Their clock minus mine.
func offset() -> int:
	var best := _best()
	return _offsets[best] if best >= 0 else 0


## Milliseconds a message needs in one direction.
func lag_ms() -> float:
	var best := _best()
	return _trips[best] / 2000.0 if best >= 0 else 0.0


func _best() -> int:
	var best := -1
	for i in _trips.size():
		if best < 0 or _trips[i] <= _trips[best]:
			best = i
	return best
