extends OnlineSuite
## Silence on the line. These tests take as long as the game's patience does.


func test_a_line_that_goes_dead() -> void:
	await _connect_both()
	var said := ["", ""]
	host.ended.connect(func(message: String) -> void: said[0] = message)
	guest.ended.connect(func(message: String) -> void: said[1] = message)
	line.cut()
	await _wait(1.2)
	check(host.quiet_for() > 0.9 and host.is_linked(), "a short silence is only a silence")
	check(await _until(func() -> bool: return said[0] != "" and said[1] != "", host.LOST_AFTER + 1.0), "a long one is the end, for both")
	check_equal(said, [host.MESSAGES[host.End.LOST], host.MESSAGES[host.End.LOST]], "in the right words")
	_hang_up()


func test_nobody_there() -> void:
	guest = _new_online()
	guest.join(HERE, 27999)
	check(await _until(func() -> bool: return guest.state == guest.State.OFF, guest.TIME_TO_JOIN + 1.0), "it gives up")
	check_equal(guest.notice, guest.MESSAGES[guest.End.UNREACHABLE], "and says so")
	guest.join("no-such-computer.invalid", 27999)
	check(await _until(func() -> bool: return guest.state == guest.State.OFF, guest.TIME_TO_JOIN + 1.0), "an unknown name too")
	check(not guest.notice.is_empty(), "with a message (%s)" % guest.notice)
	guest.join("  ", 27999)
	check_equal(guest.state, guest.State.OFF, "and an empty one at once")
	_hang_up()


func test_someone_who_never_says_hello() -> void:
	port = BadLine.free_port()
	host = _new_online()
	host.host(HERE, port)
	var net := ENetConnection.new()
	net.create_host(1, 2)
	net.connect_to_host(HERE, port, 2)
	var gone := [false]
	check(await _until(func() -> bool:
		if net.service()[0] == ENetConnection.EVENT_DISCONNECT:
			gone[0] = true
		return gone[0], host.TIME_TO_GREET + 2.0), "is sent away after a while")
	check_equal(host.state, host.State.HOSTING, "and the host still waits for a real one")
	net.destroy()
	host.free()
