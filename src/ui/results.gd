class_name ResultsScreen
extends Node2D
## What the pair did well and what to work on. The middle belongs to both of them, the sides to each player.

const CARD := Vector2(470, 620)
const CARD_AT: Array[Vector2] = [Vector2(60, 230), Vector2(1390, 230)]
const NOTICEABLE_MS := 8.0        ## average timing errors smaller than this aren't worth mentioning
const ENOUGH_HITS := 20              ## it takes this many to say something about someone's timing
const BEATS_PER_SECOND := 1.05    ## how fast the background breathes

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
var _is_best: bool = false

@onready var _menu: MenuList = $Menu
@onready var _backdrop: ShaderMaterial = ($Backdrop as ColorRect).material


func _ready() -> void:
	_result = Session.result
	_backdrop.set_shader_parameter("hall", Chart.peek(Session.song_path).hall)
	_is_best = not _result.get("is_practice", false) and Records.submit(_result.id, not _result.cpu.is_empty(), _result)
	_menu.position = Vector2(960, 922 - (30 if _can_fix_timing() else 0))
	_menu.open(_rows(), 0.8)
	_menu.chosen.connect(_on_chosen)
	Online.ended.connect(func(_message: String) -> void: _menu.open(_rows(), 0.3))


func _rows() -> Array:
	if _is_alone_now():
		return [[&"levels", "LEAVE"]] + _timing_row()
	var rows := [[&"again", "PLAY AGAIN"], [&"levels", "PICK A LEVEL"]]
	return rows + _timing_row()


func _timing_row() -> Array:
	return [[&"timing", "FIX TIMING FOR NEXT TIME"]] if _can_fix_timing() else []


## It was an online fight, and the partner has gone since.
func _is_alone_now() -> bool:
	return _result.get("is_online", false) and not Online.is_linked()


## Someone at this computer. The CPU's timing and an online partner's are not this computer's business.
func _is_here(player: Dictionary) -> bool:
	return player.get("is_here", not player.is_cpu)


## A handful of presses says nothing about someone's timing.
func _has_played(player: Dictionary) -> bool:
	return player.counts[Judgement.PERFECT] + player.counts[Judgement.GREAT] + player.counts[Judgement.GOOD] >= ENOUGH_HITS


func _is_off(player: Dictionary) -> bool:
	return _is_here(player) and _has_played(player) and absf(player.error_ms) >= NOTICEABLE_MS


## Everybody has their own press delay, so each player's average error can be taken out of theirs.
func _can_fix_timing() -> bool:
	return _result.players.any(_is_off)


func _on_chosen(id: StringName) -> void:
	match id:
		&"again":
			if Online.is_linked():
				Online.call_fight(Session.start_phase)
			else:
				Session.go_to(Session.BATTLE)
		&"levels": _leave()
		&"timing":
			for i in 2:
				var player: Dictionary = _result.players[i]
				if _is_off(player):
					# Whoever plays alone may sit on either side next time, so both sides learn it.
					for side: int in [0, 1] if not _is_here(_result.players[1 - i]) else [i]:
						Settings.nudge("press_delay_p%d_ms" % (side + 1), roundf(player.error_ms))
					player.error_ms = 0.0  # it's in the settings now, so it can't be added twice
			Settings.commit()
			_menu.open(_rows())


func _leave() -> void:
	if Online.is_linked():
		Online.call_lobby()
		return
	Session.opens_lobby = not _is_alone_now()
	Session.go_to(Session.TITLE)


func _process(delta: float) -> void:
	_time += delta
	if not _menu.is_locked() and Input.is_action_just_pressed("ui_cancel"):
		_leave()
	var beat := _time * BEATS_PER_SECOND
	_backdrop.set_shader_parameter("beat", beat)
	_backdrop.set_shader_parameter("pulse", pow(1.0 - fposmod(beat, 1.0), 2.0) * 0.5 * Settings.flash_scale())
	_backdrop.set_shader_parameter("flash", Settings.flash_scale())
	_backdrop.set_shader_parameter("energy", 0.5)
	_backdrop.set_shader_parameter("window_open", 1.0 if _result.won else 0.0)
	_backdrop.set_shader_parameter("danger", 0.0 if _result.won else 0.7)
	queue_redraw()


# --- drawing

func _draw() -> void:
	var headline: String = "%s IS SILENT" % _result.boss if _result.won else "IT'S STILL RUNNING"
	VectorFont.draw(self, headline, Vector2(960, 84), 62.0, Palette.hot(Palette.WINDOW if _result.won else Palette.DANGER, 1.4))
	var note: String = _result.title
	if not _result.cpu.is_empty():
		note += "   WITH %s CPU" % _result.cpu
	if _result.get("is_practice", false):
		note += "   STARTED LATER"
	elif _result.no_fail:
		note += "   NO-FAIL"
	elif _is_best:
		note += "   NEW BEST"
	if _is_alone_now():
		note += "   YOUR PARTNER IS GONE"
	VectorFont.draw(self, note, Vector2(960, 150), 20.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	_draw_team()
	for i in 2:
		_draw_player(i)


func _draw_team() -> void:
	var color: Color = RANK_COLORS[_result.rank]
	var arrive := clampf((_time - 0.35) * 5.0, 0.0, 1.0)
	if arrive > 0.0:
		if _result.get("is_practice", false):  # a rank needs both roles and the whole song
			VectorFont.draw(self, "PRACTICE", Vector2(960, 312), 60.0 + 40.0 * (1.0 - arrive), Palette.fade(Palette.hot(Palette.RESONANCE, 1.4), arrive))
		else:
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
	VectorFont.draw(self, "CPU" if p.is_cpu else "PLAYER %d" % (i + 1) if not _result.get("is_online", false) else "YOU" if _is_here(p) else "PARTNER", Vector2(area.get_center().x, top + 46), 32.0, Palette.TEXT)
	VectorFont.draw(self, str(p.score), Vector2(area.get_center().x, top + 106), 44.0, Palette.hot(Palette.TEXT, 1.2))

	var had_notes: Array = p.get("had_notes", [true, true])
	for role in 2:
		var value: float = p.striker if role == Role.STRIKER else p.warden
		var y := top + 178.0 + role * 62.0
		if not had_notes[role]:   # in practice someone may never have had this role
			UiArt.line(self, "AS %s" % Role.title(role), "-", left, right, y, 18.0, Palette.DIM)
			continue
		UiArt.line(self, "AS %s" % Role.title(role), "%.1f%%" % (value * 100.0), left, right, y, 18.0, Palette.role(role))
		UiArt.meter(self, Rect2(left, y + 17.0, right - left, 9.0), value * clampf(_time * 1.6, 0.0, 1.0), Palette.role(role))
	UiArt.line(self, "MASTERY OF BOTH", "%d%%" % roundi(p.mastery * 100.0) if had_notes[0] and had_notes[1] else "-", left, right, top + 306, 20.0)

	for judgement in 4:
		UiArt.line(self, Judgement.TITLES[judgement], str(p.counts[judgement]), left, right, top + 362 + judgement * 34, 17.0, Palette.JUDGEMENTS[judgement])
	UiArt.line(self, "BEST COMBO", str(p.best_combo), left, right, top + 512, 17.0)

	var timing := "RIGHT ON THE BEAT" if _has_played(p) else ""
	if _has_played(p) and absf(p.error_ms) >= NOTICEABLE_MS:
		timing = "USUALLY %d MS %s" % [absi(roundi(p.error_ms)), "LATE" if p.error_ms > 0.0 else "EARLY"]
	if p.is_cpu:
		timing = "%s PARTNER" % _result.cpu if not _result.cpu.is_empty() else "CPU"
	VectorFont.draw(self, timing, Vector2(area.get_center().x, top + 576), 16.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
