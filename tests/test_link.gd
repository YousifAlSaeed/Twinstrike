extends TestSuite
## The rules between the two players: Windows, Pressure, Charge, staggers, jams, beams and Resonance.

const S := Role.STRIKER
const W := Role.WARDEN


func test_parry_opens_a_window_and_strikes_hit_harder() -> void:
	var sim := make_sim([[2, "2s . 2s .", ". 2p:6 . ."]])
	var damage: Array[float] = []
	sim.link.boss_hit.connect(func(amount: float, _n: ChartNote) -> void: damage.append(amount))
	press_at(sim, 0, S, 2, 4.0)
	press_at(sim, 1, W, 2, 5.0)
	check_equal(sim.link.window_tier, 1, "the Window is open")
	press_at(sim, 0, S, 2, 6.0)
	check_equal(damage, [10.0, 20.0] as Array[float], "double damage inside")


func test_a_sloppy_parry_only_blocks() -> void:
	var sim := make_sim([[2, ". . . .", "2p:6 . . ."]])
	press_at(sim, 1, W, 2, 4.0, 0.1)
	check_equal(sim.link.window_tier, 0, "a Good does not open a Window")
	check_near(sim.link.integrity, 100.0, "but it does stop the hit")


func test_missed_attacks_hurt() -> void:
	var sim := make_sim([[2, ". . . .", "2b . 2p:4 ."]])
	run_to(sim, 5.5)
	check_near(sim.link.integrity, 95.0, "a Block is worth 5")
	run_to(sim, 8.0)
	check_near(sim.link.integrity, 88.0, "a Parry is worth 7")


func test_more_parries_raise_the_tier_to_four_times() -> void:
	var sim := make_sim([[2, ". . . .", "2p:6 3p:6 2p:6 3p:6"], [3, "2s . . .", ". . . ."]])
	var damage: Array[float] = []
	sim.link.boss_hit.connect(func(amount: float, _n: ChartNote) -> void: damage.append(amount))
	for i in 4:
		press_at(sim, 1, W, 2 + i % 2, 4.0 + i)
	check_equal(sim.link.window_tier, 3, "three tiers at most")
	check_near(sim.link.window_end, 13.0, "and the last parry extended it")
	press_at(sim, 0, S, 2, 8.0)
	check_equal(damage, [40.0] as Array[float], "four times the damage")


func test_finisher_cashes_the_window_in() -> void:
	var sim := make_sim([[2, ". . 4f .", "2p:6 . . ."]])
	var cleared: Array[int] = []
	var damage: Array[float] = []
	sim.link.window_cleared.connect(func(tier: int, _p: int) -> void: cleared.append(tier))
	sim.link.boss_hit.connect(func(amount: float, _n: ChartNote) -> void: damage.append(amount))
	sim.link.pressure = 1
	press_at(sim, 1, W, 2, 4.0, 0.06)
	press_at(sim, 0, S, 4, 6.0)
	check_equal(cleared, [1] as Array[int], "cleared at tier 1")
	check_equal(damage, [120.0] as Array[float], "60 times 2")
	check_equal(sim.link.window_tier, 0, "and the Window closes")
	check_equal(sim.link.pressure, 0, "taking one Pressure with it")
	check_equal(sim.score.players[0].score, 200, "its own points still get the Window multiplier")


func test_finisher_is_sealed_without_a_window() -> void:
	var sim := make_sim([[2, ". . 4f .", ". . . ."]])
	var damage: Array[float] = []
	sim.link.boss_hit.connect(func(amount: float, _n: ChartNote) -> void: damage.append(amount))
	press_at(sim, 0, S, 4, 6.0)
	check_equal(damage, [10.0] as Array[float], "a sealed Finisher barely scratches it")
	check_equal(sim.score.finishers_cleared, 0, "and clears nothing")


func test_a_miss_in_the_window_collapses_it() -> void:
	var sim := make_sim([[2, ". 2s . 2s", "2p:8 . . ."], [3, ". . . .", "2b . . ."]])
	press_at(sim, 1, W, 2, 4.0, 0.06)
	run_to(sim, 6.0)
	check_equal(sim.link.window_tier, 0, "collapsed")
	check_equal(sim.link.pressure, 1, "one Pressure")
	check_near(sim.link.integrity, 100.0 - 4.0 * 1.3, "and it stings")
	var before := sim.link.integrity
	run_to(sim, 9.0)
	check_near(before - sim.link.integrity, 5.0 * 1.3, "Pressure makes the next hit 30% stronger")


func test_a_miss_outside_a_window_costs_only_the_combo() -> void:
	var sim := make_sim([[2, "2s . . .", ". . . ."]])
	run_to(sim, 6.0)
	check_near(sim.link.integrity, 100.0, "no damage")
	check_equal(sim.link.pressure, 0, "no Pressure")


func test_a_window_fades_if_nobody_cashes_it_in() -> void:
	var sim := make_sim([[2, ". . . .", "2p:2 . . ."]])
	press_at(sim, 1, W, 2, 4.0)
	run_to(sim, 6.2)
	check(sim.link.is_window_open(), "a little grace at the end")
	run_to(sim, 6.4)
	check(not sim.link.is_window_open(), "then it closes")
	check_equal(sim.link.pressure, 0, "with no penalty")


func test_full_charge_turns_a_heavy_into_a_breaker() -> void:
	var sim := make_sim([[2, "2h . . .", ". 2b . ."], [4, ". . . .", ". 2b . ."]])
	sim.link.charge = 100.0
	run_to(sim, 3.0)
	var heavy := sim.chart.notes[0]
	check(sim.link.is_breaker(heavy), "the next Heavy is shown as a Breaker")
	press_at(sim, 0, S, 2, 4.0)
	check_near(sim.link.boss_hp, 10000.0 - 120.0, "120 damage")
	check_near(sim.link.charge, 0.0, "Charge is spent")
	check(sim.link.is_staggered(11.9) and not sim.link.is_staggered(12.1), "staggered for 8 beats")
	press_at(sim, 1, W, 2, 5.0, 0.1)
	check_equal(sim.link.window_tier, 1, "a Block now opens a Window, with wider timing")
	press_at(sim, 1, W, 2, 13.0)
	check_equal(sim.link.window_tier, 0, "once the boss recovers it is only a Block again")


func test_a_block_on_the_breaker_beat_does_not_depend_on_who_is_faster() -> void:
	for warden_error: float in [-0.03, 0.03]:
		var sim := make_sim([[2, "2h . . .", "2b . . ."]])
		sim.link.charge = 100.0
		if warden_error < 0.0:
			press_at(sim, 1, W, 2, 4.0, warden_error)
			press_at(sim, 0, S, 2, 4.0)
		else:
			press_at(sim, 0, S, 2, 4.0)
			press_at(sim, 1, W, 2, 4.0, warden_error)
		check_equal(sim.link.window_tier, 0, "still only a Block (Warden %+.2f s)" % warden_error)


func test_a_landed_finisher_adds_charge() -> void:
	var sim := make_sim([[2, ". 2f . 3f", "2p:3 . . ."]])
	press_at(sim, 1, W, 2, 4.0)
	press_at(sim, 0, S, 2, 5.0)
	check_near(sim.link.charge, 5.0, "in a Window")
	press_at(sim, 0, S, 3, 7.0)
	check_near(sim.link.charge, 5.0, "but not when it is sealed")


func test_charge_comes_from_both_players() -> void:
	var sim := make_sim([[2, "2s . . .", ". 2r>3 . ."]])
	press_at(sim, 0, S, 2, 4.0)
	check_near(sim.link.charge, 3.0, "a Strike")
	press_at(sim, 1, W, 2, 5.0)
	press_at(sim, 1, W, 3, 5.5)
	check_near(sim.link.charge, 13.0, "and a Redirect")


func test_a_missed_catch_cancels_the_throw() -> void:
	var sim := make_sim([[2, ". . . .", "2r>3 . . ."]])
	run_to(sim, 8.0)
	check_near(sim.link.integrity, 95.0, "hurt once, not twice")
	check_equal(sim.score.players[1].counts[Judgement.MISS], 1, "one miss on the record")


func test_cover_protects_the_partner() -> void:
	var sim := make_sim([[2, ". 2s 3s .", "2c . . ."], [3, ". 2s . .", ". . . ."]])
	run_to(sim, 4.5)
	check(sim.link.is_jammed(S, 1), "the Striker's lane 2 is jammed")
	var combo_broken := [false]
	sim.score.combo_broken.connect(func(p: int, _was: int) -> void: combo_broken[0] = combo_broken[0] or p == 0)
	press_at(sim, 0, S, 2, 5.0)
	press_at(sim, 0, S, 3, 6.0)
	check_equal(sim.score.players[0].counts, [1, 0, 0, 0] as Array[int], "lane 2 is dead, lane 3 is fine")
	check(not combo_broken[0], "it isn't held against the Striker")
	press_at(sim, 0, S, 2, 9.0)
	check_equal(sim.score.players[0].counts[Judgement.PERFECT], 2, "and it clears after 4 beats")


func test_striker_cover_protects_the_warden() -> void:
	var sim := make_sim([[2, "4c . . .", ". 4b . ."]])
	run_to(sim, 8.0)
	check_near(sim.link.integrity, 97.5, "a jammed attack does half damage")
	check_equal(sim.score.players[1].counts, [0, 0, 0, 0] as Array[int], "and isn't the Warden's fault")


func test_dropping_the_beam_knocks_the_drill_loose() -> void:
	var sim := make_sim([[2, "2d:3 . . .", "1g:3 . . ."]])
	var knocked := [0]
	sim.link.drill_knocked.connect(func(_n: ChartNote) -> void: knocked[0] += 1)
	press_at(sim, 0, S, 2, 4.0)
	press_at(sim, 1, W, 1, 4.0)
	release_at(sim, 1, W, 1, 5.1)
	check_equal(knocked[0], 1, "the Drill is knocked loose")
	check_equal(sim.score.players[0].combo, 1, "but the Striker keeps their combo")
	run_to(sim, 9.0)
	check_near(sim.link.integrity, 100.0 - 4 * 2.0, "the beam burns until it ends")


func test_resonance_needs_both_players() -> void:
	var rows := [[2, "2R:4 . . .", "3R:4 . . ."]]
	var sim := make_sim(rows)
	sim.link.integrity = 50.0
	sim.link.pressure = 2
	press_at(sim, 0, S, 2, 4.0)
	press_at(sim, 1, W, 3, 4.0, 0.03)
	run_to(sim, 8.2)
	check(sim.link.is_resonating(), "both held it")
	check_near(sim.link.integrity, 65.0, "it heals")
	check_equal(sim.link.pressure, 0, "and clears Pressure")
	check_near(sim.score.resonance_credit, 1.0, "in sync, so full credit")

	sim = make_sim(rows)
	var broken: Array[int] = []
	sim.link.resonance_broken.connect(func(p: int) -> void: broken.append(p))
	press_at(sim, 0, S, 2, 4.0)
	press_at(sim, 1, W, 3, 4.0)
	release_at(sim, 1, W, 3, 6.0)
	run_to(sim, 9.0)
	check(not sim.link.is_resonating(), "one player let go")
	check_equal(broken, [1] as Array[int], "and the game knows who")
	check_equal(sim.score.players[0].counts[Judgement.MISS], 0, "the other player isn't blamed")


func test_window_survives_an_emergency_swap() -> void:
	var sim := make_sim([[2, ". . . .", "3p:9 . . ."], [4, "4f . . .", ". . . ."]], [{ "bar": 3, "beat": 1, "kind": "emergency", "warn": 2 }])
	press_at(sim, 1, W, 3, 4.0)
	run_to(sim, 9.0)
	check(sim.link.is_window_open(), "still open after the swap")
	press_at(sim, 1, S, 4, 12.0)
	check_equal(sim.score.finishers_cleared, 1, "and the player who opened it finishes it")


func test_twin_strike_needs_both() -> void:
	var sim := make_sim([[2, "2s 2s . .", "2b 2b . ."]])
	press_at(sim, 0, S, 2, 4.0)
	check_equal(sim.score.twins_struck, 0, "not yet")
	press_at(sim, 1, W, 2, 4.0, 0.02)
	check_equal(sim.score.twins_struck, 1, "both landed")
	press_at(sim, 0, S, 2, 5.0)
	run_to(sim, 7.0)
	check_equal(sim.score.twins_struck, 1, "one player alone doesn't count")


func test_boss_only_dies_to_the_last_hit() -> void:
	var rows := [[2, "2s . . .", ". . . ."], [3, "1T . . .", "1T . . ."]]
	var sim := make_sim(rows)
	sim.link.boss_hp = 5.0
	press_at(sim, 0, S, 2, 4.0)
	check_near(sim.link.boss_hp, 1.0, "it hangs on")
	press_at(sim, 0, S, 1, 8.0)
	check(sim.link.is_boss_dead, "a fully worn down boss falls to one hit")

	sim = make_sim(rows)
	sim.link.boss_hp = 1100.0
	press_at(sim, 0, S, 1, 8.0)
	check(not sim.link.is_boss_dead, "at 11% it takes both")
	press_at(sim, 1, W, 1, 8.0, 0.02)
	check(sim.link.is_boss_dead, "and together they do it")

	sim = make_sim(rows)
	sim.link.boss_hp = 2000.0
	press_at(sim, 0, S, 1, 8.0)
	press_at(sim, 1, W, 1, 8.0, 0.02)
	check(not sim.link.is_boss_dead, "at 20% it survives")


func test_running_out_of_integrity_ends_the_fight() -> void:
	var sim := make_sim([[2, ". . . .", "2b . . ."]])
	var ended := [0]
	sim.link.severed.connect(func() -> void: ended[0] += 1)
	sim.link.integrity = 3.0
	run_to(sim, 8.0)
	check_equal(ended[0], 1, "severed once")
	check(sim.is_over(), "and the fight is over")

	sim = make_sim([[2, ". . . .", "2b . . ."]])
	sim.link.no_fail = true
	sim.link.integrity = 3.0
	run_to(sim, 8.0)
	check_near(sim.link.integrity, 1.0, "no-fail holds on at 1")


func test_mastery_leans_on_the_weaker_role() -> void:
	var score := ScoreKeeper.new()
	add_child(score)
	score.players[0].points = [100.0, 50.0]
	score.players[0].possible = [100.0, 100.0]
	check_near(score.mastery(0), 0.65 * 0.5 + 0.35 * 1.0, "65% weak role, 35% strong role")
	score.players[0].points = [100.0, 10.0]
	score.players[0].possible = [100.0, 10.0]
	check_near(score.mastery(0), 0.65 * 0.7 + 0.35 * 1.0, "avoiding a role caps it at 70%")


func test_breaker_is_only_promised_while_a_heavy_is_left() -> void:
	var sim := make_sim([[2, "1h . . .", ""], [3, ". . . 1s", ""]])
	run_to(sim, 3.0)
	sim.link.charge = LinkSystem.CHARGE_MAX
	check(sim.link.is_breaker_ready(), "ready while the Heavy is still ahead")
	run_to(sim, 6.0)
	check_equal(sim.link.charge, LinkSystem.CHARGE_MAX, "missing the Heavy keeps the Charge")
	check(not sim.link.is_breaker_ready(), "but nothing is promised once the last Heavy has gone by")


func test_finisher_beat_does_not_depend_on_who_is_faster() -> void:
	for warden_first: bool in [true, false]:
		var sim := make_sim([[2, "1h . 4f .", "2p:6 . 2b ."]])
		sim.link.charge = LinkSystem.CHARGE_MAX
		press_at(sim, 1, Role.WARDEN, 2, 4.0)
		press_at(sim, 0, Role.STRIKER, 1, 4.0)  # a Breaker, so the next Block is a Parry
		var tiers: Array[int] = []
		sim.link.window_cleared.connect(func(tier: int, _player: int) -> void: tiers.append(tier))
		if warden_first:
			press_at(sim, 1, Role.WARDEN, 2, 6.0, -0.02)
			press_at(sim, 0, Role.STRIKER, 4, 6.0)
		else:
			press_at(sim, 0, Role.STRIKER, 4, 6.0, -0.02)
			press_at(sim, 1, Role.WARDEN, 2, 6.0)
		check_equal(tiers, [1] as Array[int], "the Finisher takes the Window as it was (Warden first: %s)" % warden_first)
		check(not sim.link.is_window_open(), "and nothing opens right after it (Warden first: %s)" % warden_first)
