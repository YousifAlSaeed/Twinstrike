extends "res://tests/test_two_games.gd"
## Two games again: once the fight is over, the guest asks for another one.


func test_a_fight_to_the_results() -> void:
	var told := await _run([], [], ["level=2", "part=6", "again=1"])
	_check_same_result(told)
	for one: Dictionary in told:
		if not one.is_empty():
			check_equal(one.fights, 2, "they fought twice")
