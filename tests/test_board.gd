extends TestSuite
## The option for one board for both players. It may change what people see, and nothing else.


func _play(level: int, shared: bool, miss: float, part: float = 1.0, wants_frame: Callable = Callable()) -> Battle:
	Settings.one_board = shared
	Session.song_path = Session.SONGS[level]
	var battle := await SceneDriver.play(self, 0.012, miss, part, Callable(), wants_frame)
	Settings.one_board = false
	Session.song_path = Session.SONGS[1]
	return battle


func test_it_is_off_until_somebody_wants_it() -> void:
	check(not Settings.one_board, "everybody starts with a board of their own")
	var battle := await _play(1, false, 0.0, 0.01)
	check(not battle.highways[0] is SharedBoard, "and then the fight has two")
	check_equal(battle.boss.scale, Vector2.ONE, "with a big boss between them")
	battle.free()
	OptionsList.adjust(&"one_board", 1)
	check(Settings.one_board, "the option turns it on")
	OptionsList.adjust(&"one_board", 1)
	check(not Settings.one_board, "and off")
	check("one_board" in Settings.SAVED, "and it is remembered")


## The same bots play the same song on both. Not a single hit may be different.
func test_the_fight_is_the_same() -> void:
	var ends := []
	for shared: bool in [false, true]:
		var battle := await _play(1, shared, 0.05, 1.0, func(_beat: float) -> bool: return false)
		check_equal(battle.highways[0] is SharedBoard, shared, "the right board")
		ends.append([battle.sim.fingerprint(), battle.sim.score.players[0].score, battle.sim.score.players[1].score])
		battle.free()
	check(ends[0][1] > 1000, "somebody played")
	check_equal(ends[0], ends[1], "the same fight")


## Two notes on one beat and in one lane have to be seen as two, and each has to land on its own half of the button.
func test_two_notes_fit_in_one_lane() -> void:
	var battle := await _play(1, true, 0.0, 0.05)
	var board: SharedBoard = battle.highways[0]
	var ends := []
	for role in 2:
		board._lift = board._toward(role) * SharedBoard.HALF
		var at := board.point(1.5, Highway.HIT_Y)
		board._lift = 0.0
		var shape := NoteArt.base_shape(role)
		var ys := Array(shape).map(func(p: Vector2) -> float: return at.y + p.y * SharedBoard.SIZE)
		ends.append([ys.min(), ys.max()])
		var who := battle.sim.roles.player_for(role, battle.sim.beat)
		check(battle.highways[who].receptor(1).distance_to(at) < 0.5, "%s: the note lands on its button" % Role.title(role))
	check(ends[Role.STRIKER][1] <= ends[Role.WARDEN][0] + 1.0, "the Striker's note ends where the Warden's begins (%s)" % [ends])
	for lane in 4:
		check(absf(board.receptor(lane).x - board.point(lane + 0.5, Highway.TOP_Y).x) < 90.0, "a lane goes straight down")
	battle.free()


## Only one person looks at the board when the partner is a CPU or at another computer.
func test_a_partner_elsewhere_is_dim() -> void:
	var battle := await _play(1, true, 0.0, 0.02)
	var board: SharedBoard = battle.highways[0]
	var types := ControlScheme.Type
	for case: Array in [[types.KEYBOARD_LEFT, types.KEYBOARD_RIGHT, false, false], [types.KEYBOARD_BOTH, types.CPU, false, true],
			[types.ONLINE, types.GAMEPAD, true, false], [types.CPU, types.CPU, false, false]]:
		for who in 2:
			battle.inputs[who].scheme = ControlScheme.create(case[who])
		for who in 2:
			check_equal(board._dim_for(who) < 1.0, case[2 + who], "player %d of %s" % [who + 1, case.slice(0, 2)])
	battle.free()


## Every frame of every song is drawn, with some mistakes, so that everything that can be on a board has been.
## A mistake in the drawing is an error in the log, and that fails the suite.
func test_everything_can_be_drawn() -> void:
	for level in Session.SONGS.size():
		var seen := { "frames": 0 }
		Settings.one_board = true
		Session.song_path = Session.SONGS[level]
		var battle := await SceneDriver.play(self, 0.02, 0.05, 1.0, func(b: Battle) -> void:
			seen.frames += int(b.highways[0] is SharedBoard))
		check(seen.frames > 3000, "%s: %d frames" % [battle.chart.id, seen.frames])
		battle.free()
	Settings.one_board = false
	Session.song_path = Session.SONGS[1]
