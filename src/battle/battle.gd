class_name Battle
extends Node
## One song from start to finish. It connects the song clock, the players' buttons and the
## simulation, and decides when the fight is paused, lost or over.
##
## Online there is the same scene on both computers, and `fight` keeps the two together. Everything that is
## different then is in the last part of this file, or asks whether there is a `fight`.

enum State { PLAYING, PAUSED, SEVERED, OVER }

const STEMS := ["backing", "striker", "warden"]
const STEM_MUTED_DB := -26.0         ## a role's part of the music drops out when they miss...
const STEM_RETURN_SPEED := 14.0      ## ...and comes straight back on their next hit
const RESUME_COUNT := 3
const HICCUP := 1.0                  ## online: seconds without a word from the partner before the fight pauses
const TOO_LATE := 0.05               ## online: seconds that a song may start after the agreed moment
const TOGETHER := 0.015              ## online: seconds between the two songs that nobody notices...
const APART := 0.04                  ## ...and from here on the one that is ahead...
const WAIT_SPEED := 0.98             ## ...plays this much slower until they are together again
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
var fight: SharedFight               ## only online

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
var _no_fail: bool = false
var _lost_early: int = -1                     ## whose controls changed before the song had started
var _begins_at: int = -1                      ## online: my clock when the song has to start. -1 until the partner has loaded too
var _number: int = 0                          ## online: which fight this is, see _is_on()
var _waits_at_end: bool = false               ## online: the song is over here, but the partner takes long to get there
var _paused_early: bool = false               ## online: the partner paused before the song had started here
var _is_late: bool = false                    ## online: the song started after the agreed moment


func _enter_tree() -> void:
	if Settings.one_board:
		SharedBoard.put_into(self)


func _ready() -> void:
	chart = Chart.load_from(Session.song_path)
	chart.start_at_phase(Session.start_phase)
	_no_fail = Session.no_fail()
	sim.setup(chart, _no_fail)
	for player in 2:
		inputs[player].player = player
		inputs[player].scheme = Session.schemes[player]
		highways[player].setup(player, sim, clock, inputs[player])
		inputs[player].button_pressed.connect(_on_button_pressed)
		inputs[player].button_released.connect(_on_button_released)
		inputs[player].link_pressed.connect(_on_link_pressed)
		sim.press_delays[player] = 0.0 if not inputs[player].scheme.is_here() else Settings.press_delay_ms(player) / 1000.0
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
	if Settings.one_board:
		SharedBoard.arrange(self)

	sim.judge.note_hit.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 1.0)
	sim.judge.note_missed.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 0.0)
	sim.judge.hold_dropped.connect(func(note: ChartNote) -> void: _stem_wanted[note.role] = 0.0)
	sim.link.team_hurt.connect(_remember_damage)
	sim.link.severed.connect(_on_severed)
	menu.resume_pressed.connect(_resume)
	menu.retry_pressed.connect(func() -> void: _retry(Session.start_phase))
	menu.practice_pressed.connect(_practice)
	menu.quit_pressed.connect(_leave)

	_load_music()
	clock.song_ended.connect(_finish)
	if Online.is_linked():
		_go_online()
	await get_tree().create_timer(0.4).timeout  # let the scene settle before the clock starts
	if fight != null and not await _start_together():
		return
	clock.start(music, chart)
	if pause_on_focus_loss and not get_window().has_focus():
		_pause()
	if _lost_early >= 0:
		_on_scheme_changed(_lost_early)
	if _paused_early and state == State.PLAYING:
		_pause(true)
	if _is_late and state == State.PLAYING:
		_pause_to_get_together()


func _process(delta: float) -> void:
	if fight != null and _begins_at >= 0:
		_keep_together()
	if state != State.PLAYING or not clock.is_running:
		return
	if fight == null:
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
		if wants_pause and menu.visible:
			menu.carry_on()  # Start ends a pause the way it began
			get_viewport().set_input_as_handled()
			return
	if wants_pause and fight != null and state == State.PLAYING and not clock.is_running and Online.is_linked():
		_leave()  # still waiting for the partner to load
	if wants_pause and _waits_at_end and _is_on():
		_leave()  # the partner may have paused just before the end, and gone for a walk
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
		_press(player, role, lane)
	elif state == State.PAUSED and not menu.visible:
		_early.append([player, role, lane, Time.get_ticks_msec()])


func _press(player: int, role: int, lane: int) -> void:
	if fight != null:
		fight.press(role, lane, clock.input_time(player))
	else:
		sim.press(player, role, lane, clock.input_time(player))


func _on_button_released(player: int, role: int, lane: int) -> void:
	if state == State.PLAYING and clock.is_running and fight != null:
		fight.release(role, lane, clock.input_time(player))
	elif state == State.PLAYING and clock.is_running:
		sim.release(player, role, lane, clock.input_time(player))


func _on_link_pressed(player: int) -> void:
	if state == State.PLAYING and clock.is_running and fight != null:
		fight.press_link(clock.input_time(player))
	elif state == State.PLAYING and clock.is_running:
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

func _pause(by_partner: bool = false) -> void:
	state = State.PAUSED
	_count += 1
	clock.set_paused(true)
	music.pitch_scale = 1.0
	menu.show_pause()
	if fight != null:
		if not by_partner and _is_on():
			Online.tell_pause()
		menu.notice = "YOUR PARTNER PAUSED" if by_partner else "THE SONG GOES ON WHEN YOU BOTH CARRY ON"


func _resume() -> void:
	if fight != null:
		menu.show_waiting()
		if _is_on():
			Online.tell_ready(clock.song_time)
		return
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
	_carry_on()


func _carry_on() -> void:
	if pause_on_focus_loss and not get_window().has_focus():
		_pause()
		return
	state = State.PLAYING
	# Holds that were let go during the pause are forgiven: only buttons held now matter from here on.
	clock.set_paused(false)
	for press: Array in _early:  # a note may come right after the count: whoever was a little early still means it
		if Time.get_ticks_msec() - press[3] <= 100 and inputs[press[0]].is_held(press[1], press[2]):
			_press(press[0], press[1], press[2])
	_early.clear()


func _retry(from_phase: int) -> void:
	if fight != null and Online.is_linked():
		if _is_on():  # not when somebody presses the button twice
			Online.call_fight(from_phase)
		return
	Session.start_phase = from_phase
	Session.go_to(Session.BATTLE)


func _leave() -> void:
	if fight != null:
		if Online.is_linked():
			Online.call_lobby()
		else:
			Session.go_to(Session.TITLE)  # which says what happened
		return
	Session.opens_lobby = true
	Session.go_to(Session.TITLE)


func _on_severed() -> void:
	state = State.SEVERED
	menu.hide()
	_count += 1
	var this_count := _count
	clock.stop()
	var dying := create_tween().set_parallel()
	dying.tween_property(music, "pitch_scale", 0.05, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	dying.tween_property(music, "volume_db", -36.0, 1.5)
	await dying.finished
	music.stop()
	if this_count != _count:
		return
	var worst: String = _hurt_by.keys().reduce(func(a: String, b: String) -> String: return a if _hurt_by[a] >= _hurt_by[b] else b)
	var reached := chart.phase_index_at(sim.beat)
	menu.show_severed(clampf(sim.beat / chart.total_beats, 0.0, 1.0), ADVICE[worst], chart.phases[reached].name if reached > Session.start_phase and chart.has_notes_before(reached) else "")


## Once more from the part of the song where they lost.
func _practice() -> void:
	_retry(chart.phase_index_at(sim.beat))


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
	if fight != null and not await _hear_the_end():
		return
	if not (sim if fight == null else fight.truth).link.is_boss_dead:
		feedback.boss_survived()
		await get_tree().create_timer(2.4).timeout
	Session.result = _summary(sim if fight == null else fight.truth)
	Session.go_to(Session.RESULTS)


func _summary(of: BattleSim) -> Dictionary:
	var score := of.score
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
			"is_here": inputs[p].scheme.is_here(),
			"had_notes": [s.possible[Role.STRIKER] > 0, s.possible[Role.WARDEN] > 0],
		})
	return {
		"is_practice": chart.is_practice,
		"id": chart.id,
		"title": chart.title,
		"boss": chart.boss_name,
		"won": of.link.is_boss_dead,
		"rank": score.rank(of.link.is_boss_dead),
		"value": score.rank_value(),
		"cpu": BotPlayer.SKILLS[Settings.cpu_skill].title if Session.is_solo() else "",
		"link_score": score.link_score(),
		"parts": score.link_parts(),
		"best_link_combo": score.best_link_combo,
		"overkill": of.link.overkill,
		"players": players,
		"no_fail": _no_fail and not chart.is_lesson,  # nobody can lose the lesson anyway
		"is_online": fight != null,
	}


# --- online

func _go_online() -> void:
	fight = SharedFight.new()
	add_child(fight)
	_number = Online.fight_number()
	var me := Online.me()
	fight.press_delay = Settings.press_delay_ms(me) / 1000.0
	fight.setup(sim, me, _fresh_chart, _no_fail, _end_time())
	# The partner's buttons light up when they press them.
	sim.button_pressed.connect(_show_partner.bind(true))
	sim.button_released.connect(_show_partner.bind(false))
	Online.packet_came.connect(_on_packet)
	Online.song_came.connect(_on_partners_song)
	Online.pause_came.connect(_on_partner_paused)
	Online.ready_came.connect(func() -> void:
		if state == State.PAUSED:
			menu.notice = "YOUR PARTNER IS READY")
	Online.resumed.connect(_count_in_together)
	Online.ended.connect(_on_partner_gone)
	Online.begun.connect(func(at_usec: int) -> void: _begins_at = at_usec)


## False once the partner is gone, or when the next fight has been called: then this scene is only here until the
## screen is dark. Whatever it said now would be taken for a part of the next fight.
func _is_on() -> bool:
	return Online.is_linked() and Online.fight_number() == _number


## A copy of the chart as it is at the start of this fight.
func _fresh_chart() -> Chart:
	var fresh := Chart.load_from(Session.song_path)
	fresh.start_at_phase(Session.start_phase)
	return fresh


func _end_time() -> float:
	return (chart.total_beats - 1.0) * chart.sec_per_beat


func _show_partner(player: int, role: int, lane: int, down: bool) -> void:
	if player != Online.me():
		inputs[player].show_held(role, lane, down)


func _on_packet(packet: SharedFight.Packet) -> void:
	if not fight.receive(packet):
		Online.stop_nonsense()


## A computer that stutters for a moment plays its song later than the other one from then on. That costs nobody
## a hit, because every press counts by its own song, but the partner would be seen late.
func _on_partners_song(at_usec: int, song_time: float) -> void:
	if state != State.PLAYING or not clock.is_running:
		return
	var ahead := clock.song_time - _seconds_since(at_usec) - song_time
	if ahead > APART:
		music.pitch_scale = WAIT_SPEED
	elif ahead < TOGETHER:
		music.pitch_scale = 1.0


## Waits until both computers have loaded, and then for the moment they agreed on. Sound needs a while to get out
## of the speakers, so the music starts that much sooner. Returns false if this fight is off.
func _start_together() -> bool:
	if _is_on():
		Online.tell_loaded()
	var waited := 0.0
	while _begins_at < 0:
		if state != State.PLAYING:
			return false
		waited += get_process_delta_time()
		if waited > 1.0 and hud.is_quiet():
			hud.announce("WAITING FOR YOUR PARTNER", Palette.TEXT, 34.0, 1.2)
		await get_tree().process_frame
	var ahead := AudioServer.get_output_latency() + Settings.sound_delay_ms / 1000.0
	var starts := _begins_at - int(ahead * 1_000_000)
	_is_late = _seconds_since(starts) > TOO_LATE
	return await _wait_until(starts)


func _seconds_since(usec: int) -> float:
	return (Time.get_ticks_usec() - usec) / 1_000_000.0


## The message with the agreed moment came after that moment, so the partner's song is ahead of mine.
## The way out of a pause puts the two together again.
func _pause_to_get_together() -> void:
	_pause()
	menu.notice = "THE CONNECTION WAS SLOW. CARRY ON TO GET BACK IN TIME TOGETHER"


## Hits a moment much more exactly than a frame would. Returns false if something came in between.
func _wait_until(usec: int) -> bool:
	var this_count := _count
	while usec - Time.get_ticks_usec() > 20_000:
		await get_tree().process_frame
		if this_count != _count:
			return false
	OS.delay_usec(maxi(0, usec - Time.get_ticks_usec()))
	return true


## Every frame, also while the fight is paused or lost: the partner may still need my last presses.
func _keep_together() -> void:
	if not _is_on():
		return
	if state == State.PAUSED or (state == State.PLAYING and clock.is_running):
		fight.advance(clock.song_time)
	Online.send_fight(fight)
	if state == State.PLAYING and clock.is_running:
		Online.tell_song(clock.song_time)
	if fight.is_apart:
		Online.stop_apart()
	elif state == State.PLAYING and clock.is_running and _can_pause() and Online.quiet_for() > HICCUP:
		_pause()
		menu.notice = "THE CONNECTION IS SLOW. YOUR PARTNER CAN'T BE HEARD"


func _on_partner_paused() -> void:
	if not _is_on():
		return
	if state == State.OVER or state == State.SEVERED:
		Online.tell_ready(clock.song_time)  # nothing here to pause. The partner still has to get to the end
	elif not clock.is_running and state == State.PLAYING:
		_paused_early = true
	else:
		_pause(true)


## The 3-2-1 after a pause. It ends when the song has to be where it stopped here.
func _count_in_together(at_usec: int, song_time: float) -> void:
	if state != State.PAUSED:
		return
	menu.hide()
	_count += 1
	var goes_on := at_usec + int((clock.song_time - song_time) * 1_000_000)
	if _seconds_since(goes_on) > TOO_LATE:
		_pause_to_get_together()
		return
	for count in range(RESUME_COUNT, 0, -1):
		var beats := count - 1.0 + fposmod(clock.song_beat, 1.0)
		var due := goes_on - int(beats * clock.sec_per_beat * 1_000_000)
		if _seconds_since(due) > TOO_LATE:
			continue
		if not await _wait_until(due):
			return
		hud.announce_over(str(count), Palette.TEXT, 80.0, clock.sec_per_beat)
		Sfx.play("count")
	if await _wait_until(goes_on):
		_carry_on()


## The song is over here. The partner's last presses may still be on their way. Returns false if they never come.
func _hear_the_end() -> bool:
	fight.finish()
	if _is_on():
		Online.send_last(fight)
	var waited := 0.0
	while not fight.is_complete():
		if not _is_on():
			return false
		fight.advance(_end_time() + SharedFight.TICK)
		waited += get_process_delta_time()
		_waits_at_end = waited > 1.0
		if _waits_at_end and hud.is_quiet():
			hud.announce("WAITING FOR YOUR PARTNER", Palette.TEXT, 34.0, 1.2)
		await get_tree().process_frame
	_waits_at_end = false
	return not fight.truth.link.is_severed


func _on_partner_gone(message: String) -> void:
	if state == State.OVER and fight.is_complete():
		return  # the results are certain, and both have earned them
	if state == State.SEVERED and menu.visible:
		menu.show_stopped("LINK SEVERED", message)
		return
	state = State.OVER
	_count += 1
	if clock.is_running:
		clock.set_paused(true)
	menu.show_stopped("STOPPED", message)
