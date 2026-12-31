class_name Seat
extends RefCounted
## One of the two computers in a shared fight: what it shows, and what it knows.

var stage := BattleSim.new()
var fight := SharedFight.new()
var hits: int = 0


func _init(parent: Node, player: int, level: String, no_fail: bool, press_delay: float = 0.0) -> void:
	var chart := Chart.load_from(level)
	parent.add_child(stage)
	parent.add_child(fight)
	stage.setup(chart, no_fail)
	fight.press_delay = press_delay
	fight.setup(stage, player, Chart.load_from.bind(level), no_fail, end())
	stage.judge.note_hit.connect(func(note: ChartNote) -> void: hits += int(note.player == player))


func end() -> float:
	return (stage.chart.total_beats - 1.0) * stage.chart.sec_per_beat


func free_all() -> void:
	stage.free()
	fight.free()
