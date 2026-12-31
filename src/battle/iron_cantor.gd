class_name IronCantor
extends Boss
## The first boss: a pipe organ that woke up. It sings on the beat, its chest opens when a Window
## does, and each of its eyes shows the role of the player on that side.

const MASK_LEFT: PackedVector2Array = [Vector2(0, -112), Vector2(-62, -104), Vector2(-94, -44), Vector2(-74, 34), Vector2(-34, 62), Vector2(0, 62)]
const BROW: PackedVector2Array = [Vector2(0, -44), Vector2(-78, -62), Vector2(-88, -40), Vector2(-40, -20), Vector2(0, -8)]
const EYE: PackedVector2Array = [Vector2(-74, -36), Vector2(-20, -10), Vector2(-24, 8), Vector2(-66, -12)]
const JAW: PackedVector2Array = [Vector2(-52, 44), Vector2(52, 44), Vector2(38, 84), Vector2(16, 98), Vector2(-16, 98), Vector2(-38, 84)]
const PAULDRON: PackedVector2Array = [Vector2(-52, -66), Vector2(44, -52), Vector2(72, 4), Vector2(46, 70), Vector2(-58, 58), Vector2(-74, -10)]
const TORSO: PackedVector2Array = [Vector2(-158, 58), Vector2(158, 58), Vector2(128, 188), Vector2(84, 246), Vector2(-84, 246), Vector2(-128, 188)]

const CRACKS := [
	[Vector2(-30, -140), Vector2(-14, -108), Vector2(-34, -86), Vector2(-12, -60)],
	[Vector2(92, 78), Vector2(70, 104), Vector2(96, 128), Vector2(78, 160)],
	[Vector2(48, -150), Vector2(58, -118), Vector2(40, -96), Vector2(66, -70), Vector2(60, -40)],
	[Vector2(-120, 84), Vector2(-92, 112), Vector2(-108, 148), Vector2(-82, 182), Vector2(-90, 214)],
	[Vector2(-70, -90), Vector2(-52, -64), Vector2(-66, -34), Vector2(-40, -8), Vector2(-50, 18)],
	[Vector2(110, 180), Vector2(76, 196), Vector2(66, 226), Vector2(30, 240)],
	[Vector2(8, -152), Vector2(18, -120), Vector2(4, -92), Vector2(24, -66), Vector2(8, -36), Vector2(20, 0)],
]


func _init() -> void:
	accent = Color(0.95, 0.20, 0.42)
	cracks = CRACKS


func _draw_behind() -> void:
	_draw_halo()
	_draw_pipes()


func _draw_body() -> void:
	_draw_arms()
	_draw_torso()
	_draw_core()
	_draw_head()


func _draw_halo() -> void:
	var tick := floorf(_beat) + minf(1.0, fposmod(_beat, 1.0) * 5.0)  # turns one tooth per beat, like a clock
	var middle := Vector2(0, -36)
	draw_arc(middle, 226.0, 0.0, TAU, 80, _steel(0.12), 26.0)
	draw_arc(middle, 240.0, 0.0, TAU, 80, _steel(0.75), 3.0)
	draw_arc(middle, 208.0, 0.0, TAU, 80, Palette.hot(accent, (0.35 + 0.5 * _clock.pulse()) * _awake), 3.0)
	for i in 24:
		var way := Vector2.from_angle((i + tick) * TAU / 24.0)
		draw_line(middle + way * 238.0, middle + way * 260.0, _steel(0.55), 20.0)


func _draw_pipes() -> void:
	for i in range(-6, 7):
		var x := i * 45.0
		var height := 286.0 - absf(i) * 25.0
		var breath := absf(sin(floorf(_beat * 2.0) * (2.3 + i * 0.77) + i)) * pow(1.0 - fposmod(_beat * 2.0, 1.0), 1.5) * _awake * (1.0 - _stagger)
		var top := -height - 10.0 * breath
		var glow := _eye_colors[0].lerp(_eye_colors[1], (i + 6) / 12.0)
		draw_polygon(
			PackedVector2Array([Vector2(x - 15, top), Vector2(x + 15, top), Vector2(x + 22, top - 110.0 * breath - 8.0), Vector2(x - 22, top - 110.0 * breath - 8.0)]),
			PackedColorArray([Color(glow, 0.85 * breath), Color(glow, 0.85 * breath), Color(glow, 0.0), Color(glow, 0.0)]))
		draw_rect(Rect2(x - 18, top, 36, height + 90), _steel(0.10 + 0.05 * (i % 2)))
		draw_rect(Rect2(x - 12, top, 6, height + 90), _steel(0.55))
		draw_rect(Rect2(x - 20, top, 40, 9), _steel(0.85))
		draw_rect(Rect2(x - 10, top + 46, 20, 12), Palette.hot(glow, 0.25 + 1.6 * breath))


func _draw_arms() -> void:
	for side in 2:
		var m := -1.0 if side == 0 else 1.0
		var kick := _recoil[side]
		var at := Vector2(m * (214.0 - 16.0 * kick), 66.0 + 10.0 * kick + 5.0 * sin(_beat * PI + side))
		var shape := PAULDRON if side == 1 else _mirror(PAULDRON)
		draw_line(Vector2(m * 120, 96), at, _steel(0.0), 46.0)
		draw_line(Vector2(m * 120, 96), at, _steel(0.4), 10.0)
		_plate(_move(shape, at), _steel(0.16), _steel(0.9), 4.0)
		draw_arc(at, 26.0, 0.0, TAU, 28, _steel(0.6), 7.0)
		draw_circle(at, 13.0, Palette.hot(_eye_colors[side], (0.5 + 1.6 * kick + 0.4 * _clock.pulse()) * _awake))


func _draw_torso() -> void:
	_plate(TORSO, _steel(0.10), _steel(0.8), 4.0)
	for row in 3:
		var y := 92.0 + row * 44.0
		var reach := 138.0 - row * 18.0
		for m: float in [-1.0, 1.0]:
			draw_line(Vector2(m * reach, y), Vector2(m * 84.0, y + 14.0), _steel(0.5), 7.0)


func _draw_head() -> void:
	var bar_start := 1.0 if posmod(floori(_beat), _sim.chart.beats_per_bar) == 0 else 0.55
	var sing := _clock.pulse(1.6) * bar_start * _awake * (1.0 - _stagger * 0.7)
	draw_rect(Rect2(HEAD_AT + Vector2(-30, 50), Vector2(60, 70)), _steel(0.0))
	# jaw and voice
	var jaw := _move(JAW, HEAD_AT + Vector2(0, 26.0 * sing + 16.0 * _stagger))
	draw_colored_polygon(PackedVector2Array([HEAD_AT + Vector2(-46, 40), HEAD_AT + Vector2(46, 40), HEAD_AT + Vector2(34, 80 + 26.0 * sing), HEAD_AT + Vector2(-34, 80 + 26.0 * sing)]),
			Palette.hot(accent, 0.25 + 1.5 * sing))
	_plate(jaw, _steel(0.14), _steel(0.8), 3.0)
	for i in range(-2, 3):
		draw_line(HEAD_AT + Vector2(i * 14.0, 56 + 26.0 * sing), HEAD_AT + Vector2(i * 11.0, 84 + 26.0 * sing), _steel(0.55), 4.0)
	# mask, lit from the left
	for side in 2:
		var mask := MASK_LEFT if side == 0 else _mirror(MASK_LEFT)
		_plate(_move(mask, HEAD_AT), _steel(0.30 if side == 0 else 0.16), _steel(0.95), 3.0)
	for i in 5:
		var x := (i - 2) * 30.0
		var tall := 46.0 - absf(i - 2) * 9.0
		_plate(PackedVector2Array([HEAD_AT + Vector2(x - 12, -100), HEAD_AT + Vector2(x + 12, -100), HEAD_AT + Vector2(x * 1.25, -100 - tall)]), _steel(0.35), _steel(0.95), 2.0)
	# eyes: each shows the role of the player on its side
	for side in 2:
		var socket := EYE if side == 0 else _mirror(EYE)
		var color := _eye_colors[side]
		var glow := (1.3 + 0.7 * _clock.pulse()) * _awake
		if _siren > 0.0:
			color = Palette.DANGER
			glow = 2.6 if sin(_time * 26.0) > 0.0 else 0.5
		if _stagger > 0.0:
			glow *= 1.0 if sin(_time * 37.0) + sin(_time * 23.0) > 0.4 else 0.15
		draw_colored_polygon(_move(socket, HEAD_AT), Palette.hot(color, glow))
		_plate(_move(BROW if side == 0 else _mirror(BROW), HEAD_AT - Vector2(0, 6)), _steel(0.40 if side == 0 else 0.24), _steel(0.95), 3.0)
