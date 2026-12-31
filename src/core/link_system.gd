class_name LinkSystem
extends Node
## Everything the two players share: Windows, Charge, Pressure, Integrity, Resonance, jams, and
## the boss's health. This is where one player's hit or miss changes the other player's game.
##
## It listens to the Judge and turns "this note was hit" into consequences. All of the balance
## numbers are the constants below. docs/DESIGN.md explains the reason behind each rule.

signal window_opened(tier: int)
signal window_raised(tier: int)
signal window_cleared(tier: int, player: int)
signal window_collapsed(player: int)
signal window_faded
signal charge_changed(value: float)
signal charge_filled
signal breaker_fired(player: int)
signal stagger_ended
signal integrity_changed(value: float)
signal team_hurt(amount: float, note: ChartNote)
signal pressure_changed(value: int)
signal boss_hit(amount: float, note: ChartNote)
signal core_exposed
signal boss_killed
signal resonance_joined(note: ChartNote)          ## both players are holding
signal resonance_started(in_sync: bool)           ## both held to the end
signal resonance_broken(player: int)
signal resonance_ended
signal lane_jammed(role: int, lane: int, until: float)
signal drill_knocked(note: ChartNote)             ## the Warden dropped a beam and it hit the Striker
signal twin_struck(beat: float)
signal severed
signal notes_excused(notes: Array[ChartNote])       ## a tactical swap took these away. Nobody could have played them

# --- damage to the boss
const STRIKE_DAMAGE := 10.0
const HEAVY_DAMAGE := 25.0
const HEAVY_ARMOURED := 10.0      ## a Heavy with no Window open
const DRILL_TICK := 6.0
const FINISHER_DAMAGE := 60.0
const FINISHER_SEALED := 10.0
const COVER_DAMAGE := 5.0
const REDIRECT_DAMAGE := 20.0
const BREAKER_DAMAGE := 120.0
const TIER_MULTIPLIER: Array[float] = [1.0, 2.0, 3.0, 4.0]
const RESONANCE_DAMAGE := 1.5
const CORE_THRESHOLD := 0.12      ## share of boss health where the core is exposed
const TWIN_FINISHER_SHARE := 0.06 ## share of boss health each half of the last hit removes

# --- charge
const CHARGE_MAX := 100.0
const CHARGE_STRIKE := 3.0
const CHARGE_HEAVY := 6.0
const CHARGE_TICK := 1.0
const CHARGE_FINISHER := 5.0      ## only when it lands in a Window
const CHARGE_REDIRECT := 10.0
const STAGGER_BEATS := 8.0
const STAGGER_LENIENCY := 1.35
const STAGGER_ARMOUR := 0.5       ## incoming damage while the boss is staggered
const PROMOTED_WINDOW := 4.0      ## length of a Window opened by a Block during a stagger

# --- damage to the team
const INTEGRITY_MAX := 100.0
const HURT := {
	ChartNote.Kind.BLOCK: 5.0,
	ChartNote.Kind.PARRY: 7.0,
	ChartNote.Kind.CATCH: 5.0,
	ChartNote.Kind.THROW: 5.0,
	ChartNote.Kind.COVER: 4.0,
}
const BEAM_TICK := 2.0            ## every half beat that a beam is not held back
const COLLAPSE_HURT := 4.0
const JAMMED_ATTACK := 0.5        ## share of the damage from an attack in a jammed lane
const PRESSURE_MAX := 3
const PRESSURE_STEP := 0.3
const HEAL_PERFECT_PARRY := 1.0
const HEAL_FINISHER := 4.0
const HEAL_RESONANCE := 15.0

# --- shared states
const TIER_MAX := 3
const WINDOW_GRACE := 0.3         ## beats a Window lingers, so a slightly late last hit still counts
const JAM_BEATS := 4.0
const RESONANCE_BEATS := 16.0
const RESONANCE_SCORE := 2.0
const SYNC_LIMIT := 0.05          ## seconds between two presses that count as in sync

var no_fail: bool = false
var can_sever: bool = true        ## online: only the fight that knows every press may decide that it is lost
var last_hit_share: float = TWIN_FINISHER_SHARE

var beat: float = 0.0
var boss_hp: float = 1.0
var boss_hp_max: float = 1.0
var overkill: float = 0.0         ## damage dealt after the boss was already down to its last point
var integrity: float = INTEGRITY_MAX
var pressure: int = 0
var charge: float = 0.0
var window_tier: int = 0          ## 0 is closed
var window_start: float = 0.0
var window_end: float = 0.0
var stagger_from: float = -1.0
var stagger_until: float = -1.0
var resonance_until: float = -1.0
var jam_until: Array[Array] = [[-1.0, -1.0, -1.0, -1.0], [-1.0, -1.0, -1.0, -1.0]]  ## [role][lane]
var is_severed: bool = false
var is_boss_dead: bool = false

var _notes: Array[ChartNote] = []
var _judge: Judge
var _spawner: NoteSpawner
var _roles: RoleManager
var _beams: Array[Dictionary] = []   ## beams nobody is holding back: { next, end, note }
var _shaken_at: float = -1.0         ## beat of the last charted swap
var _core_announced: bool = false
var _last_heavy: float = -1.0        ## beat of the last Heavy in the song
var _tier_beat: float = -1.0         ## beat of the last Parry that changed the Window...
var _tier_before: int = 0            ## ...the tier before it did...
var _tier_until: float = -1.0        ## ...and the beat it keeps the Window open until


func setup(chart: Chart, judge: Judge, spawner: NoteSpawner, roles: RoleManager) -> void:
	boss_hp_max = chart.boss_hp
	boss_hp = chart.boss_hp
	_notes = chart.notes
	_judge = judge
	_spawner = spawner
	_roles = roles
	for note in chart.notes:
		if note.kind == ChartNote.Kind.HEAVY:
			_last_heavy = note.beat
	judge.note_hit.connect(_on_note_hit)
	judge.note_missed.connect(_on_note_missed)
	judge.note_voided.connect(_on_note_voided)
	judge.hold_ticked.connect(_on_hold_ticked)
	judge.hold_finished.connect(_on_hold_finished)
	judge.hold_dropped.connect(_on_hold_dropped)
	roles.swapped.connect(_on_swapped)


## Beams remember their note, so they need the same note in this fight's own chart.
func copy_from(other: LinkSystem, notes: Array[ChartNote]) -> void:
	beat = other.beat
	boss_hp = other.boss_hp
	boss_hp_max = other.boss_hp_max
	overkill = other.overkill
	integrity = other.integrity
	pressure = other.pressure
	charge = other.charge
	window_tier = other.window_tier
	window_start = other.window_start
	window_end = other.window_end
	stagger_from = other.stagger_from
	stagger_until = other.stagger_until
	resonance_until = other.resonance_until
	is_severed = other.is_severed
	is_boss_dead = other.is_boss_dead
	_shaken_at = other._shaken_at
	_core_announced = other._core_announced
	_last_heavy = other._last_heavy
	_tier_beat = other._tier_beat
	_tier_before = other._tier_before
	_tier_until = other._tier_until
	for role in 2:
		jam_until[role].assign(other.jam_until[role])
	_beams.clear()
	for beam in other._beams:
		var twin := beam.duplicate()
		twin.note = notes[other._notes.find(beam.note)]
		_beams.append(twin)


# --- questions the highways, the HUD and the Judge ask

func is_window_open() -> bool:
	return window_tier > 0


## The stagger starts just after the Breaker's own beat. A Block on that same beat is still a Block,
## no matter which of the two players was a few milliseconds faster.
func is_staggered(at_beat: float) -> bool:
	return at_beat > stagger_from + Chart.SAME_BEAT and at_beat < stagger_until


func is_resonating() -> bool:
	return beat < resonance_until


func is_core_exposed() -> bool:
	return boss_hp <= boss_hp_max * CORE_THRESHOLD


func leniency_for(note: ChartNote) -> float:
	return STAGGER_LENIENCY if note.role == Role.WARDEN and is_staggered(note.beat) else 1.0


## What a note will act as right now. While the boss is staggered every Block is a Parry.
func acts_as_parry(note: ChartNote) -> bool:
	return note.kind == ChartNote.Kind.PARRY or (note.kind == ChartNote.Kind.BLOCK and is_staggered(note.beat))


## Full Charge, and there is still a Heavy in the song to spend it on.
func is_breaker_ready() -> bool:
	return charge >= CHARGE_MAX and beat <= _last_heavy


## With full Charge, the next Heavy is a Breaker.
func is_breaker(note: ChartNote) -> bool:
	if note.kind != ChartNote.Kind.HEAVY or charge < CHARGE_MAX:
		return false
	for other in _spawner.live:
		if other.kind == ChartNote.Kind.HEAVY and other.state == ChartNote.State.PENDING:
			return other == note
	return false


func is_in_window(note: ChartNote) -> bool:
	return window_tier > 0 and note.beat >= window_start - 0.01 and note.beat < window_end


## The tier a hit on this note gets. A note on the same beat as the Parry that opened or raised the
## Window gets the Window as it was, or the result would depend on who was a few milliseconds faster.
func tier_for(note: ChartNote) -> int:
	if absf(note.beat - _tier_beat) < Chart.SAME_BEAT and window_tier > 0:
		return _tier_before
	return window_tier if is_in_window(note) else 0


func score_multiplier(note: ChartNote) -> float:
	var multiplier := TIER_MULTIPLIER[tier_for(note)] if note.role == Role.STRIKER else 1.0
	return multiplier * (RESONANCE_SCORE if note.beat < resonance_until - Chart.SAME_BEAT else 1.0)


func is_jammed(role: int, lane: int) -> bool:
	return beat < jam_until[role][lane]


# --- time passing

func update(now_beat: float) -> void:
	var was_staggered := is_staggered(beat)
	var was_resonating := is_resonating()
	beat = now_beat
	if window_tier > 0 and beat > window_end + WINDOW_GRACE:
		window_tier = 0
		window_faded.emit()
	if was_staggered and not is_staggered(beat):
		stagger_ended.emit()
	if was_resonating and not is_resonating():
		resonance_ended.emit()
	for beam in _beams:
		while beam.next <= beat and beam.next <= beam.end:
			beam.next += Judge.TICK
			_hurt_team(BEAM_TICK * beam.share, beam.note)
	_beams = _beams.filter(func(beam: Dictionary) -> bool: return beam.next <= beam.end)


## A tactical swap wipes the danger away, and clears the first beat after it so hands can move.
func on_tactical_swap(swap: RoleSwap) -> void:
	_set_pressure(0)
	var excused: Array[ChartNote] = []
	for note in _notes:  # not just the ones in play: the last of them may not be on screen yet
		if note.beat >= swap.beat - 0.01 and note.beat < swap.beat + _roles.rest_after_swap() - 0.01:
			for part: ChartNote in [note, note.linked]:
				if part != null and not part.is_settled() and not part in excused:
					excused.append(part)
	for note in excused:
		note.jammed = false  # an attack that never comes can't hurt
		_judge.void_note(note)
	notes_excused.emit(excused)


# --- hits

func _on_note_hit(note: ChartNote) -> void:
	var quality := Judgement.DAMAGE[note.judgement]
	match note.kind:
		ChartNote.Kind.STRIKE:
			_damage_boss(STRIKE_DAMAGE * quality * TIER_MULTIPLIER[tier_for(note)], note)
			_add_charge(CHARGE_STRIKE)
		ChartNote.Kind.HEAVY:
			if charge >= CHARGE_MAX:
				_fire_breaker(note)
			elif tier_for(note) > 0:
				_damage_boss(HEAVY_DAMAGE * quality * TIER_MULTIPLIER[tier_for(note)], note)
				_add_charge(CHARGE_HEAVY)
			else:
				_damage_boss(HEAVY_ARMOURED * quality, note)
				_add_charge(CHARGE_HEAVY)
		ChartNote.Kind.FINISHER:
			_land_finisher(note, quality)
		ChartNote.Kind.BLOCK, ChartNote.Kind.PARRY:
			if acts_as_parry(note) and note.judgement <= Judgement.GREAT:
				_open_window(note)
		ChartNote.Kind.THROW:
			_damage_boss(REDIRECT_DAMAGE * quality, note)
			_add_charge(CHARGE_REDIRECT)
		ChartNote.Kind.COVER:
			if note.role == Role.STRIKER:
				_damage_boss(COVER_DAMAGE * quality, note)
		ChartNote.Kind.RESONANCE:
			if note.linked.state == ChartNote.State.HOLDING:
				resonance_joined.emit(note)
		ChartNote.Kind.TWIN_FINISHER:
			_land_twin_finisher(note)
	if note.twin:
		_check_twin(note)


func _open_window(note: ChartNote) -> void:
	var length := note.length if note.length > 0.0 else PROMOTED_WINDOW
	_tier_until = note.beat + length if not _is_finisher_beat(note.beat) else -1.0
	if absf(note.beat - _tier_beat) >= Chart.SAME_BEAT:
		_tier_beat = note.beat
		_tier_before = window_tier if is_in_window(note) else 0
	if _is_finisher_beat(note.beat):
		pass  # the Finisher takes the Window as it is
	elif window_tier > 0:
		window_end = maxf(window_end, note.beat + length)
		if window_tier < TIER_MAX:
			window_tier += 1
			window_raised.emit(window_tier)
	else:
		window_tier = 1
		window_start = note.beat
		window_end = note.beat + length
		window_opened.emit(window_tier)
	if note.judgement == Judgement.PERFECT:
		_set_pressure(pressure - 1)
		_heal(HEAL_PERFECT_PARRY)


## A Parry on the same beat as a Finisher neither raises the Window before it nor opens a new one
## after it. Otherwise the result would depend on which player was a few milliseconds faster.
func _is_finisher_beat(at_beat: float) -> bool:
	return _spawner.live.any(func(other: ChartNote) -> bool:
		return other.kind == ChartNote.Kind.FINISHER and absf(other.beat - at_beat) < Chart.SAME_BEAT)


func _land_finisher(note: ChartNote, quality: float) -> void:
	if not is_in_window(note):
		_damage_boss(FINISHER_SEALED * quality, note)
		return
	var tier := window_tier
	_damage_boss(FINISHER_DAMAGE * quality * TIER_MULTIPLIER[tier], note)
	window_tier = 0
	_add_charge(CHARGE_FINISHER)
	_set_pressure(pressure - 1)
	_heal(HEAL_FINISHER)
	window_cleared.emit(tier, note.player)


func _fire_breaker(note: ChartNote) -> void:
	charge = 0.0
	charge_changed.emit(charge)
	stagger_from = note.beat
	stagger_until = note.beat + STAGGER_BEATS
	_damage_boss(BREAKER_DAMAGE, note)
	breaker_fired.emit(note.player)


func _land_twin_finisher(note: ChartNote) -> void:
	boss_hp = maxf(boss_hp - boss_hp_max * last_hit_share, 0.0)
	boss_hit.emit(boss_hp_max * TWIN_FINISHER_SHARE, note)
	if boss_hp <= 0.0 and not is_boss_dead:
		is_boss_dead = true
		boss_killed.emit()


## A Twin Strike needs every note on this beat, from both players.
func _check_twin(note: ChartNote) -> void:
	for other in _spawner.live:
		if absf(other.beat - note.beat) < Chart.SAME_BEAT and not other.landed():
			return
	twin_struck.emit(note.beat)


# --- misses

func _on_note_missed(note: ChartNote) -> void:
	if note.role == Role.STRIKER and tier_for(note) > 0:
		_collapse(note.player, note.beat)
	match note.kind:
		ChartNote.Kind.BLOCK, ChartNote.Kind.PARRY, ChartNote.Kind.THROW:
			_hurt_team(HURT[note.kind], note)
		ChartNote.Kind.CATCH:
			_hurt_team(HURT[note.kind], note)
			_judge.void_note(note.linked)
		ChartNote.Kind.COVER:
			if note.role == Role.WARDEN:
				_hurt_team(HURT[note.kind], note)
			_jam(Role.other(note.role), note.lane, note.beat)
		ChartNote.Kind.BRACE:
			_drop_beam(note)
		ChartNote.Kind.RESONANCE:
			_break_resonance(note)


## An attack in a jammed lane can't be blocked, so it only does part of its damage.
func _on_note_voided(note: ChartNote) -> void:
	if not note.jammed or note.role != Role.WARDEN:
		return
	if note.kind == ChartNote.Kind.BRACE:
		_drop_beam(note, JAMMED_ATTACK)
	elif HURT.has(note.kind) and not (note.kind == ChartNote.Kind.THROW and note.linked.state == ChartNote.State.VOID):
		_hurt_team(HURT[note.kind] * JAMMED_ATTACK, note)  # a Redirect is one attack, not two


# --- holds

func _on_hold_ticked(note: ChartNote) -> void:
	if note.kind == ChartNote.Kind.DRILL:
		_damage_boss(DRILL_TICK * _window_multiplier(note), note)
		_add_charge(CHARGE_TICK)


func _on_hold_finished(note: ChartNote) -> void:
	if note.kind == ChartNote.Kind.RESONANCE and note.linked.state == ChartNote.State.DONE:
		resonance_until = maxf(resonance_until, note.end_beat() + RESONANCE_BEATS)
		_set_pressure(0)
		_heal(HEAL_RESONANCE)
		resonance_started.emit(absf(note.error - note.linked.error) <= SYNC_LIMIT)


func _on_hold_dropped(note: ChartNote) -> void:
	match note.kind:
		ChartNote.Kind.DRILL:
			if is_in_window(note):
				_collapse(note.player, beat)
		ChartNote.Kind.BRACE:
			_drop_beam(note)
		ChartNote.Kind.RESONANCE:
			_break_resonance(note)


## Nobody is holding the beam back any more. It burns the team until it ends, and knocks a Drill loose.
func _drop_beam(brace: ChartNote, share: float = 1.0) -> void:
	_beams.append({ "share": share, "next": maxf(brace.next_tick, brace.beat + Judge.TICK), "end": brace.end_beat(), "note": brace })
	for note: ChartNote in _spawner.live.duplicate():
		if note.kind == ChartNote.Kind.DRILL and note.state == ChartNote.State.HOLDING:
			_judge.void_note(note)
			drill_knocked.emit(note)


func _break_resonance(note: ChartNote) -> void:
	resonance_broken.emit(note.player)
	if note.judgement == Judgement.MISS and note.linked.state == ChartNote.State.PENDING:
		_judge.miss(note.linked)  # neither of them caught it
	else:
		_judge.void_note(note.linked)


# --- shared state

func _on_swapped(swap: RoleSwap) -> void:
	if swap.kind == RoleSwap.Kind.TACTICAL:
		return
	# Jams belong to a lane of a role, so a charted swap shakes them loose.
	_shaken_at = swap.beat
	for role in 2:
		for lane in 4:
			jam_until[role][lane] = -1.0
	for note in _spawner.live:
		if note.state == ChartNote.State.PENDING:
			note.jammed = false


func _collapse(player: int, because_of: float) -> void:
	window_tier = 0
	_set_pressure(pressure + 1)
	window_collapsed.emit(player)
	_hurt_team(COLLAPSE_HURT, null)
	# In a fast song the next Parry can land before the game knows the note before it was missed.
	# That Parry opens a new Window, as it would have if it had come a moment later.
	if _tier_beat > because_of + Chart.SAME_BEAT and _tier_until > _tier_beat:
		window_tier = 1
		window_start = _tier_beat
		window_end = _tier_until
		_tier_before = 0
		window_opened.emit(window_tier)


func _jam(role: int, lane: int, from: float) -> void:
	if from < _shaken_at:
		return  # the swap came first, the news of this miss a moment later
	var until := from + JAM_BEATS
	jam_until[role][lane] = until
	for note in _spawner.live:
		var covered := note.role == role and note.lane == lane and note.beat > from + Chart.SAME_BEAT and note.beat <= until + Chart.SAME_BEAT
		if covered and note.state == ChartNote.State.PENDING and not note.is_shared():
			note.jammed = true
			if note.linked != null:  # half a Redirect is no use
				note.linked.jammed = true
	lane_jammed.emit(role, lane, until)


func _window_multiplier(note: ChartNote) -> float:
	return TIER_MULTIPLIER[window_tier] if is_in_window(note) else 1.0


func _damage_boss(amount: float, note: ChartNote) -> void:
	if is_boss_dead:
		return
	if (note.next_tick - Judge.TICK if note.is_hold() else note.beat) < resonance_until - Chart.SAME_BEAT:
		amount *= RESONANCE_DAMAGE
	# The boss can't die before the last note, so everybody gets the ending.
	overkill += maxf(0.0, amount - (boss_hp - 1.0))
	boss_hp = maxf(boss_hp - amount, 1.0)
	boss_hit.emit(amount, note)
	if is_core_exposed() and not _core_announced:
		_core_announced = true
		core_exposed.emit()


func _add_charge(amount: float) -> void:
	var before := charge
	charge = minf(charge + amount, CHARGE_MAX)
	charge_changed.emit(charge)
	if before < CHARGE_MAX and charge >= CHARGE_MAX:
		charge_filled.emit()


func _hurt_team(amount: float, note: ChartNote) -> void:
	if is_severed or is_boss_dead:
		return
	amount *= 1.0 + PRESSURE_STEP * pressure
	if is_staggered(beat):
		amount *= STAGGER_ARMOUR
	integrity = maxf(integrity - amount, 1.0 if no_fail else 0.0)
	team_hurt.emit(amount, note)
	integrity_changed.emit(integrity)
	if integrity <= 0.0 and can_sever:
		is_severed = true
		severed.emit()


func _heal(amount: float) -> void:
	if is_severed:
		return
	integrity = minf(integrity + amount, INTEGRITY_MAX)
	integrity_changed.emit(integrity)


func _set_pressure(value: int) -> void:
	value = clampi(value, 0, PRESSURE_MAX)
	if value != pressure:
		pressure = value
		pressure_changed.emit(pressure)
