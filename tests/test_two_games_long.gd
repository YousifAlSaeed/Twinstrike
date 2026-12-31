extends "res://tests/test_two_games.gd"
## A whole song in real time, so this takes minutes. Not one of the usual suites: ask for it by name.


func test_a_fight_to_the_results() -> void:
	var told := await _run(["pause=200"], ["pause=100"], ["level=1", "patience=400"], Callable(), 420.0)
	_check_same_result(told)
	if told[0].is_empty() or told[1].is_empty():
		return
	print("    the songs were at most %.0f ms apart" % (_apart(told) * 1000.0))
	# One line for every moment at which a person might notice. A computer with too much to do makes some.
	for one: Array in told[0].samples:
		for other: Array in told[1].samples:
			var apart: float = (one[1] - one[0]) - (other[1] - other[0])
			if one[2] == other[2] and absf(one[0] - other[0]) < 0.25 and absf(apart) > 0.05:
				print("    at %.1f s the host was %+.0f ms ahead" % [one[1], apart * 1000.0])
