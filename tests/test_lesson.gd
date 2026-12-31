extends "res://tests/test_playthrough.gd"
## The lesson has other targets than a fight: whoever takes it gets to the end, and everybody who tries wins.


func _init() -> void:
	level = "res://songs/metronome.json"
	average_wins = [16, 16]
	good_breakers = 1.5


func test_first_timers_survive_the_first_phase() -> void:
	var r := _survey("first timers", 0.06, 0.18, 8)
	check_equal(r.wins, 8, "everybody who tries wins the lesson")
	r = _survey("worse than that", 0.075, 0.3, 8)
	check(r.wins >= 6, "even players who miss a third of the notes nearly always do (%d of 8)" % r.wins)


func test_mashing_nothing_loses() -> void:
	var r := _survey("nobody playing", 0.0, 1.0, 1)
	check_equal(r.severed, 0, "the lesson can't be lost")
	check_equal(r.wins, 0, "but it isn't won by watching")


func test_a_missing_role_loses() -> void:
	var r := _survey("one player asleep", 0.02, 0.0, 1, func(sim: BattleSim) -> void: sim.bots[1].miss_chance = 1.0)
	check_equal(r.wins, 1, "one person can finish the lesson alone")
