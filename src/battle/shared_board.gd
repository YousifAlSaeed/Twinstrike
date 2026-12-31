class_name SharedBoard
extends Highway
## One board in the middle for both players, instead of a highway each. It is an option: Settings.one_board.
##
## The rules, the notes and the buttons stay the same, so this is only another way to draw them. There are still two
## of these, one per player, because everything else asks a player's highway where things are. Player 1's draws the
## board, and both draw their own name plate, hints and opening card beside it.
##
## Striker notes ride a little higher and Warden notes a little lower. Two notes on the same beat in the same lane
## fit together that way, and so do the two halves of every button.

const CENTER := 960.0
const LANE := 108.0
const SIZE := 0.96                  ## of the notes, which are drawn for a lane 112 wide
const FAR_Y := 170.0                ## where TOP_Y is on the screen...
const NEAR_Y := 752.0               ## ...and HIT_Y
const HALF := 17.0                  ## how far a note is moved up or down
const LIFTS := {                    ## bigger notes need more room beside their partner
	ChartNote.Kind.HEAVY: 25.0, ChartNote.Kind.PARRY: 25.0, ChartNote.Kind.FINISHER: 29.0,
	ChartNote.Kind.RESONANCE: 0.0, ChartNote.Kind.TWIN_FINISHER: 0.0,
}
const PARTNER_DIM := 0.3            ## the notes of a partner who isn't at this computer
const SIDES: Array[float] = [400.0, 1520.0]     ## the middle of what is written beside the board
const PLATE_Y := 752.0

static var trial: Script = null     ## another look to try out. Only the snapshot tool sets this

var boards: Array[Highway] = []     ## both of them, by player

var _lift: float = 0.0              ## of the note that is being drawn
var _dim: float = 1.0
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
	battle.operatives.spots = [Vector2(520, 610), Vector2(1400, 610)]
	battle.operatives.ring_at = Vector2(CENTER, 908)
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


# --- geometry

func center_x() -> float:
	return SIDES[player]


func point(lane: float, y: float) -> Vector2:
	if _squeeze_lane >= 0.0:
		lane = _squeeze_lane + _squeeze_side * 0.2 + (lane - _squeeze_lane) * 0.6
	var size := _scale_at(y)
	return Vector2(CENTER + (lane - 2.0) * LANE / SIZE * size, remap(y, TOP_Y, HIT_Y, FAR_Y, NEAR_Y) + _lift * size)


func receptor(lane: int) -> Vector2:
	return point(lane + 0.5, HIT_Y) + Vector2(0, _toward(_role) * HALF * SIZE)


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
	if _sim != null and player == 0:  # it is the board of both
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
		_draw_receptors()
		_draw_notes()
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
	if _swap_flash > 0.0:
		_strip(0, 4, BED_END, TOP_Y, Color(Color.WHITE, _swap_flash * _swap_flash * 0.3 * Settings.flash_scale()), Color(Color.WHITE, 0.0))


## No note changes in a swap, only who plays it. So the gate says who gets which colour.
func _draw_gates() -> void:
	for swap in _sim.roles.swaps:
		if swap.done or not _is_announced(swap) or swap.beat > top_beat():
			continue
		var y := beat_y(swap.beat)
		var fade := _distance_fade(y)
		var urgent := swap.kind == RoleSwap.Kind.EMERGENCY
		var glow := Palette.hot(Palette.DANGER if urgent else Color.WHITE, 1.6 + 0.6 * Settings.steady(sin(_time * 22.0), 0.0))
		_strip(0, 4, y + 26.0, y, Color(Color.WHITE, 0.0), Color(Color.WHITE, 0.25 * fade))
		_strip(0, 4, y, y - 70.0, Color(Color.WHITE, 0.2 * fade), Color(Color.WHITE, 0.0))
		for end: Array in [[-0.12, 0.0], [4.0, 4.12]]:  # not behind the words
			draw_line(point(end[0], y), point(end[1], y), Palette.fade(glow, fade), 9.0)
		for side in 2:
			var role := _sim.roles.role_at(side, swap.beat)
			var color := Palette.role(role)
			var text := Role.title(role)
			var plate := Vector2(2.0 * LANE / SIZE - 6.0, 44.0) * _scale_at(y)
			var middle := point(1 + 2 * side, y)
			draw_rect(Rect2(middle - plate * 0.5, plate), Color(Palette.INK, 0.95 * fade))
			draw_rect(Rect2(middle - plate * 0.5, plate), Palette.fade(Palette.hot(color, 1.5), fade), false, 3.0)
			text = "%s %s" % [boards[side]._input.scheme.short_name(side), text]
			VectorFont.draw(self, text, middle, VectorFont.fitting(text, 24.0, plate.x / _scale_at(y) - 20.0) * _scale_at(y), Palette.fade(Palette.hot(color, 1.6), fade))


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


func _draw_receptors() -> void:
	for who in 2:
		var board: SharedBoard = boards[who]
		_dim = _dim_for(who)
		board._draw_half_buttons(self)
	_dim = 1.0


## One player's half of the four buttons, onto the board. They flip in a swap, because they change hands.
func _draw_half_buttons(board: SharedBoard) -> void:
	var color := Palette.role(_role)
	var shape := NoteArt.base_shape(_role)
	var turn := absf(1.0 - _swap_flash * 2.0) if _swap_flash > 0.0 else 1.0
	for lane in 4:
		var at := receptor(lane)
		var held := _is_held(lane)
		var line := Palette.STATIC if _sim.link.is_jammed(_role, lane) else color
		board.draw_set_transform(at, 0.0, Vector2(1.0, maxf(turn, 0.05)) * SIZE * 1.06)
		board.draw_colored_polygon(shape, Color(Palette.INK.lerp(color, 0.45 if held else 0.08), 0.92))
		if _lane_flash[lane] > 0.0:
			board.draw_colored_polygon(shape, Palette.fade(Palette.hot(_lane_flash_color[lane], 1.5), _lane_flash[lane] * 0.8 * Settings.flash_scale()))
		NoteArt.outline(board, shape, Palette.fade(Palette.hot(line, 1.7 if held else 0.95 + 0.35 * _clock.pulse(4.0)), board._dim), 5.0)
		board.draw_set_transform(Vector2.ZERO)
		var label := _input.scheme.button_label(_role, lane)
		var bright := Palette.TEXT if _wrong <= 0.0 else Palette.hot(Palette.WINDOW, 1.0 + _wrong)
		VectorFont.draw(board, label, at + Vector2(0, 1), VectorFont.fitting(label, 20.0, LABEL_ROOM) * (1.0 + 0.3 * _wrong), bright)


# --- notes

func _draw_notes() -> void:
	var live := _sim.spawner.live
	for i in range(live.size() - 1, -1, -1):  # far to near, so close notes are on top
		var note := live[i]
		if note.state == ChartNote.State.DONE or not _sim.roles.is_revealed(note.beat) or note.beat >= top_beat() + 0.2:
			continue
		_dim = _dim_for(note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat))
		_lift = _toward(note.role) * LIFTS.get(note.kind, HALF)
		_draw_note(note)
	_lift = 0.0
	_dim = 1.0


func _draw_note_face(note: ChartNote, alpha: float) -> void:
	if note.kind == ChartNote.Kind.COVER:
		# Here the colour says who has to hit it, so the partner's is only a thin rim around it.
		var partners := Palette.fade(Palette.hot(Palette.role(Role.other(note.role)), 1.3), alpha)
		NoteArt.tap(self, note.role, alpha)
		NoteArt.outline(self, Transform2D.IDENTITY.scaled(Vector2(1.2, 1.5)) * NoteArt.base_shape(note.role), partners, 3.0)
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
	super(note, near, alpha, is_lost)
	_squeeze_lane = -1.0


# --- beside the board

func _card_lines() -> Array[String]:
	if _role == Role.STRIKER:
		return ["HIT ORANGE, POINTING UP.", "WHEN THE LANES TURN GOLD", "EVERY HIT COUNTS DOUBLE"]
	return ["HIT BLUE, POINTING DOWN.", "A CLEAN HIT ON THIS OPENS", "A WINDOW FOR YOUR STRIKER"]


func _draw_intro_card() -> void:
	super()
	_draw_buttons_of(_role, 638.0, _card_alpha(), Palette.TEXT)


## The buttons this player is about to need, under their name. On the board they would hide the partner's.
func _draw_next_buttons(swap: RoleSwap) -> void:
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
