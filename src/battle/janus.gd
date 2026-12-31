class_name Janus
extends Boss
## The last boss: a gate with two faces. The angry one always looks at the Warden and the calm one at the
## Striker, so the whole head spins around when roles swap. Its door knockers knock when it attacks, and
## the gate opens with a Window.

const CALM: PackedVector2Array = [             # both faces look left here
	Vector2(0, -130), Vector2(-58, -122), Vector2(-94, -92), Vector2(-104, -56), Vector2(-98, -44), Vector2(-130, -6), Vector2(-106, 6), Vector2(-116, 18),
	Vector2(-106, 25), Vector2(-113, 34), Vector2(-100, 44), Vector2(-106, 62), Vector2(-84, 88), Vector2(-42, 86), Vector2(-30, 130), Vector2(0, 130)]
const CALM_EYE: PackedVector2Array = [Vector2(-90, -28), Vector2(-68, -38), Vector2(-44, -26), Vector2(-66, -20)]
const ANGRY: PackedVector2Array = [
	Vector2(0, -130), Vector2(-48, -132), Vector2(-90, -108), Vector2(-124, -70), Vector2(-102, -50), Vector2(-144, -14), Vector2(-112, 0),
	Vector2(-126, 10), Vector2(-104, 24), Vector2(-56, 30), Vector2(0, 30)]
const JAW: PackedVector2Array = [
	Vector2(0, 28), Vector2(-52, 36), Vector2(-96, 40), Vector2(-120, 32), Vector2(-126, 54), Vector2(-108, 86), Vector2(-68, 98), Vector2(-36, 90),
	Vector2(-26, 130), Vector2(0, 130)]
const ANGRY_EYE: PackedVector2Array = [Vector2(-100, -38), Vector2(-44, -58), Vector2(-52, -26), Vector2(-88, -20)]
const HORNS := [
	[Vector2(-20, -128), Vector2(-46, -130), Vector2(-22, -176)],
	[Vector2(-50, -130), Vector2(-76, -116), Vector2(-66, -168)],
	[Vector2(-80, -114), Vector2(-102, -96), Vector2(-108, -146)],
]
const LAUREL := [Vector2(-34, -122), Vector2(-62, -112), Vector2(-84, -92), Vector2(-96, -68)]
const DOOR := Rect2(-206, -196, 412, 446)
const KNOCKER := Vector2(150, 104)

const CRACKS := [
	[Vector2(-30, -168), Vector2(-16, -140), Vector2(-36, -116), Vector2(-20, -92)],
	[Vector2(238, -186), Vector2(226, -150), Vector2(246, -118), Vector2(230, -84)],
	[Vector2(44, -158), Vector2(56, -128), Vector2(38, -102), Vector2(60, -74), Vector2(48, -44)],
	[Vector2(-240, 40), Vector2(-226, 76), Vector2(-246, 106), Vector2(-230, 142), Vector2(-242, 178)],
	[Vector2(-72, -108), Vector2(-54, -84), Vector2(-74, -56), Vector2(-50, -28), Vector2(-62, 4)],
	[Vector2(232, 60), Vector2(246, 92), Vector2(228, 128), Vector2(244, 160), Vector2(230, 200)],
	[Vector2(8, -176), Vector2(18, -140), Vector2(2, -108), Vector2(20, -78), Vector2(6, -48), Vector2(18, -12)],
]


func _init() -> void:
	accent = Color(0.66, 1.0, 0.14)
	cracks = CRACKS
	cable_end = Vector2(262, -196)


func _draw_body() -> void:
	_draw_gate()
	_draw_knockers()
	_plate(PackedVector2Array([Vector2(-58, 66), Vector2(58, 66), Vector2(122, 122), Vector2(-122, 122)]), _steel(0.08), _steel(0.7), 3.0)
	_draw_core()
	_draw_head()


func _draw_gate() -> void:
	var ajar := 0.05 * _clock.pulse(2.0) * _awake + 0.62 * _open
	# what is behind it
	draw_rect(DOOR, _steel(0.0).darkened(0.4))
	var light := Palette.hot(accent.lerp(Palette.WINDOW, _open), (0.42 + 0.1 * _open) * _awake)
	draw_rect(Rect2(-206.0 * ajar - 4.0, DOOR.position.y, 412.0 * ajar + 8.0, DOOR.size.y), light)
	# two doors that swing away from us
	for m: float in [-1.0, 1.0]:
		var side := 0 if m < 0.0 else 1
		var inner := m * (3.0 + 200.0 * ajar)
		var squeeze := 34.0 * ajar
		var top := DOOR.position.y
		var bottom := DOOR.end.y
		_plate(PackedVector2Array([Vector2(m * 206.0, top), Vector2(inner, top + squeeze), Vector2(inner, bottom - squeeze), Vector2(m * 206.0, bottom)]),
				_steel(0.07), _steel(0.55), 3.0)
		for column in 4:  # the song, as the bars of an equaliser
			var x := lerpf(m * 206.0, inner, 0.13 + 0.17 * column)
			var level := absf(sin(floorf(_beat * 2.0) * (2.1 + column * 0.83 + side) + column)) * (0.35 + 0.65 * _clock.pulse(1.2)) * _awake * (1.0 - _stagger)
			for block in 11:
				var lit := block < 1.0 + level * 10.0
				draw_rect(Rect2(x - 9.0, bottom - 28.0 - block * 36.0, 18.0, 24.0),
						Palette.hot(accent.lerp(_eye_colors[side], block / 10.0), 0.55 + 0.25 * _clock.pulse()) if lit else _steel(0.16))
	# pillars and roof
	for m: float in [-1.0, 1.0]:
		draw_rect(Rect2(m * 236.0 - 28.0, -200, 56, 452), _steel(0.13))
		for i in range(-1, 2):
			draw_line(Vector2(m * 236.0 + i * 15.0, -186), Vector2(m * 236.0 + i * 15.0, 236), _steel(0.02), 6.0)
		for i: float in [-28.0, 28.0]:
			draw_line(Vector2(m * 236.0 + i, -200), Vector2(m * 236.0 + i, 252), _steel(0.75), 3.0)
		_plate(PackedVector2Array([Vector2(m * 200.0, -208), Vector2(m * 274.0, -208), Vector2(m * 266.0, -184), Vector2(m * 206.0, -184)]), _steel(0.25), _steel(0.95), 3.0)
		_plate(PackedVector2Array([Vector2(m * 200.0, 256), Vector2(m * 274.0, 256), Vector2(m * 266.0, 234), Vector2(m * 206.0, 234)]), _steel(0.25), _steel(0.95), 3.0)
	_plate(PackedVector2Array([Vector2(-288, -208), Vector2(-288, -226), Vector2(0, -286), Vector2(288, -226), Vector2(288, -208)]), _steel(0.16), _steel(0.95), 4.0)
	draw_polyline(PackedVector2Array([Vector2(-236, -219), Vector2(0, -268), Vector2(236, -219)]), Palette.hot(accent, (0.4 + 0.8 * _clock.pulse()) * _awake), 4.0)


func _draw_knockers() -> void:
	for side in 2:
		var hinge := Vector2(KNOCKER.x if side == 1 else -KNOCKER.x, KNOCKER.y)
		var swing := (1.3 if side == 0 else -1.3) * sin(_recoil[side] * PI)  # up, and down again
		var ring := hinge + Vector2(0, 30).rotated(swing)
		draw_arc(ring, 27.0, 0.0, TAU, 32, _steel(0.0), 13.0)
		draw_arc(ring, 27.0, 0.0, TAU, 32, _steel(0.95).lerp(Palette.hot(_eye_colors[side], 1.8), _recoil[side]), 6.0)
		_plate(PackedVector2Array([hinge + Vector2(-15, 0), hinge + Vector2(0, -15), hinge + Vector2(15, 0), hinge + Vector2(0, 15)]), _steel(0.3), _steel(0.95), 3.0)


func _draw_head() -> void:
	# The angry face belongs to the Warden's side. After a swap it starts out on the wrong one and spins over.
	var spin := -cos(PI * smoothstep(0.0, 1.0, _turn))
	var angry := spin if _sim.roles.role_at(0, _beat) == Role.WARDEN else -spin
	_draw_calm_face(_pose(-angry), 0 if angry < 0.0 else 1)
	_draw_angry_face(_pose(angry), 0 if angry > 0.0 else 1)
	draw_circle(HEAD_AT + Vector2(0, -20), 25.0, _steel(0.0))
	draw_arc(HEAD_AT + Vector2(0, -20), 25.0, 0.0, TAU, 32, _steel(0.95), 4.0)
	draw_circle(HEAD_AT + Vector2(0, -20), 11.0, Palette.hot(accent, (0.5 + 0.9 * _clock.pulse()) * _awake))


## `way` is 1 if this face looks left, -1 if it looks right, and something in between while it turns.
func _pose(way: float) -> Transform2D:
	return Transform2D(0.0, Vector2((1.0 if way >= 0.0 else -1.0) * maxf(absf(way), 0.12), 1.0), 0.0, HEAD_AT)


func _eye(side: int, color_scale: float) -> Color:
	if _siren > 0.0:
		return Palette.hot(Palette.DANGER, 2.6 if sin(_time * 26.0) > 0.0 else 0.5)
	var flicker := 0.15 if _stagger > 0.0 and sin(_time * 37.0) + sin(_time * 23.0) <= 0.4 else 1.0
	return Palette.hot(_eye_colors[side], color_scale * (1.2 + 0.7 * _clock.pulse()) * flicker * _awake)


func _draw_calm_face(pose: Transform2D, side: int) -> void:
	var stone := Color(0.66, 0.70, 0.78).lerp(Color.BLACK, 0.35 + 0.4 * (1.0 - _awake))
	_plate(pose * CALM, stone, _steel(1.0), 3.0)
	for i in LAUREL.size():
		var at: Vector2 = LAUREL[i]
		var out := at.normalized() * 24.0
		_plate(pose * PackedVector2Array([at, at + out.rotated(0.9), at + out * 1.6, at + out.rotated(-0.2) * 0.7]), _steel(0.35), _steel(0.95), 2.0)
	draw_colored_polygon(pose * CALM_EYE, _eye(side, 0.8))
	draw_polyline(pose * PackedVector2Array([Vector2(-94, -46), Vector2(-68, -54), Vector2(-40, -44)]), _steel(0.0), 4.0)
	draw_polyline(pose * PackedVector2Array([Vector2(-108, 30), Vector2(-84, 34), Vector2(-66, 28)]), _steel(0.0), 4.0)
	draw_polyline(pose * PackedVector2Array([Vector2(-40, 86), Vector2(-24, 40), Vector2(-26, -10)]), stone.darkened(0.35), 4.0)


func _draw_angry_face(pose: Transform2D, side: int) -> void:
	var snare := 1.0 if posmod(floori(_beat), 2) == 1 else 0.6     # it shouts on the snare drum
	var sing := _clock.pulse(1.4) * snare * _awake * (1.0 - _stagger * 0.7)
	var drop := Vector2(0, 26.0 * sing)
	for horn: Array in HORNS:
		_plate(pose * PackedVector2Array(horn), _steel(0.12), _steel(0.9), 2.5)
	draw_colored_polygon(pose * PackedVector2Array([Vector2(-104, 20), Vector2(-10, 26), Vector2(-10, 40) + drop, Vector2(-110, 44) + drop]), Palette.hot(accent, 0.25 + 1.5 * sing))
	_plate(pose * (Transform2D(0.0, drop) * JAW), _steel(0.03), _steel(0.9), 3.0)
	_plate(pose * ANGRY, _steel(0.06), _steel(0.95), 3.0)
	for i in 5:
		var x := -96.0 + i * 17.0
		draw_colored_polygon(pose * PackedVector2Array([Vector2(x - 6, 24 + i), Vector2(x + 6, 25 + i), Vector2(x, 38 + i)]), _steel(1.0))
		draw_colored_polygon(pose * PackedVector2Array([Vector2(x - 14, 40) + drop, Vector2(x - 2, 40) + drop, Vector2(x - 8, 28) + drop]), _steel(1.0))
	draw_colored_polygon(pose * ANGRY_EYE, _eye(side, 1.15))
	_plate(pose * PackedVector2Array([Vector2(-126, -56), Vector2(-40, -84), Vector2(-34, -62), Vector2(-104, -38)]), _steel(0.18), _steel(0.95), 2.5)
	draw_polyline(pose * PackedVector2Array([Vector2(-84, 2), Vector2(-60, -6), Vector2(-46, 14)]), Palette.hot(accent, (0.4 + 0.8 * _clock.pulse()) * _awake), 3.0)
