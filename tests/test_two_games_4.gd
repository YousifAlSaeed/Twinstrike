extends "res://tests/test_two_games.gd"
## Two games again, and three fights. The guest starts the first one again from the pause menu. In the second one
## nobody plays, so they lose, and the host tries again. They play the third one to the end.


func test_a_fight_to_the_results() -> void:
	var told := await _run([], ["pause=16", "retry=1"], ["level=2", "part=6", "idle=2"])
	_check_same_result(told)
	for one: Dictionary in told:
		if not one.is_empty():
			check_equal(one.fights, 3, "they fought three times")
			check_equal(one.severed, 1, "and lost one of them")
