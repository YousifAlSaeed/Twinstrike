class_name MerryRuin
extends Boss
## The second boss: a carousel nobody ever switched off. It moves one horse further with every bar, and
## half a turn with every swap. The horses on a player's side rear up when it attacks there.

const FACE_AT := Vector2(0, -26)
const FACE_LEFT: PackedVector2Array = [Vector2(0, -100), Vector2(-46, -94), Vector2(-78, -64), Vector2(-86, -18), Vector2(-74, 30), Vector2(-44, 66), Vector2(0, 80)]
const ROOF := Vector2(0, -168)               ## middle of the rim
const ROOF_SIZE := Vector2(284, 40)
const ROOF_TOP := Vector2(0, -282)
const STRIPES := 16
const FLOOR := Vector2(0, 178)
const FLOOR_SIZE := Vector2(292, 84)
const RING := Vector2(258, 70)               ## where the horses run
const HORSES := 8
const LOST_HORSE := 5                        ## one pole is empty
const HORSE: PackedVector2Array = [            # facing right
	Vector2(-44, -12), Vector2(-34, -24), Vector2(-6, -18), Vector2(10, -26), Vector2(20, -48), Vector2(28, -64), Vector2(36, -54),
	Vector2(58, -40), Vector2(54, -28), Vector2(40, -32), Vector2(32, -18), Vector2(36, 0), Vector2(54, 12), Vector2(48, 30),
	Vector2(39, 28), Vector2(43, 16), Vector2(24, 11), Vector2(0, 8), Vector2(-20, 6), Vector2(-34, 14), Vector2(-54, 16),
	Vector2(-62, 34), Vector2(-71, 31), Vector2(-60, 8), Vector2(-42, 2)]
const SADDLE: PackedVector2Array = [Vector2(-24, -23), Vector2(8, -23), Vector2(14, 6), Vector2(-14, 6)]
const MANE: PackedVector2Array = [Vector2(4, -24), Vector2(12, -50), Vector2(24, -66), Vector2(24, -50), Vector2(14, -24)]

const CRACKS := [
	[Vector2(-20, -122), Vector2(-8, -100), Vector2(-24, -84), Vector2(-6, -62)],
	[Vector2(150, -224), Vector2(136, -204), Vector2(154, -188), Vector2(140, -160)],
	[Vector2(70, -100), Vector2(56, -84), Vector2(74, -60), Vector2(60, -34), Vector2(76, -8)],
	[Vector2(-96, 76), Vector2(-76, 96), Vector2(-94, 122), Vector2(-74, 146), Vector2(-88, 172)],
	[Vector2(-190, -206), Vector2(-164, -194), Vector2(-176, -172), Vector2(-148, -150)],
	[Vector2(-66, -86), Vector2(-52, -66), Vector2(-70, -48), Vector2(-56, -20), Vector2(-70, 4)],
	[Vector2(10, -100), Vector2(20, -76), Vector2(6, -52), Vector2(22, -26), Vector2(8, 0), Vector2(18, 34)],
]


func _init() -> void:
	accent = Color(1.0, 0.36, 0.70)
	cracks = CRACKS
	cable_end = Vector2(262, -160)


func _draw_body() -> void:
	var ride := _ride()
	_draw_floor(ride)
	_draw_horses(ride, false)
	_draw_pillar()
	_draw_core()
	_draw_face()
	_draw_roof(ride)
	_draw_horses(ride, true)


## How far the carousel has turned, as an angle.
func _ride() -> float:
	var swung := 0.0 if _turns == 0 else PI * (_turns - 1.0 + smoothstep(0.0, 1.0, _turn))
	return (_beat / _sim.chart.beats_per_bar + 0.5) * TAU / HORSES + swung


## A point on a circle seen from above and in front. The back is at -90 degrees, the front at 90.
func _on_circle(middle: Vector2, size: Vector2, angle: float) -> Vector2:
	return middle + Vector2(cos(angle), sin(angle)) * size


func _paint(color: Color, level: float = 1.0) -> Color:
	return Color(color.r * level, color.g * level, color.b * level).lerp(Color.BLACK, 0.6 * (1.0 - _awake))


func _draw_floor(ride: float) -> void:
	var top := PackedVector2Array()
	var edge := PackedVector2Array()
	for i in 49:
		var at := _on_circle(FLOOR, FLOOR_SIZE, i * TAU / 48.0)
		top.append(at)
		if i <= 24:
			edge.append(at)
	for i in range(24, -1, -1):
		edge.append(_on_circle(FLOOR + Vector2(0, 20), FLOOR_SIZE, i * TAU / 48.0))
	top.remove_at(48)
	draw_colored_polygon(edge, _steel(0.0))
	_plate(top, _steel(0.07), _steel(0.6), 3.0)
	for i in STRIPES:  # boards
		var angle := ride + i * TAU / STRIPES
		draw_line(_on_circle(FLOOR, FLOOR_SIZE * 0.45, angle), _on_circle(FLOOR, FLOOR_SIZE * 0.97, angle), _steel(0.22), 2.0)
		if sin(angle) > 0.0:
			_draw_bulb(_on_circle(FLOOR + Vector2(0, 10), FLOOR_SIZE, angle), i, 4.5)


## Lights that run around, one step per beat.
func _draw_bulb(at: Vector2, index: int, size: float) -> void:
	var lit := 1.0 if posmod(index + floori(_beat), 3) == 0 else 0.25
	draw_circle(at, size, Palette.hot(accent.lerp(Color.WHITE, 0.55), lit * (0.6 + 0.9 * _clock.pulse()) * _awake * (1.0 - 0.7 * _stagger)))


func _draw_horses(ride: float, in_front: bool) -> void:
	for i in HORSES:
		var angle := ride + i * TAU / HORSES
		var depth := sin(angle)
		if (depth >= 0.0) != in_front:
			continue
		var at := _on_circle(FLOOR, RING, angle)
		var near := remap(depth, -1.0, 1.0, 0.0, 1.0)
		var size := lerpf(0.66, 1.0, near)
		draw_line(Vector2(at.x, ROOF.y + depth * ROOF_SIZE.y), at, _steel(0.35 + 0.5 * near), 5.0 * size)
		if i != LOST_HORSE:
			_draw_horse(i, at, near, size, -depth)


func _draw_horse(index: int, at: Vector2, near: float, size: float, facing: float) -> void:
	var side := 0 if at.x < 0.0 else 1
	var wild := 1.0 - _sim.link.boss_hp / _sim.link.boss_hp_max
	var bob := sin(_beat * TAU / _sim.chart.beats_per_bar + index * 2.4) * (9.0 + 12.0 * wild) * _awake * (1.0 - _stagger)
	var rear := _recoil[side] * near
	var width := (1.0 if facing >= 0.0 else -1.0) * maxf(absf(facing), 0.28)
	var pose := Transform2D(-0.45 * rear * signf(width), Vector2(width, 1.0) * size, 0.0, at + Vector2(0, -46.0 * size + bob - 12.0 * rear))
	_plate(pose * HORSE, _steel(0.10 + 0.45 * near).lerp(_paint(accent, 0.5), 0.18), _steel(0.45 + 0.55 * near), 2.5)
	draw_colored_polygon(pose * MANE, _paint(accent, 0.25 + 0.45 * near))
	draw_colored_polygon(pose * SADDLE, Palette.hot(_eye_colors[side], (0.25 + 0.55 * near + 1.2 * rear) * _awake))
	draw_circle(pose * Vector2(38, -44), 3.5 * size, Palette.hot(accent, (0.8 + 1.2 * rear) * near * _awake))


func _draw_pillar() -> void:
	draw_rect(Rect2(-104, ROOF.y, 208, FLOOR.y - ROOF.y + 12.0), _steel(0.03))
	for m: float in [-1.0, 1.0]:
		draw_rect(Rect2(m * 92.0 - 12.0, ROOF.y, 24, FLOOR.y - ROOF.y + 12.0), _steel(0.18))
		draw_line(Vector2(m * 104.0, ROOF.y), Vector2(m * 104.0, FLOOR.y + 12.0), _steel(0.7), 3.0)
		for i in 5:
			_draw_bulb(Vector2(m * 92.0, -92.0 + i * 58.0), i, 4.0)


## A doll's face. It grins wide on the "oom" and a little on the "pah-pah".
func _draw_face() -> void:
	var first := posmod(floori(_beat), _sim.chart.beats_per_bar) == 0
	var sing := _clock.pulse(1.6) * (1.0 if first else 0.45) * _awake * (1.0 - _stagger * 0.7)
	for side in 2:
		var half := FACE_LEFT if side == 0 else _mirror(FACE_LEFT)
		_plate(_move(half, FACE_AT), _paint(Color(0.80, 0.72, 0.78), 0.62 if side == 0 else 0.44), _steel(1.0), 3.0)
	for side in 2:
		var m := -1.0 if side == 0 else 1.0
		var eye := FACE_AT + Vector2(m * 38.0, -20.0)
		var color := _eye_colors[side]
		var glow := (1.2 + 0.7 * _clock.pulse()) * _awake
		if _siren > 0.0:
			color = Palette.DANGER
			glow = 2.6 if sin(_time * 26.0) > 0.0 else 0.5
		if _stagger > 0.0:
			glow *= 1.0 if sin(_time * 37.0) + sin(_time * 23.0) > 0.4 else 0.15
		draw_colored_polygon(PackedVector2Array([eye + Vector2(-7, 0), eye + Vector2(0, -48), eye + Vector2(7, 0), eye + Vector2(0, 46)]), _paint(accent, 0.55))
		draw_circle(eye, 25.0, _steel(0.0))
		draw_circle(eye, 17.0, Palette.hot(color, glow))
		draw_circle(eye, 6.0, _steel(0.0))
		draw_arc(eye, 25.0, 0.0, TAU, 32, _steel(0.8), 3.0)
		draw_circle(FACE_AT + Vector2(m * 60.0, 22.0), 12.0, _paint(accent, 0.6))
	# the grin
	var mouth := PackedVector2Array()
	for i in 13:
		var x := lerpf(-50.0, 50.0, i / 12.0)
		mouth.append(FACE_AT + Vector2(x, 44.0 - 0.0068 * x * x - 6.0 * sing))
	for i in range(12, -1, -1):
		var x := lerpf(-50.0, 50.0, i / 12.0)
		mouth.append(FACE_AT + Vector2(x, 52.0 - 0.0100 * x * x + (8.0 + 22.0 * sing) * (1.0 - x * x / 2500.0)))
	_plate(mouth, Palette.hot(accent, 0.22 + 1.3 * sing), _steel(0.0), 3.0)
	for i in range(-3, 4):
		var x := i * 13.0
		var lip := 44.0 - 0.0068 * x * x - 6.0 * sing
		draw_line(FACE_AT + Vector2(x, lip), FACE_AT + Vector2(x, lip + 9.0), _paint(Color(0.9, 0.86, 0.88)), 9.0)


func _draw_roof(ride: float) -> void:
	var order := range(STRIPES)  # from the back to the front
	order.sort_custom(func(a: int, b: int) -> bool: return sin(ride + (a + 0.5) * TAU / STRIPES) < sin(ride + (b + 0.5) * TAU / STRIPES))
	for i: int in order:
		var from := ride + i * TAU / STRIPES
		var left := _on_circle(ROOF, ROOF_SIZE, from)
		var right := _on_circle(ROOF, ROOF_SIZE, from + TAU / STRIPES)
		var front := sin(from + PI / STRIPES)
		var light := 0.55 + 0.45 * front - 0.15 * cos(from + PI / STRIPES)
		var cloth := _paint(accent, 0.62 * light) if i % 2 == 0 else _paint(Color(0.78, 0.74, 0.82), 0.62 * light)
		if absf((left - ROOF_TOP).cross(right - ROOF_TOP)) < 40.0:
			continue  # seen exactly from the side, so there is nothing to draw
		draw_colored_polygon(PackedVector2Array([ROOF_TOP, left, right]), cloth)
		if front > 0.0 and absf(right.x - left.x) > 6.0:  # the fringe
			var hang := Vector2(0, 20.0 + 5.0 * sin(_beat * PI + i))
			_plate(PackedVector2Array([left, right, right.lerp(left, 0.2) + hang * 0.8, right.lerp(left, 0.5) + hang, right.lerp(left, 0.8) + hang * 0.8]), cloth.darkened(0.25), _steel(0.9), 2.0)
			_draw_bulb(left, i, 6.0)
	draw_circle(ROOF_TOP, 13.0, _steel(0.9))
	draw_circle(ROOF_TOP, 8.0, Palette.hot(accent, (0.5 + 1.3 * _clock.pulse()) * _awake))
