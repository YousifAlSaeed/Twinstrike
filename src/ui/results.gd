extends Node2D
## What the pair did well and what to work on. The middle belongs to both of them, the sides to each player.

const CARD := Vector2(470, 620)
const CARD_AT: Array[Vector2] = [Vector2(60, 230), Vector2(1390, 230)]
const NOTICEABLE_MS := 8.0        ## average timing errors smaller than this aren't worth mentioning
const BPM := 126.0

const PARTS := [
	["opened", "PARRIES THAT OPENED A WINDOW", Palette.WARDEN],
	["cleared", "WINDOWS CASHED IN", Palette.WINDOW],
	["twins", "HITS LANDED TOGETHER", Palette.TEXT],
	["resonance", "RESONANCE", Palette.RESONANCE],
	["swaps", "STEADY AFTER SWAPS", Palette.STRIKER],
]
const RANK_COLORS := {
	"S": Palette.WINDOW, "A": Palette.SAFE, "B": Palette.WARDEN, "C": Palette.RESONANCE, "D": Palette.STATIC,
}

var _result: Dictionary
var _time: float = 0.0
var _suggested_ms: int = 0

@onready var _menu: MenuList = $Menu
@onready var _backdrop: ShaderMaterial = ($Backdrop as ColorRect).material


func _ready() -> void:
	_result = Session.result
	_suggested_ms = _suggest_offset()
	var rows := [[&"again", "PLAY AGAIN"], [&"title", "TITLE SCREEN"]]
	if _suggested_ms != 0:
		rows.append([&"timing", "FIX TIMING BY %+d MS" % _suggested_ms])
	_menu.position = Vector2(960, 922 - 30 * (rows.size() - 2))
	_menu.open(rows, 0.8)
	_menu.chosen.connect(_on_chosen)


## If every human pressed late (or early) by about the same amount, it's the machine, not them.
func _suggest_offset() -> int:
	var total := 0.0
	var humans := 0
	for player: Dictionary in _result.players:
		if player.is_bot:
			continue
		humans += 1
		total += player.error_ms
		if absf(player.error_ms) < NOTICEABLE_MS or signf(player.error_ms) != signf(total):
			return 0
	return roundi(total / humans) if humans > 0 else 0


func _on_chosen(id: StringName) -> void:
	match id:
		&"again": Session.go_to(Session.BATTLE)
		&"title": Session.go_to(Session.TITLE)
		&"timing":
			Settings.input_offset_ms = clampf(Settings.input_offset_ms + _suggested_ms, -100.0, 100.0)
			Settings.commit()
			_suggested_ms = 0
			_menu.open([[&"again", "PLAY AGAIN"], [&"title", "TITLE SCREEN"]])


func _process(delta: float) -> void:
	_time += delta
	if _time > 1.0 and Input.is_action_just_pressed("ui_cancel"):
		Session.go_to(Session.TITLE)
	var beat := _time * BPM / 120.0
	_backdrop.set_shader_parameter("beat", beat)
	_backdrop.set_shader_parameter("pulse", pow(1.0 - fposmod(beat, 1.0), 2.0) * 0.5)
	_backdrop.set_shader_parameter("energy", 0.5)
	_backdrop.set_shader_parameter("window_open", 1.0 if _result.won else 0.0)
	_backdrop.set_shader_parameter("danger", 0.0 if _result.won else 0.7)
	queue_redraw()


# --- drawing

func _draw() -> void:
	var headline: String = "%s IS SILENT" % _result.boss if _result.won else "IT'S STILL RUNNING"
	VectorFont.draw(self, headline, Vector2(960, 84), 62.0, Palette.hot(Palette.WINDOW if _result.won else Palette.DANGER, 1.4))
	var note: String = _result.title + ("   NO-FAIL" if _result.no_fail else "")
	VectorFont.draw(self, note, Vector2(960, 150), 20.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	_draw_team()
	for i in 2:
		_draw_player(i)


func _draw_team() -> void:
	var color: Color = RANK_COLORS[_result.rank]
	var arrive := clampf((_time - 0.35) * 5.0, 0.0, 1.0)
	if arrive > 0.0:
		VectorFont.draw(self, _result.rank, Vector2(960, 312), 190.0 + 160.0 * (1.0 - arrive), Palette.fade(Palette.hot(color, 1.4), arrive), HORIZONTAL_ALIGNMENT_CENTER, 0.15)
	VectorFont.draw(self, "LINK SCORE %d%%" % roundi(_result.link_score * 100.0), Vector2(960, 456), 30.0, Palette.TEXT)
	for i in PARTS.size():
		var value: float = _result.parts[PARTS[i][0]]
		var y := 510.0 + i * 54.0
		var shown := value * clampf(_time * 1.6 - i * 0.2, 0.0, 1.0)
		UiArt.line(self, PARTS[i][1], "%d%%" % roundi(value * 100.0), 660.0, 1260.0, y, 16.0)
		UiArt.meter(self, Rect2(660.0, y + 15.0, 600.0, 9.0), shown, PARTS[i][2])
	var extra := "BEST LINK COMBO %d" % _result.best_link_combo
	if _result.overkill > 0.0:
		extra += "     OVERKILL %d" % roundi(_result.overkill)
	VectorFont.draw(self, extra, Vector2(960, 796), 17.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_player(i: int) -> void:
	var p: Dictionary = _result.players[i]
	var area := Rect2(CARD_AT[i], CARD)
	var left := area.position.x + 34.0
	var right := area.end.x - 34.0
	var top := area.position.y
	UiArt.panel(self, area, Palette.TEXT)
	VectorFont.draw(self, "PLAYER %d" % (i + 1), Vector2(area.get_center().x, top + 46), 32.0, Palette.TEXT)
	VectorFont.draw(self, str(p.score), Vector2(area.get_center().x, top + 106), 44.0, Palette.hot(Palette.TEXT, 1.2))

	for role in 2:
		var value: float = p.striker if role == Role.STRIKER else p.warden
		var y := top + 178.0 + role * 62.0
		UiArt.line(self, "AS %s" % Role.title(role), "%.1f%%" % (value * 100.0), left, right, y, 18.0, Palette.role(role))
		UiArt.meter(self, Rect2(left, y + 17.0, right - left, 9.0), value * clampf(_time * 1.6, 0.0, 1.0), Palette.role(role))
	UiArt.line(self, "MASTERY OF BOTH", "%d%%" % roundi(p.mastery * 100.0), left, right, top + 306, 20.0)

	for judgement in 4:
		UiArt.line(self, Judgement.TITLES[judgement], str(p.counts[judgement]), left, right, top + 362 + judgement * 34, 17.0, Palette.JUDGEMENTS[judgement])
	UiArt.line(self, "BEST COMBO", str(p.best_combo), left, right, top + 512, 17.0)

	var timing := "RIGHT ON THE BEAT"
	if absf(p.error_ms) >= NOTICEABLE_MS:
		timing = "USUALLY %d MS %s" % [absi(roundi(p.error_ms)), "LATE" if p.error_ms > 0.0 else "EARLY"]
	if p.is_bot:
		timing = "PRACTICE BOT"
	VectorFont.draw(self, timing, Vector2(area.get_center().x, top + 576), 16.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
