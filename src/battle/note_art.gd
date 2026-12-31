class_name NoteArt
extends RefCounted
## Shapes for every kind of note. Striker shapes point up at the boss, Warden shapes point down like
## a shield, so a player can tell their role without seeing colour.
##
## Shapes are drawn around (0, 0), which is the exact spot that crosses the button on the beat.
## They assume a lane 112 pixels wide. The highway scales them for distance.

const BLADE: PackedVector2Array = [Vector2(-47, 16), Vector2(-47, -3), Vector2(0, -22), Vector2(47, -3), Vector2(47, 16)]
const SHIELD: PackedVector2Array = [Vector2(-47, -16), Vector2(47, -16), Vector2(47, 3), Vector2(0, 22), Vector2(-47, 3)]
const HEAVY: PackedVector2Array = [Vector2(-52, 24), Vector2(-52, -8), Vector2(0, -34), Vector2(52, -8), Vector2(52, 24)]
const DIAMOND: PackedVector2Array = [Vector2(0, -31), Vector2(52, 0), Vector2(0, 31), Vector2(-52, 0)]
const BLADE_LINE: PackedVector2Array = [Vector2(-31, 5), Vector2(0, -8), Vector2(31, 5)]
const SHIELD_LINE: PackedVector2Array = [Vector2(-31, -5), Vector2(0, 8), Vector2(31, -5)]


static func base_shape(role: int) -> PackedVector2Array:
	return BLADE if role == Role.STRIKER else SHIELD


static func outline(canvas: CanvasItem, shape: PackedVector2Array, color: Color, width: float) -> void:
	var closed := shape.duplicate()
	closed.append(shape[0])
	closed.append(shape[1])  # overlap one edge so the last corner is joined cleanly
	canvas.draw_polyline(closed, color, width)


static func plate(canvas: CanvasItem, shape: PackedVector2Array, color: Color, alpha: float) -> void:
	canvas.draw_colored_polygon(shape, Palette.fade(color.darkened(0.35), alpha))
	outline(canvas, shape, Palette.fade(Palette.hot(color, 1.35), alpha), 4.0)


## A plain tap for either role: Strike or Block.
static func tap(canvas: CanvasItem, role: int, alpha: float) -> void:
	var color := Palette.role(role)
	plate(canvas, base_shape(role), color, alpha)
	canvas.draw_polyline(BLADE_LINE if role == Role.STRIKER else SHIELD_LINE, Palette.fade(Palette.hot(color.lightened(0.5), 1.5), alpha), 5.0)


static func heavy(canvas: CanvasItem, is_breaker: bool, time: float, alpha: float) -> void:
	var color := Color.WHITE if is_breaker else Palette.STRIKER
	plate(canvas, HEAVY, color, alpha)
	var bright := Palette.fade(Palette.hot(color.lightened(0.5), 1.7), alpha)
	for offset: float in [-6.0, 8.0]:
		canvas.draw_polyline(PackedVector2Array([Vector2(-34, 6 + offset), Vector2(0, -10 + offset), Vector2(34, 6 + offset)]), bright, 5.0)
	if is_breaker:
		var beat := 0.5 + 0.5 * sin(time * 18.0)
		canvas.draw_arc(Vector2.ZERO, 62.0 + 6.0 * beat, 0.0, TAU, 32, Palette.fade(Palette.hot(Palette.STRIKER, 2.0), alpha * (0.4 + 0.6 * beat)), 4.0)


## `live` means a Window is open, or could still open in time.
static func finisher(canvas: CanvasItem, live: bool, sealed: bool, time: float, alpha: float) -> void:
	var color := Palette.WINDOW if live else Palette.STATIC
	var points := PackedVector2Array()
	for i in 16:
		var angle := i * TAU / 16.0 - PI / 2.0
		var radius := (46.0 if i % 4 == 0 else 32.0) if i % 2 == 0 else 19.0
		points.append(Vector2(cos(angle) * radius * 1.15, sin(angle) * radius * 0.82))
	canvas.draw_colored_polygon(points, Palette.fade(color.darkened(0.25 if live else 0.6), alpha))
	outline(canvas, points, Palette.fade(Palette.hot(color, 1.7 if live else 0.9), alpha), 4.0)
	if sealed:
		padlock(canvas, Vector2.ZERO, Palette.fade(Palette.TEXT, alpha))
	elif live:
		canvas.draw_circle(Vector2.ZERO, 9.0 + 2.0 * sin(time * 14.0), Palette.fade(Palette.hot(Color.WHITE, 2.0), alpha))


static func parry(canvas: CanvasItem, time: float, alpha: float) -> void:
	var color := Palette.WARDEN.lerp(Color.WHITE, 0.25)
	plate(canvas, DIAMOND, color, alpha)
	var small := PackedVector2Array()
	for p in DIAMOND:
		small.append(p * (0.5 + 0.06 * sin(time * 10.0)))
	canvas.draw_colored_polygon(small, Palette.fade(Palette.hot(Palette.WINDOW, 1.6), alpha))


static func redirect(canvas: CanvasItem, is_throw: bool, alpha: float) -> void:
	plate(canvas, SHIELD, Palette.WARDEN, alpha)
	var bright := Palette.fade(Palette.hot(Color.WHITE, 1.4), alpha)
	var d := -1.0 if is_throw else 1.0
	canvas.draw_line(Vector2(0, -11 * d), Vector2(0, 9 * d), bright, 5.0)
	canvas.draw_polyline(PackedVector2Array([Vector2(-12, 0), Vector2(0, 12 * d), Vector2(12, 0)]), bright, 5.0)


## Filled in your own colour, with a thick rim in your partner's: this one is for them.
static func cover(canvas: CanvasItem, role: int, alpha: float) -> void:
	var partner := Palette.role(Role.other(role))
	var shape := base_shape(role)
	canvas.draw_colored_polygon(shape, Palette.fade(Palette.role(role).darkened(0.45), alpha))
	outline(canvas, shape, Palette.fade(Palette.hot(partner, 1.7), alpha), 9.0)
	var y := 1.0 if role == Role.STRIKER else -1.0
	canvas.draw_arc(Vector2(0, y), 9.0, 0.0, TAU, 20, Palette.fade(Palette.hot(partner, 1.7), alpha), 4.0)
	for step in 4:
		var way := Vector2.from_angle(step * PI / 2.0)
		canvas.draw_line(Vector2(0, y) + way * 7.0, Vector2(0, y) + way * 15.0, Palette.fade(Palette.hot(partner, 1.7), alpha), 3.0)


static func hold_head(canvas: CanvasItem, note: ChartNote, time: float, alpha: float) -> void:
	if note.kind == ChartNote.Kind.RESONANCE:
		canvas.draw_circle(Vector2.ZERO, 33.0, Palette.fade(Palette.RESONANCE.darkened(0.45), alpha))
		canvas.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 32, Palette.fade(Palette.hot(Palette.RESONANCE, 1.6), alpha), 5.0)
		canvas.draw_arc(Vector2.ZERO, 17.0 + 4.0 * sin(time * 8.0), 0.0, TAU, 24, Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 4.0)
		return
	var color := Palette.role(note.role)
	plate(canvas, base_shape(note.role), color, alpha)
	canvas.draw_line(Vector2(-30, 0), Vector2(30, 0), Palette.fade(Palette.hot(Color.WHITE, 1.3), alpha), 7.0)


static func padlock(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	canvas.draw_rect(Rect2(at + Vector2(-9, -2), Vector2(18, 13)), color)
	canvas.draw_arc(at + Vector2(0, -2), 6.5, PI, TAU, 12, color, 3.0)
