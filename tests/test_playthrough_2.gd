extends "res://tests/test_playthrough.gd"
## The same questions for the second level. It should be clearly harder than the first.


func _init() -> void:
	level = "res://songs/merry_ruin.json"
	average_wins = [6, 13]
	first_timer_wins = 1
