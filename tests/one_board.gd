extends Highway
## Rough drawings of ONE board for both players, only for the snapshot tool:
##   godot --path . --position 4000,0 res://tests/snapshots.tscn -- out=<folder> beats=44.6 level=1 board=shared
## The game itself never loads this file. What came out of it is in docs/ONE_BOARD.md.
##
## The rules and the way notes are drawn stay the same. A road still goes from TOP_Y (far) to HIT_Y (on the beat),
## and point() decides where on the screen that is.

enum Kind {
	SHARED,    ## four lanes, both roles in them. Striker notes ride a little higher, Warden notes a little lower
	WIDE,      ## eight lanes, four for each player
	CLASH,     ## four rows. Player 1's notes come from the left, Player 2's from the right, and they meet in the middle
	MEET,      ## four lanes. Warden notes fall, Striker notes rise, and they meet at a line
}

const LABELS := [["A", "S", "D", "F"], ["J", "K", "L", ";"]]   ## MODERN buttons: the same four in both roles
const HALF := 17.0                  ## how far a note in a shared lane is moved, so that both halves fit together
const LANES := { Kind.SHARED: 108.0, Kind.WIDE: 98.0, Kind.CLASH: 62.0, Kind.MEET: 104.0 }
const SIZES := { Kind.SHARED: 0.96, Kind.WIDE: 0.875, Kind.CLASH: 0.80, Kind.MEET: 0.80 }
const NEAR := { Kind.SHARED: 752.0, Kind.WIDE: 752.0, Kind.MEET: 545.0 }    ## the line where a note is on the beat
const FAR := { Kind.SHARED: 170.0, Kind.WIDE: 170.0 }
const SPLIT := 7.0                  ## WIDE: half of the line between the two sides
const BAND_TOP := 602.0             ## CLASH
const CLASH_GAP := 58.0             ## CLASH: from the middle to a player's buttons
const CLASH_STRETCH := 1.13
const MEET_GAP := 21.0
const MEET_SQUEEZE := 0.52

static var kind: Kind = Kind.SHARED
static var mine: int = -1           ## online: whose screen this is. The partner's notes are dim there

var partner: Highway
var _as: int = -1                   ## the role that is being drawn, where a road belongs to a role
var _lift: float = 0.0
var _dim: float = 1.0


## Before the battle enters the tree.
static func prepare(battle: Battle, which: Kind) -> void:
	kind = which
	for path: String in ["Stage/Highway1", "Stage/Highway2"]:
		battle.get_node(path).set_script(load("res://tests/one_board.gd"))
	battle.ready.connect(_arrange.bind(battle), CONNECT_ONE_SHOT)


## Finds a new place for everything else on the screen.
static func _arrange(battle: Battle) -> void:
	battle.highways[0].partner = battle.highways[1]
	battle.highways[1].partner = battle.highways[0]
	battle.boss.has_muzzles = false
	var people := battle.operatives
	var hud := battle.hud
	match kind:
		Kind.SHARED, Kind.WIDE:
			battle.boss.stands_at = Vector2(960, 176)
			battle.boss.scale = Vector2(0.52, 0.52)
			people.spots = [Vector2(520, 610), Vector2(1400, 610)]
			people.ring_at = Vector2(960, 908)
			hud.integrity_bar = Rect2(770, 1040, 380, 14)
			hud.announcer_y = 300.0
			hud.link_at = Vector2(1400, 940)
			hud.margins = [Vector2(260, 430), Vector2(1660, 430)]
		Kind.CLASH:
			battle.boss.stands_at = Vector2(960, 236)
			battle.boss.scale = Vector2(0.70, 0.70)
			people.spots = [Vector2(690, 588), Vector2(1230, 588)]
			people.ring_at = Vector2(960, 500)
			hud.announcer_y = 400.0
			hud.margins = [Vector2(200, 260), Vector2(1720, 260)]
		Kind.MEET:
			battle.boss.stands_at = Vector2(960, 150)
			battle.boss.scale = Vector2(0.42, 0.42)
			people.spots = [Vector2(500, 640), Vector2(1420, 640)]
			people.ring_at = Vector2(1480, 330)
			hud.integrity_bar = Rect2(770, 1040, 380, 14)
			hud.announcer_y = 300.0
			hud.link_at = Vector2(1480, 940)
			hud.margins = [Vector2(240, 420), Vector2(1680, 420)]
	var glass := battle.screen_fx.material as ShaderMaterial   # glitches stay off the board
	glass.set_shader_parameter("road_x", Vector2(960, 960))
	glass.set_shader_parameter("road_lean", 0.0)
	glass.set_shader_parameter("road_half", { Kind.SHARED: 216.0, Kind.WIDE: 400.0, Kind.CLASH: 900.0, Kind.MEET: 208.0 }[kind])


## In these two a road belongs to a role, not to a player. A swap doesn't change any note.
static func _by_role() -> bool:
	return kind == Kind.SHARED or kind == Kind.MEET


# --- geometry

func center_x() -> float:
	return [300.0, 1620.0][player] if kind == Kind.WIDE else [400.0, 1520.0][player]


func judgement_at() -> Vector2:
	match kind:
		Kind.CLASH: return Vector2([560.0, 1360.0][player], 886.0)
		Kind.MEET: return Vector2(center_x() + (100.0 if player == 0 else -100.0), 700.0)
	return Vector2(center_x(), 690.0)


func banner_at() -> Vector2:
	return Vector2([430.0, 1490.0][player], 950.0) if kind == Kind.CLASH else Vector2(center_x(), 752.0 if kind != Kind.MEET else 760.0)


func hint_at() -> Vector2:
	return banner_at() + Vector2(0, 62)


func twin_from() -> Vector2:
	match kind:
		Kind.CLASH: return point(0.0, HIT_Y)
		Kind.WIDE: return super()
	return point(0.0 if player == 0 else 4.0, HIT_Y)


func point(lane: float, y: float) -> Vector2:
	var t := (y - TOP_Y) / (HIT_Y - TOP_Y)
	var wide: float = LANES[kind]
	match kind:
		Kind.CLASH:
			var side := -1.0 if player == 0 else 1.0
			return Vector2(960.0 + side * maxf(2.0, CLASH_GAP + (HIT_Y - y) * CLASH_STRETCH), BAND_TOP + lane * wide)
		Kind.MEET:
			var up := -1.0 if _track() == Role.WARDEN else 1.0
			return Vector2(960.0 + (lane - 2.0) * wide, NEAR[kind] + up * maxf(1.0, MEET_GAP + (HIT_Y - y) * MEET_SQUEEZE))
	var narrow := lerpf(TOP_SCALE, 1.0, t)
	var at := Vector2(960.0, lerpf(FAR[kind], NEAR[kind], t) + _lift * narrow * SIZES[kind])
	if kind == Kind.WIDE:
		at.x += (lane - 4.0) * wide * narrow - SPLIT if player == 0 else lane * wide * narrow + SPLIT
	else:
		at.x += (lane - 2.0) * wide * narrow
	return at


func receptor(lane: int) -> Vector2:
	var at := point(lane + 0.5, HIT_Y)
	if kind == Kind.SHARED and _lift == 0.0:
		at.y += _half(_track()) * SIZES[kind]
	return at


func _scale_at(y: float) -> float:
	return SIZES[kind] * (1.0 if kind == Kind.CLASH or kind == Kind.MEET else super(y))


func _half(role: int) -> float:
	return -HALF if role == Role.STRIKER else HALF


func _track() -> int:
	return _as if _as >= 0 else _role


func _distance_fade(y: float) -> float:
	return super(y) * _dim


## Notes of the player who isn't sitting here.
func _dim_for(who: int) -> float:
	return 0.38 if mine >= 0 and who != mine else 1.0


func _process(delta: float) -> void:
	super(delta)
	if _by_role() and _sim != null:   # the gold belongs to the road, whoever is on it
		_gold = 1.0 if _sim.link.is_window_open() else 0.0


# --- drawing

func _draw() -> void:
	if _sim == null:
		return
	if not _by_role():
		_dim = _dim_for(player)
		super()
		return
	var my_role := _role
	if kind == Kind.MEET or player == 0:
		_as = Role.STRIKER if player == 0 else Role.WARDEN
		_role = _as
		_draw_bed()
		_draw_windows()
		_draw_beat_lines()
		_draw_gates()
		for role: int in [Role.STRIKER, Role.WARDEN] if kind == Kind.SHARED else [_as]:
			_as = role
			_role = role
			_draw_jams()
			_draw_receptors()
		_draw_notes()
		_as = -1
		_role = my_role
	_draw_banner()


func _draw_intro_card() -> void:
	pass


func _segments() -> Array[Array]:
	if not _by_role():
		return super()
	return [[_beat - (BED_END - HIT_Y) / Settings.note_speed, top_beat(), _as]]


func _draw_bed() -> void:
	if kind != Kind.SHARED:
		super()
		return
	var pulse := 1.1 + 0.9 * _clock.pulse(2.0)
	for lane in 4:
		var bed := Palette.PANEL.lerp(Palette.WINDOW if _gold > 0.0 else Palette.LINE, 0.10 if lane % 2 == 0 else 0.04)
		_strip(lane, lane + 1, BED_END, TOP_Y, Color(bed, 0.92), Color(bed, 0.0))
	for lane in range(1, 4):
		draw_line(point(lane, BED_END), point(lane, TOP_Y), Color(Palette.LINE, 0.4), 2.0)
	for side in 2:   # the only sign on the board itself of who is who
		var color := Palette.role(_sim.roles.role_at(side, _beat))
		draw_polyline_colors(PackedVector2Array([point(side * 4, BED_END), point(side * 4, TOP_Y)]),
				PackedColorArray([Palette.hot(color, pulse), Color(color, 0.0)]), 6.0)


func _draw_gates() -> void:
	if not _by_role():
		super()
		return
	for swap in _sim.roles.swaps:
		if swap.done or not _is_announced(swap) or swap.beat > top_beat():
			continue
		var y := beat_y(swap.beat)
		var fade := _distance_fade(y)
		var size: float = _scale_at(y) / SIZES[kind]
		draw_line(point(-0.12, y), point(4.12, y), Palette.fade(Palette.hot(Color.WHITE, 1.7), fade), 7.0)
		var shown: Array = [Role.STRIKER, Role.WARDEN] if kind == Kind.SHARED else [_as]
		for role: int in shown:   # who plays this colour from here on
			var who := _sim.roles.player_for(role, swap.beat)
			var color := Palette.role(role)
			var text := "%s %s" % [_input.scheme.short_name(who), Role.title(role)]
			var plate := Vector2(VectorFont.width(text, 21.0) + 22.0, 38.0) * size
			var middle := point(2, y)
			if kind == Kind.SHARED:
				middle.x += (-0.5 if who == 0 else 0.5) * (plate.x + 6.0)
			draw_rect(Rect2(middle - plate * 0.5, plate), Color(Palette.INK, 0.95 * fade))
			draw_rect(Rect2(middle - plate * 0.5, plate), Palette.fade(Palette.hot(color, 1.5), fade), false, 3.0)
			VectorFont.draw(self, text, middle, 21.0 * size, Palette.fade(Palette.hot(color, 1.6), fade))


func _draw_notes() -> void:
	if not _by_role():
		super()
		return
	var live := _sim.spawner.live
	for i in range(live.size() - 1, -1, -1):
		var note := live[i]
		if note.state == ChartNote.State.DONE or not _sim.roles.is_revealed(note.beat) or note.beat >= top_beat() + 0.2:
			continue
		if kind == Kind.MEET and note.role != _as:
			continue
		_dim = _dim_for(note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat))
		if kind == Kind.SHARED:
			_lift = _lift_of(note)
		_draw_note(note)
		_lift = 0.0
		_dim = 1.0


## Big notes need more room to sit above or below their partner.
func _lift_of(note: ChartNote) -> float:
	var up := -1.0 if note.role == Role.STRIKER else 1.0
	match note.kind:
		ChartNote.Kind.HEAVY, ChartNote.Kind.PARRY: return up * 25.0
		ChartNote.Kind.FINISHER: return up * 29.0
		ChartNote.Kind.RESONANCE, ChartNote.Kind.TWIN_FINISHER: return 0.0
	return up * HALF


func _draw_receptors() -> void:
	var owner_now := player
	if _by_role():
		owner_now = _sim.roles.player_for(_role, _beat)
	var node: Highway = self if owner_now == player else partner
	var color := Palette.role(_role)
	var shape := NoteArt.base_shape(_role)
	var turn := absf(1.0 - _swap_flash * 2.0) if _swap_flash > 0.0 and not _by_role() else 1.0
	var size: float = SIZES[kind]
	for lane in 4:
		var at := receptor(lane)
		var held: bool = node._bot_held[lane] > 0.0
		var line := Palette.STATIC if _sim.link.is_jammed(_role, lane) else color
		draw_set_transform(at, 0.0, Vector2(size, size * maxf(turn, 0.05)) * 1.06)
		draw_colored_polygon(shape, Color(Palette.INK.lerp(color, 0.45 if held else 0.08), 0.92))
		if node._lane_flash[lane] > 0.0:
			draw_colored_polygon(shape, Palette.fade(Palette.hot(node._lane_flash_color[lane], 1.5), node._lane_flash[lane] * 0.8 * Settings.flash_scale()))
		NoteArt.outline(self, shape, Palette.fade(Palette.hot(line, 1.7 if held else 0.95 + 0.35 * _clock.pulse(4.0)), _dim_for(owner_now)), 5.0)
		draw_set_transform(Vector2.ZERO)
		VectorFont.draw(self, LABELS[owner_now][lane], at + Vector2(0, 1), 21.0 * size, Palette.fade(Palette.TEXT, _dim_for(owner_now)))
