class_name Battle
extends Node
## One song from start to finish. It connects the song clock, the players' buttons and the
## simulation, and decides when the fight is paused, lost or over.

enum State { PLAYING, PAUSED, SEVERED, OVER }

const STEMS := ["backing", "striker", "warden"]
const STEM_MUTED_DB := -26.0         ## a role's part of the music drops out when they miss...
const STEM_RETURN_SPEED := 14.0      ## ...and comes straight back on their next hit
const RESUME_COUNT := 3
const ADVICE := {                    ## what to tell a team that lost, by what hurt them most
	"attacks": "MOST DAMAGE: ATTACKS THE WARDEN MISSED",
	"windows": "MOST DAMAGE: WINDOWS THE STRIKER LOST",
	"beams": "MOST DAMAGE: BEAMS THAT WERE LET GO",
	"redirects": "MOST DAMAGE: REDIRECTS THAT WERE DROPPED",
	"covers": "MOST DAMAGE: PARTNERS LEFT UNCOVERED",
}

@export var pause_on_focus_loss: bool = true

var state: State = State.PLAYING
var chart: Chart
var boss: Boss

@onready var clock: BeatManager = $BeatManager
@onready var sim: BattleSim = $BattleSim
@onready var music: AudioStreamPlayer = $Music
@onready var feedback: Feedback = $Feedback
@onready var inputs: Array[PlayerInput] = [$Input1, $Input2]
@onready var backdrop: ColorRect = $Backdrop
@onready var stage: Node2D = $Stage
@onready var operatives: Operatives = $Stage/Operatives
@onready var highways: Array[Highway] = [$Stage/Highway1, $Stage/Highway2]
@onready var fx: FxLayer = $Stage/Fx
@onready var hud: Hud = $HudLayer/Hud
@onready var screen_fx: ColorRect = $ScreenLayer/ScreenFx
@onready var menu: BattleMenu = $MenuLayer/BattleMenu

var _count: int = 0                           ## goes up when a 3-2-1 begins or is called off, so an old one knows it is over
var _stream: AudioStreamSynchronized
var _stem_level: Array[float] = [1.0, 1.0]    ## per role
var _stem_wanted: Array[float] = [1.0, 1.0]
var _hurt_by := { "attacks": 0.0, "windows": 0.0, "beams": 0.0, "redirects": 0.0, "covers": 0.0 }
var _early: Array[Array] = []                 ## buttons pressed while the 3-2-1 was still counting: [player, role, lane, when]
var _lost_early: int = -1                     ## whose controls changed before the song had started


func _ready() -> void:
	chart = Chart.load_from(Session.song_path)
	chart.start_at_phase(Session.start_phase)
	sim.setup(chart, Settings.no_fail)
	for player in 2:
		inputs[player].player = player
		inputs[player].scheme = Session.schemes[player]
		highways[player].setup(player, sim, clock, inputs[player])
		inputs[player].button_pressed.connect(_on_button_pressed)
		inputs[player].button_released.connect(_on_button_released)
		inputs[player].link_pressed.connect(_on_link_pressed)
		sim.press_delays[player] = 0.0 if inputs[player].scheme.is_cpu() else Settings.press_delay_ms(player) / 1000.0
		if inputs[player].scheme.is_cpu():
			var skill: Dictionary = BotPlayer.SKILLS[Settings.cpu_skill]
			sim.add_bot(player, skill.jitter, skill.miss, randi())
	Session.scheme_changed.connect(_on_scheme_changed)
	boss = Boss.create(chart)
	stage.add_child(boss)
	stage.move_child(boss, 0)  # behind everything else on the stage
	boss.setup(sim, clock)
	operatives.setup(sim, clock)
	hud.setup(sim, clock, inputs, boss.accent)
	(backdrop.material as ShaderMaterial).set_shader_parameter("hall", chart.hall)
	feedback.setup(self)

	sim.judge.note_hit.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 1.0)
	sim.judge.note_missed.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 0.0)
	sim.judge.hold_dropped.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 0.0)
	sim.link.team_hurt.connect(_remember_damage)
	sim.link.severed.connect(_on_severed)
	menu.resume_pressed.connect(_resume)
	menu.retry_pressed.connect(func() -> void: Session.go_to(Session.BATTLE))
	menu.practice_pressed.connect(_practice)
	menu.quit_pressed.connect(_leave)

	_load_music()
	clock.song_ended.connect(_finish)
	await get_tree().create_timer(0.4).timeout  # let the scene settle before the clock starts
	clock.start(music, chart)
	if pause_on_focus_loss and not get_window().has_focus():
		_pause()
	if _lost_early >= 0:
		_on_scheme_changed(_lost_early)


func _process(delta: float) -> void:
	if state != State.PLAYING or not clock.is_running:
		return
	sim.step(clock.song_time)
	_mix_stems(delta)
	if clock.song_beat >= chart.total_beats - 1.0:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	var wants_pause := event.is_action_pressed("ui_cancel")
	if event is InputEventJoypadButton and event.is_pressed():
		wants_pause = (event as InputEventJoypadButton).button_index == JOY_BUTTON_START
	if event is InputEventJoypadButton and event.is_pressed() and state == State.PAUSED:
		Session.give_back(event.device)
	if wants_pause and _can_pause():
		_pause()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and pause_on_focus_loss and is_node_ready() and _can_pause():
		_pause()


## While the fight runs, and also while the 3-2-1 after a pause counts down. Not once the boss is beaten:
## leaving from the pause menu would throw the win away.
func _can_pause() -> bool:
	return (state == State.PLAYING and clock.is_running and not sim.link.is_boss_dead) or (state == State.PAUSED and not menu.visible)


# --- input

func _on_button_pressed(player: int, role: int, lane: int) -> void:
	if state == State.PLAYING and clock.is_running:
		sim.press(player, role, lane, clock.input_time(player))
	elif state == State.PAUSED and not menu.visible:
		_early.append([player, role, lane, Time.get_ticks_msec()])


func _on_button_released(player: int, role: int, lane: int) -> void:
	if state == State.PLAYING and clock.is_running:
		sim.release(player, role, lane, clock.input_time(player))


func _on_link_pressed(player: int) -> void:
	if state == State.PLAYING and clock.is_running:
		sim.press_link(player, clock.input_time(player))


## A gamepad was unplugged, or came back. Stop the fight before the missing buttons cost them anything.
func _on_scheme_changed(player: int) -> void:
	if _can_pause():
		_pause()
	elif state == State.PLAYING:
		_lost_early = player
	inputs[player].release_all()
	inputs[player].scheme = Session.schemes[player]
	if state == State.PAUSED:
		var has_pad := inputs[player].scheme.type == ControlScheme.Type.GAMEPAD
		menu.notice = "%s'S GAMEPAD IS BACK" % inputs[player].scheme.short_name(player) if has_pad \
				else "%s'S GAMEPAD IS GONE. PLUG IT BACK IN, OR CARRY ON WITH THE KEYBOARD" % inputs[player].scheme.short_name(player)


# --- music

## The three stems play as one stream, so they can never drift apart.
func _load_music() -> void:
	_stream = AudioStreamSynchronized.new()
	_stream.stream_count = STEMS.size()
	for i in STEMS.size():
		_stream.set_sync_stream(i, load(chart.stems[STEMS[i]]))
	music.stream = _stream


func _mix_stems(delta: float) -> void:
	for role in 2:
		if _stem_level[role] != _stem_wanted[role]:
			_stem_level[role] = move_toward(_stem_level[role], _stem_wanted[role], delta * STEM_RETURN_SPEED)
			_stream.set_sync_stream_volume(role + 1, lerpf(STEM_MUTED_DB, 0.0, _stem_level[role]))


# --- pausing and ending

func _pause() -> void:
	state = State.PAUSED
	_count += 1
	clock.set_paused(true)
	menu.show_pause()


func _resume() -> void:
	menu.hide()
	_count += 1
	var this_count := _count
	for count in range(RESUME_COUNT, 0, -1):
		hud.announce_over(str(count), Palette.TEXT, 80.0, clock.sec_per_beat)
		Sfx.play("count")
		# The song may have stopped anywhere in a beat. The last wait is as long as it takes to be in time with it.
		var beats := 1.0 if count > 1 else fposmod(clock.song_beat, 1.0)
		await get_tree().create_timer(beats * clock.sec_per_beat).timeout
		if this_count != _count:
			return
	if pause_on_focus_loss and not get_window().has_focus():
		_pause()
		return
	state = State.PLAYING
	# Holds that were let go during the pause are forgiven: only buttons held now matter from here on.
	clock.set_paused(false)
	for press: Array in _early:  # a note may come right after the count: whoever was a little early still means it
		if Time.get_ticks_msec() - press[3] <= 100 and inputs[press[0]].held[press[1]][press[2]]:
			sim.press(press[0], press[1], press[2], clock.input_time(press[0]))
	_early.clear()


func _leave() -> void:
	Session.opens_lobby = true
	Session.go_to(Session.TITLE)


func _on_severed() -> void:
	state = State.SEVERED
	clock.stop()
	var dying := create_tween().set_parallel()
	dying.tween_property(music, "pitch_scale", 0.05, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	dying.tween_property(music, "volume_db", -36.0, 1.5)
	await dying.finished
	music.stop()
	var worst: String = _hurt_by.keys().reduce(func(a: String, b: String) -> String: return a if _hurt_by[a] >= _hurt_by[b] else b)
	var reached := chart.phase_index_at(sim.beat)
	menu.show_severed(clampf(sim.beat / chart.total_beats, 0.0, 1.0), ADVICE[worst], chart.phases[reached].name if reached > Session.start_phase and chart.has_notes_before(reached) else "")


## Once more from the part of the song where they lost.
func _practice() -> void:
	Session.start_phase = chart.phase_index_at(sim.beat)
	Session.go_to(Session.BATTLE)


func _remember_damage(amount: float, note: ChartNote) -> void:
	var cause := "windows"
	if note != null:
		match note.kind:
			ChartNote.Kind.BRACE: cause = "beams"
			ChartNote.Kind.CATCH, ChartNote.Kind.THROW: cause = "redirects"
			ChartNote.Kind.COVER: cause = "covers"
			_: cause = "attacks"
	_hurt_by[cause] += amount


func _finish() -> void:
	if state == State.OVER or state == State.SEVERED:
		return
	state = State.OVER
	clock.stop()
	if not sim.link.is_boss_dead:
		feedback.boss_survived()
		await get_tree().create_timer(2.4).timeout
	Session.result = _summary()
	Session.go_to(Session.RESULTS)


func _summary() -> Dictionary:
	var score := sim.score
	var players := []
	for p in 2:
		var s := score.players[p]
		players.append({
			"score": s.score,
			"best_combo": s.best_combo,
			"counts": s.counts.duplicate(),
			"striker": score.accuracy(p, Role.STRIKER),
			"warden": score.accuracy(p, Role.WARDEN),
			"mastery": score.mastery(p),
			"error_ms": score.average_error_ms(p),
			"is_cpu": inputs[p].scheme.is_cpu(),
			"had_notes": [s.possible[Role.STRIKER] > 0, s.possible[Role.WARDEN] > 0],
		})
	return {
		"is_practice": chart.is_practice,
		"id": chart.id,
		"title": chart.title,
		"boss": chart.boss_name,
		"won": sim.link.is_boss_dead,
		"rank": score.rank(sim.link.is_boss_dead),
		"value": score.rank_value(),
		"cpu": BotPlayer.SKILLS[Settings.cpu_skill].title if Session.is_solo() else "",
		"link_score": score.link_score(),
		"parts": score.link_parts(),
		"best_link_combo": score.best_link_combo,
		"overkill": sim.link.overkill,
		"players": players,
		"no_fail": Settings.no_fail and not chart.is_lesson,  # nobody can lose the lesson anyway
	}
