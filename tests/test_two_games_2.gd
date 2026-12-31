extends "res://tests/test_two_games.gd"
## Two games again: the line breaks, first for a moment and then for good.


func test_a_fight_to_the_results() -> void:
	var told := await _run([], [], ["level=1", "part=5"], func(time: float) -> void:
		line.cut((time > 14.0 and time < 15.8) or (time > 16.7 and time < 18.7)))  # again during the 3-2-1
	_check_same_result(told)
	if not told[0].is_empty() and not told[1].is_empty():
		check(told[0].pauses >= 1 and told[1].pauses >= 1, "a silence pauses the fight for both")
		var apart := _apart(told)
		print("    the songs were at most %.0f ms apart" % (apart * 1000.0))
		check(apart < SAME_MOMENT, "and afterwards they are together again (%.3f s apart)" % apart)


func test_a_line_that_is_cut() -> void:
	var told := await _run([], [], ["level=1", "part=5"], func(time: float) -> void: line.cut(time > 12.0))
	for one: Dictionary in told:
		check(not one.is_empty(), "both have something to say")
		if not one.is_empty():
			check_equal(one.end, "stopped", "the fight stops")
			check_equal(one.stopped, Online.MESSAGES[Online.End.LOST], "and says why")
			check_equal(one.end_page, Title.Page.ONLINE, "then it is back where one can host or join again")
