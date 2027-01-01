class_name BoardIdeas
extends SharedBoard
## Ideas for how the shared board could look, only for pictures: snapshots.tscn -- board=shared try=bars,colors
##
##   bars     a bar in your colour below your half of the board. Before a swap it fills up with the next colour
##   trade    the same bars, but before a swap they move over to the partner
##   spin     with TIMING BALL: the ring of every target is a ball in two colours, Player 1's on the left and Player 2's
##            on the right. It winds up on the last three beats before a swap, and then spins half around
##   bigspin  the same with one big ball, which comes down on the gate
##   colors   gold is only around the board, a star has an orange rim, and words about hits are white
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
	if _sim != null and player == 0 and ideas.has("bigspin"):
		_draw_big_ball()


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


# --- a ball that spins

const SPIN := 0.7                   ## beats
const BIG := 46.0
const WIND := 0.24                  ## how far it winds up on every beat


func _draw_targets() -> void:
	super()
	if ideas.has("spin") and Settings.timing_ball:
		for lane in 4:
			_draw_two_colours(receptor(lane), RING + 5.0, _spin(), 1.0, false)


func _draw_big_ball() -> void:
	var gone := smoothstep(SPIN, SPIN + 0.5, _since_swap)
	if gone < 0.95:
		_draw_two_colours(point(2.0, HIT_Y), BIG * (1.0 - gone), _spin(), 1.0 - gone, true)
	for swap in _sim.roles.swaps:
		if not swap.done and _is_announced(swap) and swap.beat <= top_beat():
			var y := beat_y(swap.beat)
			_draw_two_colours(point(2.0, y), BIG * _scale_at(y), _spin(), _distance_fade(y), true)


## Backwards a little on each of the last three beats, and then all the way to the other side. It gets there in the
## colours from before the swap, turned around, and those are the new ones.
func _spin() -> float:
	if _since_swap < SPIN:
		var way := _since_swap / SPIN
		return lerpf(-3.0 * WIND, PI, 1.0 - pow(1.0 - way, 3.0)) + 0.35 * sin(way * PI) * way
	var next := _next_swap_soon()
	if next == null:
		return 0.0
	var wound := 3.0 - (next.beat - _beat)
	return -WIND * (floorf(wound) + minf(1.0, fposmod(wound, 1.0) * 4.0)) if wound > 0.0 else 0.0


func _draw_two_colours(at: Vector2, radius: float, angle: float, alpha: float, has_arrows: bool) -> void:
	draw_circle(at, radius + 5.0, Color(Palette.INK, 0.9 * alpha))
	for side in 2:
		var role := _sim.roles.role_at(side, _beat)
		if _since_swap < SPIN:
			role = Role.other(role)
		var middle := (PI if side == 0 else 0.0) + angle
		var half := PackedVector2Array()
		for i in 17:
			half.append(at + Vector2.from_angle(middle - PI / 2.0 + PI * i / 16.0) * radius)
		var is_busy := _since_swap < SPIN or _next_swap_soon() != null
		draw_colored_polygon(half, Palette.fade(Palette.hot(Palette.role(role), 1.3), alpha) if is_busy else Color(Palette.role(role).darkened(0.25), alpha))
		if has_arrows:  # shape says the same as colour, and up stays up while it spins
			var spot := at + Vector2.from_angle(middle) * radius * 0.5
			var up := _toward(role)
			var arm := radius * 0.22
			draw_polyline(PackedVector2Array([spot + Vector2(-arm, -arm * 0.5 * up), spot + Vector2(0, arm * 0.5 * up), spot + Vector2(arm, -arm * 0.5 * up)]), Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 5.0 * radius / BIG + 1.0)
	var across := Vector2.from_angle(angle + PI / 2.0) * radius
	draw_line(at - across, at + across, Color(Palette.INK, alpha), 4.0)
	draw_arc(at, radius, 0.0, TAU, 40, Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 4.0)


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
