class_name LagLine
extends RefCounted
## One direction of a bad network, in pretend time: packets are late, by a different amount each, and some never arrive.

var delay: float = 0.05
var jitter: float = 0.02
var loss: float = 0.1
var is_cut: bool = false

var _rng := RandomNumberGenerator.new()
var _on_the_way: Array[Array] = []    # [when it arrives, bytes]


func _init(seed_value: int, late: float, uneven: float, lost: float) -> void:
	_rng.seed = seed_value
	delay = late
	jitter = uneven
	loss = lost


func send(now: float, bytes: PackedByteArray) -> void:
	if not is_cut and _rng.randf() >= loss:
		_on_the_way.append([now + delay + _rng.randf() * jitter, bytes])


## What has arrived by now. Late packets overtake each other, as they do in real life.
func receive(now: float) -> Array[PackedByteArray]:
	var here: Array[PackedByteArray] = []
	for entry in _on_the_way.filter(func(e: Array) -> bool: return e[0] <= now):
		here.append(entry[1])
	_on_the_way = _on_the_way.filter(func(e: Array) -> bool: return e[0] > now)
	return here
