class_name TapTest
extends RefCounted
## Works out one player's timing from two rows of taps: first on a beat they can only hear, then on
## notes they can only see. The calibration screen collects the taps, this does the arithmetic.
##
## How late a tap arrives, measured from the beat:
##   HEARD = delay of the sound + delay of the button + how early or late this person likes to press
##   SEEN  = delay of the picture + delay of the button + the same habit
##
## Notes are judged by where they are drawn, so the press delay is SEEN, habit included.
## The sound delay is HEARD - SEEN: how far the sound is behind the picture. The button and the habit
## cancel out. Below zero, the picture is the late one, which is common on televisions.

enum Row { HEARD, SEEN }

const WARM_UP := 4               ## the first taps don't count: everybody needs a moment to find the beat
const WANTED := 16               ## taps that do count
const ENOUGH := 10               ## fewer than this and there is no answer
const TOO_UNEVEN_MS := 45.0      ## more scatter than this and the answer would be a guess
const EARLIEST := 0.2            ## a tap in the last fifth before a beat belongs to that beat, any other to the one before

var _taps: Array[Array] = [[], []]     # per Row, in milliseconds after the beat


## Sound can easily be 300 ms late and never early, so the search is lopsided.
static func after_beat_ms(time: float, sec_per_beat: float) -> float:
	return (fposmod(time / sec_per_beat + EARLIEST, 1.0) - EARLIEST) * sec_per_beat * 1000.0


func add(row: Row, after_ms: float) -> void:
	_taps[row].append(after_ms)


func count(row: Row) -> int:
	return _taps[row].size()


func is_untouched() -> bool:
	return _taps[Row.HEARD].is_empty() and _taps[Row.SEEN].is_empty()


func is_done(row: Row) -> bool:
	return count(row) >= WARM_UP + WANTED


## The taps that count.
func counted(row: Row) -> Array:
	return _taps[row].slice(WARM_UP, WARM_UP + WANTED)


## The average of the middle half, so a few wild taps change nothing. The one in the middle would do that too,
## but at 60 frames per second it moves in steps.
func delay_ms(row: Row) -> float:
	var sorted := counted(row)
	if sorted.is_empty():
		return 0.0
	sorted.sort()
	@warning_ignore("integer_division")
	var edge := sorted.size() / 4
	var middle := sorted.slice(edge, sorted.size() - edge)
	return middle.reduce(func(sum: float, tap: float) -> float: return sum + tap, 0.0) / middle.size()


## How much the taps scatter around that, comparable to a standard deviation.
func spread_ms(row: Row) -> float:
	var middle := delay_ms(row)
	return 1.4826 * _median(counted(row).map(func(tap: float) -> float: return absf(tap - middle)))


func is_usable() -> bool:
	for row: Row in [Row.HEARD, Row.SEEN]:
		if counted(row).size() < ENOUGH or spread_ms(row) > TOO_UNEVEN_MS:
			return false
	return true


func press_delay_ms() -> float:
	return delay_ms(Row.SEEN)


func sound_delay_ms() -> float:
	return delay_ms(Row.HEARD) - delay_ms(Row.SEEN)


static func _median(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	@warning_ignore("integer_division")
	var middle := sorted.size() / 2
	return sorted[middle] if sorted.size() % 2 == 1 else (sorted[middle - 1] + sorted[middle]) * 0.5
