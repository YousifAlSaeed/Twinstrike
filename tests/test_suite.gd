class_name TestSuite
extends Node
## Base class for tests. Every method whose name starts with "test_" is run by test_runner.gd.

const STEP := 1.0 / 120.0

var failures: PackedStringArray = []
var checks: int = 0
var current: String = ""


func check(passed: bool, message: String) -> void:
	checks += 1
	if not passed:
		failures.append("%s: %s" % [current, message])


func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, expected, actual])


func check_near(actual: float, expected: float, message: String, tolerance: float = 0.001) -> void:
	check(absf(actual - expected) <= tolerance, "%s (expected %s, got %s)" % [message, expected, actual])


## Builds a small fight from track rows, e.g. [[1, "2s . . .", "2b . . ."]].
func make_sim(rows: Array, swaps: Array = [], extra: Dictionary = {}) -> BattleSim:
	var data := {
		"id": "test", "title": "Test", "boss": "TEST", "bpm": 120, "beats_per_bar": 4, "bars": 32, "boss_hp": 10000,
		"swaps": swaps, "track": [],
	}
	for row: Array in rows:
		data.track.append({ "bar": row[0], "S": row[1], "W": row[2] })
	data.merge(extra, true)
	var chart := Chart.new()
	chart._read(data)
	check(chart.errors.is_empty(), "test chart is valid: %s" % ", ".join(chart.errors))
	var sim := BattleSim.new()
	add_child(sim)
	sim.setup(chart)
	sim.step(0.0)  # the game always steps before it reads input
	return sim


## Runs the simulation forward to a beat.
func run_to(sim: BattleSim, beat: float) -> void:
	var target := beat * sim.chart.sec_per_beat
	while sim.time < target:
		sim.step(minf(sim.time + STEP, target))


## Moves to a beat, then presses with the given error in seconds.
func press_at(sim: BattleSim, player: int, role: int, lane: int, beat: float, error: float = 0.0) -> void:
	run_to(sim, beat + error / sim.chart.sec_per_beat)
	sim.press(player, role, lane - 1, beat * sim.chart.sec_per_beat + error)


func release_at(sim: BattleSim, player: int, role: int, lane: int, beat: float) -> void:
	run_to(sim, beat)
	sim.release(player, role, lane - 1, beat * sim.chart.sec_per_beat)
