extends OnlineSuite
## The line to a partner: greeting, lobby, pauses, and everybody who should not get in.
## What takes long to notice is in test_online_waits.gd, and whole fights in two games are in test_two_games.gd.


func test_two_games_find_each_other() -> void:
	Session.song_path = Session.SONGS[2]
	Session.start_phase = 3
	Settings.no_fail = true
	await _connect_both(0.03, 0.01, 0.1)
	check(host.me() == 0 and guest.me() == 1, "the host is player 1")
	check(await _until(func() -> bool: return guest.song == 2 and guest.part == 3 and guest.no_fail), "the guest knows the host's lobby")
	Session.song_path = Session.SONGS[1]
	Session.start_phase = 0
	Settings.no_fail = false
	host.share_lobby()
	check(await _until(func() -> bool: return guest.song == 1 and guest.part == 0 and not guest.no_fail), "and hears of every change")
	await _wait(0.8)
	check_near(guest._clock.offset(), 0.0, "on one computer both have the same clock", 15000.0)
	check(guest.lag_ms() > 25.0 and guest.lag_ms() < 60.0, "the lag is measured (%.0f ms)" % guest.lag_ms())
	_hang_up()


func test_a_partner_who_leaves() -> void:
	await _connect_both()
	var said := [""]
	host.ended.connect(func(message: String) -> void: said[0] = message)
	guest.leave()
	check(await _until(func() -> bool: return said[0] != ""), "the host hears of it")
	check_equal(said[0], host.MESSAGES[host.End.LEFT], "in the right words")
	check_equal(host.state, host.State.OFF, "and the line is closed")
	host.host(HERE, port)
	check_equal(host.state, host.State.HOSTING, "the same port can be used again at once")
	_hang_up()


func test_a_third_player_is_told_that_it_is_full() -> void:
	await _connect_both()
	var third := _new_online()
	third.join(HERE, port)
	check(await _until(func() -> bool: return third.state == third.State.OFF), "it is sent away")
	check_equal(third.notice, third.MESSAGES[third.End.FULL], "with the reason")
	check(host.is_linked() and guest.is_linked(), "and the two others play on")
	third.free()
	_hang_up()


func test_another_version_is_told_so() -> void:
	for case: Array in [[1, "VERSION"], [2, "VERSION"], [3, "LEVELS"]]:
		port = BadLine.free_port()
		host = _new_online()
		host.host(HERE, port)
		var net := ENetConnection.new()
		net.create_host(1, 2)
		var peer := net.connect_to_host(HERE, port, 2)
		var greeting := [Wire.MAGIC, SameGame.PROTOCOL, SameGame.rules(), SameGame.levels()]
		greeting[case[0]] = (greeting[case[0]] + 1) % 65536
		var reason := [-1]
		check(await _until(func() -> bool:
			var event := net.service()
			if event[0] == ENetConnection.EVENT_CONNECT:
				peer.send(0, Wire.pack(Wire.Say.HELLO, greeting), ENetPacketPeer.FLAG_RELIABLE)
			elif event[0] == ENetConnection.EVENT_DISCONNECT:
				reason[0] = event[2]
			return reason[0] >= 0), "it is sent away")
		check_equal(reason[0], host.End[case[1]], "because of its %s" % case[1])
		check(host.state == host.State.HOSTING and not host.notice.is_empty(), "the host is told, and goes on waiting")
		net.destroy()
		host.free()


## Someone who has the right version and then sends rubbish. Nothing may crash, and the line has to close.
func test_a_partner_who_sends_rubbish() -> void:
	seed(4)
	var rubbish: Array[PackedByteArray] = [
		PackedByteArray([255, 1, 2]), PackedByteArray([Wire.Say.INPUT]), Wire.pack(Wire.Say.FIGHT, [1, 0, 0, 0]),
		Wire.pack(Wire.Say.SETUP, [200, 0, 0]), Wire.pack(Wire.Say.HELLO, [1, 2, 3, 4]), Wire.pack(Wire.Say.BEGIN, [0, 1]).slice(0, 5),
	]
	var big := PackedByteArray()
	big.resize(60000)
	rubbish.append(big)
	for bytes in rubbish:
		await _connect_both()
		guest._partner.send(0, bytes, ENetPacketPeer.FLAG_RELIABLE)
		check(await _until(func() -> bool: return not host.is_linked()), "the host hangs up (%d bytes)" % bytes.size())
		check_equal(host.notice, host.MESSAGES[host.End.NONSENSE], "and says why")
		_hang_up()
	await _connect_both()
	host._partner.send(0, Wire.pack(Wire.Say.FIGHT, [1, 1, 99, 0]), ENetPacketPeer.FLAG_RELIABLE)
	check(await _until(func() -> bool: return not guest.is_linked()), "a guest doesn't start a part that doesn't exist")
	_hang_up()


# --- one fight: start, pause, go on

func test_both_start_and_go_on_at_the_same_moment() -> void:
	await _connect_both(0.05, 0.02, 0.1)
	await _wait(1.0)
	var begins := [0, 0]
	var resumes := [[], []]
	var pauses := [0, 0]
	var calls := [0, 0]
	for i in 2:
		var side: Node = [host, guest][i]
		side.fight_called.connect(func() -> void: calls[i] += 1)
		side.begun.connect(func(at: int) -> void: begins[i] = at)
		side.pause_came.connect(func() -> void: pauses[i] += 1)
		side.resumed.connect(func(at: int, song_time: float) -> void: resumes[i] = [at, song_time])
	Session.is_pinned = true
	guest._in_fight = true
	host._in_fight = true
	guest.call_fight(0)
	check(await _until(func() -> bool: return calls == [1, 1]), "a fight the guest asked for begins on both sides")
	host.tell_loaded()
	await _wait(0.3)
	check_equal(begins, [0, 0], "the song waits for whoever loads slower")
	guest.tell_loaded()
	check(await _until(func() -> bool: return begins[0] > 0 and begins[1] > 0), "then both know when it starts")
	check(begins[0] > Time.get_ticks_usec() + 500_000, "which is still a while away")
	check_near(begins[0] - begins[1], 0.0, "at the same moment", 15000.0)

	guest.tell_pause()
	host.tell_pause()  # both at once
	await _wait(0.3)
	check_equal(pauses, [0, 0], "two pauses at once are one pause")
	host.tell_ready(20.0)
	await _wait(0.3)
	check(resumes[0].is_empty() and guest.is_partner_ready(), "one of them can't carry on alone, but the other one hears of it")
	guest.tell_pause()
	check(await _until(func() -> bool: return pauses[0] == 1), "another pause is heard")
	check(not guest.is_partner_ready(), "and everybody has to say again that they are ready")
	guest.tell_ready(20.25)
	host.tell_ready(20.0)
	check(await _until(func() -> bool: return resumes[0].size() == 2 and resumes[1].size() == 2), "when both have, the song goes on")
	var here: float = resumes[0][0] / 1_000_000.0 - resumes[0][1]
	var there: float = resumes[1][0] / 1_000_000.0 - resumes[1][1]
	check_near(here - there, 0.0, "and it is at the same place on both sides", 0.015)
	_hang_up()


# --- addresses

func test_addresses() -> void:
	check_equal(Online.clean("  100.101.102.103\n"), "100.101.102.103", "a pasted address")
	check_equal(Online.clean("My-PC.tail1234.ts.net"), "my-pc.tail1234.ts.net", "a computer name")
	check_equal(Online.clean("a b/c:\u00e9\"'"), "abc", "nothing else gets through")
	check(Online.clean("x".repeat(500)).length() <= 63, "and not too much of it")
	for letter in "abcdefghijklmnopqrstuvwxyz0123456789.-":
		check(VectorFont.SHAPES.has(letter.to_upper()), "the lettering has %s" % letter)
	for good: String in ["100.64.0.1", "100.127.255.254", "100.100.1.2"]:
		check(Online.is_tailscale(good), "%s is a Tailscale address" % good)
	for bad: String in ["100.63.0.1", "100.128.0.1", "192.168.1.5", "10.0.0.1", "127.0.0.1", "100.64", "", "fe80::1"]:
		check(not Online.is_tailscale(bad), "%s is not" % bad)


func test_only_tailscale_counts_as_tailscale() -> void:
	var home := { "name": "{1}", "friendly": "Wi-Fi", "addresses": ["fe80::1", "192.168.1.5"] }
	var provider := { "name": "wwan0", "friendly": "Mobile", "addresses": ["100.70.1.1"] }
	var windows := { "name": "{2}", "friendly": "Tailscale", "addresses": ["fd7a:115c:a1e0::1", "100.101.1.2"] }
	var linux := { "name": "tailscale0", "friendly": "tailscale0", "addresses": ["100.101.1.3"] }
	var mac := { "name": "utun4", "friendly": "utun4", "addresses": ["100.101.1.4"] }
	var off := { "name": "{2}", "friendly": "Tailscale", "addresses": ["fe80::2", "169.254.83.107"] }
	check_equal(Online.pick_address([home, provider, windows], false), "100.101.1.2", "on Windows")
	check_equal(Online.pick_address([provider, linux], false), "100.101.1.3", "on Linux")
	check_equal(Online.pick_address([home, mac], true), "100.101.1.4", "on a Mac")
	check_equal(Online.pick_address([home, provider, off], false), "", "a provider's address is not enough when Tailscale is off")
	check_equal(Online.pick_address([home, provider], true), "", "on a Mac neither")
	check_equal(Online.pick_address([], false), "", "no network at all")


func test_every_message_can_be_drawn() -> void:
	for message: String in Online.MESSAGES.values():
		for letter in message:
			check(letter == " " or VectorFont.SHAPES.has(letter), "'%s' in '%s'" % [letter, message])
		check(VectorFont.width(message, 20.0) < 1800.0, "'%s' fits on the screen" % message)
