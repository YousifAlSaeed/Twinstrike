extends TestSuite
## Role swaps: who plays what, when warnings fire, and the swap the players trigger themselves.

const FULL := "2s 3s 2s 3s"
const GUARD := "2b 3b 2b 3b"


func _song(bars: int = 20) -> Array:
	var rows := []
	for bar in range(1, bars + 1):
		rows.append([bar, FULL, GUARD])
	return rows


func test_roles_flip_at_the_exact_beat() -> void:
	var sim := make_sim([[1, "2s . . .", "2b . . ."]], [{ "bar": 2, "beat": 1, "kind": "scheduled", "warn": 4 }, { "bar": 3, "beat": 3, "kind": "emergency", "warn": 2 }])
	check_equal(sim.roles.role_at(0, 0.0), Role.STRIKER, "player 1 starts as the Striker")
	check_equal(sim.roles.role_at(1, 0.0), Role.WARDEN, "player 2 starts as the Warden")
	check_equal(sim.roles.role_at(0, 3.99), Role.STRIKER, "not yet")
	check_equal(sim.roles.role_at(0, 4.0), Role.WARDEN, "swapped exactly on the beat")
	check_equal(sim.roles.player_for(Role.STRIKER, 4.0), 1, "player 2 now has the Striker track")
	check_equal(sim.roles.role_at(0, 10.0), Role.STRIKER, "the second swap flips it back")


func test_warning_count_and_swap_fire_once_each() -> void:
	var sim := make_sim(_song(5), [{ "bar": 4, "beat": 1, "kind": "scheduled", "warn": 8 }])
	var log: Array[String] = []
	sim.roles.swap_warned.connect(func(_s: RoleSwap) -> void: log.append("warn@%d" % roundi(sim.beat)))
	sim.roles.swap_counted.connect(func(_s: RoleSwap, left: int) -> void: log.append("%d@%d" % [left, roundi(sim.beat)]))
	sim.roles.swapped.connect(func(_s: RoleSwap) -> void: log.append("swap@%d" % roundi(sim.beat)))
	run_to(sim, 16.0)
	check_equal(log, ["warn@4", "4@8", "3@9", "2@10", "1@11", "swap@12"] as Array[String], "warning, countdown and swap")


func test_emergency_notes_stay_hidden_until_the_siren() -> void:
	var sim := make_sim(_song(4), [{ "bar": 2, "beat": 3, "kind": "emergency", "warn": 2 }])
	run_to(sim, 3.9)
	check(sim.roles.is_revealed(5.0), "notes before the swap are visible")
	check(not sim.roles.is_revealed(6.0), "notes after it are hidden")
	run_to(sim, 4.0)
	check(sim.roles.is_revealed(6.0), "the siren reveals them")


func test_swapped_player_plays_the_other_track() -> void:
	var sim := make_sim([[1, "2s . . .", ". . . ."], [2, ". 2s . .", ". . . ."]], [{ "bar": 2, "beat": 1, "kind": "scheduled", "warn": 4 }])
	var hits: Array[int] = []
	sim.judge.note_hit.connect(func(n: ChartNote) -> void: hits.append(n.player))
	press_at(sim, 0, Role.STRIKER, 2, 0.0)
	press_at(sim, 0, Role.STRIKER, 2, 5.0)
	check_equal(hits, [0] as Array[int], "player 1 can't hit player 2's note after the swap")
	press_at(sim, 1, Role.STRIKER, 2, 5.0, 0.01)
	check_equal(hits, [0, 1] as Array[int], "player 2 can")


func test_tactical_swap_needs_both_on_the_same_strong_beat() -> void:
	var sim := make_sim(_song())
	run_to(sim, 8.0)
	sim.press_link(0, 4.0)
	check_equal(sim.roles.swaps.size(), 0, "one player is not enough")
	run_to(sim, 10.0)
	sim.press_link(1, 5.0)
	check_equal(sim.roles.swaps.size(), 0, "two different strong beats don't count")
	sim.press_link(0, 5.05)
	check_equal(sim.roles.swaps.size(), 1, "both on beat 3 of the bar does it")
	check_near(sim.roles.swaps[0].beat, 12.0, "it lands on the next bar line")
	run_to(sim, 12.1)
	check_equal(sim.roles.role_now(0), Role.WARDEN, "and the roles really change")


func test_tactical_swap_gives_enough_warning() -> void:
	var sim := make_sim(_song())
	run_to(sim, 8.0)
	sim.press_link(0, 4.0)
	sim.press_link(1, 4.0)
	check_near(sim.roles.swaps[0].beat, 12.0, "asked on beat 1, lands a full bar later")
	check(sim.roles.swaps[0].warn >= 2.0, "never less than two beats of warning")


func test_tactical_swap_is_refused() -> void:
	var sim := make_sim(_song(), [{ "bar": 6, "beat": 1, "kind": "scheduled", "warn": 8 }])
	var reasons: Array[String] = []
	sim.roles.link_refused.connect(func(_p: int, why: String) -> void: reasons.append(why))
	run_to(sim, 5.0)
	sim.press_link(0, 2.5)
	run_to(sim, 16.0)
	sim.press_link(0, 8.0)
	check_equal(reasons, ["OFF THE BEAT", "LINK LOCKED"] as Array[String], "off the beat, and too close to a charted swap")
	run_to(sim, 32.0)
	sim.press_link(0, 16.0)
	sim.press_link(1, 16.0)
	run_to(sim, 40.0)
	sim.press_link(0, 20.0)
	check_equal(reasons[-1], "RECHARGING", "not twice in a row")


func test_tactical_swap_clears_pressure_and_the_next_beat() -> void:
	var sim := make_sim(_song())
	sim.link.pressure = 2
	run_to(sim, 8.0)
	sim.press_link(0, 4.0)
	sim.press_link(1, 4.0)
	check_equal(sim.link.pressure, 0, "pressure is gone")
	var cleared := sim.spawner.live.filter(func(n: ChartNote) -> bool: return n.state == ChartNote.State.VOID)
	check_equal(cleared.size(), 2, "both notes on the landing beat are cleared")
	for note: ChartNote in cleared:
		check_near(note.beat, 12.0, "only the landing beat")


func test_link_in_a_waltz() -> void:
	var rows := []
	for bar in range(1, 25):
		rows.append([bar, "1s . .", "1b . ."])
	for beat: float in [6.0, 7.0, 8.0]:
		var sim := make_sim(rows, [], { "beats_per_bar": 3, "bpm": 150 })
		run_to(sim, beat)
		for player in 2:
			sim.press_link(player, beat * sim.chart.sec_per_beat)
		check_equal(sim.score.tactical_swaps, 1 if beat == 6.0 else 0, "only the first beat of a bar is strong (beat %d)" % (int(beat) % 3 + 1))
		if beat == 6.0:
			check_near(sim.roles.swaps[0].beat, 9.0, "it lands on the next bar line")


func test_fast_songs_leave_time_after_a_tactical_swap() -> void:
	var sim := make_sim([[1, "1s . . .", "1b . . ."], [2, "1s . . .", "1b . . ."], [3, "1s 1s 2s . 3s . . .", "1b . . ."], [4, "1s 1s 2s . 3s . . .", "1b . . ."], [12, "1s . . .", "1b . . ."]], [], { "bpm": 180 })
	run_to(sim, 6.0)
	for player in 2:
		sim.press_link(player, 6.0 * sim.chart.sec_per_beat)
	check_near(sim.roles.swaps[0].beat, 12.0, "two beats would be over too soon at 180 BPM")
	run_to(sim, 11.0)
	var left := sim.chart.notes.filter(func(n: ChartNote) -> bool: return n.beat >= 12.0 and n.beat < 16.0 and n.state == ChartNote.State.PENDING)
	check(left.all(func(n: ChartNote) -> bool: return (n.beat - 12.0) * sim.chart.sec_per_beat >= 0.44), "nothing comes within 0.45 seconds: %s" % [left])


func test_tactical_swap_never_lands_inside_a_hold() -> void:
	var rows := [[1, "1s . . .", "1b . . ."], [2, "2s . . .", "2b . . ."], [3, ". . 2R:6 .", ". . 2R:6 ."], [12, "1s . . .", "1b . . ."]]
	var sim := make_sim(rows)
	run_to(sim, 10.0)
	check(not sim.roles.tactical_available(), "and nothing suggests it")
	for player in 2:
		sim.press_link(player, 10.0 * sim.chart.sec_per_beat)
	check_equal(sim.score.tactical_swaps, 0, "beat 12 is in the middle of the hold")


## The screen only offers a swap when pressing Link on the next strong beat would really work.
func test_the_offer_to_swap_is_always_true() -> void:
	for path: String in Session.SONGS:
		var chart := Chart.load_from(path)
		var every := 2.0 if chart.beats_per_bar == 4 else 3.0
		var wrong := 0
		var offered := 0
		for i in int(chart.total_beats / every) - 1:
			var sim := BattleSim.new()
			add_child(sim)
			sim.setup(Chart.load_from(path))
			sim.link.no_fail = true
			for beat in range(0, int(i * every) + 1, 4):
				sim.step(beat * chart.sec_per_beat)
			sim.step((i * every - 0.5) * chart.sec_per_beat)
			var offer := sim.roles.tactical_available()
			for player in 2:
				sim.press_link(player, i * every * chart.sec_per_beat)
			offered += 1 if offer else 0
			wrong += 1 if offer != (sim.score.tactical_swaps == 1) else 0
			sim.free()
		check_equal(wrong, 0, "%s: offers that were wrong" % chart.id)
		check(offered > 10, "%s: there are chances to swap (%d)" % [chart.id, offered])


func test_buttons_of_the_next_role_are_forgiven() -> void:
	var sim := make_sim([[1, "1s . . .", "1b . . ."], [4, "1s . . .", "1b . . ."]], [{ "bar": 3, "beat": 1, "kind": "scheduled", "warn": 4 }])
	var scolded := [0]
	sim.judge.wrong_stance.connect(func(_p: int) -> void: scolded[0] += 1)
	press_at(sim, 0, Role.WARDEN, 1, 7.8)
	check_equal(scolded[0], 0, "a hair before the swap")
	press_at(sim, 0, Role.STRIKER, 1, 8.5)
	check_equal(scolded[0], 0, "or just after it, with the old ones")
	press_at(sim, 0, Role.STRIKER, 1, 10.5)
	check_equal(scolded[0], 1, "but not for good")

