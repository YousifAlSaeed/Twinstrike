class_name Feedback
extends Node
## What the players see, hear and feel when something happens. It listens to the simulation and
## answers with sparks, sounds, words, shakes and rumble. It never changes the game itself, so
## anything in here can be turned off or restyled without touching a rule.

const SHAKE_DECAY := 6.0
const SHAKE_REACH := 14.0             ## pixels, at a strength of 1
const LANE_SHARE := 0.2               ## the lanes get only this much of a shake: people are reading them

var _let_go_by: int = -1              ## who broke the last Resonance Hold, and when
var _let_go_at: float = 0.0
var _sim: BattleSim
var _clock: BeatManager
var _highways: Array[Highway]
var _inputs: Array[PlayerInput]
var _boss: Boss
var _operatives: Operatives
var _fx: FxLayer
var _hud: Hud
var _stage: Node2D
var _screen: ShaderMaterial
var _backdrop: ShaderMaterial

var _shake: float = 0.0
var _glitch: float = 0.0
var _split: float = 0.0
var _white: float = 0.0
var _grey: float = 0.0
var _danger: float = 0.0
var _open: float = 0.0
var _resonance: float = 0.0
var _siren_on: bool = false
var _time: float = 0.0


func setup(battle: Battle) -> void:
	_sim = battle.sim
	_clock = battle.clock
	_highways = battle.highways
	_inputs = battle.inputs
	_boss = battle.boss
	_operatives = battle.operatives
	_fx = battle.fx
	_hud = battle.hud
	_stage = battle.stage
	_screen = battle.screen_fx.material as ShaderMaterial
	_backdrop = battle.backdrop.material as ShaderMaterial
	_screen.set_shader_parameter("road_x", Vector2(Highway.CENTERS[0], Highway.CENTERS[1]))
	_screen.set_shader_parameter("road_y", Vector2(Highway.TOP_Y, Highway.HIT_Y))
	_screen.set_shader_parameter("road_half", Highway.LANE_WIDTH * 2.0)
	_screen.set_shader_parameter("road_top_scale", Highway.TOP_SCALE)
	_screen.set_shader_parameter("road_lean", Highway.LEAN)

	var judge := _sim.judge
	judge.note_hit.connect(_on_note_hit)
	judge.note_missed.connect(_on_note_missed)
	judge.hold_ticked.connect(_on_hold_ticked)
	judge.hold_finished.connect(_on_hold_finished)
	judge.hold_dropped.connect(_on_hold_dropped)
	judge.wrong_stance.connect(func(_p: int) -> void: Sfx.play("wrong"))

	var link := _sim.link
	link.window_opened.connect(_on_window_opened)
	link.window_raised.connect(_on_window_raised)
	link.window_cleared.connect(_on_window_cleared)
	link.window_collapsed.connect(_on_window_collapsed)
	link.charge_filled.connect(_on_charge_filled)
	link.breaker_fired.connect(_on_breaker_fired)
	link.team_hurt.connect(_on_team_hurt)
	link.core_exposed.connect(_on_core_exposed)
	link.boss_killed.connect(_on_boss_killed)
	link.resonance_joined.connect(_on_resonance_joined)
	link.resonance_started.connect(_on_resonance_started)
	link.resonance_broken.connect(_on_resonance_broken)
	link.lane_jammed.connect(_on_lane_jammed)
	link.drill_knocked.connect(_on_drill_knocked)
	link.twin_struck.connect(_on_twin_struck)
	link.severed.connect(_on_severed)

	var roles := _sim.roles
	roles.swap_warned.connect(_on_swap_warned)
	roles.swap_counted.connect(_on_swap_counted)
	roles.swapped.connect(_on_swapped)
	roles.link_called.connect(func(_p: int, _b: float) -> void: Sfx.play("link_call"))
	roles.link_refused.connect(_on_link_refused)
	_clock.beat_passed.connect(_on_beat)


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength * Settings.flash_scale() * Settings.shake_strength)


func _process(delta: float) -> void:
	if _sim == null:
		return
	_time += delta
	_shake = maxf(0.0, _shake - delta * SHAKE_DECAY * maxf(_shake, 0.4))
	_glitch = maxf(0.0, _glitch - delta * 3.0)
	_split = maxf(0.0, _split - delta * 3.5)
	_white = maxf(0.0, _white - delta * 3.0)
	var jolt := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * SHAKE_REACH
	_stage.position = jolt * LANE_SHARE  # with everything on it, so sparks stay lined up with the buttons
	_boss.position = _boss.stands_at + jolt * (1.0 - LANE_SHARE)

	var link := _sim.link
	var low := clampf((0.35 - link.integrity / LinkSystem.INTEGRITY_MAX) * 2.4, 0.0, 0.8)
	var wanted := maxf(low * (0.6 + 0.4 * Settings.steady(_clock.pulse(), 0.5)), link.pressure * 0.12)
	if _siren_on:  # one pulse per beat, so never more than three a second. Faster red flashing is a risk for some people.
		wanted = maxf(wanted, 0.15 + 0.35 * Settings.steady(_clock.pulse(1.0), 0.5))
	_danger = lerpf(_danger, wanted, minf(1.0, delta * 10.0))
	_open = move_toward(_open, 1.0 if link.is_window_open() else 0.0, delta * 5.0)
	_resonance = move_toward(_resonance, 1.0 if link.is_resonating() else 0.0, delta * 2.0)

	var scale := Settings.flash_scale()
	_screen.set_shader_parameter("time", _time)
	_screen.set_shader_parameter("glitch", Settings.steady(_glitch, 0.0))
	_screen.set_shader_parameter("split", _split * scale)
	_screen.set_shader_parameter("white", _white * scale)
	_screen.set_shader_parameter("danger", _danger)
	_screen.set_shader_parameter("grey", _grey)

	var beat := _clock.song_beat
	_backdrop.set_shader_parameter("beat", beat)
	_backdrop.set_shader_parameter("pulse", _clock.pulse(2.0) * scale)
	_backdrop.set_shader_parameter("flash", scale)
	_backdrop.set_shader_parameter("jolt", jolt / _stage.get_viewport_rect().size)
	_backdrop.set_shader_parameter("energy", clampf(0.2 + 0.16 * _sim.chart.phase_index_at(beat), 0.2, 1.0))
	_backdrop.set_shader_parameter("window_open", _open)
	_backdrop.set_shader_parameter("resonance", _resonance)
	_backdrop.set_shader_parameter("danger", _danger)
	_backdrop.set_shader_parameter("left_color", Palette.role(_sim.roles.role_at(0, beat)))
	_backdrop.set_shader_parameter("right_color", Palette.role(_sim.roles.role_at(1, beat)))


func _rumble(player: int, weak: float, strong: float, seconds: float) -> void:
	var scheme := _inputs[player].scheme
	if scheme.type == ControlScheme.Type.GAMEPAD and Settings.rumble > 0.0:
		Input.start_joy_vibration(scheme.device, weak * Settings.rumble, strong * Settings.rumble, seconds)


# --- notes

func _on_note_hit(note: ChartNote) -> void:
	var road := _highways[note.player]
	var at := road.receptor(note.lane)
	var perfect := note.judgement == Judgement.PERFECT
	var color := Palette.JUDGEMENTS[note.judgement]
	var role_color := Palette.role(note.role)
	road.flash_lane(note.lane, Palette.JUDGEMENTS[Judgement.PERFECT] if perfect else role_color)
	_fx.sparks(at, Palette.hot(role_color, 1.8), 12 if perfect else 6, 620.0 if perfect else 420.0, Vector2.UP, 1.1)
	if perfect and road.wants_rings():
		_fx.ring(at, Palette.hot(color, 1.6), 26.0, 74.0, 0.28)
	_judgement_word(road, Judgement.TITLES[note.judgement], road.word_color(note.judgement), 0.0 if perfect else note.error)
	if note.role == Role.STRIKER:
		_striker_hit(note, perfect)
	else:
		_warden_hit(note, perfect)


func _striker_hit(note: ChartNote, perfect: bool) -> void:
	var from := _operatives.weapon_position(note.player)
	var in_window := _sim.link.is_window_open()
	var color := Palette.hot(Palette.WINDOW if in_window else Palette.STRIKER, 1.8)
	match note.kind:
		ChartNote.Kind.STRIKE, ChartNote.Kind.COVER:
			_fx.beam(from, _boss.core_position() + Vector2(randf_range(-60, 60), randf_range(-70, 40)), color, 15.0 if in_window else 9.0)
			Sfx.play("strike_perfect" if perfect else "strike", randf_range(0.97, 1.04))
			if note.kind == ChartNote.Kind.COVER:
				_covered(note)
		ChartNote.Kind.HEAVY:
			_fx.beam(from, _boss.core_position(), color, 30.0, 0.3)
			_fx.sparks(_boss.core_position(), color, 14, 700.0)
			Sfx.play("heavy")
			shake(0.25)
			_rumble(note.player, 0.2, 0.5, 0.1)
		ChartNote.Kind.DRILL:
			Sfx.play("strike")
		ChartNote.Kind.FINISHER:
			_fx.beam(from, _boss.core_position(), Palette.STATIC, 12.0)
			Sfx.play("strike", 0.7)
		ChartNote.Kind.TWIN_FINISHER:
			_fx.beam(from, _boss.core_position(), Palette.hot(Palette.WINDOW, 2.2), 70.0, 0.5)
			Sfx.play("finisher")
			shake(0.8)


func _warden_hit(note: ChartNote, perfect: bool) -> void:
	var guard := _operatives.weapon_position(note.player)
	var parried := _sim.link.acts_as_parry(note) and note.judgement <= Judgement.GREAT
	match note.kind:
		ChartNote.Kind.BLOCK, ChartNote.Kind.PARRY:
			if parried:
				_fx.ring(guard, Palette.hot(Palette.WARDEN.lightened(0.4), 2.0), 30.0, 96.0, 0.32, 8.0)
				Sfx.play("parry", 1.0 if perfect else 0.94)
				_rumble(note.player, 0.6, 0.2, 0.09)
			else:
				_fx.ring(guard, Palette.hot(Palette.WARDEN, 1.3), 24.0, 66.0, 0.22, 6.0)
				Sfx.play("block", randf_range(0.97, 1.03))
		ChartNote.Kind.CATCH:
			Sfx.play("block", 1.2)
		ChartNote.Kind.THROW:
			_fx.beam(guard, _boss.core_position(), Palette.hot(Palette.WARDEN, 2.0), 24.0, 0.3)
			_fx.word("+CHARGE", _operatives.ring_at + Vector2(0, 116), Palette.hot(Palette.STRIKER, 1.4), 18.0, 0.6, 10.0, &"charge")
			Sfx.play("redirect")
		ChartNote.Kind.COVER:
			_covered(note)
		ChartNote.Kind.BRACE:
			Sfx.play("block", 0.8)
		ChartNote.Kind.TWIN_FINISHER:
			_fx.beam(guard, _boss.core_position(), Palette.hot(Palette.WARDEN.lightened(0.3), 2.2), 70.0, 0.5)
			Sfx.play("finisher", 1.1)
			shake(0.8)


func _covered(note: ChartNote) -> void:
	var partner := 1 - note.player
	var saved := _highways[partner].receptor(note.lane)
	_fx.beam(_operatives.weapon_position(note.player), saved, Palette.hot(Palette.role(note.role), 1.8), 16.0, 0.3)
	_fx.ring(saved, Palette.hot(Palette.role(note.role), 1.8), 70.0, 34.0, 0.3)
	Sfx.play("cover")


func _on_note_missed(note: ChartNote) -> void:
	var road := _highways[note.player]
	_judgement_word(road, "MISS", Palette.JUDGEMENTS[Judgement.MISS], 0.0)
	if note.role == Role.STRIKER:
		Sfx.play("miss")


## Written below the buttons, never on the lanes, where it would hide the next note.
## EARLY goes on the left of the word and LATE on the right.
func _judgement_word(road: Highway, text: String, color: Color, error: float) -> void:
	var at := road.judgement_at()
	_fx.word(text, at, Palette.hot(color, 1.2), 26.0, 0.5, 0.0, StringName("judgement%d" % road.player))
	var side := signf(error)
	_fx.word("" if error == 0.0 else ("LATE" if side > 0.0 else "EARLY"), at + Vector2(130.0 * side, 0.0), Palette.DIM.lightened(0.2), 16.0, 0.5, 0.0,
			StringName("error%d" % road.player))


# --- holds

func _on_hold_ticked(note: ChartNote) -> void:
	var at := _highways[note.player].receptor(note.lane)
	var color := Palette.RESONANCE if note.kind == ChartNote.Kind.RESONANCE else Palette.role(note.role)
	_fx.sparks(at, Palette.hot(color, 1.8), 7, 480.0, Vector2.UP, 0.8)
	if note.kind == ChartNote.Kind.DRILL:
		_rumble(note.player, 0.4, 0.0, 0.08)
	if Settings.reduced_flashing:
		return  # a beam or a bolt on every half beat is up to six flashes a second
	if note.kind == ChartNote.Kind.DRILL:
		_fx.beam(_operatives.weapon_position(note.player), _boss.core_position(), Palette.hot(Palette.STRIKER, 1.7), 12.0, 0.2)
	elif note.kind == ChartNote.Kind.BRACE:
		var guard := _operatives.weapon_position(note.player)
		_fx.beam(_boss.core_position(), guard, Palette.hot(_boss.accent, 1.8), 22.0, 0.24)
		_fx.sparks(guard, Palette.hot(Palette.WARDEN, 1.8), 8, 520.0)
	elif note.role == Role.STRIKER and note.linked.state == ChartNote.State.HOLDING:
		_fx.lightning(_highways[0].receptor(note.lane if note.player == 0 else note.linked.lane),
				_highways[1].receptor(note.lane if note.player == 1 else note.linked.lane), Palette.hot(Palette.RESONANCE, 1.8), 6.0, 0.26)


func _on_hold_finished(note: ChartNote) -> void:
	var at := _highways[note.player].receptor(note.lane)
	_fx.ring(at, Palette.hot(Palette.role(note.role), 1.8), 30.0, 96.0, 0.35)


func _on_hold_dropped(note: ChartNote) -> void:
	_judgement_word(_highways[note.player], "DROPPED", Palette.DANGER, 0.0)
	Sfx.play("miss")


# --- the link

func _on_window_opened(_tier: int) -> void:
	_hud.announce("WINDOW OPEN", Palette.WINDOW, 40.0, 0.6)
	Sfx.play("window_open")
	_fx.ring(_boss.core_position(), Palette.hot(Palette.WINDOW, 2.0), 40.0, 170.0, 0.4, 12.0)
	_split = 0.6


func _on_window_raised(tier: int) -> void:
	_hud.announce("WINDOW X%d" % int(LinkSystem.TIER_MULTIPLIER[tier]), Palette.WINDOW, 44.0, 0.55)
	Sfx.play("window_up", 0.94 + 0.12 * (tier - 1))
	_fx.ring(_boss.core_position(), Palette.hot(Palette.WINDOW, 2.0), 40.0, 170.0, 0.4, 10.0)


func _on_window_cleared(tier: int, player: int) -> void:
	var from := _operatives.weapon_position(player)
	_fx.beam(from, _boss.core_position(), Palette.hot(Palette.WINDOW, 2.4), 52.0, 0.42)
	_fx.sparks(_boss.core_position(), Palette.hot(Palette.WINDOW, 2.0), 46, 1100.0)
	_fx.ring(_boss.core_position(), Palette.hot(Color.WHITE, 2.0), 50.0, 330.0, 0.5, 18.0)
	_hud.announce("FINISHER X%d" % int(LinkSystem.TIER_MULTIPLIER[tier]), Palette.WINDOW, 50.0, 0.9)
	Sfx.play("finisher")
	shake(0.4 + 0.2 * tier)
	_split = 1.0
	_white = maxf(_white, 0.012 * tier)
	_rumble(player, 0.5, 0.9, 0.2)


func _on_window_collapsed(player: int) -> void:
	_highways[player].show_collapse()
	_hud.announce("WINDOW LOST", Palette.DANGER, 40.0, 0.8)
	Sfx.play("collapse")
	shake(0.35)


func _on_charge_filled() -> void:
	if not _sim.link.is_breaker_ready():
		return
	_hud.announce("BREAKER READY", Palette.STRIKER.lightened(0.4), 38.0, 0.9)
	Sfx.play("charge_full")
	_fx.ring(_operatives.ring_at, Palette.hot(Palette.STRIKER, 2.0), 60.0, 170.0, 0.5, 10.0)


func _on_breaker_fired(player: int) -> void:
	_fx.beam(_operatives.weapon_position(player), _boss.core_position(), Palette.hot(Color.WHITE, 2.4), 80.0, 0.5)
	_fx.sparks(_boss.core_position(), Palette.hot(Palette.STRIKER, 2.2), 70, 1300.0)
	for size: float in [180.0, 300.0, 440.0]:
		_fx.ring(_boss.core_position(), Palette.hot(Palette.STRIKER.lightened(0.3), 2.0), 40.0, size, 0.6, 14.0)
	_hud.announce("STAGGERED: PARRY EVERYTHING", Palette.WARDEN.lightened(0.3), 34.0, 1.6, Hud.Weight.ORDER)
	Sfx.play("breaker")
	Sfx.play("stagger")
	shake(1.0)
	_white = 0.06
	_glitch = maxf(_glitch, 0.3)
	_rumble(player, 0.8, 1.0, 0.35)


func _on_team_hurt(amount: float, note: ChartNote) -> void:
	var strength := clampf(amount / 8.0, 0.2, 1.0)
	if note != null:
		var player := note.player if note.player >= 0 else _sim.roles.player_for(note.role, note.beat)
		_highways[player].show_hurt(strength)
		_fx.beam(_boss.head_position(), _operatives.weapon_position(player), Palette.hot(Palette.DANGER, 1.8), 26.0 * strength, 0.3)
		_rumble(player, 0.4, strength, 0.18)
	Sfx.play("hurt", randf_range(0.94, 1.04), linear_to_db(0.5 + 0.5 * strength))
	shake(0.3 * strength)
	_split = maxf(_split, 0.5 * strength)


func _on_lane_jammed(role: int, lane: int, _until: float) -> void:
	var player := _sim.roles.player_for(role, _clock.song_beat)
	var at := _highways[player].receptor(lane)
	_fx.word("JAMMED", at - Vector2(0, 66), Palette.STATIC.lightened(0.4), 20.0, 1.1, 10.0)
	_fx.sparks(at, Palette.STATIC.lightened(0.3), 20, 500.0)
	Sfx.play("jam")


func _on_drill_knocked(note: ChartNote) -> void:
	_judgement_word(_highways[note.player], "KNOCKED LOOSE", Palette.STATIC.lightened(0.4), 0.0)


func _on_twin_struck(_beat: float) -> void:
	for player in 2:
		var road := _highways[player]
		var from := road.twin_from()
		var to := _operatives.ring_at + Vector2(-90.0 if player == 0 else 90.0, 10.0)
		_fx.lightning(from, to, Palette.hot(Color.WHITE.lerp(Palette.role(_sim.roles.role_now(player)), 0.45), 1.6), 3.0, 0.16)
	Sfx.play("twin", randf_range(0.95, 1.08))


func _on_resonance_joined(_note: ChartNote) -> void:
	_hud.announce("HOLD IT", Palette.RESONANCE, 40.0, 0.9)


func _on_resonance_started(in_sync: bool) -> void:
	_hud.announce("RESONANCE" if not in_sync else "PERFECT RESONANCE", Palette.RESONANCE, 46.0, 1.3)
	Sfx.play("resonance")
	for player in 2:
		_fx.ring(_operatives.weapon_position(player), Palette.hot(Palette.RESONANCE, 2.0), 30.0, 120.0, 0.5, 10.0)
	_split = 0.8


func _on_resonance_broken(player: int) -> void:
	var was_both := _let_go_by == 1 - player and _time - _let_go_at < 0.4
	_let_go_by = player
	_let_go_at = _time
	var who := "YOU BOTH" if was_both else _inputs[player].scheme.short_name(player)
	_hud.announce("%s LET GO" % who, Palette.DANGER, 36.0, 1.0)
	Sfx.play("resonance_break")


# --- the boss

func _on_core_exposed() -> void:
	_hud.announce("CORE EXPOSED", Palette.WINDOW, 48.0, 1.4, Hud.Weight.ORDER)
	Sfx.play("core")
	shake(0.5)


func _on_boss_killed() -> void:
	_white = 0.12
	_glitch = 0.5
	shake(1.4)
	_hud.announce("TWIN STRIKE", Palette.WINDOW, 70.0, 1.6, Hud.Weight.SWAP)
	get_tree().create_timer(Boss.COLLAPSE_AT).timeout.connect(func() -> void:
		Sfx.play("boss_die")
		_white = 0.45
		shake(2.0)
		for i in 4:
			_fx.sparks(_boss.core_position(), Palette.hot(Palette.WINDOW, 2.2), 80, 1500.0)
			_fx.ring(_boss.core_position(), Palette.hot(Color.WHITE, 2.0), 40.0, 260.0 + 220.0 * i, 0.9, 22.0))


func boss_survived() -> void:
	_hud.announce("IT'S STILL RUNNING", Palette.DANGER, 52.0, 2.6, Hud.Weight.SWAP)
	Sfx.play("roar")
	shake(0.8)


func _on_severed() -> void:
	Sfx.play("severed")
	shake(1.2)
	_glitch = 1.0
	_siren_on = false
	create_tween().tween_property(self, "_grey", 0.75, 1.2)


# --- swaps

func _on_swap_warned(swap: RoleSwap) -> void:
	match swap.kind:
		RoleSwap.Kind.EMERGENCY:
			_siren_on = true
			_glitch = 1.0
			_hud.announce("EMERGENCY SWAP", Palette.DANGER, 54.0, _clock.sec_per_beat * swap.warn, Hud.Weight.SWAP)
			Sfx.play("siren")
			for player in 2:
				_rumble(player, 0.7, 0.7, 0.5)
		RoleSwap.Kind.TACTICAL:
			_hud.announce("TACTICAL SWAP", Palette.SAFE, 44.0, 0.9, Hud.Weight.SWAP)
			Sfx.play("warning", 1.12)
		_:
			if swap.warn > 4.0:
				_hud.announce("ROLE SWAP COMING", Palette.TEXT, 40.0, minf(1.6, (swap.warn - 4.0) * _clock.sec_per_beat), Hud.Weight.SWAP)
			Sfx.play("warning")


func _on_swap_counted(swap: RoleSwap, beats_left: int) -> void:
	if swap.kind == RoleSwap.Kind.EMERGENCY:
		return
	if _hud.is_quiet():  # each player's name plate counts too, so nothing important gets pushed aside
		_hud.announce(str(beats_left), Palette.TEXT, 62.0, _clock.sec_per_beat * 0.9)
	Sfx.play("count", 1.0 + 0.06 * (4 - beats_left))


func _on_swapped(swap: RoleSwap) -> void:
	_siren_on = false
	_hud.announce_over("SWAP", Color.WHITE, 72.0, 0.55)
	Sfx.play("swap")
	_split = 1.0
	if swap.kind == RoleSwap.Kind.EMERGENCY:
		_glitch = 0.8
	shake(0.55)
	for player in 2:
		var road := _highways[player]
		var color := Palette.role(_sim.roles.role_at(player, swap.beat))
		for lane in 4 if road.wants_rings() else 0:
			_fx.ring(road.receptor(lane), Palette.hot(color, 1.8), 24.0, 96.0, 0.4)
		_rumble(player, 0.5, 0.3, 0.12)


func _on_link_refused(player: int, reason: String) -> void:
	var at := Vector2(Hud.MARGIN_X[player], 800.0)
	_fx.word(reason, Vector2(clampf(at.x, 120.0, 1800.0), at.y), Palette.DIM.lightened(0.2), 14.0, 0.9, 12.0)
	Sfx.play("wrong")


## The machine clears its throat as it wakes up, and roars at the start of the last two phases.
func _on_beat(beat: int) -> void:
	if beat == 4:
		Sfx.play("roar", 0.9)
		shake(0.3)
	for phase in _sim.chart.phases:
		if beat > 16 and is_equal_approx(phase.beat + 1.0, beat):  # a beat late: most phases start with a swap
			_hud.announce(phase.name, Palette.TEXT, 46.0, 1.4)
