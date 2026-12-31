class_name Judgement
extends RefCounted
## How close a press was to the beat, and what that is worth.

enum { PERFECT, GREAT, GOOD, MISS }

## Largest allowed error for each judgement, in seconds either side of the beat.
const WINDOWS: Array[float] = [0.045, 0.090, 0.130]
const POINTS: Array[int] = [100, 70, 35, 0]
const DAMAGE: Array[float] = [1.0, 0.85, 0.6, 0.0]
const TITLES: Array[String] = ["PERFECT", "GREAT", "GOOD", "MISS"]


## `leniency` widens every window. 1.35 means 35% wider.
static func from_error(error: float, leniency: float = 1.0) -> int:
	var size := absf(error)
	for judgement in WINDOWS.size():
		if size <= WINDOWS[judgement] * leniency:
			return judgement
	return MISS
