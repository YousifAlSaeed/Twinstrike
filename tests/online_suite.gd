class_name OnlineSuite
extends TestSuite
## Two copies of Online that talk over a real connection on this computer, with a bad line in between.

const HERE := "127.0.0.1"

var host: Node
var guest: Node
var line: BadLine
var port: int = 0


func _new_online() -> Node:
	var online: Node = (load("res://src/autoload/online.gd") as GDScript).new()
	add_child(online)
	return online


func _until(done: Callable, seconds: float = 3.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _connect_both(late: float = 0.01, uneven: float = 0.005, lost: float = 0.0) -> void:
	port = BadLine.free_port()
	host = _new_online()
	guest = _new_online()
	line = BadLine.new(port + 1, port, late, uneven, lost)
	add_child(line)
	host.host(HERE, port)
	guest.join(HERE, port + 1)
	check(await _until(func() -> bool: return host.is_linked() and guest.is_linked()), "they find each other")


func _hang_up() -> void:
	for node: Variant in [guest, host, line]:
		if is_instance_valid(node):
			node.free()
	guest = null
	host = null
	line = null
