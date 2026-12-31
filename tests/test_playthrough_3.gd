extends "res://tests/test_playthrough.gd"
## The same questions for the last level. Most pairs should need a few tries.


func _init() -> void:
	level = "res://songs/janus.json"
	average_wins = [2, 9]
	first_timer_wins = 0
