class_name Hud
extends Node2D
## Everything both players share a view of: boss health at the top, Integrity and Pressure at the
## bottom, each player's combo on the outer edge, and the announcer in the middle.

const MID := 960.0
const ANNOUNCER_Y := 606.0
const BOSS_BAR := Rect2(400, 10, 1120, 14)
const INTEGRITY_BAR := Rect2(770, 886, 380, 16)
const MARGIN_X: Array[float] = [98.0, 1822.0]

var _sim: BattleSim
var _accent := Color.WHITE       ## the boss's own colour, for its health bar
var _clock: BeatManager
var _input: Array[PlayerInput]
var _time: float = 0.0
var _shown_boss_hp: float = 1.0        ## the bar drains a moment after the hit, so damage is visible
var _shown_integrity: float = 1.0
var _boss_flash: float = 0.0
var _integrity_flash: float = 0.0
var _combo_pop: Array[float] = [0.0, 0.0]
var _link_call: float = 0.0
var _link_caller: int = -1
var _announcement: Dictionary = {}


func setup(sim: BattleSim, clock: BeatManager, input: Array[PlayerInput], accent: Color) -> void:
	_accent = accent
	_sim = sim
	_clock = clock
	_input = input
	sim.link.boss_hit.connect(func(_a: float, _n: ChartNote) -> void: _boss_flash = 1.0)
	sim.link.team_hurt.connect(func(_a: float, _n: ChartNote) -> void: _integrity_flash = 1.0)
	sim.score.combo_changed.connect(func(p: int, combo: int) -> void: _combo_pop[p] = 1.0 if combo % 10 == 0 and combo > 0 else maxf(_combo_pop[p], 0.35))
	sim.roles.link_called.connect(_on_link_called)
	sim.tactical_swap_agreed.connect(func(_s: RoleSwap) -> void: _link_call = 0.0)


func _on_link_called(player: int, beat: float) -> void:
	if beat < _sim.roles.tactical_ready_at:
		return  # the CPU partner has already said yes
	_link_call = 1.0
	_link_caller = player


## Big text in the middle of the screen. A new announcement replaces the old one.
func announce(text: String, color: Color, size: float = 44.0, seconds: float = 0.8) -> void:
	_announcement = { "text": text, "color": color, "size": size, "life": seconds, "age": 0.0 }


func is_quiet() -> bool:
	return _announcement.is_empty()


func _process(delta: float) -> void:
	if _sim == null:
		return
	_time += delta
	var link := _sim.link
	_shown_boss_hp = lerpf(_shown_boss_hp, link.boss_hp / link.boss_hp_max, minf(1.0, delta * 4.0))
	_shown_integrity = lerpf(_shown_integrity, link.integrity / LinkSystem.INTEGRITY_MAX, minf(1.0, delta * 5.0))
	_boss_flash = maxf(0.0, _boss_flash - delta * 6.0)
	_integrity_flash = maxf(0.0, _integrity_flash - delta * 2.5)
	_link_call = maxf(0.0, _link_call - delta / (_clock.sec_per_beat * 6.0))
	for p in 2:
		_combo_pop[p] = maxf(0.0, _combo_pop[p] - delta * 4.0)
	if not _announcement.is_empty():
		_announcement.age += delta
		if _announcement.age >= _announcement.life:
			_announcement = {}
	queue_redraw()


func _draw() -> void:
	if _sim == null:
		return
	_draw_boss_bar()
	_draw_integrity()
	_draw_link_row()
	for player in 2:
		_draw_player_margin(player)
	_draw_announcement()


func _bar(area: Rect2, value: float, shown: float, color: Color, lag_color: Color) -> void:
	draw_rect(area.grow(4.0), Color(Palette.INK, 0.92))
	draw_rect(area, Color(Palette.STEEL, 0.75))
	draw_rect(Rect2(area.position, Vector2(area.size.x * maxf(value, shown), area.size.y)), lag_color)
	draw_rect(Rect2(area.position, Vector2(area.size.x * value, area.size.y)), color)


func _draw_boss_bar() -> void:
	var link := _sim.link
	var value := link.boss_hp / link.boss_hp_max
	var exposed := link.is_core_exposed()
	var color := Palette.hot(_accent, 1.25 + 0.8 * _boss_flash)
	if exposed:
		color = Palette.hot(Palette.WINDOW, 1.3 + 0.8 * absf(sin(_time * 7.0)))
	_bar(BOSS_BAR, value, _shown_boss_hp, color, Color(1, 1, 1, 0.85))
	var mark := BOSS_BAR.position.x + BOSS_BAR.size.x * LinkSystem.CORE_THRESHOLD
	draw_line(Vector2(mark, 6), Vector2(mark, 28), Palette.hot(Palette.WINDOW, 1.2), 3.0)
	VectorFont.draw(self, _sim.chart.boss_name, Vector2(BOSS_BAR.position.x - 22, 18), 19.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 0.13)
	var phase: Dictionary = _sim.chart.phases[_sim.chart.phase_index_at(_clock.song_beat)]
	var right: String = phase.name
	if link.overkill > 0.0:
		right = "OVERKILL %d" % roundi(link.overkill)
	elif exposed:
		right = "CORE EXPOSED"
	VectorFont.draw(self, right, Vector2(BOSS_BAR.end.x + 22, 18), 19.0, Palette.hot(Palette.WINDOW, 1.2) if exposed else Palette.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0.13)


func _draw_integrity() -> void:
	var link := _sim.link
	var value := link.integrity / LinkSystem.INTEGRITY_MAX
	var low := value < 0.3
	var color := Palette.SAFE.lerp(Palette.DANGER, clampf((0.55 - value) * 3.0, 0.0, 1.0))
	color = Palette.hot(color, 1.1 + (0.9 * absf(sin(_time * 8.0)) if low else 0.0))
	_bar(INTEGRITY_BAR, value, _shown_integrity, color.lerp(Palette.hot(Color.WHITE, 1.8), _integrity_flash * 0.6), Palette.DANGER)
	VectorFont.draw(self, "INTEGRITY", Vector2(INTEGRITY_BAR.position.x, 868), 13.0, Palette.DIM, HORIZONTAL_ALIGNMENT_LEFT, 0.14)
	for i in LinkSystem.PRESSURE_MAX:
		var at := Vector2(INTEGRITY_BAR.end.x - 14.0 - i * 32.0, 868)
		var on := i < link.pressure
		var fill := Palette.hot(Palette.DANGER, 1.4 + 0.6 * _clock.pulse()) if on else Color(Palette.STEEL, 0.8)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -10), at + Vector2(12, 9), at + Vector2(-12, 9)]), fill)
	if link.pressure > 0:
		VectorFont.draw(self, "PRESSURE", Vector2(INTEGRITY_BAR.end.x - 104.0, 868), 13.0, Palette.hot(Palette.DANGER, 1.2), HORIZONTAL_ALIGNMENT_RIGHT, 0.14)


## Link combo, and the prompt for a swap the players trigger themselves.
func _draw_link_row() -> void:
	var combo := _sim.score.link_combo
	if combo >= 10:
		VectorFont.draw(self, "LINK %d" % combo, Vector2(MID, 934), 24.0, Palette.TEXT)
	if _sim.link.is_resonating():
		var left := (_sim.link.resonance_until - _clock.song_beat) / LinkSystem.RESONANCE_BEATS
		var color := Palette.hot(Palette.RESONANCE, 1.3 + 0.5 * _clock.pulse())
		VectorFont.draw(self, "RESONANCE X2", Vector2(MID, 972), 19.0, color, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		draw_rect(Rect2(MID - 110.0 * left, 990, 220.0 * left, 5), color)
	if _link_call > 0.0:
		var partner := 1 - _link_caller
		var pulse := 1.0 + 0.8 * _clock.pulse()
		VectorFont.draw(self, "%s WANTS TO SWAP" % _input[_link_caller].scheme.short_name(_link_caller), Vector2(MID, 1018), 20.0, Palette.hot(Palette.TEXT, pulse), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		var partners_key := "   P%d: %s" % [partner + 1, _input[partner].scheme.link_label()] if _input[partner].scheme.is_here() else ""
		VectorFont.draw(self, "BOTH PRESS LINK ON %s%s" % [_sim.roles.strong_beats(), partners_key], Vector2(MID, 1048), 14.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	elif _sim.link.pressure > 0 and _sim.roles.tactical_available():
		var keys := [_input[0].scheme.link_label(), _input[1].scheme.link_label()].filter(func(key: String) -> bool: return not key.is_empty())
		if keys.size() == 1 and _input.all(func(input: PlayerInput) -> bool: return not input.scheme.is_cpu()):
			keys.insert(0 if _input[0].scheme.link_label().is_empty() else 1, "PARTNER")
		if keys.size() == 1:  # alone: the CPU follows
			VectorFont.draw(self, "SWAP TO CLEAR PRESSURE", Vector2(MID, 1020), 15.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
			VectorFont.draw(self, "%s ON %s" % [keys[0], _sim.roles.strong_beats()], Vector2(MID, 1046), 15.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		elif keys.size() == 2:
			VectorFont.draw(self, "SWAP TOGETHER TO CLEAR PRESSURE", Vector2(MID, 1020), 15.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
			VectorFont.draw(self, "%s + %s" % keys, Vector2(MID, 1046), 15.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_player_margin(player: int) -> void:
	var score := _sim.score.players[player]
	var at := Vector2(MARGIN_X[player], 560.0)
	var color := Palette.role(_sim.roles.role_at(player, _clock.song_beat))
	if score.combo >= 5:
		var pop := 1.0 + 0.3 * _combo_pop[player]
		VectorFont.draw(self, str(score.combo), at, 52.0 * pop, Palette.hot(color, 1.2 + 0.6 * _combo_pop[player]))
		VectorFont.draw(self, "COMBO", at + Vector2(0, 48), 14.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.14)
		var multiplier := ScoreKeeper.combo_multiplier(score.combo)
		if multiplier > 1.0:
			VectorFont.draw(self, "X%s" % String.num(multiplier, 1), at + Vector2(0, 82), 22.0, Palette.TEXT)
	VectorFont.draw(self, str(score.score), Vector2(at.x, 700), 20.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.12)
	VectorFont.draw(self, "SCORE", Vector2(at.x, 728), 12.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.14)


func _draw_announcement() -> void:
	if _announcement.is_empty():
		return
	var t: float = _announcement.age / _announcement.life
	var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - _announcement.age * 9.0)
	var alpha := clampf((1.0 - t) * 4.0, 0.0, 1.0)
	var size: float = _announcement.size * pop
	VectorFont.draw(self, _announcement.text, Vector2(MID, ANNOUNCER_Y), size, Palette.fade(Palette.hot(_announcement.color, 1.6), alpha),
			HORIZONTAL_ALIGNMENT_CENTER, 0.13, 6.0)
