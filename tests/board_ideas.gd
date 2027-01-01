class_name BoardIdeas
extends SharedBoard
## Ideas for how the shared board could look, only for pictures: snapshots.tscn -- board=shared try=bars,colors
##
##   bars     a bar in your colour below your half of the board. Before a swap it fills up with the next colour
##   trade    the same bars, but before a swap they move over to the partner
##   colors   gold is only around the board, a star has an orange rim, and words about hits are white
##
## And what shows the exact moment. All of these keep one spot for both, the middle of the lane on the line:
##   knob     a ball on the flat side of every note, and a ring on the line that it has to be in
##   side     the same ball, but Striker notes point left and Warden notes point right, so they are level
##   mine     like side, but the left half is always Player 1's and the right half Player 2's, whatever their role is
##   bare     with side or mine: no ball and no ring. Both notes are level, so their tips show the moment
##   needle   every note carries a piece of the line with it
##   closing  a ring around the target gets smaller, and fits when it is time
##
## Tried and thrown out: hollow Warden notes. They look like empty targets.

const BAR_Y := 792.0
const BAR := Vector2(262, 46)

static var ideas: PackedStringArray = []

var _since_swap: float = 99.0       ## beats


func _process(delta: float) -> void:
	super(delta)
	_since_swap = 99.0
	for swap in _sim.roles.swaps if _sim != null else []:
		if swap.beat <= _beat and swap.done:
			_since_swap = minf(_since_swap, _beat - swap.beat)


func _draw() -> void:
	super()
	if _sim != null and player == 0 and (ideas.has("bars") or ideas.has("trade")):
		_draw_bars()


# --- whose colour is it?

func _draw_bars() -> void:
	var next := _next_swap_soon()
	var left := next.beat - _beat if next != null else 99.0
	for role in 2:  # the bars belong to the roles, like the notes
		var who := _sim.roles.player_for(role, _beat)
		var spot := _bar_x(who)
		var y := BAR_Y
		if ideas.has("trade") and left < 2.0:
			var way := smoothstep(2.0, 0.0, left)
			spot = lerpf(spot, _bar_x(1 - who), way)
			y += _toward(role) * 25.0 * sin(way * PI)
		var color := Palette.role(role)
		var fresh := clampf(1.0 - _since_swap / 2.0, 0.0, 1.0)
		_dim = _dim_for(who)
		var shape := _bar(Vector2(spot, y), role, 0.0, 1.0)
		draw_colored_polygon(shape, Color(Palette.INK.lerp(color, lerpf(0.55, 0.95, fresh)), 0.4 + 0.6 * _dim))
		if ideas.has("bars") and left < 4.0:
			var full := 1.0 - left / 4.0
			full = (floorf(full * 4.0) + minf(1.0, fmod(full * 4.0, 1.0) * 4.0)) / 4.0   # a quarter on every beat
			var other := Palette.role(Role.other(role))
			for from_left: bool in [true, false]:   # from both ends to the middle, so it closes when the beat is there
				var part := _bar(Vector2(spot, y), role, 0.0 if from_left else 1.0 - full * 0.5, full * 0.5 if from_left else 1.0)
				draw_colored_polygon(part, Palette.fade(Palette.hot(other, 1.15), 0.4 + 0.6 * _dim))
		NoteArt.outline(self, shape, Palette.fade(Palette.hot(color, 1.2 + 0.6 * fresh), _dim), 4.0)
	for who in 2:
		var is_here: bool = boards[who]._input.scheme.is_here()
		var text: String = "YOU" if is_here and not boards[1 - who]._input.scheme.is_here() else boards[who]._input.scheme.short_name(who)
		VectorFont.draw(self, text, Vector2(_bar_x(who), BAR_Y), 26.0, Palette.fade(Palette.TEXT, 0.4 + 0.6 * _dim_for(who)), HORIZONTAL_ALIGNMENT_CENTER, 0.16, 5.0)
	_dim = 1.0


func _bar_x(who: int) -> float:
	return CENTER + (-1.0 if who == 0 else 1.0) * LANE


## A piece of a long note shape: up for the Striker, down for the Warden. `from` and `to` go from 0 to 1.
func _bar(at: Vector2, role: int, from: float, to: float) -> PackedVector2Array:
	var up := _toward(role)
	var edge := func(t: float) -> Vector2: return at + Vector2((t - 0.5) * BAR.x, (BAR.y * 0.5 - 14.0 * absf(t - 0.5) * 2.0) * up)
	var shape := PackedVector2Array([edge.call(from)])
	if from < 0.5 and to > 0.5:
		shape.append(edge.call(0.5))
	shape.append(edge.call(to))
	shape.append(at + Vector2((to - 0.5) * BAR.x, -BAR.y * 0.5 * up))
	shape.append(at + Vector2((from - 0.5) * BAR.x, -BAR.y * 0.5 * up))
	return shape


# --- colours

func word_color(judgement: int) -> Color:
	return [Color.WHITE, Color(0.78, 0.81, 0.88), Color(0.52, 0.55, 0.62), Palette.DANGER][judgement] if ideas.has("colors") else super(judgement)


func _draw_plate_text(text: String, color: Color, alpha: float) -> void:
	super(text, Palette.TEXT if ideas.has("colors") else color, alpha)


func _draw_bed() -> void:
	var gold: Array = [boards[0]._gold, boards[1]._gold]
	if ideas.has("colors"):
		boards[0]._gold = 0.0
		boards[1]._gold = 0.0
	super()
	boards[0]._gold = gold[0]
	boards[1]._gold = gold[1]


func _draw_window_zone(from: float, until: float, is_open: bool) -> void:
	if not ideas.has("colors"):
		super(from, until, is_open)
		return
	var near := minf(beat_y(from), BED_END)
	var far := maxf(beat_y(until), TOP_Y)
	if near <= far:
		return
	var glow := Palette.hot(Palette.WINDOW, 1.3 + 0.4 * _clock.pulse()) if is_open else Color(Palette.WINDOW, 0.75)
	for side: float in [-1.0, 1.0]:
		_strip(2.0 + side * 2.06, 2.0 + side * (2.24 if is_open else 2.13), near, far, Palette.fade(glow, _distance_fade(near)), Palette.fade(glow, _distance_fade(far)))
	if is_open and until < top_beat():
		draw_line(point(-0.24, far), point(4.24, far), Palette.fade(glow, _distance_fade(far)), 8.0)


func _draw_note_face(note: ChartNote, alpha: float) -> void:
	if _has_ball() and note.kind != ChartNote.Kind.RESONANCE:
		_draw_note_with_ball(note, alpha)
		return
	if ideas.has("needle") and note.kind != ChartNote.Kind.RESONANCE:
		super(note, alpha)
		var y := -_lift_of(note)
		draw_line(Vector2(-60, y), Vector2(60, y), Color(Palette.INK, alpha), 9.0)
		draw_line(Vector2(-60, y), Vector2(60, y), Palette.fade(Palette.hot(Color.WHITE, 1.5), alpha), 4.0)
		return
	if not ideas.has("colors"):
		super(note, alpha)
		return
	var orange := Palette.fade(Palette.hot(Palette.STRIKER, 1.6), alpha)
	if note.kind == ChartNote.Kind.FINISHER:  # gold says what it does, the orange roof under it says whose it is
		NoteArt.plate(self, Transform2D.IDENTITY.scaled(Vector2(1.18, 1.0)) * NoteArt.HEAVY, Palette.STRIKER, alpha)
		super(note, alpha)
		return
	super(note, alpha)
	var is_golden := note.role == Role.STRIKER and note.kind != ChartNote.Kind.RESONANCE and _sim.link.is_window_open() and note.beat <= _sim.link.window_end
	if is_golden and note.kind != ChartNote.Kind.COVER:  # the rim stays orange, and the gold goes around it
		var shape := NoteArt.HEAVY if note.kind == ChartNote.Kind.HEAVY else NoteArt.BLADE
		NoteArt.outline(self, shape, orange, 5.0)
		NoteArt.outline(self, Transform2D.IDENTITY.scaled(Vector2(1.12, 1.28)) * shape, Palette.fade(Palette.hot(Palette.WINDOW, 1.5), alpha), 4.0)


# --- the exact moment

const BALL := 12.0
const ARROW: PackedVector2Array = [Vector2(-53, 0), Vector2(-30, -27), Vector2(-1, -27), Vector2(-1, 27), Vector2(-30, 27)]   ## to the left
const WIDE_TARGET: PackedVector2Array = [Vector2(-56, 0), Vector2(-31, -31), Vector2(31, -31), Vector2(56, 0), Vector2(31, 31), Vector2(-31, 31)]


func _is_sideways() -> bool:
	return ideas.has("side") or ideas.has("mine")


func _has_ball() -> bool:
	return ideas.has("knob") or _is_sideways()


func _lift_of(note: ChartNote) -> float:
	if note.kind == ChartNote.Kind.RESONANCE or note.kind == ChartNote.Kind.TWIN_FINISHER:
		return 0.0
	if _is_sideways():
		return 0.0
	if ideas.has("knob") and not (_has_own_ball(note) and not _shares(note)):
		return _toward(note.role) * LIFTS.get(note.kind, HALF)
	return super(note)


## The bright middle of a star and of a diamond is a ball already.
func _has_own_ball(note: ChartNote) -> bool:
	return note.kind in [ChartNote.Kind.FINISHER, ChartNote.Kind.PARRY] or _sim.link.acts_as_parry(note)


## Below zero for the left half of the lane.
func _side_of(role: int, beat: float) -> float:
	if ideas.has("mine"):
		return -1.0 if _sim.roles.player_for(role, beat) == 0 else 1.0
	return _toward(role)


func _draw_ribbon(note: ChartNote, near: float, alpha: float, is_lost: bool) -> void:
	if _is_sideways() and note.kind != ChartNote.Kind.RESONANCE:
		_squeeze_lane = note.lane + 0.5
		_squeeze_side = _side_of(note.role, note.beat)
		super(note, near, alpha, is_lost)
		_squeeze_lane = -1.0
		return
	super(note, near, alpha, is_lost)


func _draw_note_with_ball(note: ChartNote, alpha: float) -> void:
	var color := Palette.role(note.role)
	var is_plain := note.kind in [ChartNote.Kind.STRIKE, ChartNote.Kind.BLOCK] and not _sim.link.acts_as_parry(note)
	var ball := Vector2.ZERO
	var side := _side_of(note.role, note.beat)
	if not _is_sideways():
		super._draw_note_face(note, alpha)
		if _has_own_ball(note) and not _shares(note):
			return
		ball.y = -_lift_of(note)
	elif is_plain:
		var shape := Transform2D.IDENTITY.scaled(Vector2(-side, 1)) * ARROW
		NoteArt.plate(self, shape, color, alpha)
		var bright := Palette.fade(Palette.hot(color.lightened(0.5), 1.5), alpha)
		if ideas.has("mine"):  # the way it points is the player here, so this has to say what the colour says
			var up := _toward(note.role)
			draw_polyline(PackedVector2Array([Vector2(side * 38, -5 * up), Vector2(side * 26, 7 * up), Vector2(side * 14, -5 * up)]), bright, 5.0)
		else:
			draw_polyline(PackedVector2Array([Vector2(side * 24, -11), Vector2(side * 36, 0), Vector2(side * 24, 11)]), bright, 5.0)
	else:
		var y := HIT_Y if note.state == ChartNote.State.HOLDING else beat_y(note.beat)
		var size := _note_size(note, y)
		var at := point(note.lane + 0.5, y)
		draw_set_transform(at + Vector2(side * 28.0 * size.x, 0), 0.0, size * Vector2(0.56, 0.9))
		super._draw_note_face(note, alpha)
		draw_set_transform(at, 0.0, size)
	if not ideas.has("bare"):
		_draw_ball(ball, color, alpha, _shares(note), side)


## Two notes together have one ball, and each colours its own half.
func _draw_ball(at: Vector2, color: Color, alpha: float, is_half: bool, side: float) -> void:
	var from := 0.0
	var to := TAU
	if is_half:
		var middle := (0.0 if side > 0.0 else PI) if _is_sideways() else signf(-at.y if at.y != 0.0 else 1.0) * PI / 2.0
		from = middle - PI / 2.0
		to = middle + PI / 2.0
	var round_shape := PackedVector2Array()
	var squash := Vector2(1.0 / STRETCH.x * STRETCH.y, 1.0)   # round, although notes are wider than high
	for i in 17:
		round_shape.append(at + Vector2.from_angle(lerpf(from, to, i / 16.0)) * BALL * squash)
	draw_colored_polygon(round_shape if is_half else round_shape.slice(0, 16), Palette.fade(Palette.hot(color.lightened(0.35), 1.3), alpha))
	draw_polyline(round_shape, Palette.fade(Palette.hot(Color.WHITE, 1.5), alpha), 4.0)


func _draw_targets() -> void:
	if not _is_sideways():
		super()
	else:
		draw_line(point(-0.12, HIT_Y), point(4.12, HIT_Y), Palette.hot(Palette.TEXT, 0.75 + 0.5 * _clock.pulse(3.0)), 4.0)
		for lane in 4:
			_on_target(lane)
			draw_colored_polygon(WIDE_TARGET, Color(Palette.INK, 0.88))
			for role in 2:
				var strength: float = _hit[role][lane] * Settings.flash_scale()
				if strength > 0.0:
					var half := Transform2D.IDENTITY.scaled(Vector2(-_side_of(role, _beat) * 1.08, 1.18)) * ARROW
					draw_colored_polygon(half, Palette.fade(Palette.hot(Palette.role(role).lightened(0.3), 1.6), strength))
			NoteArt.outline(self, WIDE_TARGET, Palette.hot(Palette.TEXT, 0.8), 4.0)
			draw_set_transform(Vector2.ZERO)
			for role in 2:
				var light: float = _hit[role][lane] * 0.45 * Settings.flash_scale()
				var middle := lane + 0.5 + 0.21 * _side_of(role, _beat)
				if light > 0.0:
					_strip(middle - 0.21, middle + 0.21, HIT_Y - 40.0, HIT_Y - 220.0, Color(Palette.role(role), light), Color(Palette.role(role), 0.0))
	for lane in 4:
		var at := receptor(lane)
		if _has_ball() and not ideas.has("bare"):
			draw_circle(at, BALL + 6.0, Color(Palette.INK, 0.9))
			draw_arc(at, BALL + 5.0, 0.0, TAU, 32, Palette.hot(Color.WHITE, 1.2 + 0.4 * _clock.pulse(3.0)), 4.0)
		if ideas.has("closing"):
			for note in _sim.spawner.live:
				var left := note.beat - _beat
				if note.lane == lane and note.state == ChartNote.State.PENDING and left > -0.05 and left < 1.0:
					draw_set_transform(at, 0.0, STRETCH * SIZE * (1.05 + 0.9 * maxf(left, 0.0)))
					NoteArt.outline(self, TARGET if _shares(note) else _half_target(note.role), Palette.fade(Palette.hot(Palette.role(note.role), 1.5), 1.0 - left), 4.0)
					draw_set_transform(Vector2.ZERO)
