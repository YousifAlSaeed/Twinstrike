class_name VectorFont
extends RefCounted
## The game's own lettering, drawn as glowing strokes. No font file, no licence, same on every machine.
## Letters sit on a grid 4 units wide and 6 units tall, with y going down.
## Use it for anything loud. Long sentences read better in the normal UI font.

const UNITS := 6.0       ## letter height in grid units
const GAP := 1.6         ## space between letters
const DEFAULT_WEIGHT := 0.115  ## stroke width compared to letter height

## Each letter is a list of strokes, and each stroke is a list of x, y pairs.
const SHAPES := {
	"A": [[0,6, 0,2, 2,0, 4,2, 4,6], [0,4, 4,4]],
	"B": [[0,6, 0,0, 3,0, 4,1, 4,2, 3,3, 4,4, 4,5, 3,6, 0,6], [0,3, 3,3]],
	"C": [[4,0, 1,0, 0,1, 0,5, 1,6, 4,6]],
	"D": [[0,0, 3,0, 4,1, 4,5, 3,6, 0,6, 0,0]],
	"E": [[4,0, 0,0, 0,6, 4,6], [0,3, 3,3]],
	"F": [[4,0, 0,0, 0,6], [0,3, 3,3]],
	"G": [[4,0, 1,0, 0,1, 0,5, 1,6, 4,6, 4,3, 2.2,3]],
	"H": [[0,0, 0,6], [4,0, 4,6], [0,3, 4,3]],
	"I": [[0,0, 0,6]],
	"J": [[4,0, 4,5, 3,6, 1,6, 0,5, 0,4]],
	"K": [[0,0, 0,6], [4,0, 0,3.2], [1.3,2.4, 4,6]],
	"L": [[0,0, 0,6, 4,6]],
	"M": [[0,6, 0,0, 2.4,3, 4.8,0, 4.8,6]],
	"N": [[0,6, 0,0, 4,6, 4,0]],
	"O": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0]],
	"P": [[0,6, 0,0, 3,0, 4,1, 4,2.4, 3,3.4, 0,3.4]],
	"Q": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0], [2.4,4.2, 4.3,6.4]],
	"R": [[0,6, 0,0, 3,0, 4,1, 4,2.4, 3,3.4, 0,3.4], [2,3.4, 4,6]],
	"S": [[4,0, 1,0, 0,1, 0,2, 1,3, 3,3, 4,4, 4,5, 3,6, 0,6]],
	"T": [[0,0, 4,0], [2,0, 2,6]],
	"U": [[0,0, 0,5, 1,6, 3,6, 4,5, 4,0]],
	"V": [[0,0, 2,6, 4,0]],
	"W": [[0,0, 1,6, 2.6,2.4, 4.2,6, 5.2,0]],
	"X": [[0,0, 4,6], [4,0, 0,6]],
	"Y": [[0,0, 2,3, 4,0], [2,3, 2,6]],
	"Z": [[0,0, 4,0, 0,6, 4,6]],
	# For key labels: what other keyboards print on the key right of L.
	"Ö": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0], [1,-1.7, 1,-1.2], [3,-1.7, 3,-1.2]],
	"Ò": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0], [1,-2, 2.4,-1]],
	"Ø": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0], [0,6.4, 4,-0.4]],
	"Ñ": [[0,6, 0,0, 4,6, 4,0], [0.6,-1.1, 1.4,-1.7, 2.6,-1.1, 3.4,-1.7]],
	"Æ": [[0,6, 0,2, 2,0, 5,0], [2.4,0, 2.4,6, 5,6], [0,3, 4.4,3]],
	"Ç": [[4,0, 1,0, 0,1, 0,5, 1,6, 4,6], [2.4,6, 2.4,7.4, 1.4,7.8]],
	"É": [[4,0, 0,0, 0,6, 4,6], [0,3, 3,3], [1.6,-1, 3,-2]],
	"0": [[1,0, 3,0, 4,1, 4,5, 3,6, 1,6, 0,5, 0,1, 1,0]],
	"1": [[0,1.2, 1.4,0, 1.4,6]],
	"2": [[0,1, 1,0, 3,0, 4,1, 4,2.2, 0,6, 4,6]],
	"3": [[0,0, 3,0, 4,1, 4,2, 3,3, 4,4, 4,5, 3,6, 0,6], [1,3, 3,3]],
	"4": [[3,6, 3,0, 0,4.2, 4,4.2]],
	"5": [[4,0, 0,0, 0,2.6, 3,2.6, 4,3.6, 4,5, 3,6, 0,6]],
	"6": [[4,0, 1,0, 0,1, 0,5, 1,6, 3,6, 4,5, 4,3.6, 3,2.6, 0,2.6]],
	"7": [[0,0, 4,0, 1.4,6]],
	"8": [[1,3, 0,2, 0,1, 1,0, 3,0, 4,1, 4,2, 3,3, 1,3, 0,4, 0,5, 1,6, 3,6, 4,5, 4,4, 3,3]],
	"9": [[4,3.4, 1,3.4, 0,2.4, 0,1, 1,0, 3,0, 4,1, 4,5, 3,6, 0,6]],
	"-": [[0,3, 2.6,3]],
	"+": [[0,3, 3,3], [1.5,1.5, 1.5,4.5]],
	"=": [[0,2, 3,2], [0,4, 3,4]],
	".": [[0,5.4, 0,6]],
	",": [[0.4,5.2, 0,6.8]],
	":": [[0,1.6, 0,2.3], [0,4.4, 0,5.1]],
	";": [[0.4,1.6, 0.4,2.3], [0.4,4.6, 0,6.2]],
	"!": [[0,0, 0,4], [0,5.3, 0,6]],
	"?": [[0,1, 1,0, 3,0, 4,1, 4,2, 2,3.4, 2,4.2], [2,5.3, 2,6]],
	"'": [[0,0, 0,1.6]],
	"/": [[0,6, 3,0]],
	"%": [[0,6, 4,0], [0.4,0.4, 0.4,1.6], [3.6,4.4, 3.6,5.6]],
	"(": [[1.2,0, 0,1.4, 0,4.6, 1.2,6]],
	")": [[0,0, 1.2,1.4, 1.2,4.6, 0,6]],
	"[": [[1.4,0, 0,0, 0,6, 1.4,6]],
	"]": [[0,0, 1.4,0, 1.4,6, 0,6]],
	"<": [[2.6,0.8, 0,3, 2.6,5.2]],
	">": [[0,0.8, 2.6,3, 0,5.2]],
	"←": [[4.6,3, 0,3], [2,1, 0,3, 2,5]],
	"→": [[0,3, 4.6,3], [2.6,1, 4.6,3, 2.6,5]],
	"↑": [[2,5.6, 2,0.6], [0,2.6, 2,0.6, 4,2.6]],
	"↓": [[2,0.4, 2,5.4], [0,3.4, 2,5.4, 4,3.4]],
	"□": [[0.2,0.8, 4.2,0.8, 4.2,5.2, 0.2,5.2, 0.2,0.8]],
	"✕": [[0.2,0.8, 4.2,5.2], [4.2,0.8, 0.2,5.2]],
	"△": [[2.4,0.4, 4.8,5.2, 0,5.2, 2.4,0.4]],
	"○": [[1.2,0.6, 3.4,0.6, 4.6,1.8, 4.6,4.2, 3.4,5.4, 1.2,5.4, 0,4.2, 0,1.8, 1.2,0.6]],
}
const SPACE := 2.2

static var _strokes: Dictionary = {}   # letter -> Array[PackedVector2Array]
static var _widths: Dictionary = {}    # letter -> width in units


static func width(text: String, size: float) -> float:
	_prepare()
	var units := 0.0
	for letter in text.to_upper():
		units += _widths.get(letter, SPACE) + GAP
	return maxf(units - GAP, 0.0) * size / UNITS


## The size at which this text is at most `room` pixels wide, but never more than `size`.
static func fitting(text: String, size: float, room: float) -> float:
	return size * minf(1.0, room / maxf(1.0, width(text, size)))


## Draws `text` with `at` in its vertical middle. `at` is also the horizontal middle, or the left or
## right end, depending on `align`. A dark outline keeps it readable on top of anything.
static func draw(canvas: CanvasItem, text: String, at: Vector2, size: float, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, weight: float = DEFAULT_WEIGHT, outline: float = 0.0) -> void:
	_prepare()
	var unit := size / UNITS
	var pen := at - Vector2(0.0, size * 0.5)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		pen.x -= width(text, size) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		pen.x -= width(text, size)
	if outline > 0.0:
		_stroke(canvas, text, pen, unit, Color(Palette.INK, color.a * 0.85), size * weight + outline * 2.0)
	_stroke(canvas, text, pen, unit, color, size * weight)


static func _stroke(canvas: CanvasItem, text: String, pen: Vector2, unit: float, color: Color, line_width: float) -> void:
	for letter in text.to_upper():
		if _strokes.has(letter):
			for stroke: PackedVector2Array in _strokes[letter]:
				canvas.draw_polyline(Transform2D(0.0, Vector2(unit, unit), 0.0, pen) * stroke, color, line_width)
		pen.x += (_widths.get(letter, SPACE) + GAP) * unit


static func _prepare() -> void:
	if not _strokes.is_empty():
		return
	for letter: String in SHAPES:
		var strokes: Array[PackedVector2Array] = []
		var widest := 0.0
		for flat: Array in SHAPES[letter]:
			var points := PackedVector2Array()
			for i in range(0, flat.size(), 2):
				points.append(Vector2(flat[i], flat[i + 1]))
				widest = maxf(widest, flat[i])
			strokes.append(points)
		_strokes[letter] = strokes
		_widths[letter] = widest
