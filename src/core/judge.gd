class_name Judge
extends Node
## Matches button presses to notes and decides Perfect, Great, Good or Miss.
## It knows nothing about damage or score: it only announces what happened.

signal note_hit(note: ChartNote)
signal note_missed(note: ChartNote)
signal note_voided(note: ChartNote)              ## taken off the table, nobody's fault
signal hold_ticked(note: ChartNote)              ## every half beat while a hold is held
signal hold_finished(note: ChartNote)
signal hold_dropped(note: ChartNote)             ## the player let go too early
signal pressed_nothing(player: int, role: int, lane: int)
signal wrong_stance(player: int)                 ## used the other role's buttons

const TICK := 0.5                                ## beats between hold ticks
const RELEASE_SLACK := 0.3                       ## beats before the end where letting go is fine...
const RELEASE_SLACK_TIME := 0.14                 ## ...and at least this many seconds
const FINISHER_LENIENCY := 1.5                   ## the very last note of a fight is a big moment, not a trap
const STANCE_GRACE := 1.5                        ## beats after a swap before the wrong buttons are pointed out

var _spawner: NoteSpawner
var _roles: RoleManager
var _link: LinkSystem
var _sec_per_beat: float = 0.5
var _time: float = 0.0


func setup(chart: Chart, spawner: NoteSpawner, roles: RoleManager, link: LinkSystem) -> void:
	_sec_per_beat = chart.sec_per_beat
	_spawner = spawner
	_roles = roles
	_link = link


## Seconds either side of the beat in which this note can still be hit.
func reach(note: ChartNote) -> float:
	return Judgement.WINDOWS[Judgement.GOOD] * leniency(note)


func leniency(note: ChartNote) -> float:
	if note.kind == ChartNote.Kind.TWIN_FINISHER:
		return FINISHER_LENIENCY
	return _link.leniency_for(note)


## `role` can be Role.EITHER. Then the press is for this player's closest note in that lane, whichever role it
## belongs to. So a late press for the last note before a swap still counts for that note, and a press after the
## swap is for the new role. The rest after every swap is longer than two presses can reach, so it's never both.
func press(player: int, role: int, lane: int, time: float) -> void:
	var note := _find_target(player, role, lane, time)
	if note == null:
		var beat := time / _sec_per_beat
		if role == Role.EITHER:
			pressed_nothing.emit(player, _roles.role_at(player, beat), lane)
			return
		var close := [beat, beat - STANCE_GRACE, beat + 1.0]  # around a swap both sets of buttons are fine
		if close.all(func(at: float) -> bool: return _roles.role_at(player, at) != role):
			wrong_stance.emit(player)
		else:
			pressed_nothing.emit(player, role, lane)
		return
	note.player = player
	note.error = time - note.time
	note.judgement = Judgement.from_error(note.error, leniency(note))
	note.judged_at = time
	if note.is_hold():
		note.state = ChartNote.State.HOLDING
		note.next_tick = note.beat + TICK
	else:
		note.state = ChartNote.State.DONE
	note_hit.emit(note)


func release(player: int, role: int, lane: int, time: float) -> void:
	for note in _spawner.live:
		if note.state == ChartNote.State.HOLDING and note.player == player and _is_role(note, role) and note.lane == lane:
			if time / _sec_per_beat >= note.end_beat() - maxf(RELEASE_SLACK, RELEASE_SLACK_TIME / _sec_per_beat):
				_finish_hold(note)
			else:
				note.state = ChartNote.State.MISSED
				note.judged_at = time
				hold_dropped.emit(note)
			return


func miss(note: ChartNote) -> void:
	note.state = ChartNote.State.MISSED
	note.player = _roles.player_for(note.role, note.beat)
	note.judgement = Judgement.MISS
	note.judged_at = _time
	note_missed.emit(note)


func copy_from(other: Judge) -> void:
	_time = other._time


func is_last_hit_due(player: int, time: float) -> bool:
	return _spawner.live.any(func(note: ChartNote) -> bool:
		return note.kind == ChartNote.Kind.TWIN_FINISHER and note.state == ChartNote.State.PENDING \
				and absf(time - note.time) <= reach(note) and _roles.player_for(note.role, note.beat) == player)


## Takes a note out of play without blaming anyone.
func void_note(note: ChartNote) -> void:
	if not note.is_settled():
		note.state = ChartNote.State.VOID
		note.judged_at = _time
		note_voided.emit(note)


func update(time: float) -> void:
	_time = time
	var beat := time / _sec_per_beat
	# Handlers can void other notes while we loop, so work on a copy.
	for note: ChartNote in _spawner.live.duplicate():
		if note.state == ChartNote.State.PENDING:
			if note.jammed:
				if time >= note.time:
					void_note(note)
			elif time > note.time + reach(note):
				miss(note)
		elif note.state == ChartNote.State.HOLDING:
			while note.state == ChartNote.State.HOLDING and note.next_tick <= beat and note.next_tick <= note.end_beat():
				note.next_tick += TICK
				hold_ticked.emit(note)
			if note.state == ChartNote.State.HOLDING and beat >= note.end_beat():
				_finish_hold(note)


func _finish_hold(note: ChartNote) -> void:
	while note.next_tick <= note.end_beat():
		note.next_tick += TICK
		hold_ticked.emit(note)
	note.state = ChartNote.State.DONE
	hold_finished.emit(note)


static func _is_role(note: ChartNote, role: int) -> bool:
	return role == Role.EITHER or note.role == role


## The open note this press was closest to. If it were the earliest one, then after one missed note in a fast
## run, every press would count for the note before it.
func _find_target(player: int, role: int, lane: int, time: float) -> ChartNote:
	var closest: ChartNote = null
	for note in _spawner.live:
		if note.state != ChartNote.State.PENDING or note.jammed:
			continue
		if note.kind == ChartNote.Kind.THROW and note.linked.state != ChartNote.State.DONE:
			continue  # nothing to throw yet
		# Any button lands the last hit of the fight.
		if note.kind != ChartNote.Kind.TWIN_FINISHER and (not _is_role(note, role) or note.lane != lane):
			continue
		var gap := absf(time - note.time)
		if gap <= reach(note) and (closest == null or gap < absf(time - closest.time)) and _roles.player_for(note.role, note.beat) == player:
			closest = note
	return closest
