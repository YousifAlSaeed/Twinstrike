class_name UiArt
extends RefCounted
## Small pieces shared by the title and results screens.

const LEAN := 0.2   ## how far leaning letters and boxes tip over, compared to their height


static func panel(canvas: CanvasItem, area: Rect2, color: Color) -> void:
	canvas.draw_rect(area, Color(Palette.INK, 0.88))
	canvas.draw_rect(area, Color(color, 0.35), false, 2.0)
	canvas.draw_line(area.position, area.position + Vector2(area.size.x, 0), Palette.hot(color, 1.3), 5.0)


static func meter(canvas: CanvasItem, area: Rect2, value: float, color: Color) -> void:
	canvas.draw_rect(area, Color(Palette.STEEL, 0.8))
	canvas.draw_rect(Rect2(area.position, Vector2(area.size.x * clampf(value, 0.0, 1.0), area.size.y)), Palette.hot(color, 1.15))


## The corners of a box that leans to the right. `area` is as wide as the box from its lowest to its highest corner.
static func leaning(area: Rect2, lean: float = LEAN) -> PackedVector2Array:
	var over := Vector2(area.size.y * lean, 0)
	return PackedVector2Array([area.position + over, Vector2(area.end.x, area.position.y), area.end - over, Vector2(area.position.x, area.end.y)])


## Letters that lean to the right.
static func slanted(canvas: CanvasItem, text: String, at: Vector2, size: float, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, weight: float = 0.15) -> void:
	canvas.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-LEAN, 1), at))
	VectorFont.draw(canvas, text, Vector2.ZERO, size, color, align, weight)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


## A label on the left and a value on the right of the same line.
static func line(canvas: CanvasItem, label: String, value: String, left: float, right: float, y: float, size: float, color: Color = Palette.TEXT) -> void:
	VectorFont.draw(canvas, label, Vector2(left, y), size, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_LEFT, 0.13)
	VectorFont.draw(canvas, value, Vector2(right, y), size, color, HORIZONTAL_ALIGNMENT_RIGHT, 0.13)


## One of a player's four buttons for a role: the same shape and label as on the highway.
static func button(canvas: CanvasItem, at: Vector2, role: int, label: String, is_held: bool) -> void:
	var color := Palette.role(role)
	var shape := NoteArt.base_shape(role)
	canvas.draw_set_transform(at, 0.0, Vector2(0.86, 0.86))
	canvas.draw_colored_polygon(shape, Palette.hot(color, 1.2) if is_held else Palette.INK.lerp(color, 0.14))
	NoteArt.outline(canvas, shape, Palette.hot(color, 1.8 if is_held else 1.0), 5.0)
	canvas.draw_set_transform(Vector2.ZERO)
	VectorFont.draw(canvas, label, at + Vector2(0, 2 if role == Role.STRIKER else -3), VectorFont.fitting(label, 19.0, 52.0), Palette.INK if is_held else Palette.TEXT)
