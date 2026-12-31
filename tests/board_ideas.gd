class_name BoardIdeas
extends SharedBoard
## Ideas for how the shared board could look, only for pictures: snapshots.tscn -- board=shared try=keys,fill
##
## All of them have a wider board, targets that never flip (they belong to a role, like the notes), hits in the colour
## of the role, and a red cross where a note was missed. Then:
##   keys    the letters are on key caps below the targets: Player 1's on the left, Player 2's on the right
##   notes   the letters are on the notes
##   fill    before a swap every key cap fills up with the next colour
##   gate    a swap is one big bar with two colours, and a word for everybody afterwards
##   frame   a Window is a golden frame, and the lanes stay dark
## Tried and thrown out: filled Striker notes and hollow Warden notes. A hollow note looks like an empty target.

const WIDE := 134.0
const WIDER := Vector2(1.24, 1.1)   ## how much bigger the notes are than on the board of today
const END_Y := 716.0
const CAPS_Y := 790.0
const NEW_SIDES: Array[float] = [430.0, 1490.0]

static var ideas: PackedStringArray = []

var _pop: Array = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]     ## by role and lane: a hit...
var _cross: Array = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]   ## ...and a miss
var _since_swap: float = 99.0       ## beats


func setup(for_player: int, sim: BattleSim, clock: BeatManager, input: PlayerInput) -> void:
	super(for_player, sim, clock, input)
	sim.judge.note_hit.connect(func(note: ChartNote) -> void: _pop[note.role][note.lane] = 1.0)
	sim.judge.hold_ticked.connect(func(note: ChartNote) -> void: _pop[note.role][note.lane] = maxf(_pop[note.role][note.lane], 0.6))
	sim.judge.note_missed.connect(func(note: ChartNote) -> void: _cross[note.role][note.lane] = 1.0)
	sim.judge.hold_dropped.connect(func(note: ChartNote) -> void: _cross[note.role][note.lane] = 1.0)


func _arranged(battle: Battle) -> void:
	battle.operatives.ring_at = Vector2(CENTER, 914)
	battle.operatives.spots = [Vector2(480, 590), Vector2(1440, 590)]
	(battle.screen_fx.material as ShaderMaterial).set_shader_parameter("road_half", WIDE * 2.0)


func wants_rings() -> bool:
	return false


func center_x() -> float:
	return NEW_SIDES[player]


func point(lane: float, y: float) -> Vector2:
	if _squeeze_lane >= 0.0:
		lane = _squeeze_lane + _squeeze_side * 0.2 + (lane - _squeeze_lane) * 0.6
	var size := _scale_at(y)
	return Vector2(CENTER + (lane - 2.0) * WIDE / SIZE * size, remap(y, TOP_Y, HIT_Y, FAR_Y, END_Y) + _lift * WIDER.y * size)


func receptor(lane: int) -> Vector2:
	return target(_role, lane)


func target(role: int, lane: int) -> Vector2:
	return point(lane + 0.5, HIT_Y) + Vector2(0, _toward(role) * HALF * SIZE * WIDER.y)


func _note_size(note: ChartNote, y: float) -> Vector2:
	var is_round := note.kind in [ChartNote.Kind.RESONANCE, ChartNote.Kind.FINISHER]
	return (Vector2.ONE * WIDER.y if is_round else WIDER) * _scale_at(y)


func _process(delta: float) -> void:
	super(delta)
	for role in 2:
		for lane in 4:
			_pop[role][lane] = maxf(0.0, _pop[role][lane] - delta * 4.0)
			_cross[role][lane] = maxf(0.0, _cross[role][lane] - delta * 2.2)
	_since_swap = 99.0
	for swap in _sim.roles.swaps if _sim != null else []:
		if swap.beat <= _beat and swap.done:
			_since_swap = minf(_since_swap, _beat - swap.beat)


func _draw() -> void:
	if _sim == null:
		return
	if player == 0:
		_draw_bed()
		_draw_windows()
		_draw_beat_lines()
		_draw_gates()
		_draw_jams()
		_draw_targets()
		_draw_notes()
		_draw_marks()
		if not ideas.has("notes"):
			for who in 2:
				_draw_caps(boards[who])
	_draw_intro_card()
	_draw_banner()


# --- the road

func _draw_bed() -> void:
	var flash := _swap_flash
	var gold: Array = [boards[0]._gold, boards[1]._gold]
	if ideas.has("frame"):
		boards[0]._gold = 0.0
		boards[1]._gold = 0.0
	_swap_flash = 0.0
	super()
	_swap_flash = flash
	boards[0]._gold = gold[0]
	boards[1]._gold = gold[1]
	if flash > 0.0:  # each half in the colour of the player on that side
		for side in 2:
			var glow := Palette.role(_sim.roles.role_at(side, _beat))
			_strip(2 * side, 2 * side + 2, BED_END, TOP_Y, Color(glow, flash * flash * 0.5 * Settings.flash_scale()), Color(glow, 0.0))


func _draw_window_zone(from: float, until: float, is_open: bool) -> void:
	if not ideas.has("frame"):
		super(from, until, is_open)
		return
	var near := minf(beat_y(from), BED_END)
	var far := maxf(beat_y(until), TOP_Y)
	if near <= far:
		return
	var glow := Palette.hot(Palette.WINDOW, 1.3 + 0.4 * _clock.pulse()) if is_open else Color(Palette.WINDOW, 0.75)
	for side: float in [-1.0, 1.0]:
		var inner := 2.0 + side * 2.05
		var outer := 2.0 + side * (2.27 if is_open else 2.13)
		_strip(inner, outer, near, far, Palette.fade(glow, _distance_fade(near)), Palette.fade(glow, _distance_fade(far)))
	if is_open and until < top_beat():
		draw_line(point(-0.27, far), point(4.27, far), Palette.fade(glow, _distance_fade(far)), 8.0)


func _draw_gates() -> void:
	for swap in _sim.roles.swaps:
		if swap.done or not _is_announced(swap) or swap.beat > top_beat():
			continue
		var y := beat_y(swap.beat)
		var fade := _distance_fade(y)
		var size := _scale_at(y)
		var is_big := ideas.has("gate")
		var urgent := swap.kind == RoleSwap.Kind.EMERGENCY
		var tall := (78.0 if is_big else 46.0) * size
		var words := fade * clampf((swap.beat - _beat) * 2.5 - 0.6, 0.0, 1.0)   # gone before they reach the targets
		for side in 2:
			var role := _sim.roles.role_at(side, swap.beat)
			var color := Palette.role(role)
			var left := point(2.0 * side, y)
			var right := point(2.0 * side + 2.0, y)
			var area := Rect2(left.x, y_of(y) - tall * 0.5, right.x - left.x, tall)
			draw_rect(area, Color(Palette.INK.lerp(color, 0.85 if is_big else 0.12), 0.95 * fade * (0.35 + 0.65 * words)))
			draw_rect(area.grow(-2.0), Palette.fade(Palette.hot(color, 1.5), fade * (0.35 + 0.65 * words)), false, 4.0)
			var ink := Palette.INK if is_big else Palette.hot(color, 1.6)
			var text := "%s %s" % [boards[side]._input.scheme.short_name(side), Role.title(role)]
			VectorFont.draw(self, text, area.get_center(), VectorFont.fitting(text, 34.0 if is_big else 26.0, 2.0 * WIDE - 44.0) * size, Palette.fade(ink, words), HORIZONTAL_ALIGNMENT_CENTER, 0.18 if is_big else 0.15)
		var edge := Palette.fade(Palette.hot(Palette.DANGER if urgent else Color.WHITE, 1.7), fade)
		draw_line(point(-0.12, y) + Vector2(0, tall * 0.5), point(4.12, y) + Vector2(0, tall * 0.5), edge, 6.0)


func y_of(y: float) -> float:
	return point(2.0, y).y


# --- the targets

func _draw_targets() -> void:
	var gold := maxf(boards[0]._gold, boards[1]._gold)
	for role in 2:
		var who := _sim.roles.player_for(role, _beat)
		var board: BoardIdeas = boards[who]
		_dim = _dim_for(who)
		var color := Palette.role(role)
		var shape := NoteArt.base_shape(role)
		for lane in 4:
			var held := board._is_held(lane)
			var line := Palette.STATIC if _sim.link.is_jammed(role, lane) else color
			var pop: float = _pop[role][lane]
			if held or pop > 0.0:  # light runs up this role's share of the lane
				var middle := lane + 0.5
				var light := maxf(0.22 if held else 0.0, 0.5 * pop * Settings.flash_scale()) * _dim
				_strip(middle - 0.42, middle + 0.42, HIT_Y, HIT_Y - 190.0, Color(color, light), Color(color, 0.0))
			var grow := 1.0 + 0.14 * pop
			draw_set_transform(target(role, lane), 0.0, WIDER * SIZE * 1.05 * grow)
			draw_colored_polygon(shape, Color(Palette.INK.lerp(color, 0.55 if held else 0.10), 0.92))
			if pop > 0.0:
				draw_colored_polygon(shape, Palette.fade(Palette.hot(color.lightened(0.35), 1.7), pop * Settings.flash_scale()))
			NoteArt.outline(self, shape, Palette.fade(Palette.hot(line, 1.8 if held else 1.0 + 0.3 * _clock.pulse(4.0)), _dim), 5.0)
			if role == Role.STRIKER and gold > 0.0 and ideas.has("frame"):
				NoteArt.outline(self, Transform2D.IDENTITY.scaled(Vector2(1.08, 1.22)) * shape, Color(Palette.hot(Palette.WINDOW, 1.4), gold), 4.0)
			draw_set_transform(Vector2.ZERO)
	_dim = 1.0


func _draw_marks() -> void:
	for role in 2:
		for lane in 4:
			var left: float = _cross[role][lane]
			if left <= 0.0:
				continue
			var at := target(role, lane)
			draw_set_transform(at, 0.0, WIDER * SIZE * 1.05)
			draw_colored_polygon(NoteArt.base_shape(role), Color(Palette.DANGER.darkened(0.3), 0.9 * minf(1.0, left * 2.0)))
			draw_set_transform(Vector2.ZERO)
			var red := Palette.fade(Palette.hot(Palette.DANGER, 1.8), minf(1.0, left * 2.0))
			draw_line(at + Vector2(-17, -13), at + Vector2(17, 13), red, 7.0)
			draw_line(at + Vector2(-17, 13), at + Vector2(17, -13), red, 7.0)


## Player 1's keys are always on the left and Player 2's on the right. Only their colour and their shape change.
func _draw_caps(board: BoardIdeas) -> void:
	if not board._input.scheme.is_here():
		return
	var is_alone := not boards[1 - board.player]._input.scheme.is_here()
	var role := board._role
	var color := Palette.role(role)
	var next := _next_swap_soon()
	var turned := 0.0     # how much of the cap already has the next colour
	if ideas.has("fill") and next != null:
		turned = clampf(1.0 - (next.beat - _beat) / minf(4.0, next.warn), 0.0, 1.0)
		turned = (floorf(turned * 4.0) + minf(1.0, fmod(turned * 4.0, 1.0) * 4.0)) / 4.0   # a quarter on every beat
	for lane in 4:
		var middle := point(lane + 0.5, HIT_Y).x
		var half := Vector2(58.0 if is_alone else 29.5, 24.0)
		var at := Vector2(middle if is_alone else middle + (-31.5 if board.player == 0 else 31.5), CAPS_Y)
		var held := board._is_held(lane)
		if held:
			at.y += 4.0
		var shape := _cap(at, half, role)
		draw_colored_polygon(shape, Palette.INK.lerp(color, 0.75 if held else 0.28))
		if turned > 0.0:
			var other := Palette.role(Role.other(role))
			var part := _cap(at, half, role, turned)
			draw_colored_polygon(part, Palette.INK.lerp(other, 0.85))
			var y := at.y + half.y - 2.0 * half.y * turned
			draw_line(Vector2(at.x - half.x, y), Vector2(at.x + half.x, y), Palette.hot(other, 1.8), 3.0)
		var fresh := clampf(1.0 - _since_swap / 2.0, 0.0, 1.0)
		if fresh > 0.0:
			draw_colored_polygon(shape, Color(Palette.hot(color, 1.3), 0.75 * fresh))
		NoteArt.outline(self, shape, Palette.hot(color, 1.7 if held or fresh > 0.0 else 1.1), 3.0)
		var next_role := role if next == null else _sim.roles.role_at(board.player, next.beat)
		var label := board._input.scheme.button_label(next_role if turned >= 0.5 else role, lane)
		var bright := Palette.TEXT if board._wrong <= 0.0 else Palette.hot(Palette.WINDOW, 1.0 + board._wrong)
		VectorFont.draw(self, label, at + Vector2(0, -2.0 * _toward(role)), VectorFont.fitting(label, 30.0 if is_alone else 27.0, 2.0 * half.x - 9.0), bright, HORIZONTAL_ALIGNMENT_CENTER, 0.15, 4.0)


## A key cap that points up for the Striker and down for the Warden, or its lowest part.
func _cap(at: Vector2, half: Vector2, role: int, part: float = 1.0) -> PackedVector2Array:
	var tip := 9.0
	var shape: PackedVector2Array
	if role == Role.STRIKER:
		shape = [at + Vector2(-half.x, half.y), at + Vector2(-half.x, -half.y + tip), at + Vector2(0, -half.y - 2.0), at + Vector2(half.x, -half.y + tip), at + half]
	else:
		shape = [at - half, at + Vector2(half.x, -half.y), at + Vector2(half.x, half.y - tip), at + Vector2(0, half.y + 2.0), at + Vector2(-half.x, half.y - tip)]
	if part >= 1.0:
		return shape
	var line := at.y + half.y - 2.0 * half.y * part
	var cut := Geometry2D.intersect_polygons(shape, PackedVector2Array([Vector2(at.x - 100, line), Vector2(at.x + 100, line), Vector2(at.x + 100, at.y + 100), Vector2(at.x - 100, at.y + 100)]))
	return cut[0] if not cut.is_empty() else PackedVector2Array([at, at, at])


# --- notes

## The cross on the target says that a note was missed. It doesn't also have to fall across the keys.
func _draw_note(note: ChartNote) -> void:
	if note.state != ChartNote.State.MISSED or note.is_hold():
		super(note)


func _draw_note_face(note: ChartNote, alpha: float) -> void:
	var is_plain := note.kind in [ChartNote.Kind.STRIKE, ChartNote.Kind.BLOCK] and not _sim.link.acts_as_parry(note)
	var is_golden := note.role == Role.STRIKER and note.kind != ChartNote.Kind.FINISHER and note.kind != ChartNote.Kind.RESONANCE \
			and _sim.link.is_window_open() and note.beat <= _sim.link.window_end
	var shape := NoteArt.HEAVY if note.kind == ChartNote.Kind.HEAVY else NoteArt.base_shape(note.role)
	if is_golden and ideas.has("frame"):
		NoteArt.outline(self, Transform2D.IDENTITY.scaled(Vector2(1.1, 1.24)) * shape, Palette.fade(Palette.hot(Palette.WINDOW, 1.5), alpha), 4.0)
		if note.kind == ChartNote.Kind.HEAVY:
			NoteArt.heavy(self, _sim.link.is_breaker(note), Settings.steady(_time, 0.0), alpha)
		elif note.kind == ChartNote.Kind.DRILL:
			NoteArt.hold_head(self, note, _time, alpha)
		else:
			NoteArt.tap(self, note.role, alpha)
	else:
		super(note, alpha)
	if ideas.has("notes") and note.kind not in [ChartNote.Kind.RESONANCE, ChartNote.Kind.FINISHER]:
		var who := note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat)
		var label := boards[who]._input.scheme.button_label(note.role, note.lane)
		if is_plain:
			draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2(0.92, 0.84)) * shape, Palette.fade(Palette.role(note.role).darkened(0.45), alpha))
		VectorFont.draw(self, label, Vector2(0, 2.0 * -_toward(note.role)), VectorFont.fitting(label, 25.0, 74.0), Palette.fade(Palette.hot(Color.WHITE, 1.2), alpha), HORIZONTAL_ALIGNMENT_CENTER, 0.16, 4.0)


# --- beside the board

## For a moment after a swap, everybody is told which notes are theirs now.
func _draw_banner() -> void:
	super()
	if not ideas.has("gate") or _since_swap > 3.0:
		return
	var alpha := clampf((3.0 - _since_swap) * 2.0, 0.0, 1.0)
	var color := Palette.role(_role)
	var at := Vector2(center_x(), PLATE_Y + 128.0)
	draw_set_transform(at - Vector2(132, 0), 0.0, Vector2(1.0, 1.2))
	NoteArt.tap(self, _role, alpha)
	draw_set_transform(Vector2.ZERO)
	VectorFont.draw(self, "NOW HIT THESE", at + Vector2(-66, 0), 28.0, Palette.fade(Palette.hot(color, 1.5), alpha), HORIZONTAL_ALIGNMENT_LEFT, 0.15)
