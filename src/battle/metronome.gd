class_name Metronome
extends Boss
## The practice machine: a giant metronome. Its arm reaches one side or the other exactly on the beat,
## and its lamps count the bar, so it shows new players when to press.

const CASE: PackedVector2Array = [Vector2(-66, -262), Vector2(66, -262), Vector2(176, 236), Vector2(-176, 236)]
const PANEL: PackedVector2Array = [Vector2(-46, -238), Vector2(46, -238), Vector2(136, 214), Vector2(-136, 214)]
const HEAD: PackedVector2Array = [Vector2(-78, -46), Vector2(78, -46), Vector2(58, 40), Vector2(24, 58), Vector2(-24, 58), Vector2(-58, 40)]
const EYE: PackedVector2Array = [Vector2(-60, -20), Vector2(-16, -10), Vector2(-20, 12), Vector2(-50, 8)]
const PIVOT := Vector2(0, 92)
const ARM := 372.0
const HEAD_ALONG := 206.0     ## how far up the arm the head sits
const SWING := 0.44

const CRACKS := [
	[Vector2(-96, 60), Vector2(-74, 90), Vector2(-100, 122), Vector2(-78, 160)],
	[Vector2(40, -250), Vector2(28, -214), Vector2(52, -186), Vector2(34, -150)],
	[Vector2(120, 120), Vector2(96, 150), Vector2(118, 184), Vector2(92, 220)],
	[Vector2(-50, -226), Vector2(-36, -190), Vector2(-60, -150), Vector2(-40, -112), Vector2(-62, -76)],
	[Vector2(70, -20), Vector2(92, 14), Vector2(74, 48), Vector2(104, 84)],
	[Vector2(-140, 200), Vector2(-104, 206), Vector2(-90, 226), Vector2(-52, 230)],
]


func _init() -> void:
	accent = Color(0.70, 0.74, 0.86)
	cracks = CRACKS
	cable_end = Vector2(124, 30)


## 1 when the arm is all the way to the right, -1 to the left. It gets there exactly on the beat.
func _side() -> float:
	return cos(_beat * PI) * _awake * (1.0 - _stagger * 0.8)


func _draw_behind() -> void:
	for i in 13:   # the scale it swings along
		var share := (i - 6) / 6.0 * 1.12
		var way := Vector2.from_angle(-PI / 2.0 + share * SWING)
		var near := clampf(1.0 - absf(share - _side()) * 5.0, 0.0, 1.0)
		var is_end := i == 0 or i == 12
		draw_line(PIVOT + way * (ARM + (4.0 if is_end else 16.0)), PIVOT + way * (ARM + 34.0),
				Palette.hot(accent, 1.6 * near) if near > 0.0 else _steel(0.6), 8.0 if is_end else 5.0)


func _draw_body() -> void:
	for m: float in [-1.0, 1.0]:
		_plate(PackedVector2Array([Vector2(m * 176, 236), Vector2(m * 110, 236), Vector2(m * 118, 262), Vector2(m * 188, 262)]), _steel(0.05), _steel(0.8))
	_plate(CASE, _steel(0.16), _steel(0.95), 4.0)
	_plate(PANEL, _steel(0.02), _steel(0.5), 3.0)
	_draw_lamps()
	_draw_core()
	_draw_arm()


## The lamps on both sides of the case light up one by one: 1, 2, 3, 4.
func _draw_lamps() -> void:
	var count := posmod(floori(_beat + 0.02), _sim.chart.beats_per_bar)
	for i in _sim.chart.beats_per_bar:
		var y := 40.0 - i * 62.0
		var reach := lerpf(46.0, 136.0, (y + 238.0) / 452.0) - 12.0
		var glow := (0.6 + 1.6 * _clock.pulse() * float(i == count)) * _awake if i <= count else 0.0
		for m: float in [-1.0, 1.0]:
			draw_line(Vector2(m * reach, y), Vector2(m * (reach - 24.0), y), Palette.hot(accent, glow) if glow > 0.0 else _steel(0.35), 9.0)


func _draw_arm() -> void:
	var angle := _side() * SWING + _stagger * 0.5 * sin(_time * 5.0)
	var along := Vector2.from_angle(-PI / 2.0 + angle)
	draw_line(PIVOT, PIVOT + along * ARM, _steel(0.0), 16.0)
	draw_line(PIVOT, PIVOT + along * ARM, _steel(0.9), 6.0)
	draw_circle(PIVOT + along * ARM, 11.0, Palette.hot(accent, (0.5 + 1.8 * _clock.pulse()) * _awake))
	draw_circle(PIVOT, 13.0, _steel(0.7))
	var turned := Transform2D(angle * 0.6, PIVOT + along * HEAD_ALONG)
	_plate(turned * HEAD, _steel(0.30), _steel(1.0), 4.0)
	var talk := _clock.pulse(1.6) * _awake * (1.0 - _stagger * 0.7)
	draw_colored_polygon(turned * PackedVector2Array([Vector2(-22, 24), Vector2(22, 24), Vector2(16, 32 + 16.0 * talk), Vector2(-16, 32 + 16.0 * talk)]),
			Palette.hot(accent, 0.3 + 1.4 * talk))
	for side in 2:   # each eye shows the role of the player on its side
		var glow := (1.3 + 0.7 * _clock.pulse()) * _awake
		if _stagger > 0.0:
			glow *= 1.0 if sin(_time * 37.0) + sin(_time * 23.0) > 0.4 else 0.15
		draw_colored_polygon(turned * (EYE if side == 0 else _mirror(EYE)), Palette.hot(_eye_colors[side], glow))
