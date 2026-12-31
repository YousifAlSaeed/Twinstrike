class_name Boss
extends Node2D
## What all bosses have in common: they move with the beat, flinch when they are hit, kick when they
## attack, open their core when a Window opens, crack as they lose health, and fall apart at the end.
## A new boss sets `accent` and `cracks` in _init() and draws itself in _draw_behind() and _draw_body().
##
## Only artwork. Health, attacks and weak points all live in LinkSystem and the chart.

const SCRIPTS := {                            ## by the "id" of the chart
	"metronome": "res://src/battle/metronome.gd",
	"iron_cantor": "res://src/battle/iron_cantor.gd",
	"merry_ruin": "res://src/battle/merry_ruin.gd",
	"janus": "res://src/battle/janus.gd",
}
const STANDS_AT := Vector2(960, 330)
const HEAD_AT := Vector2(0, -44)
const CORE_AT := Vector2(0, 150)
const CORE_RADIUS := 64.0
const MUZZLES: Array[Vector2] = [Vector2(-438, -238), Vector2(438, -238)]  ## the top end of each highway
const COLLAPSE_AT := 1.3                      ## seconds from the killing blow to the explosion
const SPRING_STEP := 1.0 / 60.0               ## the longest step the recoil spring can take without overshooting
const SPRING_LIMIT := 0.5                     ## seconds: after this long it is back at rest anyway
const TURN_TIME := 0.5                        ## seconds a boss may take to turn around after a swap

var accent := Color.WHITE                     ## its voice, its core, its beams and its health bar
var cracks: Array = []                        ## lines that light up one after the other as it loses health
var cable_end := Vector2(230, 40)             ## where the cables from the highways plug in, on the right side

var stands_at := STANDS_AT
var has_muzzles: bool = true                  ## where the two highways begin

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
var _eye_colors: Array[Color] = [Palette.STRIKER, Palette.WARDEN]   ## per side: the role of the player there
var _turns: int = 0                           ## how many swaps there have been
var _turn: float = 1.0                        ## 0 when a swap lands, 1 when the boss has turned around
var _dead_for: float = -1.0
var _shards: Array[Dictionary] = []


static func create(chart: Chart) -> Boss:
	var boss: Boss = load(SCRIPTS.get(chart.id, SCRIPTS.iron_cantor)).new()
	boss.name = "Boss"
	boss.position = STANDS_AT
	return boss


func setup(sim: BattleSim, clock: BeatManager) -> void:
	_sim = sim
	_clock = clock
	sim.link.boss_hit.connect(_on_hit)
	sim.link.boss_killed.connect(func() -> void: _dead_for = 0.0)
	sim.roles.swap_warned.connect(func(s: RoleSwap) -> void: _siren = 1.0 if s.kind == RoleSwap.Kind.EMERGENCY else 0.0)
	sim.roles.swapped.connect(_on_swapped)
	sim.judge.note_hit.connect(_on_attack_resolved)
	sim.judge.note_missed.connect(_on_attack_resolved)


func core_position() -> Vector2:
	return global_position + (CORE_AT + _offset) * scale


func head_position() -> Vector2:
	return global_position + (HEAD_AT + _offset) * scale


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


func _on_swapped(_swap: RoleSwap) -> void:
	_siren = 0.0
	_turns += 1
	_turn = 0.0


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
	_turn = minf(1.0, _turn + delta / TURN_TIME)
	_swing_back(delta)
	var glow := 1.0 + _hurt * 0.55 * Settings.flash_scale()
	modulate = Color(glow, glow, glow)
	if _dead_for >= 0.0:
		_die(delta)
	queue_redraw()


## The spring that pulls the boss back after a hit. A long frame is taken in small steps: in one big one
## the spring would push harder than it should, and throw the boss across the screen.
func _swing_back(delta: float) -> void:
	var left := minf(delta, SPRING_LIMIT)
	while left > 0.0:
		var step := minf(left, SPRING_STEP)
		_velocity += (-_offset * 260.0 - _velocity * 17.0) * step
		_offset += _velocity * step
		left -= step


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


# --- to be drawn by each boss

## How bright the red eyes are during a siren: they blink about four times a second.
func _siren_glow() -> float:
	return Settings.steady(2.6 if sin(_time * 26.0) > 0.0 else 0.5, 1.8)


## Eyes that cut out like a loose bulb while the boss is staggered. 1 when it isn't.
func _stagger_flicker() -> float:
	if _stagger <= 0.0:
		return 1.0
	return Settings.steady(1.0 if sin(_time * 37.0) + sin(_time * 23.0) > 0.4 else 0.15, 0.45)


## Whatever stands still behind it.
func _draw_behind() -> void:
	pass


## The boss itself. Everything drawn here sways and shakes.
func _draw_body() -> void:
	pass


# --- drawing

func _draw() -> void:
	if _sim == null:
		return
	if has_muzzles:
		_draw_muzzles()
	if _dead_for >= COLLAPSE_AT:
		_draw_shards()
		return
	var sway := Vector2(sin(_beat * PI / 4.0) * 7.0, sin(_beat * PI) * 3.0 + _stagger * 26.0)
	var tilt := _stagger * 0.07 * sin(_time * 3.0) + sin(_beat * PI / 8.0) * 0.012
	if _dead_for >= 0.0:
		sway += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 14.0 * _dead_for * Settings.flash_scale()
	_draw_behind()
	draw_set_transform(_offset + sway, tilt)
	_draw_body()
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
			_draw_cable(at + Vector2(-156 if side == 1 else 156, -24), Vector2(cable_end.x if side == 1 else -cable_end.x, cable_end.y) + _offset, color)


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


## The weak point: an iris that opens with the Window.
func _draw_core() -> void:
	var exposed := _sim.link.is_core_exposed()
	var tier := _sim.link.window_tier
	var inner := Palette.WINDOW if not exposed else Color(1.0, 0.95, 0.85)
	var heat := (0.5 + 0.22 * tier + 0.35 * _clock.pulse()) * _open + 0.12
	draw_circle(CORE_AT, CORE_RADIUS + 10.0, _steel(0.0))
	draw_circle(CORE_AT, CORE_RADIUS, Palette.hot(accent.lerp(inner, _open), heat * _awake))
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


func _draw_cracks() -> void:
	var damage := 1.0 - _sim.link.boss_hp / _sim.link.boss_hp_max
	for i in cracks.size():
		var shown := clampf(damage * (cracks.size() + 0.5) - i, 0.0, 1.0)
		if shown <= 0.0:
			continue
		var line := PackedVector2Array(cracks[i])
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
