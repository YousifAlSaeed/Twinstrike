class_name SharedFight
extends Node
## One fight on two computers. Both keep the same list of presses, and both work out the result from it
## in the same way, so neither has to believe the other. No network in here: it only fills and reads packets.
##
## There are three copies of the fight:
##   truth    is behind by the delay of the line. It only moves up to the moment for which both players'
##            presses are known, takes them in song order, and moves in fixed ticks. That makes it exactly
##            the same on both computers. The score, the end and the results come from here.
##   stage    is what this computer shows. Its own player's presses count at once, the partner's when they
##            arrive, each judged by its own time in the song.
##   preview  is never seen. Every frame it takes the truth and adds the presses the truth doesn't have yet.
##            The stage then takes over its state. So a press that came too late to be shown in the right
##            order still ends up in the right place.

enum What { UP, DOWN, LINK }

const TICK := 1.0 / 120.0           ## seconds between two steps of the truth
const CHECK_EVERY := 240            ## ticks between two comparisons with the partner
const PER_PACKET := 48              ## presses in one packet at most
const MOST_PRESSES := 20000         ## in one fight. Nobody can press that often, so it is not a person


class Press:
	var at: float
	var player: int
	var what: What
	var role: int       ## or Role.EITHER: both computers find out which one from the same state of the fight
	var lane: int


## What one computer tells the other, many times a second. It repeats every press the other one hasn't
## confirmed yet, so a lost packet costs nothing but a moment.
class Packet:
	var known: float = -INF       ## no press before this time is missing. INF: there won't be any more
	var got: int = 0              ## presses received from the other side so far
	var first: int = 0            ## the number of the first press in this packet
	var presses: Array[Press] = []
	var check_tick: int = -1      ## the newest comparison, see fingerprint()
	var check: int = 0


var me: int = 0
var truth := BattleSim.new()
var stage: BattleSim
var press_delay: float = 0.0        ## seconds the calibration takes off this player's presses
var is_apart: bool = false          ## the two truths are not the same. Can only happen if the games are different

var _preview := BattleSim.new()
var _presses: Array[Array] = [[], []]       ## per player, in order
var _used: Array[int] = [0, 0]              ## per player: how many of them the truth has
var _known: Array[float] = [-INF, -INF]     ## per player: no press before this time is missing
var _shown: int = 0                         ## how many of the partner's presses are on the stage
var _confirmed: int = 0                     ## how many of my presses the partner has
var _tick: int = 0
var _last_tick: int = 0
var _checks: Dictionary[int, int] = {}      ## tick -> fingerprint of my truth
var _newest_check: int = -1
var _their_tick: int = -1                   ## their newest comparison waits here if my truth isn't that far yet
var _their_check: int = 0
var _told_dead: bool = false
var _told_severed: bool = false


## `load_chart` returns a fresh copy of the chart, because every fight writes into its own notes.
## `until` is the song time at which the fight is over.
func setup(on_stage: BattleSim, my_player: int, load_chart: Callable, no_fail: bool, until: float) -> void:
	stage = on_stage
	me = my_player
	for sim: BattleSim in [truth, _preview]:
		add_child(sim)
		sim.setup(load_chart.call(), no_fail)
	stage.link.can_sever = false
	_preview.link.can_sever = false
	stage.link.boss_killed.connect(func() -> void: _told_dead = true)
	_tick = floori((stage.chart.start_beat * stage.chart.sec_per_beat - 1.0) / TICK)
	_last_tick = floori(until / TICK)
	truth.step(_tick * TICK)
	stage.known_until = _tick * TICK


# --- what happens here

func press(role: int, lane: int, at: float) -> void:
	_add_mine(What.DOWN, role, lane, at)


func release(role: int, lane: int, at: float) -> void:
	_add_mine(What.UP, role, lane, at)


func press_link(at: float) -> void:
	_add_mine(What.LINK, 0, 0, at)


func _add_mine(what: What, role: int, lane: int, at: float) -> void:
	if _known[me] == INF or _presses[me].size() >= MOST_PRESSES:
		return
	var new := Press.new()
	new.at = maxf(at, _known[me])  # the partner was promised that nothing earlier would come
	new.player = me
	new.what = what
	new.role = role
	new.lane = lane
	_known[me] = new.at
	_presses[me].append(new)
	_send(stage, new)


## The song is at `now` on this computer.
func advance(now: float) -> void:
	_known[me] = maxf(_known[me], now - press_delay)
	_run_truth(minf(now, minf(_known[0], _known[1])))
	stage.known_until = _tick * TICK
	var theirs := _presses[1 - me]
	while _shown < theirs.size() and theirs[_shown].at <= now:
		_send(stage, theirs[_shown])
		_shown += 1
	stage.step(now)
	_line_up(now)
	if truth.link.is_boss_dead and not _told_dead:
		stage.link.boss_killed.emit()
	if truth.link.is_severed and not _told_severed:  # the stage already is: it has just become a copy
		_told_severed = true
		stage.link.severed.emit()


## I won't press anything any more: the song is over.
func finish() -> void:
	_known[me] = INF


## The song is over for both players, and everything they did is in the truth.
func is_complete() -> bool:
	return truth.link.is_severed or (_tick >= _last_tick and _known[0] == INF and _known[1] == INF)


func _run_truth(until: float) -> void:
	while _tick < _last_tick and (_tick + 1) * TICK <= until and not truth.link.is_severed:
		_tick += 1
		var next := _next_press(_used)
		while next != null and next.at < _tick * TICK:
			_used[next.player] += 1
			_send(truth, next)
			next = _next_press(_used)
		truth.step(_tick * TICK)
		if _tick % CHECK_EVERY == 0 or _tick == _last_tick or truth.link.is_severed:
			_checks[_tick] = truth.fingerprint()
			_checks.erase(_newest_check - CHECK_EVERY * 8)
			_newest_check = _tick
	_compare()


## The earliest press that isn't used yet. On the same instant player 1 goes first, on both computers.
func _next_press(used: Array[int], most: int = MOST_PRESSES) -> Press:
	var best: Press = null
	for player in 2:
		var there := _presses[player].size() if player == me else mini(_presses[player].size(), most)
		if used[player] < there and (best == null or _presses[player][used[player]].at < best.at):
			best = _presses[player][used[player]]
	return best


func _line_up(now: float) -> void:
	_preview.copy_from(truth)
	_preview.known_until = stage.known_until
	_preview.spawner.update(now / stage.chart.sec_per_beat)  # the truth may be so far behind that my note isn't in play there
	var used := _used.duplicate()
	var next := _next_press(used, _shown)
	while next != null:
		used[next.player] += 1
		_send(_preview, next)
		next = _next_press(used, _shown)
	_preview.step(now)
	stage.copy_from(_preview)


static func _send(sim: BattleSim, event: Press) -> void:
	match event.what:
		What.DOWN: sim.press(event.player, event.role, event.lane, event.at)
		What.UP: sim.release(event.player, event.role, event.lane, event.at)
		What.LINK: sim.press_link(event.player, event.at)


# --- what the partner hears, and what they say

func packet(first: int = _confirmed) -> Packet:
	var out := Packet.new()
	var mine := _presses[me]
	out.first = first
	out.presses.assign(mine.slice(first, first + PER_PACKET))
	var next := first + out.presses.size()
	out.known = _known[me] if next >= mine.size() else mine[next].at
	out.got = _presses[1 - me].size()
	out.check_tick = _newest_check
	out.check = _checks.get(_newest_check, 0)
	return out


## Everything the partner may still need. Goodbye packets: they have to arrive, because nobody repeats them.
func last_packets() -> Array[Packet]:
	var out: Array[Packet] = [packet()]
	while out[-1].first + PER_PACKET < _presses[me].size():
		out.append(packet(out[-1].first + PER_PACKET))
	return out


## Returns false for something that this game would never send. Nothing of it is used then.
func receive(from: Packet) -> bool:
	var them := 1 - me
	var had := _presses[them].size()
	if from.got > _presses[me].size() or from.first > had or from.first < 0 or is_nan(from.known):
		return false
	if from.first + from.presses.size() > MOST_PRESSES or from.presses.size() > PER_PACKET:
		return false
	var fresh := from.presses.slice(had - from.first)
	var before: float = _known[them]
	for new in fresh:
		if not is_finite(new.at) or new.at < before or new.what not in [What.UP, What.DOWN, What.LINK] \
				or new.role < 0 or new.role > Role.EITHER or new.lane < 0 or new.lane > 3:
			return false
		new.player = them
		before = new.at
	if not fresh.is_empty() and from.known < before:
		return false
	_presses[them].append_array(fresh)
	_known[them] = maxf(_known[them], from.known)
	_confirmed = maxi(_confirmed, from.got)
	if from.check_tick > _their_tick:
		_their_tick = from.check_tick
		_their_check = from.check
		_compare()
	return true


func _compare() -> void:
	if _checks.has(_their_tick) and _checks[_their_tick] != _their_check:
		is_apart = true
