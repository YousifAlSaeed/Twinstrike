extends TestSuite
## Runs the real battle scene with two bots, drawing code included, from the first beat to the
## results. Catches the mistakes that rules tests can't see. The other levels extend this suite.

var level: int = 0      ## index in Session.SONGS


func test_good_bots_win_the_real_scene() -> void:
	Session.song_path = Session.SONGS[level]
	var battle := await SceneDriver.play(self, 0.012, 0.0, 1.0)
	check_equal(battle.state, Battle.State.OVER, "the fight ended by itself")
	check(battle.sim.link.is_boss_dead, "the boss is dead")
	check_equal(Session.last_request, Session.RESULTS, "the results screen was asked for")
	check(Session.result.get("won", false), "the result says they won")
	check_equal(Session.result.rank, "S", "near-perfect play is an S")
	battle.queue_free()
	Session.song_path = Session.SONGS[0]


## Practice from the last part: it plays to the end, can be won, and only counts what was played.
func test_practice_from_the_last_part() -> void:
	Session.song_path = Session.SONGS[level]
	Session.start_phase = Chart.peek(Session.song_path).phases.size() - 1
	var battle := await SceneDriver.play(self, 0.012, 0.0, 1.0)
	check(battle.chart.start_beat > 100.0, "the song started late")
	check(battle.sim.link.is_boss_dead, "the boss is dead")
	check(Session.result.is_practice, "it is marked as practice")
	check_equal(Session.result.players[0].counts[3] + Session.result.players[1].counts[3], 0, "nothing before that part counts as missed")
	Session.start_phase = 0
	Session.song_path = Session.SONGS[0]
	battle.queue_free()

