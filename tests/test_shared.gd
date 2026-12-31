extends TestSuite
## The parts of a fight on two computers: whose press counts when, what a copy has to hold, and what happens to
## packets that no honest game would send. Whole fights are in test_shared_fights.gd.

const LEVEL := "res://songs/iron_cantor.json"

var rng := RandomNumberGenerator.new()


func test_my_own_hit_counts_at_once() -> void:
	var side := Seat.new(self, 0, LEVEL, false)
	var note: ChartNote = side.stage.chart.notes.filter(func(n: ChartNote) -> bool: return side.stage.roles.player_for(n.role, n.beat) == 0)[0]
	side.fight.advance(note.time)
	side.fight.press(note.role, note.lane, note.time + 0.01)
	check_equal(side.hits, 1, "before anything was heard from the partner")
	check_equal(note.state, ChartNote.State.DONE, "the note is gone")
	side.fight.advance(note.time + 0.05)
	check_equal(note.state, ChartNote.State.DONE, "and stays gone")
	check_equal(side.stage.score.players[0].score, 100, "with its points")
	side.free_all()


## The partner pressed in time, but the news needs longer than the note's whole timing window.
func test_a_late_message_is_no_late_press() -> void:
	var side := Seat.new(self, 0, LEVEL, false)
	var note: ChartNote = side.stage.chart.notes.filter(func(n: ChartNote) -> bool: return side.stage.roles.player_for(n.role, n.beat) == 1)[0]
	side.fight.advance(note.time + 0.5)
	check_equal(note.state, ChartNote.State.PENDING, "nobody calls it a miss while it isn't known")
	var packet := SharedFight.Packet.new()
	var press := SharedFight.Press.new()
	press.at = note.time + 0.02
	press.what = SharedFight.What.DOWN
	press.role = note.role
	press.lane = note.lane
	packet.presses = [press]
	packet.known = note.time + 0.4
	check(side.fight.receive(packet), "it is accepted")
	side.fight.advance(note.time + 0.51)
	check_equal(note.judgement, Judgement.PERFECT, "it is judged by when it was pressed")
	side.free_all()


## Every variable of the rules has to be in copy_from(). This finds the one that somebody forgets next year.
func test_a_copy_is_complete() -> void:
	var from := BattleSim.new()
	var to := BattleSim.new()
	for sim: BattleSim in [from, to]:
		add_child(sim)
		sim.setup(Chart.load_from(LEVEL), true)
		sim.step(0.0)
	rng.seed = 77
	var events := ScriptPlayer.plan(from.chart, func(_n: ChartNote) -> float: return rng.randfn(0.0, 0.05), func(_n: ChartNote) -> bool: return rng.randf() > 0.2)
	for i in 300:
		events.append([rng.randf() * 100.0, i % 2, rng.randi() % 2, rng.randi() % 4, i / 2 % 3, 0.0])
	ScriptPlayer.sort(events)
	var compared := [0]
	ScriptPlayer.run(from, events, func() -> float: return 1.0 / 60.0, 100.0, 0.0, func(sim: BattleSim) -> void:
		if randi() % 40 > 0:
			return
		to.copy_from(sim)
		compared[0] += 1
		for pair: Array in [[from.roles, to.roles], [from.spawner, to.spawner], [from.judge, to.judge], [from.link, to.link], [from.score, to.score], [from, to]]:
			_compare_objects(pair[0], pair[1])
		for i in from.chart.notes.size():
			_compare_objects(from.chart.notes[i], to.chart.notes[i])
		for i in from.roles.swaps.size():
			_compare_objects(from.roles.swaps[i], to.roles.swaps[i])
		for i in 2:
			_compare_objects(from.score.players[i], to.score.players[i]))
	check(compared[0] > 50, "it was compared often (%d times)" % compared[0])
	from.free()
	to.free()


func _compare_objects(a: Object, b: Object) -> void:
	for property in a.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var one: String = _plain(a.get(property.name))
			var two: String = _plain(b.get(property.name))
			if one != two:
				check(false, "%s.%s is not copied: %s and %s" % [(a.get_script() as Script).get_global_name(), property.name, one, two])


## Objects are named by what they are, because the copy has objects of its own.
func _plain(value: Variant) -> String:
	if value is ChartNote:
		return "note %d" % value.id
	if value is Object:
		return "object"
	if value is Array:
		return str(value.map(_plain))
	if value is Dictionary:
		return str(value.keys()) + str(value.values().map(_plain))
	return var_to_str(value)


# --- somebody sends rubbish

func test_impossible_packets_are_refused() -> void:
	var side := Seat.new(self, 0, LEVEL, false)
	side.fight.advance(5.0)
	var good := func() -> SharedFight.Packet:
		var packet := SharedFight.Packet.new()
		packet.known = 4.0
		for at: float in [2.0, 3.0]:
			var press := SharedFight.Press.new()
			press.at = at
			press.what = SharedFight.What.DOWN
			packet.presses.append(press)
		return packet
	var spoilers := {
		"a time that is no number": func(p: SharedFight.Packet) -> void: p.presses[1].at = NAN,
		"a press at the end of time": func(p: SharedFight.Packet) -> void: p.presses[1].at = INF,
		"presses in the wrong order": func(p: SharedFight.Packet) -> void: p.presses[0].at = 3.5,
		"a press after what is known": func(p: SharedFight.Packet) -> void: p.known = 2.5,
		"a fifth lane": func(p: SharedFight.Packet) -> void: p.presses[0].lane = 4,
		"a role that nobody has": func(p: SharedFight.Packet) -> void: p.presses[0].role = 3,
		"an unknown button": func(p: SharedFight.Packet) -> void: p.presses[0].what = 9 as SharedFight.What,
		"a hole in the list": func(p: SharedFight.Packet) -> void: p.first = 7,
		"news of presses I never made": func(p: SharedFight.Packet) -> void: p.got = 1,
		"known until never": func(p: SharedFight.Packet) -> void: p.known = NAN,
	}
	for what: String in spoilers:
		var packet: SharedFight.Packet = good.call()
		spoilers[what].call(packet)
		check(not side.fight.receive(packet), what)
	check(side.fight.receive(good.call()), "a good one is fine")
	check(side.fight.receive(good.call()), "and so is the same one again")
	var early: SharedFight.Packet = good.call()
	early.first = 2
	early.presses.assign([good.call().presses[1]])
	check(not side.fight.receive(early), "a press before the time that was already settled")
	side.free_all()


func test_bytes_survive_the_trip_and_rubbish_does_not() -> void:
	var packet := SharedFight.Packet.new()
	packet.known = INF
	packet.got = 12
	packet.first = 345
	packet.check_tick = 960
	packet.check = 0xFFFFFFFE
	for i in SharedFight.PER_PACKET:
		var press := SharedFight.Press.new()
		press.at = i * 0.1
		press.what = i % 3 as SharedFight.What
		press.role = i % 3
		press.lane = i % 4
		packet.presses.append(press)
	var bytes := Wire.pack_input(7, packet)
	check(bytes.size() < Wire.BIGGEST, "the biggest packet fits (%d bytes)" % bytes.size())
	check_equal(Wire.fight_of(bytes), 7, "the fight")
	var back := Wire.unpack_input(bytes)
	check(back.known == INF and back.got == 12 and back.first == 345 and back.check_tick == 960 and back.check == 0xFFFFFFFE, "the numbers")
	for i in SharedFight.PER_PACKET:
		var a := packet.presses[i]
		var b := back.presses[i]
		check(a.at == b.at and a.what == b.what and a.role == b.role and a.lane == b.lane, "press %d" % i)
	check(Wire.unpack_input(bytes.slice(0, -1)) == null, "one byte short")
	bytes.append(0)
	check(Wire.unpack_input(bytes) == null, "one byte too long")

	check_equal(Wire.unpack(Wire.pack(Wire.Say.RESUME, [3, 2, -123456789012, 1.25])), [Wire.Say.RESUME, 3, 2, -123456789012, 1.25], "other messages")
	check(Wire.unpack(Wire.pack(Wire.Say.READY, [1, 1, NAN])).is_empty(), "no times that are no numbers")
	check(Wire.unpack(PackedByteArray()).is_empty(), "nothing is not a message")
	rng.seed = 5
	for i in 3000:
		var noise := PackedByteArray()
		for j in rng.randi() % 80:
			noise.append(rng.randi() % (16 if j == 0 else 256))
		Wire.unpack(noise)
		Wire.unpack_input(noise)
	check(true, "random bytes never break anything")


## Names sort by where they are in memory unless they are text, and that is different on every computer.
func test_the_rules_are_read_in_the_same_order_everywhere() -> void:
	for script in SameGame.RULES:
		var names := SameGame.names_in(script.get_script_constant_map())
		var there := script.get_script_constant_map().keys().map(func(name: StringName) -> String: return String(name))
		there.sort()
		check(not names.is_empty() or there.is_empty(), "%s has names" % script.get_global_name())
		check_equal(names, there, "%s from A to Z" % script.get_global_name())
	var mixed := {}
	for letter in "qhzbtwacmx":
		mixed[StringName("made_up_name_" + letter)] = 1
	check_equal("".join(SameGame.names_in(mixed).map(func(name: String) -> String: return name.right(1))), "abchmqtwxz", "names that nobody used before too")


func test_the_partners_clock() -> void:
	var clock := NetClock.new()
	rng.seed = 9
	var ahead := 5_000_000_123
	for i in 40:
		var asked := i * 250_000
		var there := 8000 + rng.randi() % 60000
		var back := 8000 + (rng.randi() % 60000 if i % 5 > 0 else 0)
		clock.add(asked, asked + there + ahead, asked + there + back)
	check_near(clock.offset() - ahead, 0.0, "the clocks agree within a few milliseconds, although the line is uneven", 12000.0)
	check(clock.lag_ms() >= 8.0 and clock.lag_ms() < 25.0, "the lag is about right (%.1f ms)" % clock.lag_ms())
	check_equal(clock.count(), NetClock.KEEP, "old answers are forgotten")
