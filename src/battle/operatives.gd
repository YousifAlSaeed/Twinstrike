class_name Operatives
extends Node2D
## The two players in the world: small armoured figures joined by the Link cable, with the Link's
## state (Window tier and countdown, Charge) shown on the ring between them.
##
## The figures stay put. In a swap, the blade and the shield fly across to the other player.

const SPOTS: Array[Vector2] = [Vector2(772, 838), Vector2(1148, 838)]
const RING_AT := Vector2(960, 742)
const RING_RADIUS := 82.0
const WEAPON_FLIGHT := 0.32      ## seconds for the weapons to change hands

var spots: Array[Vector2] = SPOTS.duplicate()
var ring_at := RING_AT

var _sim: BattleSim
var _clock: BeatManager
var _time: float = 0.0
var _beat: float = 0.0
var _act: Array[float] = [0.0, 0.0]        ## 1 to 0 after an attack or a block
var _hurt: Array[float] = [0.0, 0.0]
var _flight: float = 1.0                   ## 0 to 1 while weapons are in the air
var _spark: float = 0.0
var _ring_pop: float = 0.0


func setup(sim: BattleSim, clock: BeatManager) -> void:
	_sim = sim
	_clock = clock
	sim.judge.note_hit.connect(func(note: ChartNote) -> void: _act[note.player] = 1.0)
	sim.judge.note_missed.connect(func(note: ChartNote) -> void: _hurt[note.player] = 0.7)
	sim.link.team_hurt.connect(_on_team_hurt)
	sim.link.twin_struck.connect(func(_b: float) -> void: _spark = 1.0)
	sim.link.window_opened.connect(func(_t: int) -> void: _ring_pop = 1.0)
	sim.link.window_raised.connect(func(_t: int) -> void: _ring_pop = 1.0)
	sim.roles.swapped.connect(func(_s: RoleSwap) -> void: _flight = 0.0)


func weapon_position(player: int) -> Vector2:
	var toward := 1.0 if player == 0 else -1.0
	return spots[player] + Vector2(toward * 46.0, -96.0)


func _on_team_hurt(_amount: float, note: ChartNote) -> void:
	if note != null and note.player >= 0:
		_hurt[note.player] = 1.0
	else:
		_hurt = [0.8, 0.8]


func _process(delta: float) -> void:
	if _sim == null:
		return
	_time += delta
	_beat = _clock.song_beat
	for i in 2:
		_act[i] = maxf(0.0, _act[i] - delta * 4.5)
		_hurt[i] = maxf(0.0, _hurt[i] - delta * 3.0)
	_flight = minf(1.0, _flight + delta / WEAPON_FLIGHT)
	_spark = maxf(0.0, _spark - delta * 5.0)
	_ring_pop = maxf(0.0, _ring_pop - delta * 4.0)
	queue_redraw()


func _draw() -> void:
	if _sim == null:
		return
	_draw_cable()
	_draw_ring()
	for player in 2:
		_draw_figure(player)
	_draw_weapons()


func _draw_cable() -> void:
	var color := Palette.LINE
	var width := 5.0
	var slack := 34.0
	if _sim.link.is_resonating():
		color = Palette.hot(Palette.RESONANCE, 1.3 + 0.7 * _clock.pulse())
		width = 9.0
		slack = 16.0
	for player in 2:
		var from := spots[player] + Vector2(0, -62)
		var to := ring_at + Vector2(-RING_RADIUS if player == 0 else RING_RADIUS, 0)
		var points := PackedVector2Array()
		for i in 13:
			var t := i / 12.0
			points.append(from.lerp(to, t) + Vector2(0, sin(t * PI) * slack + sin(t * 9.0 + _time * 5.0) * 2.0))
		var side_color := color if _sim.link.is_resonating() else Palette.role(_sim.roles.role_at(player, _beat)).darkened(0.25)
		draw_polyline(points, Color(Palette.INK, 0.9), width + 6.0)
		draw_polyline(points, side_color.lerp(Palette.hot(Color.WHITE, 1.8), _spark), width)


func _draw_ring() -> void:
	var link := _sim.link
	var swell := 1.0 + 0.10 * _ring_pop + 0.02 * _clock.pulse()
	var radius := RING_RADIUS * swell
	draw_circle(ring_at, radius + 4.0, Color(Palette.INK, 0.92))
	draw_arc(ring_at, radius, 0.0, TAU, 64, Palette.STEEL.lightened(0.05), 12.0)

	# Charge fills the inner ring.
	var charge := link.charge / LinkSystem.CHARGE_MAX
	var ready := link.is_breaker_ready()
	var charge_color := Palette.hot(Palette.STRIKER, 1.5 + 0.9 * Settings.steady(absf(sin(_time * 9.0)), 0.6) if ready else 1.1)
	draw_arc(ring_at, radius - 15.0, 0.0, TAU, 56, Color(Palette.STEEL, 0.7), 7.0)
	if charge > 0.005:
		draw_arc(ring_at, radius - 15.0, -PI / 2.0, -PI / 2.0 + TAU * charge, 56, charge_color, 7.0)

	if link.is_window_open():
		var total := maxf(link.window_end - link.window_start, 0.01)
		var left := clampf((link.window_end - _beat) / total, 0.0, 1.0)
		var gold := Palette.hot(Palette.WINDOW, 1.5 + 0.6 * _clock.pulse())
		draw_arc(ring_at, radius, -PI / 2.0, -PI / 2.0 + TAU * left, 64, gold, 12.0)
		VectorFont.draw(self, "X%d" % int(LinkSystem.TIER_MULTIPLIER[link.window_tier]), ring_at - Vector2(0, 6), 50.0 * swell, gold)
		VectorFont.draw(self, "WINDOW", ring_at + Vector2(0, 38), 13.0, Palette.WINDOW, HORIZONTAL_ALIGNMENT_CENTER, 0.14)
	elif ready:
		VectorFont.draw(self, "BREAKER", ring_at - Vector2(0, 8), 16.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.14)
		VectorFont.draw(self, "HIT A HEAVY", ring_at + Vector2(0, 15), 9.5, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.15)
	else:
		VectorFont.draw(self, "%d" % int(link.charge), ring_at - Vector2(0, 6), 34.0, Palette.TEXT)
		VectorFont.draw(self, "CHARGE", ring_at + Vector2(0, 26), 13.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.14)


func _draw_figure(player: int) -> void:
	var role := _sim.roles.role_at(player, _beat)
	var color := Palette.role(role).lerp(Palette.DANGER, _hurt[player])
	var toward := 1.0 if player == 0 else -1.0
	var bob := 4.0 * _clock.pulse(1.5)
	var act := _act[player]
	var lunge := act * (20.0 if role == Role.STRIKER else 6.0)
	var knock := _hurt[player] * -16.0
	var dark := Color(0.10, 0.12, 0.18)
	var mid := Color(0.19, 0.22, 0.32)
	var trim := Palette.hot(color, 1.3 + 0.8 * act)
	draw_set_transform(spots[player] + Vector2(toward * (lunge + knock), bob), toward * (0.10 * act - 0.12 * _hurt[player]), Vector2(toward, 1.0))
	# legs, planted wide
	draw_polyline(PackedVector2Array([Vector2(-8, -56), Vector2(-26, -28), Vector2(-34, 2)]), dark, 17.0)
	draw_polyline(PackedVector2Array([Vector2(8, -56), Vector2(28, -30), Vector2(24, 2)]), mid, 17.0)
	draw_line(Vector2(-46, 3), Vector2(-24, 3), mid, 8.0)
	draw_line(Vector2(14, 3), Vector2(38, 3), mid, 8.0)
	# back arm, body, front arm
	draw_polyline(PackedVector2Array([Vector2(-10, -106), Vector2(-30, -84), Vector2(-14, -66)]), dark, 13.0)
	var body: PackedVector2Array = [Vector2(-26, -118), Vector2(24, -122), Vector2(30, -92), Vector2(16, -52), Vector2(-16, -52), Vector2(-28, -88)]
	draw_colored_polygon(body, mid)
	NoteArt.outline(self, body, Color(0.34, 0.39, 0.52), 2.5)
	draw_polyline(PackedVector2Array([Vector2(-6, -108), Vector2(8, -86), Vector2(-2, -64)]), trim, 4.0)
	draw_polyline(PackedVector2Array([Vector2(16, -110), Vector2(38, -92), Vector2(46, -98)]), mid.lightened(0.12), 14.0)
	# helmet and visor
	var helmet: PackedVector2Array = [Vector2(-18, -128), Vector2(-20, -152), Vector2(-4, -166), Vector2(16, -160), Vector2(24, -142), Vector2(18, -126)]
	draw_colored_polygon(helmet, mid.lightened(0.05))
	NoteArt.outline(self, helmet, Color(0.40, 0.45, 0.58), 2.5)
	draw_line(Vector2(2, -146), Vector2(23, -143), trim, 6.0)
	draw_set_transform(Vector2.ZERO)


func _draw_weapons() -> void:
	for player in 2:
		var role := _sim.roles.role_at(player, _beat)
		var toward := 1.0 if player == 0 else -1.0
		var act := _act[player]
		var hand := weapon_position(player) + Vector2(toward * act * 20.0, 4.0 * _clock.pulse(1.5))
		var angle := 0.0
		if role == Role.STRIKER:
			angle = toward * (0.5 - 1.5 * sin(act * PI) * act)
		if _flight < 1.0:  # thrown across from the other player
			var t := 1.0 - pow(1.0 - _flight, 2.0)
			var from := weapon_position(1 - player)
			hand = from.lerp(hand, t) - Vector2(0, sin(t * PI) * (110.0 if role == Role.STRIKER else 40.0))
			angle += (1.0 - t) * TAU * 1.5 * toward
		draw_set_transform(hand, angle, Vector2(toward, 1.0))
		if role == Role.STRIKER:
			_draw_blade(act)
		else:
			_draw_shield(act)
	draw_set_transform(Vector2.ZERO)


func _draw_blade(act: float) -> void:
	var glow := Palette.hot(Palette.STRIKER, 1.5 + 1.2 * act)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, 0), Vector2(-8, -74), Vector2(2, -112), Vector2(9, -70), Vector2(6, 0)]), Palette.fade(glow, 0.9))
	draw_line(Vector2(0, -4), Vector2(1, -98), Palette.hot(Color.WHITE, 1.5), 3.0)
	draw_line(Vector2(-14, 2), Vector2(14, 2), Color(0.45, 0.50, 0.62), 7.0)


func _draw_shield(act: float) -> void:
	var glow := Palette.hot(Palette.WARDEN, 1.4 + 1.4 * act)
	var grow := 1.0 + 0.25 * act
	var face := PackedVector2Array()
	for p: Vector2 in [Vector2(4, -58), Vector2(26, -44), Vector2(32, 0), Vector2(22, 42), Vector2(4, 58), Vector2(-2, 0)]:
		face.append(p * grow)
	draw_colored_polygon(face, Palette.fade(Palette.WARDEN, 0.35 + 0.4 * act))
	NoteArt.outline(self, face, glow, 5.0)
	draw_line(Vector2(12, -30) * grow, Vector2(14, 30) * grow, Palette.hot(Color.WHITE, 1.2 + act), 4.0)
