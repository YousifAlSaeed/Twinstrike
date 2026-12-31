extends TestSuite
## A robot plays the whole level by sending real keyboard events for both players.


func test_real_key_presses_win_the_level() -> void:
	Session.schemes = [
		ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)]
	var battle: Battle = (load(Session.BATTLE) as PackedScene).instantiate()
	battle.pause_on_focus_loss = false
	add_child(battle)
	var robot := KeyRobot.new(battle)
	robot.link_beats = [40.0]
	add_child(robot)
	await SceneDriver.drive(self, battle, 1.0)
	check(battle.sim.link.is_boss_dead, "both keyboard sides together kill the boss")
	check_equal(battle.sim.score.tactical_swaps, 1, "Space and Enter on the same beat trigger a tactical swap")
	for player in 2:
		var score := battle.sim.score.players[player]
		check(score.counts[Judgement.MISS] <= 4, "player %d misses almost nothing (%s)" % [player + 1, score.counts])
	robot.free()
	battle.queue_free()
