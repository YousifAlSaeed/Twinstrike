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

const TACTICAL_LEAD := 2.0        ## a tactical swap lands on the first bar line at least this many beats away...
const TACTICAL_LEAD_TIME := 0.9   ## ...and at least this many seconds, so fast songs leave time to read it
const SWAP_REST_TIME := 0.45      ## after a swap no note comes sooner than one beat, or this many seconds
const TACTICAL_COOLDOWN := 16.0
const TACTICAL_CLEARANCE := 6.0   ## not allowed this close to a charted swap
const EPSILON := 0.001

var swaps: Array[RoleSwap] = []
var beat: float = 0.0
var tactical_ready_at: float = 0.0

var _beats_per_bar: int = 4
var _sec_per_beat: float = 0.5
var _first_note_beat: float = 0.0
var _last_note_beat: float = 0.0
var _called_beat: Array[float] = [-1.0, -1.0]
var _holds: Array[Vector2] = []     ## from beat, to beat


func setup(chart: Chart) -> void:
	swaps.assign(chart.swaps)
	_beats_per_bar = chart.beats_per_bar
	_sec_per_beat = chart.sec_per_beat
	if not chart.notes.is_empty():
		_first_note_beat = chart.notes[0].beat
		_last_note_beat = chart.notes[-1].beat
	for note in chart.notes:
		if note.is_hold():
			_holds.append(Vector2(note.beat, note.end_beat()))


func copy_from(other: RoleManager) -> void:
	beat = other.beat
	tactical_ready_at = other.tactical_ready_at
	_called_beat.assign(other._called_beat)
	swaps.assign(other.swaps.map(func(swap: RoleSwap) -> RoleSwap: return swap.copy()))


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


## True if both players could swap by pressing Link on the next strong beat.
func tactical_available() -> bool:
	var late := Judgement.WINDOWS[Judgement.GOOD] / _sec_per_beat
	return _refusal(ceilf((beat - late) / _strong_every()) * _strong_every()).is_empty()


## Link works on beats 1 and 3 of a bar, or only on beat 1 in a waltz.
func strong_beats() -> String:
	return "BEAT 1 OR 3" if _beats_per_bar == 4 else "BEAT 1"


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


## How many beats after a swap stay free, so hands can move.
func rest_after_swap() -> float:
	return maxf(1.0, SWAP_REST_TIME / _sec_per_beat)


## A player pressed Link. If both do it on the same strong beat, the roles swap at the next bar line.
## Returns the new swap, or null.
func press_link(player: int, at_beat: float) -> RoleSwap:
	if swaps.any(func(s: RoleSwap) -> bool: return s.kind == RoleSwap.Kind.TACTICAL and not s.done):
		return null  # already agreed
	var strong := roundf(at_beat / _strong_every()) * _strong_every()
	if absf(at_beat - strong) * _sec_per_beat > Judgement.WINDOWS[Judgement.GOOD]:
		link_refused.emit(player, "OFF THE BEAT")
		return null
	var refusal := _refusal(strong)
	if not refusal.is_empty():
		link_refused.emit(player, refusal)
		return null
	var landing := _landing(strong)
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


func _strong_every() -> float:
	return 2.0 if _beats_per_bar % 2 == 0 else float(_beats_per_bar)


func _landing(strong: float) -> float:
	var lead := maxf(TACTICAL_LEAD, TACTICAL_LEAD_TIME / _sec_per_beat)
	return ceilf((strong + lead - EPSILON) / _beats_per_bar) * _beats_per_bar


## Why a tactical swap called on this beat isn't possible. Empty if it is.
func _refusal(strong: float) -> String:
	if strong < tactical_ready_at:
		return "RECHARGING"
	var landing := _landing(strong)
	if strong < _first_note_beat or landing > _last_note_beat - _beats_per_bar or _blocking_swap(landing) != null:
		return "LINK LOCKED"
	for swap in swaps:  # one swap at a time: not while the next one is already being announced
		if not swap.done and landing > swap.beat - swap.warn + EPSILON and landing < swap.beat:
			return "LINK LOCKED"
	for hold in _holds:  # nobody should have to change hands in the middle of a hold
		if hold.x < landing - EPSILON and hold.y > landing + EPSILON:
			return "LINK LOCKED"
	return ""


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
