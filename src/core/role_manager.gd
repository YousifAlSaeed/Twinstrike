class_name RoleManager
extends Node
## Knows which player holds which role at any beat, past or future, and runs every kind of swap.
##
## Charts are written for roles. A swap never touches the notes: it only changes the answer to
## "who plays the Striker track at beat X?". Every other system asks that question here, which is
## why a swap can be added in the middle of a song without anything getting out of step.

signal swap_warned(swap: RoleSwap)
signal swap_counted(swap: RoleSwap, beats_left: int)
signal swapped(swap: RoleSwap)
signal link_called(player: int, beat: float)       ## one player asked for a tactical swap
signal link_refused(player: int, reason: String)

const TACTICAL_LEAD := 2.0        ## a tactical swap lands on the first bar line at least this many beats away
const TACTICAL_COOLDOWN := 16.0
const TACTICAL_CLEARANCE := 6.0   ## not allowed this close to a charted swap
const STRONG_BEAT_EVERY := 2.0    ## beats 1 and 3
const EPSILON := 0.001

var swaps: Array[RoleSwap] = []
var beat: float = 0.0
var tactical_ready_at: float = 0.0

var _beats_per_bar: int = 4
var _sec_per_beat: float = 0.5
var _first_note_beat: float = 0.0
var _last_note_beat: float = 0.0
var _called_beat: Array[float] = [-1.0, -1.0]


func setup(chart: Chart) -> void:
	swaps.assign(chart.swaps)
	_beats_per_bar = chart.beats_per_bar
	_sec_per_beat = chart.sec_per_beat
	if not chart.notes.is_empty():
		_first_note_beat = chart.notes[0].beat
		_last_note_beat = chart.notes[-1].beat


# --- questions anyone can ask

func role_at(player: int, at_beat: float) -> int:
	return (player + _flips_before(at_beat)) % 2


func player_for(role: int, at_beat: float) -> int:
	return (role + _flips_before(at_beat)) % 2


func role_now(player: int) -> int:
	return role_at(player, beat)


func next_swap() -> RoleSwap:
	for swap in swaps:
		if not swap.done:
			return swap
	return null


## Notes behind an emergency swap are hidden until its warning starts.
func is_revealed(at_beat: float) -> bool:
	for swap in swaps:
		if swap.kind == RoleSwap.Kind.EMERGENCY and not swap.warned and swap.beat <= at_beat + EPSILON:
			return false
	return true


func tactical_available() -> bool:
	return beat >= tactical_ready_at and beat >= _first_note_beat and _blocking_swap(beat) == null


# --- running the swaps

func update(now_beat: float) -> void:
	beat = now_beat
	for swap in swaps:
		if swap.done:
			continue
		var left := swap.beat - beat
		if not swap.warned and left <= swap.warn:
			swap.warned = true
			swap_warned.emit(swap)
		if swap.warned:
			var count := ceili(left - EPSILON)
			if count < swap.last_count:
				swap.last_count = count
				if count >= 1 and count <= 4:
					swap_counted.emit(swap, count)
		if left <= EPSILON:
			swap.done = true
			swapped.emit(swap)


## A player pressed Link. If both do it on the same strong beat, the roles swap at the next bar line.
## Returns the new swap, or null.
func press_link(player: int, at_beat: float) -> RoleSwap:
	var strong := roundf(at_beat / STRONG_BEAT_EVERY) * STRONG_BEAT_EVERY
	if absf(at_beat - strong) * _sec_per_beat > Judgement.WINDOWS[Judgement.GOOD]:
		link_refused.emit(player, "OFF THE BEAT")
		return null
	if strong < tactical_ready_at:
		link_refused.emit(player, "RECHARGING")
		return null
	var landing := ceilf((strong + TACTICAL_LEAD - EPSILON) / _beats_per_bar) * _beats_per_bar
	if strong < _first_note_beat or landing > _last_note_beat - _beats_per_bar or _blocking_swap(landing) != null:
		link_refused.emit(player, "LINK LOCKED")
		return null
	_called_beat[player] = strong
	if absf(_called_beat[1 - player] - strong) > EPSILON:
		link_called.emit(player, strong)
		return null

	_called_beat = [-1.0, -1.0]
	tactical_ready_at = landing + TACTICAL_COOLDOWN
	var swap := RoleSwap.create(landing, RoleSwap.Kind.TACTICAL, landing - strong)
	swaps.append(swap)
	swaps.sort_custom(func(a: RoleSwap, b: RoleSwap) -> bool: return a.beat < b.beat)
	return swap


func _flips_before(at_beat: float) -> int:
	var flips := 0
	for swap in swaps:
		if swap.beat <= at_beat + EPSILON:
			flips += 1
	return flips


func _blocking_swap(around: float) -> RoleSwap:
	for swap in swaps:
		if absf(swap.beat - around) < TACTICAL_CLEARANCE:
			return swap
	return null
