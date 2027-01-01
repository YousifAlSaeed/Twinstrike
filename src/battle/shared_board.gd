class_name SharedBoard
extends Highway
## One board in the middle for both players, instead of a highway each. It is an option: Settings.one_board.
##
## The rules, the notes and the buttons stay the same, so this is only another way to draw them. There are still two
## of these, one per player, because everything else asks a player's highway where things are. Player 1's draws the
## board, and both draw their own name plate, hints and opening card beside it.
##
## There is one line for everybody: whoever a note is for, it is on the beat when its middle is on the line. Only two
## notes in the same lane on the same beat make room for each other. The Striker's moves up and the Warden's down, so
## they join into one six-sided note, with the line between them.
##
## With the option TIMING BALL, a ball on the flat side of every note is what has to be on the line, and there is a ring
## for it. Then the Striker's notes are always above their ball and the Warden's below it, also when they are alone.
##
## In a swap the notes keep their role, and the players trade colours. A big ball comes down on the gate to show it: its
## left half has Player 1's colour and its right half Player 2's. On the line it spins half around, and from there every
## note on the road turns over once and lights up. They all look the same again before the first one can be hit.

const CENTER := 960.0
const LANE := 134.0
const SIZE := 0.96                  ## of the notes, which are drawn for a lane 112 wide...
const STRETCH := Vector2(1.24, 1.1) ## ...so they have to grow with this one. Round ones only as much as they get taller
const FAR_Y := 170.0                ## where TOP_Y is on the screen...
const NEAR_Y := 716.0               ## ...and HIT_Y
const HALF := 17.0                  ## how far a note is moved up or down if it has to share
const LIFTS := {                    ## bigger notes need more room beside their partner
	ChartNote.Kind.HEAVY: 25.0, ChartNote.Kind.PARRY: 25.0, ChartNote.Kind.FINISHER: 29.0,
	ChartNote.Kind.RESONANCE: 0.0, ChartNote.Kind.TWIN_FINISHER: 0.0,
}
const TARGET: PackedVector2Array = [Vector2(-47, 20), Vector2(-47, -20), Vector2(0, -39), Vector2(47, -20), Vector2(47, 20), Vector2(0, 39)]   ## as big as two notes together
const BALL := 12.0                  ## with the option TIMING BALL: the radius of the ball on a note...
const RING := 17.0                  ## ...and of the ring it has to be in
const BIG_BALL := 46.0              ## the radius of the one on the gate
const WIND := 0.24                  ## how far it winds up on each of the last three beats
const SPIN := 0.6                   ## beats
const TURN := 0.4                   ## beats that a note needs to turn over. The first one comes one beat after the swap
const WAVE := 0.1                   ## beats later for every beat that a note is further away
const ASLEEP := 0.5                 ## how bright the notes behind a gate are
const PARTNER_DIM := 0.3            ## the notes of a partner who isn't at this computer
const SIDES: Array[float] = [430.0, 1490.0]     ## the middle of what is written beside the board
const PLATE_Y := 752.0
const LETTERS_Y := 790.0

static var trial: Script = null     ## another look to try out. Only the snapshot tool sets this

var boards: Array[Highway] = []     ## both of them, by player

var _lift: float = 0.0              ## of the note that is being drawn
var _dim: float = 1.0
var _swapped_at: float = -99.0      ## the beat of the last swap that was seen here. Practice can start right behind one
var _since_swap: float = 99.0       ## in beats
var _asleep: float = 0.0            ## the notes behind the next gate: from 0, awake, to 1
var _turn: float = 0.0              ## of the note that is being drawn
var _is_shared: Dictionary = {}     ## by the id of a note: is there one for the partner at the very same spot?
var _hit: Array = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]      ## by role and lane, from 1 down to 0
var _missed: Array = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
var _was_shared: Array = [[false, false, false, false], [false, false, false, false]]   ## that note
var _squeeze_lane: float = -1.0     ## the middle of a lane that two holds have to share right now...
var _squeeze_side: float = 0.0      ## ...and who gets which half


## Before the highways enter the tree.
static func put_into(battle: Battle) -> void:
	for path: String in ["Stage/Highway1", "Stage/Highway2"]:
		battle.get_node(path).set_script(trial if trial != null else load("res://src/battle/shared_board.gd"))


## Finds a new place for everything else on the screen. After Feedback is set up, which does the same for two boards.
static func arrange(battle: Battle) -> void:
	for board: SharedBoard in battle.highways:
		board.boards = battle.highways
	battle.boss.has_muzzles = false
	battle.boss.stands_at = Vector2(CENTER, 176)
	battle.boss.scale = Vector2(0.52, 0.52)
	battle.operatives.spots = [Vector2(480, 590), Vector2(1440, 590)]
	battle.operatives.ring_at = Vector2(CENTER, 914)
	battle.hud.integrity_bar = Rect2(770, 1040, 380, 14)
	battle.hud.announcer_y = 150.0
	battle.hud.link_at = Vector2(1400, 940)
	battle.hud.margins = [Vector2(130, 430), Vector2(1790, 430)]
	var glass := battle.screen_fx.material as ShaderMaterial   # glitches stay off the board
	glass.set_shader_parameter("road_x", Vector2(CENTER, CENTER))
	glass.set_shader_parameter("road_y", Vector2(FAR_Y, NEAR_Y))
	glass.set_shader_parameter("road_half", LANE * 2.0)
	glass.set_shader_parameter("road_lean", 0.0)
	for board: SharedBoard in battle.highways:
		board._arranged(battle)


## For a look that wants something in another place.
func _arranged(_battle: Battle) -> void:
	pass


func setup(for_player: int, sim: BattleSim, clock: BeatManager, input: PlayerInput) -> void:
	super(for_player, sim, clock, input)
	sim.roles.swapped.connect(func(swap: RoleSwap) -> void: _swapped_at = swap.beat)
	sim.judge.note_hit.connect(func(note: ChartNote) -> void: _remember(_hit, note, 1.0))
	sim.judge.hold_ticked.connect(func(note: ChartNote) -> void: _remember(_hit, note, 0.6))
	sim.judge.note_missed.connect(func(note: ChartNote) -> void: _remember(_missed, note, 1.0))
	sim.judge.hold_dropped.connect(func(note: ChartNote) -> void: _remember(_missed, note, 1.0))


func _remember(what: Array, note: ChartNote, strength: float) -> void:
	what[note.role][note.lane] = maxf(what[note.role][note.lane], strength)
	_was_shared[note.role][note.lane] = _shares(note)


## The targets light up themselves, in the colour of the role. Rings around them would cover the partner's notes.
func wants_rings() -> bool:
	return false


# --- geometry

func center_x() -> float:
	return SIDES[player]


func point(lane: float, y: float) -> Vector2:
	if _squeeze_lane >= 0.0:
		lane = _squeeze_lane + _squeeze_side * 0.2 + (lane - _squeeze_lane) * 0.6
	var size := _scale_at(y)
	return Vector2(CENTER + (lane - 2.0) * LANE / SIZE * size, remap(y, TOP_Y, HIT_Y, FAR_Y, NEAR_Y) + _lift * STRETCH.y * size)


func receptor(lane: int) -> Vector2:
	return point(lane + 0.5, HIT_Y)


func _note_size(note: ChartNote, y: float) -> Vector2:
	var is_round := note.kind in [ChartNote.Kind.RESONANCE, ChartNote.Kind.FINISHER]
	return (Vector2.ONE * STRETCH.y if is_round else STRETCH) * _scale_at(y)


## Is there a note for the partner in the same lane on the same beat? It stays that way when one of them is gone.
func _shares(note: ChartNote) -> bool:
	if not _is_shared.has(note.id):
		var is_same := func(other: ChartNote) -> bool:
			return other.role != note.role and other.lane == note.lane and absf(other.beat - note.beat) < 0.01
		_is_shared[note.id] = note.kind not in [ChartNote.Kind.RESONANCE, ChartNote.Kind.TWIN_FINISHER] \
				and (_sim.chart.notes.any(is_same) or _sim.spawner.live.any(is_same))
	return _is_shared[note.id]


## A star, a diamond and a Resonance Hold are round enough: their bright middle is a ball already.
func _has_ball(note: ChartNote) -> bool:
	if not Settings.timing_ball or note.kind in [ChartNote.Kind.RESONANCE, ChartNote.Kind.TWIN_FINISHER]:
		return false
	return _shares(note) or not (note.kind in [ChartNote.Kind.FINISHER, ChartNote.Kind.PARRY] or _sim.link.acts_as_parry(note))


## How far a note is moved so that it fits with the partner's. Alone, its middle is on the line: the points of the
## shapes would pull it a little to one side.
func _lift_of(note: ChartNote) -> float:
	if _shares(note) or _has_ball(note):
		return _toward(note.role) * LIFTS.get(note.kind, HALF)
	var is_pointed := note.kind not in [ChartNote.Kind.RESONANCE, ChartNote.Kind.FINISHER, ChartNote.Kind.TWIN_FINISHER, ChartNote.Kind.PARRY]
	return -3.0 * _toward(note.role) if is_pointed else 0.0

func judgement_at() -> Vector2:
	return Vector2(center_x(), PLATE_Y - 62.0)


func banner_at() -> Vector2:
	return Vector2(center_x(), PLATE_Y)


func hint_at() -> Vector2:
	return Vector2(center_x(), PLATE_Y + 62.0)


func card_x() -> float:
	return center_x()


func twin_from() -> Vector2:
	return point(0.0 if player == 0 else 4.0, HIT_Y)


func _scale_at(y: float) -> float:
	return SIZE * super(y)


## Up for the Striker, down for the Warden, like their shapes.
func _toward(role: int) -> float:
	return -1.0 if role == Role.STRIKER else 1.0


func _distance_fade(y: float) -> float:
	return super(y) * _dim


## With the partner at another computer, or a CPU, only one person looks at this board. Their notes come first.
func _dim_for(who: int) -> float:
	var is_alone := boards[0]._input.scheme.is_here() != boards[1]._input.scheme.is_here()
	return PARTNER_DIM if is_alone and not boards[who]._input.scheme.is_here() else 1.0


func _process(delta: float) -> void:
	super(delta)
	for role in 2:
		for lane in 4:
			_hit[role][lane] = maxf(0.0, _hit[role][lane] - delta * 4.0)
			_missed[role][lane] = maxf(0.0, _missed[role][lane] - delta * 2.2)
	if _sim == null:
		return
	_since_swap = _beat - _swapped_at if _beat >= _swapped_at else 99.0
	_asleep = move_toward(_asleep, 1.0 if _next_swap_soon() != null else 0.0, delta * 5.0) if _since_swap > 0.5 else _asleep
	if player == 0:  # it is the board of both
		position.x = sin(_time * 90.0) * maxf(_hurt, boards[1]._hurt) * 4.0 * Settings.flash_scale()


# --- drawing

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
		_draw_misses()
		_draw_big_ball()
		for board: SharedBoard in boards:
			if Settings.board_letters or board._wrong > 0.0:
				_draw_letters(board)
	_draw_intro_card()
	_draw_banner()
	if _next_swap_soon() != null:
		_draw_next_buttons(_next_swap_soon())


## A Window is for whoever is the Striker, and on this board that is always somebody.
func _segments() -> Array[Array]:
	return [[_beat - (BED_END - HIT_Y) / Settings.note_speed, top_beat(), Role.STRIKER]]


## The same as on two boards: which role this player has on which part of the road.
func _own_segments() -> Array[Array]:
	return super._segments()


func _draw_bed() -> void:
	var gold := maxf(boards[0]._gold, boards[1]._gold)
	var hurt := maxf(boards[0]._hurt, boards[1]._hurt)
	var tint := Palette.LINE.lerp(Palette.WINDOW, gold).lerp(Palette.DANGER, hurt * 0.8)
	for lane in 4:
		var bed := Palette.PANEL.lerp(tint, 0.10 if lane % 2 == 0 else 0.04)
		_strip(lane, lane + 1, BED_END, TOP_Y, Color(bed, 0.92), Color(bed, 0.0))
	for lane in range(1, 4):
		draw_line(point(lane, BED_END), point(lane, TOP_Y), Color(Palette.LINE, 0.4), 2.0)
	# The left edge is Player 1 and the right edge Player 2, in the colour of their notes.
	var pulse := 1.1 + 0.9 * _clock.pulse(2.0)
	for side in 2:
		var board: SharedBoard = boards[side]
		for segment in board._own_segments():
			var near := minf(beat_y(segment[0]), BED_END)
			var far := maxf(beat_y(segment[1]), TOP_Y)
			if near <= far:
				continue
			var color := Palette.role(segment[2]).lerp(Palette.DANGER, board._hurt * 0.8)
			draw_polyline_colors(PackedVector2Array([point(side * 4, near), point(side * 4, far)]),
					PackedColorArray([Palette.fade(Palette.hot(color, pulse), _distance_fade(near)), Palette.fade(Palette.hot(color, pulse * 0.7), _distance_fade(far))]), 6.0)
	var collapse := maxf(boards[0]._collapse, boards[1]._collapse)
	if collapse > 0.0:
		_strip(0, 4, BED_END, TOP_Y, Color(Palette.DANGER, 0.4 * collapse * Settings.flash_scale()), Color(Palette.DANGER, 0.0))
	if _swap_flash > 0.0:  # Player 1's half and Player 2's half, in the colour that is theirs from now on
		for side in 2:
			var glow := Palette.role(_sim.roles.role_at(side, _beat))
			_strip(2 * side, 2 * side + 2, BED_END, TOP_Y, Color(glow, _swap_flash * _swap_flash * 0.5 * Settings.flash_scale()), Color(glow, 0.0))


## No note changes in a swap, only who plays it. So the gate says who gets which colour.
func _draw_gates() -> void:
	for swap in _sim.roles.swaps:
		if swap.done or not _is_announced(swap) or swap.beat > top_beat():
			continue
		var y := beat_y(swap.beat)
		var fade := _distance_fade(y)
		var size := _scale_at(y)
		var tall := 48.0 * size
		var words := fade * clampf((swap.beat - _beat) * 2.5 - 0.6, 0.0, 1.0)   # gone before they get to the targets
		for side in 2:
			var role := _sim.roles.role_at(side, swap.beat)
			var color := Palette.role(role)
			var from := point(2 * side, y) - Vector2(0, tall)   # on top of the line, which is where the swap is
			var area := Rect2(from, Vector2(point(2 * side + 2, y).x - from.x, tall))
			draw_rect(area, Color(Palette.INK.lerp(color, 0.15), 0.95 * words))
			draw_rect(area, Palette.fade(Palette.hot(color, 1.5), words), false, 3.0)
			area = area.grow_side(SIDE_RIGHT if side == 0 else SIDE_LEFT, -BIG_BALL * size)   # the big ball is in front of the rest
			var text := "%s %s" % [boards[side]._input.scheme.short_name(side), Role.title(role)]
			VectorFont.draw(self, text, area.get_center(), VectorFont.fitting(text, 28.0, 2.0 * LANE - BIG_BALL - 24.0) * size, Palette.fade(Palette.hot(color, 1.6), words))
		var urgent := swap.kind == RoleSwap.Kind.EMERGENCY
		var glow := Palette.hot(Palette.DANGER if urgent else Color.WHITE, 1.6 + 0.6 * Settings.steady(sin(_time * 22.0), 0.0))
		draw_line(point(-0.12, y), point(4.12, y), Palette.fade(glow, fade), 7.0)


## Backwards a little on each of the last three beats, and then all the way to the other side. It gets there in the
## colours from before the swap, but turned around, and those are the new ones.
func _big_ball_angle() -> float:
	if _since_swap < SPIN:
		var way := _since_swap / SPIN
		return lerpf(-3.0 * WIND, PI, 1.0 - pow(1.0 - way, 3.0)) + 0.35 * sin(way * PI) * way
	var next := _next_swap_soon()
	var wound := 3.0 - (next.beat - _beat) if next != null else 0.0
	return -WIND * (floorf(wound) + minf(1.0, fposmod(wound, 1.0) * 4.0)) if wound > 0.0 else 0.0


func _draw_big_ball() -> void:
	var left := 1.0 - smoothstep(SPIN, 0.95, _since_swap)   # gone before the first note can be there
	if left > 0.05:
		_draw_two_colours(point(2.0, HIT_Y), BIG_BALL * left, left, _since_swap < SPIN)
	for swap in _sim.roles.swaps:
		if not swap.done and _is_announced(swap) and swap.beat <= top_beat():
			var y := beat_y(swap.beat)
			_draw_two_colours(point(2.0, y), BIG_BALL * _scale_at(y), _distance_fade(y), false)
			return   # the one behind it doesn't know yet who will have which colour


func _draw_two_colours(at: Vector2, radius: float, alpha: float, is_old: bool) -> void:
	draw_circle(at, radius + 5.0, Color(Palette.INK, 0.9 * alpha))
	var angle := _big_ball_angle()
	for side in 2:
		var role := _sim.roles.role_at(side, _beat)
		if is_old:
			role = Role.other(role)
		var middle := (PI if side == 0 else 0.0) + angle
		var half := PackedVector2Array()
		for i in 17:
			half.append(at + Vector2.from_angle(middle - PI / 2.0 + PI * i / 16.0) * radius)
		draw_colored_polygon(half, Palette.fade(Palette.hot(Palette.role(role), 1.3), alpha))
		# The arrow says the same as the colour, so its up stays up while the ball spins.
		var spot := at + Vector2.from_angle(middle) * radius * 0.5
		var arm := Vector2(0.24, 0.13 * _toward(role)) * radius
		draw_polyline(PackedVector2Array([spot - arm, spot + Vector2(0, arm.y), spot + Vector2(arm.x, -arm.y)]), Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 1.0 + 5.0 * radius / BIG_BALL)
	var across := Vector2.from_angle(angle + PI / 2.0) * radius
	draw_line(at - across, at + across, Color(Palette.INK, alpha), 4.0)
	draw_arc(at, radius, 0.0, TAU, 40, Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 4.0)


## How far a note is in turning over because of the swap that was just now, from 0 to 1.
func _turned(note: ChartNote) -> float:
	var behind := note.beat - (_beat - _since_swap)   # beats after the swap
	return clampf((_since_swap - maxf(0.0, behind - 1.0) * WAVE) / TURN, 0.0, 1.0) if behind >= 0.0 else 1.0


## Notes behind a gate are for after the swap, so they aren't lit yet.
func _light_of(note: ChartNote) -> float:
	var next := _next_swap_soon()
	var is_behind := next != null and note.beat >= next.beat
	return lerpf(1.0, ASLEEP, _asleep if is_behind else 1.0 - minf(1.0, _turned(note) * 2.0))


## A lane is only jammed for one role, so the static takes only that role's half: see _draw_ribbon().
func _draw_jams() -> void:
	var mine := _role
	for role in 2:
		_role = role
		for lane in 4:
			if _sim.link.is_jammed(role, lane):
				_squeeze(lane, role)
				_draw_jam(lane)
				_squeeze_lane = -1.0
	_role = mine


func _squeeze(lane: int, role: int) -> void:
	_squeeze_lane = lane + 0.5
	_squeeze_side = _toward(role)


## One line, and one target in every lane. They belong to nobody, so nothing about them changes in a swap. A press and
## a hit fill them with the colour of the role: the upper half is the Striker's, and the lower half the Warden's.
func _draw_targets() -> void:
	draw_line(point(-0.12, HIT_Y), point(4.12, HIT_Y), Palette.hot(Palette.TEXT, 0.75 + 0.5 * _clock.pulse(3.0)), 4.0)
	for lane in 4:
		_on_target(lane)
		draw_colored_polygon(TARGET, Color(Palette.INK, 0.88))
		draw_line(Vector2(-47, 0), Vector2(47, 0), Color(Palette.TEXT, 0.5), 3.0)
		for role in 2:
			var who := _sim.roles.player_for(role, _beat)
			var color := Palette.role(role)
			var held: bool = boards[who]._is_held(lane)
			var hit: float = _hit[role][lane]
			var half := _half_target(role)
			if held:
				draw_colored_polygon(half, Color(color, 0.5 * _dim_for(who)))
			if hit > 0.0:
				var share := TARGET if not _was_shared[role][lane] else half
				draw_colored_polygon(share, Palette.fade(Palette.hot(color.lightened(0.3), 1.6), hit * _dim_for(who) * Settings.flash_scale()))
		NoteArt.outline(self, TARGET, Palette.hot(Palette.TEXT, 0.8 + 0.3 * _clock.pulse(4.0)), 4.0)
		draw_set_transform(Vector2.ZERO)
		for role in 2:  # and light runs up the lane
			var light: float = _hit[role][lane] * 0.45 * _dim_for(_sim.roles.player_for(role, _beat)) * Settings.flash_scale()
			if light > 0.0:
				var color := Palette.role(role)
				_strip(lane + 0.08, lane + 0.92, HIT_Y - 50.0, HIT_Y - 230.0, Color(color, light), Color(color, 0.0))
		if Settings.timing_ball:
			draw_circle(receptor(lane), RING, Color(Palette.INK, 0.9))
			draw_arc(receptor(lane), RING, 0.0, TAU, 32, Palette.hot(Color.WHITE, 1.3), 4.0)


func _on_target(lane: int) -> void:
	draw_set_transform(receptor(lane), 0.0, STRETCH * SIZE * 1.05)


func _half_target(role: int) -> PackedVector2Array:
	var up := _toward(role)
	return PackedVector2Array([Vector2(-47, 0), Vector2(47, 0), Vector2(47, 20 * up), Vector2(0, 39 * up), Vector2(-47, 20 * up)])


func _draw_misses() -> void:
	for role in 2:
		for lane in 4:
			var left: float = _missed[role][lane]
			if left <= 0.0:
				continue
			var alpha := minf(1.0, left * 2.0) * _dim_for(_sim.roles.player_for(role, _beat))
			var is_half: bool = _was_shared[role][lane]
			_on_target(lane)
			draw_colored_polygon(_half_target(role) if is_half else TARGET, Color(Palette.DANGER.darkened(0.4), 0.85 * alpha))
			draw_set_transform(Vector2.ZERO)
			var at := receptor(lane) + Vector2(0, _toward(role) * HALF * STRETCH.y * SIZE if is_half else 0.0)
			var arm := Vector2(15, 12) if is_half else Vector2(24, 20)
			var red := Palette.fade(Palette.hot(Palette.DANGER, 1.8), alpha)
			draw_line(at - arm, at + arm, red, 7.0)
			draw_line(at + Vector2(-arm.x, arm.y), at + Vector2(arm.x, -arm.y), red, 7.0)


## For whoever wants them. Player 1's are always on the left in a lane and Player 2's on the right, so in a swap only
## their colour and their shape change. For somebody who is alone here they take the whole lane.
func _draw_letters(board: SharedBoard) -> void:
	if not board._input.scheme.is_here():
		return
	var is_alone := not boards[1 - board.player]._input.scheme.is_here()
	var half := Vector2(60.0 if is_alone else 29.5, 23.0)
	var color := Palette.role(board._role)
	var up := _toward(board._role)
	for lane in 4:
		var at := Vector2(point(lane + 0.5, HIT_Y).x + (0.0 if is_alone else -31.5 if board.player == 0 else 31.5), LETTERS_Y)
		var held := board._is_held(lane)
		var cap := PackedVector2Array([at + Vector2(-half.x, -half.y * up), at + Vector2(-half.x, (half.y - 9.0) * up), at + Vector2(0, (half.y + 3.0) * up),
				at + Vector2(half.x, (half.y - 9.0) * up), at + Vector2(half.x, -half.y * up)])
		draw_colored_polygon(cap, Palette.INK.lerp(color, 0.75 if held else 0.28))
		NoteArt.outline(self, cap, Palette.hot(color, 1.7 if held else 1.1), 3.0)
		var label := board._input.scheme.button_label(board._role, lane)
		VectorFont.draw(self, label, at - Vector2(0, 2.0 * up), VectorFont.fitting(label, 27.0, 2.0 * half.x - 9.0) * (1.0 + 0.2 * board._wrong), Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.15, 4.0)


# --- notes

func _draw_notes() -> void:
	var live := _sim.spawner.live
	for i in range(live.size() - 1, -1, -1):  # far to near, so close notes are on top
		var note := live[i]
		if note.state == ChartNote.State.DONE or not _sim.roles.is_revealed(note.beat) or note.beat >= top_beat() + 0.2:
			continue
		_dim = _dim_for(note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat))
		_dim *= _light_of(note)
		_lift = _lift_of(note)
		_turn = TAU * smoothstep(0.0, 1.0, _turned(note))
		_draw_note(note)
	_lift = 0.0
	_turn = 0.0
	_dim = 1.0


## The cross on the line says that a note was missed. It doesn't also have to fall across what is below.
func _draw_note(note: ChartNote) -> void:
	if note.state == ChartNote.State.MISSED and not note.is_hold():
		return
	super(note)
	if note.state in [ChartNote.State.PENDING, ChartNote.State.HOLDING] and not note.jammed and _has_ball(note):
		_draw_ball(note)


## Two notes together have one ball, and each colours its own half of it.
func _draw_ball(note: ChartNote) -> void:
	var y := HIT_Y if note.state == ChartNote.State.HOLDING else beat_y(note.beat)
	var alpha := _distance_fade(y) if note.state == ChartNote.State.PENDING else _dim
	if alpha <= 0.01:
		return
	var lift := _lift
	_lift = 0.0  # the ball is on the beat, whatever had to make room
	var at := point(note.lane + 0.5, y)
	_lift = lift
	var up := _toward(note.role) * PI / 2.0 + _turn
	var reach := PI / 2.0 if _shares(note) else PI
	var edge := PackedVector2Array()
	for i in 25:
		edge.append(at + Vector2.from_angle(lerpf(up - reach, up + reach, i / 24.0)) * BALL * _scale_at(y) * STRETCH.y)
	draw_colored_polygon(edge if _shares(note) else edge.slice(0, 24), Palette.fade(Palette.hot(Palette.role(note.role).lightened(0.35), 1.3), alpha))
	draw_polyline(edge, Palette.fade(Palette.hot(Color.WHITE, 1.5), alpha), 4.0)


func _draw_note_face(note: ChartNote, alpha: float) -> void:
	if _turn > 0.0 and _turn < TAU:  # around the line, so two notes together turn as one
		var y := beat_y(note.beat)
		var size := _note_size(note, y)
		var arm := Vector2(0, _lift * STRETCH.y * _scale_at(y))
		draw_set_transform_matrix(Transform2D(_turn, point(note.lane + 0.5, y) - arm) * Transform2D(0.0, size, 0.0, arm))
	if note.kind == ChartNote.Kind.COVER:
		# Here the colour says who has to hit it, so the partner's is only a thin rim around it.
		var partners := Palette.fade(Palette.hot(Palette.role(Role.other(note.role)), 1.3), alpha)
		NoteArt.tap(self, note.role, alpha)
		NoteArt.outline(self, Transform2D.IDENTITY.scaled(Vector2(1.2, 1.5)) * NoteArt.base_shape(note.role), partners, 3.0)
		return
	if note.kind in [ChartNote.Kind.CATCH, ChartNote.Kind.THROW] and _has_ball(note):
		# The ball is where the arrow would be, so there is a smaller one on each side of it.
		NoteArt.plate(self, NoteArt.SHIELD, Palette.WARDEN, alpha)
		var bright := Palette.fade(Palette.hot(Color.WHITE, 1.4), alpha)
		var down := 1.0 if note.kind == ChartNote.Kind.CATCH else -1.0
		for x: float in [-28.0, 28.0]:
			draw_line(Vector2(x, -3.0 - 8.0 * down), Vector2(x, -3.0 + 6.0 * down), bright, 4.0)
			draw_polyline(PackedVector2Array([Vector2(x - 8.0, -3.0), Vector2(x, -3.0 + 8.0 * down), Vector2(x + 8.0, -3.0)]), bright, 4.0)
		return
	super(note, alpha)
	if note.kind == ChartNote.Kind.RESONANCE:
		# Both hold one of these. The Striker's has an orange roof, the Warden's a blue keel, and in one lane they make a ring.
		var up := _toward(note.role)
		var color := Palette.fade(Palette.hot(Palette.role(note.role), 1.6), alpha)
		draw_arc(Vector2.ZERO, 42.0, 0.0, PI * up, 24, color, 8.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-13, 44 * up), Vector2(13, 44 * up), Vector2(0, 60 * up)]), color)
	elif note.role == Role.STRIKER and note.kind != ChartNote.Kind.FINISHER and _sim.link.is_window_open() and note.beat <= _sim.link.window_end:
		# The gold is on the lanes of both, but it only counts for these.
		NoteArt.outline(self, NoteArt.HEAVY if note.kind == ChartNote.Kind.HEAVY else NoteArt.BLADE, Palette.fade(Palette.hot(Palette.WINDOW, 1.5), alpha), 5.0)


## A drill and a beam can be in the same lane at the same time. Then each gets half of it.
func _draw_ribbon(note: ChartNote, near: float, alpha: float, is_lost: bool) -> void:
	for other in _sim.spawner.live:
		if other.role != note.role and other.lane == note.lane and other.is_hold() and other.kind != ChartNote.Kind.RESONANCE \
				and other.beat < note.end_beat() and other.end_beat() > note.beat:
			_squeeze(note.lane, note.role)
	var lift := _lift
	_lift = 0.0  # a hold starts and ends on the line too, only its head had to make room
	super(note, near, alpha, is_lost)
	_lift = lift
	_squeeze_lane = -1.0


# --- beside the board

func _card_lines() -> Array[String]:
	if _role == Role.STRIKER:
		return ["HIT ORANGE, POINTING UP.", "WHEN THE LANES TURN GOLD", "EVERY HIT COUNTS DOUBLE"]
	return ["HIT BLUE, POINTING DOWN.", "A CLEAN HIT ON THIS OPENS", "A WINDOW FOR YOUR STRIKER"]


func _draw_intro_card() -> void:
	super()
	_draw_buttons_of(_role, 638.0, _card_alpha(), Palette.TEXT)


## The buttons this player is about to need, under their name.
func _draw_next_buttons(swap: RoleSwap) -> void:
	if not Settings.board_letters:
		return
	var next_role := _sim.roles.role_at(player, swap.beat)
	if not _input.scheme.keeps_hands():
		_draw_buttons_of(next_role, PLATE_Y + 118.0, 1.0, Palette.hot(Palette.role(next_role), 1.0 + 0.8 * _clock.pulse()))


func _draw_buttons_of(role: int, y: float, alpha: float, color: Color) -> void:
	if alpha <= 0.0 or not _input.scheme.is_here():
		return
	for lane in 4:
		var label := _input.scheme.button_label(role, lane)
		var at := Vector2(center_x() + (lane - 1.5) * 72.0, y)
		draw_rect(Rect2(at - Vector2(32, 22), Vector2(64, 44)), Color(Palette.INK, 0.9 * alpha))
		draw_rect(Rect2(at - Vector2(32, 22), Vector2(64, 44)), Color(Palette.role(role), 0.8 * alpha), false, 2.0)
		VectorFont.draw(self, label, at, VectorFont.fitting(label, 24.0, 52.0), Palette.fade(color, alpha))
