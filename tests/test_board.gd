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
	check(not Settings.board_letters, "there are no letters on it")
	OptionsList.adjust(&"board_letters", 1)
	check(Settings.board_letters, "until somebody wants them")
	OptionsList.adjust(&"board_letters", 1)
	check("board_letters" in Settings.SAVED, "and that is remembered too")
	check(not Settings.timing_ball, "the notes have no ball")
	OptionsList.adjust(&"timing_ball", 1)
	check(Settings.timing_ball, "until somebody wants it")
	OptionsList.adjust(&"timing_ball", 1)
	check(not Settings.timing_ball and "timing_ball" in Settings.SAVED, "and it goes away again, and is remembered")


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


## There is one line for both roles. A note that is higher or lower than the partner's feels early or late.
func test_both_roles_have_the_same_moment() -> void:
	var battle := await _play(1, true, 0.0, 0.05)
	var board: SharedBoard = battle.highways[0]
	var alone := [0, 0]
	var together := 0
	for note in battle.chart.notes:
		if note.kind not in [ChartNote.Kind.STRIKE, ChartNote.Kind.BLOCK]:
			continue
		var ends := _ends_on_the_line(board, note)
		if board._shares(note):
			together += 1
			var partner: ChartNote = battle.chart.notes.filter(func(n: ChartNote) -> bool: return n.role != note.role and n.lane == note.lane and is_equal_approx(n.beat, note.beat))[0]
			if partner.kind in [ChartNote.Kind.STRIKE, ChartNote.Kind.BLOCK]:
				var others := _ends_on_the_line(board, partner)
				check(absf((minf(ends[0], others[0]) + maxf(ends[1], others[1])) * 0.5 - board.receptor(note.lane).y) < 1.0, "two notes have the line between them")
				check(minf(ends[1], others[1]) <= maxf(ends[0], others[0]) + 1.0, "and they don't cover each other")
		else:
			alone[note.role] += 1
			check(absf((ends[0] + ends[1]) * 0.5 - board.receptor(note.lane).y) < 1.0, "the middle of a note is on the line on its beat (%s)" % Role.title(note.role))
	check(alone.min() > 20 and together > 20, "there was something to look at (%s, %d)" % [alone, together])
	for lane in 4:
		check_equal(battle.highways[0].receptor(lane), battle.highways[1].receptor(lane), "both players have the same target")
		check(absf(board.receptor(lane).x - board.point(lane + 0.5, Highway.TOP_Y).x) < 90.0, "a lane goes nearly straight down")
	battle.free()


## With the ball, a note is above it or below it, and never moves away from it when the partner has one there too.
func test_the_ball_is_on_the_flat_side() -> void:
	var battle := await _play(1, true, 0.0, 0.05)
	var board: SharedBoard = battle.highways[0]
	Settings.timing_ball = true
	var seen := [0, 0]
	for note in battle.chart.notes:
		if note.kind not in [ChartNote.Kind.STRIKE, ChartNote.Kind.BLOCK]:
			continue
		seen[note.role] += 1
		var ends := _ends_on_the_line(board, note)
		var flat: float = ends[1] if note.role == Role.STRIKER else ends[0]
		check(board._has_ball(note), "a plain note has a ball")
		check(absf(flat - board.receptor(note.lane).y) < 2.0, "which is in the ring on the beat (%s, %.1f)" % [Role.title(note.role), flat - board.receptor(note.lane).y])
	check(seen.min() > 40, "there was something to look at (%s)" % [seen])
	Settings.timing_ball = false
	check(not battle.chart.notes.any(board._has_ball), "without the option there is none")
	battle.free()


## In a swap the notes on the road turn over. Each of them has to be still again half a beat before it is hit.
func test_notes_are_still_again_after_a_swap() -> void:
	var seen := { "swaps": 0, "turning": 0, "late": 0, "asleep": 0, "ball": 0 }
	var looked := func(battle: Battle) -> void:
		var board: SharedBoard = battle.highways[0]
		seen.swaps += int(board._since_swap < 0.03)
		for note in battle.sim.spawner.live:
			var is_turning := board._turned(note) < 1.0
			seen.turning += int(is_turning)
			if note.state == ChartNote.State.PENDING and note.beat >= board._beat and note.beat - board._beat < 0.5:
				seen.late += int(is_turning)
				seen.asleep += int(board._light_of(note) < 1.0)
				seen.ball += int(board._since_swap < 0.95 and note.beat - board._beat < 0.04)
	for level in range(1, 4):
		Settings.one_board = true
		Session.song_path = Session.SONGS[level]
		var swaps: Array = Chart.load_from(Session.song_path).swaps.map(func(swap: RoleSwap) -> float: return swap.beat)
		var battle := await SceneDriver.play(self, 0.0, 0.0, 1.0, looked, func(beat: float) -> bool: return swaps.any(func(at: float) -> bool: return beat > at - 0.3 and beat < at + 2.0))
		battle.free()
	Settings.one_board = false
	Session.song_path = Session.SONGS[1]
	check(seen.swaps > 15 and seen.turning > 500, "notes turn over (%d)" % seen.turning)
	check_equal(seen.late, 0, "but none when it is about to be hit")
	check_equal(seen.asleep, 0, "and all of them are lit by then")
	check_equal(seen.ball, 0, "and the big ball is gone")


## The highest and the lowest pixel of a note on its beat.
func _ends_on_the_line(board: SharedBoard, note: ChartNote) -> Array:
	board._lift = board._lift_of(note)
	var at := board.point(note.lane + 0.5, Highway.HIT_Y)
	board._lift = 0.0
	var ys := Array(NoteArt.base_shape(note.role)).map(func(p: Vector2) -> float: return at.y + p.y * board._note_size(note, Highway.HIT_Y).y)
	return [ys.min(), ys.max()]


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
		Settings.board_letters = level % 2 == 1
		Settings.timing_ball = level >= 2
		Session.song_path = Session.SONGS[level]
		var battle := await SceneDriver.play(self, 0.02, 0.05, 1.0, func(b: Battle) -> void:
			seen.frames += int(b.highways[0] is SharedBoard))
		check(seen.frames > 3000, "%s: %d frames" % [battle.chart.id, seen.frames])
		battle.free()
	Settings.one_board = false
	Session.song_path = Session.SONGS[1]
	Settings.board_letters = false
	Settings.timing_ball = false
