extends TestSuite
## Timing windows, misses, holds and stray presses. The test charts run at 120 BPM, so a beat is 0.5 s.


func test_timing_windows() -> void:
	for case: Array in [
		[0.0, Judgement.PERFECT], [0.044, Judgement.PERFECT], [-0.044, Judgement.PERFECT],
		[0.046, Judgement.GREAT], [-0.089, Judgement.GREAT], [0.091, Judgement.GOOD], [-0.129, Judgement.GOOD],
		[0.131, Judgement.MISS],
	]:
		check_equal(Judgement.from_error(case[0]), case[1], "error of %s s" % case[0])
	check_equal(Judgement.from_error(0.060, 1.35), Judgement.PERFECT, "a stagger widens the windows")


func test_press_is_judged_by_its_own_time() -> void:
	var sim := make_sim([[2, "2s . . .", ". . . ."]])
	var hits: Array[ChartNote] = []
	sim.judge.note_hit.connect(func(n: ChartNote) -> void: hits.append(n))
	press_at(sim, 0, Role.STRIKER, 2, 4.0, 0.07)
	check_equal(hits.size(), 1, "the note is hit")
	check_equal(hits[0].judgement, Judgement.GREAT, "70 ms late is Great")
	check_near(hits[0].error, 0.07, "and the error is recorded")


func test_a_note_nobody_presses_is_missed_once() -> void:
	var sim := make_sim([[2, "2s . . .", ". . . ."]])
	var missed: Array[ChartNote] = []
	sim.judge.note_missed.connect(func(n: ChartNote) -> void: missed.append(n))
	run_to(sim, 4.0 + 0.12 / 0.5)
	check_equal(missed.size(), 0, "still hittable 120 ms late")
	run_to(sim, 8.0)
	check_equal(missed.size(), 1, "missed exactly once")
	check_equal(missed[0].player, 0, "and it belongs to the Striker")


func test_wrong_lane_and_empty_presses_are_free() -> void:
	var sim := make_sim([[2, "2s . . .", ". . . ."]])
	var empty := [0]
	sim.judge.pressed_nothing.connect(func(_p: int, _r: int, _l: int) -> void: empty[0] += 1)
	press_at(sim, 0, Role.STRIKER, 3, 4.0)
	press_at(sim, 0, Role.STRIKER, 2, 4.0, 0.01)
	check_equal(empty[0], 1, "the wrong lane does nothing")
	check_equal(sim.score.players[0].counts, [1, 0, 0, 0] as Array[int], "and the right lane still counts")


func test_wrong_stance_is_pointed_out() -> void:
	var sim := make_sim([[1, "2s . . .", ". . . ."], [3, "2s . . .", "2b . . ."]], [{ "bar": 2, "beat": 1, "kind": "scheduled", "warn": 4 }])
	var warned: Array[int] = []
	sim.judge.wrong_stance.connect(func(p: int) -> void: warned.append(p))
	press_at(sim, 0, Role.STRIKER, 2, 4.5)
	check_equal(warned.size(), 0, "just after a swap the old buttons are forgiven")
	press_at(sim, 0, Role.STRIKER, 2, 8.0)
	check_equal(warned, [0] as Array[int], "later the game points at the right ones")


## With the same buttons for both roles, the note decides which one was meant. Player 1 has a Strike just before the
## swap and a Block after it, both in lane 2.
func test_shared_buttons_around_a_swap() -> void:
	for step: Array in [
		[3.75, 0.12, Role.STRIKER, "late for the last note before the swap, after the line"],
		[3.75, -0.12, Role.STRIKER, "early for it"],
		[5.0, -0.12, Role.WARDEN, "early for the first note after the swap"],
		[5.0, 0.12, Role.WARDEN, "late for it"],
	]:
		var sim := make_sim([[1, "2s . . . . . . . . . . . . . . 2s", ". . . ."], [2, ". . . .", ". 2b . ."]], [{ "bar": 2, "beat": 1, "kind": "scheduled", "warn": 3 }])
		var hit: Array[ChartNote] = []
		sim.judge.note_hit.connect(func(note: ChartNote) -> void: hit.append(note))
		press_at(sim, 0, Role.EITHER, 2, step[0], step[1])
		check_equal(hit.map(func(note: ChartNote) -> Array: return [note.role, note.beat]), [[step[2], step[0]]], step[3])
		sim.free()


func test_shared_buttons_are_never_the_wrong_ones() -> void:
	var sim := make_sim([[1, "2s . . .", ". . . ."], [3, "2s . . .", "2b . . ."]], [{ "bar": 2, "beat": 1, "kind": "scheduled", "warn": 4 }])
	var wrong := [0]
	var empty: Array[int] = []
	sim.judge.wrong_stance.connect(func(_p: int) -> void: wrong[0] += 1)
	sim.judge.pressed_nothing.connect(func(_p: int, role: int, _l: int) -> void: empty.append(role))
	for beat: float in [2.0, 3.9, 4.1, 6.5]:
		press_at(sim, 0, Role.EITHER, 1, beat)
	check_equal([wrong[0], empty], [0, [Role.STRIKER, Role.STRIKER, Role.WARDEN, Role.WARDEN] as Array[int]], "nothing there, but nothing wrong either")
	press_at(sim, 0, Role.EITHER, 2, 8.0)
	press_at(sim, 1, Role.EITHER, 2, 8.0)
	check_equal([sim.score.players[0].counts[0], sim.score.players[1].counts[0]], [1, 1], "each player hits the note of their own role")


func test_a_shared_button_holds() -> void:
	for early: bool in [false, true]:
		var sim := make_sim([[2, "2d:2 . . .", ". . . ."]])
		var ended := []
		sim.judge.hold_finished.connect(func(_n: ChartNote) -> void: ended.append("finished"))
		sim.judge.hold_dropped.connect(func(_n: ChartNote) -> void: ended.append("dropped"))
		press_at(sim, 0, Role.EITHER, 2, 4.0)
		release_at(sim, 0, Role.EITHER, 2, 4.75 if early else 6.0)
		run_to(sim, 7.0)
		check_equal(ended, ["dropped" if early else "finished"], "letting go counts for the note it holds")
		sim.free()


func test_fast_notes_in_one_lane_are_taken_in_order() -> void:
	var sim := make_sim([[2, "2s 2s . . . . . .", ". . . ."]])
	press_at(sim, 0, Role.STRIKER, 2, 4.0, 0.1)
	press_at(sim, 0, Role.STRIKER, 2, 4.5, 0.0)
	check_equal(sim.score.players[0].counts, [1, 0, 1, 0] as Array[int], "a late first hit doesn't eat the second note")


## At 175 BPM two eighths are only 171 ms apart. One missed note must not drag the rest of the run down.
func test_one_miss_stays_one_miss() -> void:
	var sim := make_sim([[2, "2s 2s 2s 2s 2s 2s 2s 2s", ". . . ."]], [], { "bpm": 175 })
	for i in range(1, 8):
		press_at(sim, 0, Role.STRIKER, 2, 4.0 + i * 0.5, -0.044)
	run_to(sim, 9.0)
	check_equal(sim.score.players[0].counts, [7, 0, 0, 1] as Array[int], "one miss, seven perfect")


func test_hold_pays_out_and_finishes_by_itself() -> void:
	var sim := make_sim([[2, "2d:3 . . .", ". . . ."]])
	var events := { "ticks": 0, "finished": 0, "dropped": 0 }
	sim.judge.hold_ticked.connect(func(_n: ChartNote) -> void: events.ticks += 1)
	sim.judge.hold_finished.connect(func(_n: ChartNote) -> void: events.finished += 1)
	sim.judge.hold_dropped.connect(func(_n: ChartNote) -> void: events.dropped += 1)
	press_at(sim, 0, Role.STRIKER, 2, 4.0)
	run_to(sim, 9.0)
	check_equal(events, { "ticks": 6, "finished": 1, "dropped": 0 }, "three beats held")
	check_equal(sim.score.players[0].combo, 2, "the start and the end both count toward combo")


func test_letting_go_early_drops_the_hold() -> void:
	var sim := make_sim([[2, "2d:3 . . .", ". . . ."]])
	var dropped := [0]
	sim.judge.hold_dropped.connect(func(_n: ChartNote) -> void: dropped[0] += 1)
	press_at(sim, 0, Role.STRIKER, 2, 4.0)
	release_at(sim, 0, Role.STRIKER, 2, 5.2)
	check_equal(dropped[0], 1, "dropped")
	check_equal(sim.score.players[0].combo, 0, "and the combo is gone")


func test_letting_go_slightly_early_is_fine() -> void:
	var sim := make_sim([[2, "2d:3 . . .", ". . . ."]])
	press_at(sim, 0, Role.STRIKER, 2, 4.0)
	release_at(sim, 0, Role.STRIKER, 2, 6.8)
	check_equal(sim.score.players[0].combo, 2, "a fifth of a beat early still counts")


func test_last_hit_takes_any_button() -> void:
	var sim := make_sim([[2, "1T . . .", "1T . . ."]])
	press_at(sim, 0, Role.WARDEN, 4, 4.0)
	press_at(sim, 1, Role.STRIKER, 3, 4.0, 0.16)
	check_equal(sim.score.players[0].counts[Judgement.PERFECT], 1, "even from the other button set")
	check_equal(sim.score.players[1].counts[Judgement.MISS], 0, "and its timing is wider")
