class_name Highway
extends Node2D
## One player's side of the screen: four lanes, the notes coming down them, and the four buttons.
##
## A highway belongs to a player and never moves. When roles swap, only its colours, shapes and
## button labels change. It draws what the simulation says and makes no decisions of its own.

const LANE_WIDTH := 112.0
const LABEL_ROOM := 62.0         ## for what is written on a button
const HIT_Y := 836.0            ## where a note is exactly on the beat
const TOP_Y := 92.0
const BED_END := 890.0
const TOP_SCALE := 0.60         ## lanes get narrower toward the boss...
const LEAN := 92.0              ## ...and lean in toward it. Notes still move at a constant speed.
const CENTERS: Array[float] = [430.0, 1490.0]
const JUDGEMENT_Y := 912.0
const BANNER_Y := 966.0
const HINT_Y := 1028.0
const INTRO_END := 14.0         ## beats: the "how to play this role" card is gone by now...
const INTRO_CLEAR := 1.5        ## ...and at least this many seconds before the first note has to be hit

var player: int = 0

var _sim: BattleSim
var _clock: BeatManager
var _input: PlayerInput
var _beat: float = 0.0
var _role: int = Role.STRIKER
var _time: float = 0.0

# Small animations, all of them running from 1 down to 0.
var _lane_flash: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _lane_flash_color: Array[Color] = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
var _swap_flash: float = 0.0
var _hurt: float = 0.0
var _wrong: float = 0.0
var _reveal: float = 0.0
var _collapse: float = 0.0
var _intro_end: float = INTRO_END
var _gold: float = 0.0          ## how golden the lanes are right now
var _bot_held: Array[float] = [0.0, 0.0, 0.0, 0.0]


func setup(for_player: int, sim: BattleSim, clock: BeatManager, input: PlayerInput) -> void:
	player = for_player
	_sim = sim
	_clock = clock
	_input = input
	if not sim.chart.notes.is_empty():
		_intro_end = minf(INTRO_END, sim.chart.notes[0].beat - INTRO_CLEAR / sim.chart.sec_per_beat)
	sim.roles.swapped.connect(func(_s: RoleSwap) -> void: _swap_flash = 1.0)
	sim.roles.swap_warned.connect(func(s: RoleSwap) -> void: _reveal = 1.0 if s.kind == RoleSwap.Kind.EMERGENCY else 0.0)
	sim.judge.wrong_stance.connect(func(p: int) -> void: _wrong = 1.0 if p == player else _wrong)
	sim.button_pressed.connect(_on_button_pressed)


# --- geometry

func center_x() -> float:
	return CENTERS[player]


## `lane` goes from 0 (left edge) to 4 (right edge), so the middle of the first lane is 0.5.
func point(lane: float, y: float) -> Vector2:
	var t := (y - TOP_Y) / (HIT_Y - TOP_Y)
	var toward_boss := LEAN if player == 0 else -LEAN
	return Vector2(center_x() + toward_boss * (1.0 - t) + (lane - 2.0) * LANE_WIDTH * _scale_at(y), y)


func receptor(lane: int) -> Vector2:
	return point(lane + 0.5, HIT_Y)


## Where this player's words go: how good the last hit was, who they are, and hints.
func judgement_at() -> Vector2:
	return Vector2(center_x(), JUDGEMENT_Y)


func banner_at() -> Vector2:
	return Vector2(center_x(), BANNER_Y)


func hint_at() -> Vector2:
	return Vector2(center_x(), HINT_Y)


## The middle of the card that explains the role.
func card_x() -> float:
	return point(2, 430.0).x


## Where the lightning of a Twin Strike starts: at the edge next to the partner.
func twin_from() -> Vector2:
	return point(4.0 if player == 0 else 0.0, HIT_Y)


func beat_y(beat: float) -> float:
	return HIT_Y - (beat - _beat) * Settings.note_speed


func top_beat() -> float:
	return _beat + (HIT_Y - TOP_Y) / Settings.note_speed


func _scale_at(y: float) -> float:
	return lerpf(TOP_SCALE, 1.0, (y - TOP_Y) / (HIT_Y - TOP_Y))


func _note_size(_note: ChartNote, y: float) -> Vector2:
	return Vector2.ONE * _scale_at(y)


# --- reactions, called by Feedback

## The colour of the word for a hit.
func word_color(judgement: int) -> Color:
	return Palette.JUDGEMENTS[judgement]


## Is it Feedback that draws the rings around the buttons? SharedBoard can do that itself.
func wants_rings() -> bool:
	return true


func flash_lane(lane: int, color: Color) -> void:
	_lane_flash[lane] = 1.0
	_lane_flash_color[lane] = color


func show_hurt(strength: float) -> void:
	_hurt = maxf(_hurt, strength)


func show_collapse() -> void:
	_collapse = 1.0


func _on_button_pressed(who: int, _role_used: int, lane: int) -> void:
	if who == player:
		_bot_held[lane] = 1.0


func _process(delta: float) -> void:
	if _sim == null:
		return
	_time += delta
	_beat = _clock.song_beat
	_role = _sim.roles.role_at(player, _beat)
	for lane in 4:
		_lane_flash[lane] = maxf(0.0, _lane_flash[lane] - delta * 4.5)
		_bot_held[lane] = maxf(0.0, _bot_held[lane] - delta * 7.0)
	_swap_flash = maxf(0.0, _swap_flash - delta * 2.2)
	_hurt = maxf(0.0, _hurt - delta * 3.0)
	_wrong = maxf(0.0, _wrong - delta * 1.4)
	_reveal = maxf(0.0, _reveal - delta * 2.4)
	_collapse = maxf(0.0, _collapse - delta * 2.6)
	_gold = move_toward(_gold, 1.0 if _sim.link.is_window_open() and _role == Role.STRIKER else 0.0, delta * 7.0)
	position.x = sin(_time * 90.0) * _hurt * 4.0 * Settings.flash_scale()
	queue_redraw()


# --- drawing

func _draw() -> void:
	if _sim == null:
		return
	_draw_bed()
	_draw_windows()
	_draw_beat_lines()
	_draw_gates()
	_draw_jams()
	_draw_receptors()
	_draw_intro_card()  # under the notes: it must never hide one
	_draw_notes()
	_draw_banner()


## The stretches of road between swaps, nearest first: [from beat, to beat, role].
func _segments() -> Array[Array]:
	var found: Array[Array] = []
	var from := _beat - (BED_END - HIT_Y) / Settings.note_speed
	var end := top_beat()
	for swap in _sim.roles.swaps:
		if swap.beat > from and swap.beat < end and _is_announced(swap):
			found.append([from, swap.beat, _sim.roles.role_at(player, from)])
			from = swap.beat
	found.append([from, end, _sim.roles.role_at(player, from)])
	return found


func _is_announced(swap: RoleSwap) -> bool:
	return swap.warned or swap.kind != RoleSwap.Kind.EMERGENCY


func _strip(lane_a: float, lane_b: float, y_near: float, y_far: float, near: Color, far: Color) -> void:
	draw_polygon(
		PackedVector2Array([point(lane_a, y_near), point(lane_b, y_near), point(lane_b, y_far), point(lane_a, y_far)]),
		PackedColorArray([near, near, far, far]))


func _distance_fade(y: float) -> float:
	return clampf((y - TOP_Y) / 150.0, 0.0, 1.0)


func _draw_bed() -> void:
	for segment in _segments():
		var near := minf(beat_y(segment[0]), BED_END)
		var far := maxf(beat_y(segment[1]), TOP_Y)
		if near <= far:
			continue
		var color := Palette.role(segment[2]).lerp(Palette.WINDOW, _gold * 0.8 if segment[2] == Role.STRIKER else 0.0)
		color = color.lerp(Palette.DANGER, _hurt * 0.8)
		var fade_near := _distance_fade(near)
		var fade_far := _distance_fade(far)
		for lane in 4:
			var bed := Palette.PANEL.lerp(color, 0.07 if lane % 2 == 0 else 0.03)
			_strip(lane, lane + 1, near, far, Color(bed, 0.88 * fade_near), Color(bed, 0.88 * fade_far))
		for lane in range(1, 4):
			draw_line(point(lane, near), point(lane, far), Color(color, 0.16 * fade_near), 2.0)
		for lane: float in [0.0, 4.0]:
			var pulse := 1.1 + 0.9 * _clock.pulse(2.0)
			draw_polyline_colors(
				PackedVector2Array([point(lane, near), point(lane, far)]),
				PackedColorArray([Palette.fade(Palette.hot(color, pulse), fade_near), Palette.fade(Palette.hot(color, pulse * 0.7), fade_far)]), 5.0)
	if _swap_flash > 0.0:
		var glow := Palette.role(_role)
		var strength := _swap_flash * _swap_flash * 0.55 * Settings.flash_scale()
		_strip(0, 4, BED_END, TOP_Y, Color(glow, strength), Color(glow, 0.0))
	if _collapse > 0.0:
		_strip(0, 4, BED_END, TOP_Y, Color(Palette.DANGER, 0.4 * _collapse * Settings.flash_scale()), Color(Palette.DANGER, 0.0))


## The Striker sees every Window on the road: outlined while it is only a chance, filled in once it is real.
func _draw_windows() -> void:
	var link := _sim.link
	for note in _sim.spawner.live:
		if note.state == ChartNote.State.PENDING and link.acts_as_parry(note) and not note.jammed and _sim.roles.is_revealed(note.beat):
			var length := note.length if note.length > 0.0 else LinkSystem.PROMOTED_WINDOW
			_draw_window_zone(note.beat, note.beat + length, false)
	if link.is_window_open():
		_draw_window_zone(_beat - 1.0, link.window_end, true)


func _draw_window_zone(from: float, until: float, is_open: bool) -> void:
	for segment in _segments():
		if segment[2] != Role.STRIKER:
			continue
		var near := minf(beat_y(maxf(from, segment[0])), BED_END)
		var far := maxf(beat_y(minf(until, segment[1])), TOP_Y)
		if near <= far:
			continue
		var fade_near := _distance_fade(near)
		var fade_far := _distance_fade(far)
		if is_open:
			var glow := 0.20 + 0.10 * _clock.pulse()
			_strip(0, 4, near, far, Color(Palette.WINDOW, glow * fade_near), Color(Palette.WINDOW, glow * 0.7 * fade_far))
			if until < top_beat() and until <= segment[1] + 0.01:
				draw_line(point(0, far), point(4, far), Palette.fade(Palette.hot(Palette.WINDOW, 1.5), fade_far), 4.0)
		else:
			for lane: float in [0.07, 3.93]:
				var y := near
				while y > far:
					draw_line(point(lane, y), point(lane, maxf(y - 12.0, far)), Color(Palette.WINDOW, 0.6 * _distance_fade(y)), 4.0)
					y -= 26.0


func _draw_beat_lines() -> void:
	for whole in range(ceili(_beat - 0.3), floori(top_beat()) + 1):
		var y := beat_y(whole)
		var is_bar := whole % _sim.chart.beats_per_bar == 0
		draw_line(point(0, y), point(4, y), Color(Palette.LINE, (0.55 if is_bar else 0.2) * _distance_fade(y)), 3.0 if is_bar else 1.5)


## The bright bar that carries a role swap down the road.
func _draw_gates() -> void:
	for swap in _sim.roles.swaps:
		if swap.done or not _is_announced(swap) or swap.beat > top_beat():
			continue
		var y := beat_y(swap.beat)
		var fade := _distance_fade(y)
		var next_role := _sim.roles.role_at(player, swap.beat)
		var color := Palette.role(next_role)
		var urgent := swap.kind == RoleSwap.Kind.EMERGENCY
		var glow := Palette.hot(Palette.DANGER if urgent else Color.WHITE, 1.6 + 0.6 * Settings.steady(sin(_time * 22.0), 0.0))
		_strip(0, 4, y + 26.0, y, Color(color, 0.0), Color(color, 0.5 * fade))
		_strip(0, 4, y, y - 70.0, Color(color, 0.42 * fade), Color(color, 0.0))
		draw_line(point(-0.12, y), point(4.12, y), Palette.fade(glow, fade), 7.0)
		var size := _scale_at(y)
		var middle := point(2, y)
		var plate := Vector2(VectorFont.width(Role.title(next_role), 30.0) + 44.0, 48.0) * size
		draw_rect(Rect2(middle - plate * 0.5, plate), Color(Palette.INK, 0.95 * fade))
		draw_rect(Rect2(middle - plate * 0.5, plate), Palette.fade(Palette.hot(color, 1.5), fade), false, 3.0)
		VectorFont.draw(self, Role.title(next_role), middle, 28.0 * size, Palette.fade(Palette.hot(color, 1.6), fade))


func _draw_jams() -> void:
	for lane in 4:
		if _sim.link.is_jammed(_role, lane):
			_draw_jam(lane)


func _draw_jam(lane: int) -> void:
	var until: float = _sim.link.jam_until[_role][lane]
	var far := maxf(beat_y(until), TOP_Y)
	var y := BED_END
	while y > far:
		var fade := _distance_fade(y)
		var wobble := sin(y * 12.9 + Settings.steady(_time, 0.0) * 40.0) * 0.08
		draw_line(point(lane + 0.12, y), point(lane + 0.88 + wobble, maxf(y - 34.0, far)), Color(Palette.STATIC, 0.55 * fade), 4.0)
		draw_line(point(lane + 0.88, y), point(lane + 0.12 + wobble, maxf(y - 34.0, far)), Color(Palette.STATIC, 0.3 * fade), 3.0)
		y -= 38.0


# --- notes

func _draw_notes() -> void:
	var live := _sim.spawner.live
	for i in range(live.size() - 1, -1, -1):  # far to near, so close notes are on top
		var note := live[i]
		var owner_now := note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat)
		if owner_now != player or note.state == ChartNote.State.DONE or not _sim.roles.is_revealed(note.beat):
			continue
		if note.beat < top_beat() + 0.2:
			_draw_note(note)


func _draw_note(note: ChartNote) -> void:
	var y := beat_y(note.beat)
	var alpha := _distance_fade(y)
	var since := _sim.time - note.judged_at
	var is_lost := false
	match note.state:
		ChartNote.State.HOLDING:
			y = HIT_Y
			alpha = 1.0
		ChartNote.State.MISSED:
			is_lost = true
			alpha *= clampf(1.0 - since / 0.45, 0.0, 1.0)
		ChartNote.State.VOID:
			is_lost = true
			alpha *= clampf(1.0 - since / 0.25, 0.0, 1.0)
	if _reveal > 0.0 and note.beat > _beat + 1.0:  # an emergency swap has just thrown these at you
		alpha *= Settings.steady(1.0 if sin(_time * 70.0 + note.id) > _reveal * 1.6 - 0.8 else 0.25, 1.0 - 0.6 * _reveal)
	if alpha <= 0.01:
		return

	if note.is_hold():
		_draw_ribbon(note, y, alpha, is_lost)
	if note.kind == ChartNote.Kind.CATCH and note.linked.state == ChartNote.State.PENDING:
		_draw_throw_line(note, alpha)
	if note.kind == ChartNote.Kind.TWIN_FINISHER:
		_draw_twin_finisher(y, alpha)
		return

	var at := point(note.lane + 0.5, y)
	var size := _note_size(note, y)
	if is_lost or note.jammed:
		draw_set_transform(at, 0.0, size)
		NoteArt.plate(self, NoteArt.base_shape(note.role), Palette.STATIC if note.jammed or note.state == ChartNote.State.VOID else Palette.DANGER.darkened(0.2), alpha * 0.7)
	else:
		draw_set_transform(at, 0.0, size)
		_draw_note_face(note, alpha)
	draw_set_transform(Vector2.ZERO)


func _draw_note_face(note: ChartNote, alpha: float) -> void:
	var link := _sim.link
	match note.kind:
		ChartNote.Kind.HEAVY:
			NoteArt.heavy(self, link.is_breaker(note), Settings.steady(_time, 0.0), alpha)
		ChartNote.Kind.FINISHER:
			var is_open := link.is_in_window(note)
			var is_sealed := not is_open and not _could_still_open(note)
			NoteArt.finisher(self, not is_sealed, is_sealed, _time, alpha)
		ChartNote.Kind.PARRY:
			NoteArt.parry(self, _time, alpha)
		ChartNote.Kind.BLOCK when link.acts_as_parry(note):
			NoteArt.parry(self, _time, alpha)
		ChartNote.Kind.CATCH:
			NoteArt.redirect(self, false, alpha)
		ChartNote.Kind.THROW:
			NoteArt.redirect(self, true, alpha)
		ChartNote.Kind.COVER:
			NoteArt.cover(self, note.role, alpha)
		ChartNote.Kind.DRILL, ChartNote.Kind.BRACE, ChartNote.Kind.RESONANCE:
			NoteArt.hold_head(self, note, _time, alpha)
		_:
			NoteArt.tap(self, note.role, alpha)


## Is there still a Parry on the way that would open a Window for this Finisher?
func _could_still_open(finisher: ChartNote) -> bool:
	for note in _sim.spawner.live:
		if note.beat >= finisher.beat:
			return false
		if note.state == ChartNote.State.PENDING and _sim.link.acts_as_parry(note) and not note.jammed:
			var length := note.length if note.length > 0.0 else LinkSystem.PROMOTED_WINDOW
			if note.beat + length > finisher.beat:
				return true
	return false


func _draw_ribbon(note: ChartNote, near: float, alpha: float, is_lost: bool) -> void:
	var far := maxf(beat_y(note.end_beat()), TOP_Y)
	if far >= near:
		return
	var color := Palette.RESONANCE if note.kind == ChartNote.Kind.RESONANCE else Palette.role(note.role)
	if is_lost:
		color = Palette.STATIC
	var is_held := note.state == ChartNote.State.HOLDING
	var lane := float(note.lane)
	var body := 0.62 if is_held else 0.38
	_strip(lane + 0.2, lane + 0.8, near, far, Color(color, body * alpha), Color(color, body * _distance_fade(far) * alpha))
	var edge := Palette.hot(color, 1.9 if is_held else 1.1)
	for side: float in [0.2, 0.8]:
		draw_line(point(lane + side, near), point(lane + side, far), Palette.fade(edge, alpha), 4.0)
	if beat_y(note.end_beat()) > TOP_Y:
		draw_line(point(lane + 0.12, far), point(lane + 0.88, far), Palette.fade(edge, alpha), 6.0)
	if is_lost:
		return
	# A pattern that keeps moving down the ribbon, different for each kind of hold.
	var spacing := 44.0
	var y := near - fposmod(-_time * 150.0, spacing)
	while y - 16.0 > far:
		var mark := Palette.fade(Palette.hot(color.lightened(0.45), 1.3), alpha * _distance_fade(y) * 0.85)
		match note.kind:
			ChartNote.Kind.DRILL:
				draw_polyline(PackedVector2Array([point(lane + 0.3, y), point(lane + 0.5, y - 15.0), point(lane + 0.7, y)]), mark, 4.0)
			ChartNote.Kind.BRACE:
				draw_line(point(lane + 0.3, y), point(lane + 0.7, y), mark, 5.0)
			_:
				draw_circle(point(lane + 0.5, y), 6.0 * _scale_at(y), mark)
		y -= spacing


func _draw_throw_line(catch_note: ChartNote, alpha: float) -> void:
	var from := point(catch_note.lane + 0.5, beat_y(catch_note.beat))
	var throw := catch_note.linked
	var to_y := beat_y(throw.beat)
	var to := point(throw.lane + 0.5, to_y)
	var middle := Vector2((from.x + to.x) * 0.5, (from.y + to.y) * 0.5)
	var bend := PackedVector2Array([from, Vector2(from.x, middle.y), Vector2(to.x, middle.y), to])
	draw_polyline(bend, Palette.fade(Palette.hot(Palette.WARDEN, 1.3), alpha * 0.9), 9.0 * _scale_at(to_y))
	draw_polyline(bend, Palette.fade(Color.WHITE, alpha * 0.7), 3.0)


func _draw_twin_finisher(y: float, alpha: float) -> void:
	var glow := Palette.hot(Palette.WINDOW, 1.6 + 0.5 * Settings.steady(sin(_time * 16.0), 0.0))
	_strip(0, 4, y + 30.0, y - 30.0, Color(Palette.WINDOW.darkened(0.4), 0.95 * alpha), Color(Palette.WINDOW.darkened(0.4), 0.95 * alpha))
	for edge: float in [-30.0, 30.0]:
		draw_line(point(0, y + edge), point(4, y + edge), Palette.fade(glow, alpha), 6.0)
	VectorFont.draw(self, "TWIN STRIKE", point(2, y), 30.0 * _scale_at(y), Palette.fade(Palette.hot(Color.WHITE, 1.4), alpha))


# --- buttons and text

func _draw_receptors() -> void:
	var color := Palette.role(_role)
	var shape := NoteArt.base_shape(_role)
	var turn := absf(1.0 - _swap_flash * 2.0) if _swap_flash > 0.0 else 1.0  # flips over when roles swap
	var next := _next_swap_soon()
	for lane in 4:
		var at := receptor(lane)
		var held := _is_held(lane)
		var jammed := _sim.link.is_jammed(_role, lane)
		var line := Palette.STATIC if jammed else color
		draw_set_transform(at, 0.0, Vector2(1.06, 1.06 * maxf(turn, 0.05)))
		draw_colored_polygon(shape, Color(Palette.INK.lerp(color, 0.45 if held else 0.08), 0.92))
		if _lane_flash[lane] > 0.0:
			draw_colored_polygon(shape, Palette.fade(Palette.hot(_lane_flash_color[lane], 1.5), _lane_flash[lane] * 0.8 * Settings.flash_scale()))
		NoteArt.outline(self, shape, Palette.hot(line, 1.7 if held else 0.95 + 0.35 * _clock.pulse(4.0)), 5.0)
		draw_set_transform(Vector2.ZERO)
		var label := _input.scheme.button_label(_role, lane)
		var bright := Palette.TEXT if _wrong <= 0.0 else Palette.hot(Palette.WINDOW, 1.0 + _wrong)
		VectorFont.draw(self, label, at + Vector2(0, 1), VectorFont.fitting(label, 21.0, LABEL_ROOM) * (1.0 + 0.5 * _wrong), bright)
		if next != null and not _input.scheme.keeps_hands():
			_draw_next_button(lane, next)


## During a warning, the buttons you are about to need slide up from below.
func _draw_next_button(lane: int, swap: RoleSwap) -> void:
	var left := swap.beat - _beat
	var next_role := _sim.roles.role_at(player, swap.beat)
	var label := _input.scheme.button_label(next_role, lane)
	var y := HIT_Y + 30.0 + 11.0 * clampf(left, 0.0, 1.0)
	var pulse := 1.0 + 0.8 * _clock.pulse()
	VectorFont.draw(self, label, Vector2(receptor(lane).x, y), VectorFont.fitting(label, 24.0, LABEL_ROOM), Palette.hot(Palette.role(next_role), pulse), HORIZONTAL_ALIGNMENT_CENTER, 0.14, 4.0)


func _next_swap_soon() -> RoleSwap:
	var swap := _sim.roles.next_swap()
	return swap if swap != null and swap.warned and swap.beat - _beat <= 4.0 else null


func _is_held(lane: int) -> bool:
	if _input.scheme.is_cpu():
		return _bot_held[lane] > 0.0
	return _input.held[_role][lane]


func _draw_banner() -> void:
	var color := Palette.role(_role)
	var turn := absf(1.0 - _swap_flash * 2.0) if _swap_flash > 0.0 else 1.0
	var title := Role.title(_role)
	var soon := _next_swap_soon()
	if soon != null:  # the last beats before a swap: who this player is about to be
		var next_role := _sim.roles.role_at(player, soon.beat)
		title = "%s IN %d" % [Role.title(next_role), maxi(1, ceili(soon.beat - _beat - 0.01))]
		color = Palette.role(next_role)
	var at := banner_at()
	draw_set_transform(at, 0.0, Vector2(1.0, maxf(turn, 0.05)))
	var who := _input.scheme.short_name(player)
	var who_width := VectorFont.width(who, 24.0)
	var width := VectorFont.width(title, 34.0) + who_width + 98.0
	draw_rect(Rect2(-width * 0.5, -29.0, width, 58.0), Color(Palette.INK.lerp(color, 0.10), 0.9))
	draw_line(Vector2(-width * 0.5, 29.0), Vector2(width * 0.5, 29.0), Palette.hot(color, 1.4), 4.0)
	VectorFont.draw(self, who, Vector2(-width * 0.5 + 24.0, 0), 24.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
	VectorFont.draw(self, title, Vector2(width * 0.5 - 34.0, 0), 34.0, Palette.hot(color, 1.5), HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform(Vector2.ZERO)

	if _wrong > 0.0:
		_draw_plate_text("USE THESE BUTTONS", Palette.WINDOW, minf(1.0, _wrong * 2.0))
		return
	if not Settings.show_hints and not _sim.chart.is_lesson:
		return
	for hint in _sim.chart.hints:
		if _beat >= hint.beat and _beat < hint.until and _role in hint.roles:
			var alpha := minf(1.0, minf((_beat - hint.beat) * 4.0, (hint.until - _beat) * 2.0))
			_draw_plate_text(hint.text, Palette.TEXT, alpha)
			return


func _draw_plate_text(text: String, color: Color, alpha: float) -> void:
	var size := 19.0
	var plate := Vector2(VectorFont.width(text, size) + 36.0, 40.0)
	var at := hint_at()
	draw_rect(Rect2(at - plate * 0.5, plate), Color(Palette.INK, 0.9 * alpha))
	draw_rect(Rect2(at - plate * 0.5, plate), Color(Palette.role(_role), 0.8 * alpha), false, 2.0)
	VectorFont.draw(self, text, at, size, Palette.fade(color, alpha), HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _card_alpha() -> float:
	return clampf(_intro_end - _beat, 0.0, 1.0) * clampf((_beat - 0.5) * 1.5, 0.0, 1.0)


func _card_lines() -> Array[String]:
	if _role == Role.STRIKER:
		return ["HIT THE MACHINE.", "WHEN YOUR LANES TURN GOLD", "EVERY HIT COUNTS DOUBLE"]
	return ["STOP ITS ATTACKS.", "A CLEAN HIT ON THIS OPENS", "A WINDOW FOR YOUR STRIKER"]


## Before the first note: who you are, which buttons are yours, and what to do.
func _draw_intro_card() -> void:
	var alpha := _card_alpha()
	if alpha <= 0.0:
		return
	var color := Palette.role(_role)
	var x := card_x()
	var card := Rect2(x - 205.0, 226.0, 410.0, 444.0)
	draw_rect(card, Color(Palette.INK, 0.93 * alpha))
	draw_line(card.position, card.position + Vector2(card.size.x, 0), Palette.fade(Palette.hot(color, 1.4), alpha), 4.0)
	VectorFont.draw(self, _input.scheme.player_name(player), Vector2(x, 268.0), 26.0, Palette.fade(Palette.TEXT, alpha))
	VectorFont.draw(self, Role.title(_role), Vector2(x, 330.0), 62.0, Palette.fade(Palette.hot(color, 1.6), alpha))
	var lines := _card_lines()
	for i in lines.size():
		VectorFont.draw(self, lines[i], Vector2(x, 408.0 + 38.0 * i), 17.0, Palette.fade(Palette.TEXT, alpha), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	draw_set_transform(Vector2(x, 562.0), 0.0, Vector2(1.25, 1.25))
	if _role == Role.STRIKER:
		NoteArt.tap(self, _role, alpha)
	else:
		NoteArt.parry(self, _time, alpha)
	draw_set_transform(Vector2.ZERO)
	if _input.scheme.is_cpu():
		VectorFont.draw(self, "%s PARTNER" % BotPlayer.SKILLS[Settings.cpu_skill].title, Vector2(x, 638.0), 20.0, Palette.fade(Palette.DIM, alpha))
