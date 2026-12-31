class_name BadLine
extends Node
## A real network line on this computer that behaves like a bad one: it passes packets between a guest and a host
## late, unevenly, and not all of them. The guest calls the port of this line instead of the host's.

var to_host: LagLine
var to_guest: LagLine
var passed: int = 0

var _outside := PacketPeerUDP.new()     # the guest talks to this
var _inside := PacketPeerUDP.new()      # and this talks to the host


static var _claims: Array[PacketPeerUDP] = []


## A port for a host that no other test uses, not even one in another program: many run at once.
## The next port is free too, for a line. The one after that stays taken as a sign for the others.
static func free_port() -> int:
	while true:
		var port := 28000 + 4 * (randi() % 4000)
		var claim := PacketPeerUDP.new()
		if claim.bind(port + 2, "127.0.0.1") != OK:
			continue
		var is_free := true
		for one: int in [port, port + 1]:
			var probe := PacketPeerUDP.new()
			is_free = is_free and probe.bind(one, "127.0.0.1") == OK
			probe.close()
		if is_free:
			_claims.append(claim)
			return port
	return 0


func _init(port: int, host_port: int, late: float, uneven: float, lost: float) -> void:
	process_priority = -300
	to_host = LagLine.new(1, late, uneven, lost)
	to_guest = LagLine.new(2, late, uneven, lost)
	_outside.bind(port, "127.0.0.1")
	_inside.bind(0, "127.0.0.1")
	_inside.set_dest_address("127.0.0.1", host_port)


func cut(is_cut: bool = true) -> void:
	to_host.is_cut = is_cut
	to_guest.is_cut = is_cut


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec() / 1_000_000.0
	while _outside.get_available_packet_count() > 0:
		to_host.send(now, _outside.get_packet())
		_outside.set_dest_address(_outside.get_packet_ip(), _outside.get_packet_port())
	while _inside.get_available_packet_count() > 0:
		to_guest.send(now, _inside.get_packet())
	for bytes in to_host.receive(now):
		_inside.put_packet(bytes)
		passed += 1
	for bytes in to_guest.receive(now):
		_outside.put_packet(bytes)
		passed += 1
