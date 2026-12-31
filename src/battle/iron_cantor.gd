class_name IronCantor
extends Node2D
## The first boss: a pipe organ that woke up. It sings on the beat, its chest opens when a Window
## does, and each of its eyes shows the role of the player on that side.
##
## Only artwork. Health, attacks and weak points all live in LinkSystem and the chart.

const ACCENT := Color(0.95, 0.20, 0.42)
const HEAD_AT := Vector2(0, -44)
const CORE_AT := Vector2(0, 150)
const CORE_RADIUS := 64.0
const MUZZLES: Array[Vector2] = [Vector2(-438, -238), Vector2(438, -238)]  ## the top end of each highway
const COLLAPSE_AT := 1.3   ## seconds from the killing blow to the explosion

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

var _sim: BattleSim
var _clock: BeatManager
var _time: float = 0.0
var _beat: float = 0.0
var _awake: float = 0.0
var _open: float = 0.0
var _stagger: float = 0.0
var _hurt: float = 0.0
var _siren: float = 0.0
var _recoil: Array[float] = [0.0, 0.0]
var _offset := Vector2.ZERO
var _velocity := Vector2.ZERO
var _eye_colors: Array[Color] = [Palette.STRIKER, Palette.WARDEN]
var _dead_for: float = -1.0
var _shards: Array[Dictionary] = []


func setup(sim: BattleSim, clock: BeatManager) -> void:
	_sim = sim
	_clock = clock
	sim.link.boss_hit.connect(_on_hit)
	sim.link.boss_killed.connect(func() -> void: _dead_for = 0.0)
	sim.roles.swap_warned.connect(func(s: RoleSwap) -> void: _siren = 1.0 if s.kind == RoleSwap.Kind.EMERGENCY else 0.0)
	sim.roles.swapped.connect(func(_s: RoleSwap) -> void: _siren = 0.0)
	sim.judge.note_hit.connect(_on_attack_resolved)
	sim.judge.note_missed.connect(_on_attack_resolved)


func core_position() -> Vector2:
	return global_position + CORE_AT + _offset


func head_position() -> Vector2:
	return global_position + HEAD_AT + _offset


func muzzle_position(player: int) -> Vector2:
	return global_position + MUZZLES[player]


func _on_hit(amount: float, _note: ChartNote) -> void:
	var strength := clampf(amount / 120.0, 0.06, 1.0)
	_hurt = maxf(_hurt, 0.25 + strength * 0.75)
	_velocity += Vector2(randf_range(-1.0, 1.0), -0.9) * 420.0 * strength


## Each Warden note is one of the boss's attacks, so the arm on that side kicks when it lands.
func _on_attack_resolved(note: ChartNote) -> void:
	if note.role == Role.WARDEN and not note.is_shared():
		_recoil[note.player] = 1.0


func _process(delta: float) -> void:
	if _sim == null:
		return
	_time += delta
	_beat = _clock.song_beat
	_awake = clampf((_beat - 2.0) / 4.0, 0.0, 1.0)
	var link := _sim.link
	var wants_open := 1.0 if link.is_window_open() or (link.is_core_exposed() and _beat > 1.0) else 0.0
	_open = move_toward(_open, wants_open, delta * (9.0 if wants_open > _open else 6.0))
	_stagger = move_toward(_stagger, 1.0 if link.is_staggered(_beat) else 0.0, delta * 4.0)
	_hurt = maxf(0.0, _hurt - delta * 5.0)
	for side in 2:
		_recoil[side] = maxf(0.0, _recoil[side] - delta * 5.0)
		_eye_colors[side] = _eye_colors[side].lerp(Palette.role(_sim.roles.role_at(side, _beat)), minf(1.0, delta * 14.0))
	_velocity += (-_offset * 260.0 - _velocity * 17.0) * delta
	_offset += _velocity * delta
	var glow := 1.0 + _hurt * 0.55 * Settings.flash_scale()
	modulate = Color(glow, glow, glow)
	if _dead_for >= 0.0:
		_die(delta)
	queue_redraw()


func _die(delta: float) -> void:
	var before := _dead_for
	_dead_for += delta
	if before < COLLAPSE_AT and _dead_for >= COLLAPSE_AT:
		for i in 46:
			var angle := randf() * TAU
			_shards.append({
				"at": Vector2(cos(angle) * randf() * 170.0, randf_range(-250.0, 230.0)),
				"velocity": Vector2(cos(angle) * randf_range(120.0, 760.0), randf_range(-720.0, 120.0)),
				"spin": randf_range(-9.0, 9.0), "angle": randf() * TAU, "size": randf_range(14.0, 52.0), "hot": randf() < 0.35,
			})
	for shard in _shards:
		shard.velocity.y += 900.0 * delta
		shard.at += shard.velocity * delta
		shard.angle += shard.spin * delta


# --- drawing

func _draw() -> void:
	if _sim == null:
		return
	_draw_muzzles()
	if _dead_for >= COLLAPSE_AT:
		_draw_shards()
		return
	var sway := Vector2(sin(_beat * PI / 4.0) * 7.0, sin(_beat * PI) * 3.0 + _stagger * 26.0)
	var tilt := _stagger * 0.07 * sin(_time * 3.0) + sin(_beat * PI / 8.0) * 0.012
	if _dead_for >= 0.0:
		sway += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * _dead_for
	_draw_halo()
	_draw_pipes()
	draw_set_transform(_offset + sway, tilt)
	_draw_arms()
	_draw_torso()
	_draw_core()
	_draw_head()
	_draw_cracks()
	draw_set_transform(Vector2.ZERO)
	if _dead_for >= 0.0:
		_draw_death_rays()


func _steel(level: float) -> Color:
	return Palette.STEEL.lerp(Color(0.42, 0.47, 0.60), level).lerp(Color.BLACK, 0.55 * (1.0 - _awake))


func _plate(shape: PackedVector2Array, fill: Color, line: Color, width: float = 3.0) -> void:
	draw_colored_polygon(shape, fill)
	NoteArt.outline(self, shape, line, width)


func _mirror(shape: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2.ZERO) * shape


func _move(shape: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * shape


func _draw_muzzles() -> void:
	for side in 2:
		var color := _eye_colors[side]
		var at := MUZZLES[side] - Vector2(0, 26.0 * _recoil[side] * 0.4)
		var body := PackedVector2Array([
			at + Vector2(-156, -58), at + Vector2(156, -58), at + Vector2(170, -10), at + Vector2(140, 26), at + Vector2(-140, 26), at + Vector2(-170, -10)])
		_plate(body, _steel(0.05), _steel(0.8), 4.0)
		for lane in 4:
			var x := (lane - 1.5) * Highway.LANE_WIDTH * Highway.TOP_SCALE
			draw_line(at + Vector2(x - 22, 12), at + Vector2(x + 22, 12), Palette.hot(color, (0.7 + 1.2 * _recoil[side] + 0.5 * _clock.pulse()) * _awake), 7.0)
		if _dead_for < COLLAPSE_AT:
			_draw_cable(at + Vector2(-156 if side == 1 else 156, -24), Vector2(230 if side == 1 else -230, 40) + _offset, color)


func _draw_cable(from: Vector2, to: Vector2, color: Color) -> void:
	var control := Vector2(lerpf(from.x, to.x, 0.35), maxf(from.y, to.y) + 36.0)
	var points := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		points.append(from.lerp(control, t).lerp(control.lerp(to, t), t))
	draw_polyline(points, _steel(0.0).darkened(0.3), 20.0)
	draw_polyline(points, _steel(0.7), 3.0)
	var spot := fposmod(-_beat, 1.0) * 16.0
	var index := clampi(int(spot), 0, 15)
	draw_circle(points[index].lerp(points[index + 1], fposmod(spot, 1.0)), 8.0, Palette.hot(color, 1.8 * _awake))


func _draw_halo() -> void:
	var tick := floorf(_beat) + minf(1.0, fposmod(_beat, 1.0) * 5.0)  # turns one tooth per beat, like a clock
	var middle := Vector2(0, -36)
	draw_arc(middle, 226.0, 0.0, TAU, 80, _steel(0.12), 26.0)
	draw_arc(middle, 240.0, 0.0, TAU, 80, _steel(0.75), 3.0)
	draw_arc(middle, 208.0, 0.0, TAU, 80, Palette.hot(ACCENT, (0.35 + 0.5 * _clock.pulse()) * _awake), 3.0)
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


func _draw_core() -> void:
	var exposed := _sim.link.is_core_exposed()
	var tier := _sim.link.window_tier
	var inner := Palette.WINDOW if not exposed else Color(1.0, 0.95, 0.85)
	var heat := (0.5 + 0.22 * tier + 0.35 * _clock.pulse()) * _open + 0.12
	draw_circle(CORE_AT, CORE_RADIUS + 10.0, _steel(0.0))
	draw_circle(CORE_AT, CORE_RADIUS, Palette.hot(ACCENT.lerp(inner, _open), heat * _awake))
	draw_circle(CORE_AT, CORE_RADIUS * 0.34 * _open, Palette.hot(Color(1.0, 0.95, 0.85), 1.15 * _open))
	var gap := CORE_RADIUS * (0.10 + 0.86 * _open)
	for i in 8:  # iris blades
		var a := i * TAU / 8.0 + _open * 0.9
		var outer := CORE_RADIUS + 3.0
		_plate(PackedVector2Array([
			CORE_AT + Vector2.from_angle(a) * outer,
			CORE_AT + Vector2.from_angle(a + TAU / 8.0) * outer,
			CORE_AT + Vector2.from_angle(a + TAU / 5.0) * gap,
		]), _steel(0.22), _steel(0.7), 2.0)
	draw_arc(CORE_AT, CORE_RADIUS + 8.0, 0.0, TAU, 48, _steel(0.8).lerp(Palette.hot(Palette.WINDOW, 1.6), _open), 8.0)


func _draw_head() -> void:
	var bar_start := 1.0 if posmod(floori(_beat), 4) == 0 else 0.55
	var sing := _clock.pulse(1.6) * bar_start * _awake * (1.0 - _stagger * 0.7)
	draw_rect(Rect2(HEAD_AT + Vector2(-30, 50), Vector2(60, 70)), _steel(0.0))
	# jaw and voice
	var jaw := _move(JAW, HEAD_AT + Vector2(0, 26.0 * sing + 16.0 * _stagger))
	draw_colored_polygon(PackedVector2Array([HEAD_AT + Vector2(-46, 40), HEAD_AT + Vector2(46, 40), HEAD_AT + Vector2(34, 80 + 26.0 * sing), HEAD_AT + Vector2(-34, 80 + 26.0 * sing)]),
			Palette.hot(ACCENT, 0.25 + 1.5 * sing))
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


func _draw_cracks() -> void:
	var damage := 1.0 - _sim.link.boss_hp / _sim.link.boss_hp_max
	for i in CRACKS.size():
		var shown := clampf(damage * (CRACKS.size() + 0.5) - i, 0.0, 1.0)
		if shown <= 0.0:
			continue
		var line := PackedVector2Array(CRACKS[i])
		var glow := Palette.hot(Color(1.0, 0.62, 0.22), 1.2 + 0.9 * _clock.pulse())
		draw_polyline(line, Color(0, 0, 0, 0.75 * shown), 9.0)
		draw_polyline(line, Palette.fade(glow, shown), 4.0)


func _draw_death_rays() -> void:
	var grow := clampf(_dead_for / COLLAPSE_AT, 0.0, 1.0)
	for i in 11:
		var a := i * TAU / 11.0 + _dead_for * 0.8 + sin(i * 7.0)
		var reach := 900.0 * grow * (0.6 + 0.4 * sin(i * 3.7))
		var wide := 0.05 + 0.05 * grow
		draw_polygon(
			PackedVector2Array([CORE_AT, CORE_AT + Vector2.from_angle(a - wide) * reach, CORE_AT + Vector2.from_angle(a + wide) * reach]),
			PackedColorArray([Palette.hot(Color(1.0, 0.95, 0.8, 0.9), 2.0), Color(1.0, 0.8, 0.4, 0.0), Color(1.0, 0.8, 0.4, 0.0)]))


func _draw_shards() -> void:
	var fade := clampf(1.0 - (_dead_for - COLLAPSE_AT) / 2.6, 0.0, 1.0)
	for shard in _shards:
		var size: float = shard.size
		draw_set_transform(shard.at, shard.angle)
		var shape := PackedVector2Array([Vector2(-size, -size * 0.4), Vector2(size * 0.5, -size * 0.6), Vector2(size, size * 0.3), Vector2(-size * 0.3, size * 0.6)])
		draw_colored_polygon(shape, Palette.fade(Palette.hot(Palette.WINDOW, 1.3) if shard.hot else _steel(0.35), fade))
	draw_set_transform(Vector2.ZERO)
