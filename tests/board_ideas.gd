class_name BoardIdeas
extends SharedBoard
## Ideas for how the shared board could look, only for pictures: snapshots.tscn -- board=shared try=colors
##
##   colors   gold is only around the board, a star has an orange rim, and words about hits are white
##
## Tried and thrown out: hollow Warden notes. They look like empty targets.

static var ideas: PackedStringArray = []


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
