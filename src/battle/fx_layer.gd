class_name FxLayer
extends Node2D
## Short-lived effects: sparks, rings, beams, lightning and floating words.
## Everything is drawn in one _draw() call, so hundreds of sparks cost almost nothing.

const GRAVITY := 900.0
const MAX_SPARKS := 500


class Spark:
	var position: Vector2
	var velocity: Vector2
	var color: Color
	var age: float = 0.0
	var life: float
	var width: float
	var gravity: float


class Ring:
	var position: Vector2
	var color: Color
	var from: float
	var to: float
	var width: float
	var age: float = 0.0
	var life: float


class Beam:
	var from: Vector2
	var to: Vector2
	var color: Color
	var width: float
	var age: float = 0.0
	var life: float
	var jagged: bool
	var points: PackedVector2Array


class Word:
	var text: String
	var position: Vector2
	var color: Color
	var size: float
	var age: float = 0.0
	var life: float
	var rise: float
	var slot: StringName


var _sparks: Array[Spark] = []
var _rings: Array[Ring] = []
var _beams: Array[Beam] = []
var _words: Array[Word] = []
var _rng := RandomNumberGenerator.new()


func sparks(at: Vector2, color: Color, count: int, speed: float, direction: Vector2 = Vector2.ZERO, spread: float = PI, gravity: float = GRAVITY) -> void:
	for i in count:
		if _sparks.size() >= MAX_SPARKS:
			return
		var s := Spark.new()
		var angle := direction.angle() + _rng.randf_range(-spread, spread) if direction != Vector2.ZERO else _rng.randf() * TAU
		s.position = at
		s.velocity = Vector2.from_angle(angle) * speed * _rng.randf_range(0.35, 1.0)
		s.color = color
		s.life = _rng.randf_range(0.2, 0.55)
		s.width = _rng.randf_range(2.0, 4.5)
		s.gravity = gravity
		_sparks.append(s)


func ring(at: Vector2, color: Color, from: float, to: float, life: float = 0.35, width: float = 6.0) -> void:
	var r := Ring.new()
	r.position = at
	r.color = color
	r.from = from
	r.to = to
	r.life = life
	r.width = width
	_rings.append(r)


## A slash of light that shoots from one point to another.
func beam(from: Vector2, to: Vector2, color: Color, width: float = 14.0, life: float = 0.22) -> void:
	_add_beam(from, to, color, width, life, false)


func lightning(from: Vector2, to: Vector2, color: Color, width: float = 4.0, life: float = 0.2) -> void:
	_add_beam(from, to, color, width, life, true)


## A word with a `slot` replaces the last word in that slot, so fast notes never pile up text.
func word(text: String, at: Vector2, color: Color, size: float = 30.0, life: float = 0.6, rise: float = 34.0, slot: StringName = &"") -> void:
	if slot != &"":
		_words = _words.filter(func(old: Word) -> bool: return old.slot != slot)
	var w := Word.new()
	w.slot = slot
	w.text = text
	w.position = at
	w.color = color
	w.size = size
	w.life = life
	w.rise = rise
	_words.append(w)


func clear() -> void:
	_sparks.clear()
	_rings.clear()
	_beams.clear()
	_words.clear()


func _add_beam(from: Vector2, to: Vector2, color: Color, width: float, life: float, jagged: bool) -> void:
	var b := Beam.new()
	b.from = from
	b.to = to
	b.color = color
	b.width = width
	b.life = life
	b.jagged = jagged
	if jagged:
		b.points = _jagged_line(from, to)
	_beams.append(b)


func _jagged_line(from: Vector2, to: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array([from])
	var steps := maxi(4, int(from.distance_to(to) / 46.0))
	var side := (to - from).orthogonal().normalized()
	for i in range(1, steps):
		var t := float(i) / steps
		points.append(from.lerp(to, t) + side * _rng.randf_range(-24.0, 24.0) * sin(t * PI))
	points.append(to)
	return points


func _process(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s := _sparks[i]
		s.age += delta
		if s.age >= s.life:
			_sparks[i] = _sparks[-1]
			_sparks.pop_back()
			continue
		s.velocity.y += s.gravity * delta
		s.velocity *= 1.0 - 1.6 * delta
		s.position += s.velocity * delta
	_grow_old(_rings, delta)
	_grow_old(_beams, delta)
	_grow_old(_words, delta)
	queue_redraw()


func _grow_old(list: Array, delta: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		list[i].age += delta
		if list[i].age >= list[i].life:
			list.remove_at(i)


func _draw() -> void:
	var strength := Settings.steady(1.0, 0.5)
	for b in _beams:
		var t := b.age / b.life
		var fade := (1.0 - t) * (1.0 - t) * strength
		if b.jagged:
			draw_polyline(b.points, Palette.fade(b.color, fade * 0.35), b.width * 3.0)
			draw_polyline(b.points, Palette.fade(b.color, fade), b.width)
			continue
		var head := b.from.lerp(b.to, minf(1.0, t * 4.0))
		var side := (b.to - b.from).orthogonal().normalized() * b.width * (1.0 - t)
		var tail := b.from.lerp(b.to, maxf(0.0, t * 1.4 - 0.4))
		var middle := tail.lerp(head, 0.7)
		if tail.distance_squared_to(head) > 4.0 and side.length_squared() > 0.01:
			draw_colored_polygon(PackedVector2Array([tail, middle + side, head, middle - side]), Palette.fade(b.color, fade))
	for r in _rings:
		var t := r.age / r.life
		var eased := 1.0 - pow(1.0 - t, 3.0)
		draw_arc(r.position, lerpf(r.from, r.to, eased), 0.0, TAU, 40, Palette.fade(r.color, (1.0 - t) * strength), r.width * (1.0 - t * 0.7))
	for s in _sparks:
		var fade := 1.0 - s.age / s.life
		draw_line(s.position, s.position - s.velocity * 0.028, Palette.fade(s.color, fade), s.width * fade)
	for w in _words:
		var t := w.age / w.life
		var pop := 1.0 + 0.45 * maxf(0.0, 1.0 - t * 7.0)
		var fade := clampf((1.0 - t) * 2.5, 0.0, 1.0)
		VectorFont.draw(self, w.text, w.position - Vector2(0.0, w.rise * t), w.size * pop, Palette.fade(w.color, fade),
				HORIZONTAL_ALIGNMENT_CENTER, 0.13, 3.0)
