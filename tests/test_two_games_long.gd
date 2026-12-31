extends "res://tests/test_two_games.gd"
## A whole song in real time, so this takes minutes. Not one of the usual suites: ask for it by name.


func test_a_fight_to_the_results() -> void:
	var told := await _run(["pause=200"], ["pause=100"], ["level=1", "patience=400"], Callable(), 420.0)
	_check_same_result(told)
	print("    the songs were at most %.0f ms apart" % (_apart(told) * 1000.0))
