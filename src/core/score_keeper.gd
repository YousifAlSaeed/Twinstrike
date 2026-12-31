class_name ScoreKeeper
extends Node
## Combos, personal scores, the shared Link Score and the final rank.
##
## The rank rewards partnership over solo skill: half of it is the Link Score, and each player's
## Mastery leans on whichever role they are worse at.

signal combo_changed(player: int, combo: int)
signal combo_broken(player: int, lost: int)
signal link_combo_changed(value: int)

const COMBO_STEPS := { 50: 1.6, 25: 1.4, 10: 1.2 }   ## combo needed -> score multiplier, highest first
const SWAP_WATCH := 4.0                              ## beats after a swap that count toward swap stability

const WEIGHT_OPENED := 0.25
const WEIGHT_CLEARED := 0.25
const WEIGHT_TWINS := 0.25
const WEIGHT_RESONANCE := 0.15
const WEIGHT_SWAPS := 0.10
const OUT_OF_SYNC := 0.8                             ## worth of a Resonance Hold that was held but not in sync

const MASTERY_WEAK := 0.65
const MASTERY_STRONG := 0.35
const MIN_ROLE_SHARE := 0.2                          ## play less of a role than this and its accuracy is capped
const AVOIDED_ROLE_CAP := 0.7

const RANKS := [[0.95, "S"], [0.86, "A"], [0.75, "B"], [0.60, "C"], [0.0, "D"]]


class PlayerScore:
	var score: int = 0
	var combo: int = 0
	var best_combo: int = 0
	var counts: Array[int] = [0, 0, 0, 0]    # per judgement
	var points: Array[float] = [0.0, 0.0]    # per role
	var possible: Array[float] = [0.0, 0.0]  # per role
	var error_sum: float = 0.0
	var error_count: int = 0

	func copy_from(other: PlayerScore) -> void:
		score = other.score
		combo = other.combo
		best_combo = other.best_combo
		counts.assign(other.counts)
		points.assign(other.points)
		possible.assign(other.possible)
		error_sum = other.error_sum
		error_count = other.error_count


var players: Array[PlayerScore] = [PlayerScore.new(), PlayerScore.new()]
var link_combo: int = 0
var best_link_combo: int = 0

var parries: int = 0
var parries_clean: int = 0
var finishers: int = 0
var finishers_cleared: int = 0
var twins: int = 0
var twins_struck: int = 0
var resonances: int = 0
var resonance_credit: float = 0.0
var swap_points: float = 0.0
var swap_possible: float = 0.0
var tactical_swaps: int = 0

var _chart: Chart
var _link: LinkSystem
var _roles: RoleManager


func setup(chart: Chart, judge: Judge, roles: RoleManager, link: LinkSystem) -> void:
	_chart = chart
	_roles = roles
	_link = link
	judge.note_hit.connect(_on_note_hit)
	judge.note_missed.connect(_on_note_missed)
	judge.hold_finished.connect(func(note: ChartNote) -> void: _count(note, Judgement.PERFECT))
	judge.hold_dropped.connect(func(note: ChartNote) -> void: _count(note, Judgement.MISS))
	link.notes_excused.connect(_on_notes_excused)
	link.window_cleared.connect(func(_tier: int, _player: int) -> void: finishers_cleared += 1)
	link.twin_struck.connect(func(_beat: float) -> void: twins_struck += 1)
	link.resonance_started.connect(func(in_sync: bool) -> void: resonance_credit += 1.0 if in_sync else OUT_OF_SYNC)

	var last_twin := -1.0
	for note in chart.notes:
		if note.twin and note.beat - last_twin > Chart.SAME_BEAT:
			twins += 1
			last_twin = note.beat
		match note.kind:
			ChartNote.Kind.PARRY: parries += 1
			ChartNote.Kind.FINISHER: finishers += 1
			ChartNote.Kind.RESONANCE: resonances += 1 if note.role == Role.STRIKER else 0


func copy_from(other: ScoreKeeper) -> void:
	for player in 2:
		players[player].copy_from(other.players[player])
	link_combo = other.link_combo
	best_link_combo = other.best_link_combo
	parries = other.parries
	parries_clean = other.parries_clean
	finishers = other.finishers
	finishers_cleared = other.finishers_cleared
	twins = other.twins
	twins_struck = other.twins_struck
	resonances = other.resonances
	resonance_credit = other.resonance_credit
	swap_points = other.swap_points
	swap_possible = other.swap_possible
	tactical_swaps = other.tactical_swaps


## Notes that a tactical swap took away don't count for or against anybody. Neither does a Finisher
## whose only Parry was among them.
func _on_notes_excused(notes: Array[ChartNote]) -> void:
	var twin_beats := {}
	for note in notes:
		if note.twin:
			twin_beats[roundi(note.beat * 100.0)] = true
		match note.kind:
			ChartNote.Kind.PARRY: parries -= 1
			ChartNote.Kind.FINISHER: finishers -= 1
			ChartNote.Kind.RESONANCE: resonances -= 1 if note.role == Role.STRIKER else 0
	twins -= twin_beats.size()
	for finisher in _chart.notes:
		if finisher.kind != ChartNote.Kind.FINISHER or finisher in notes:
			continue
		var openers := _chart.notes.filter(func(n: ChartNote) -> bool:
			return n.kind == ChartNote.Kind.PARRY and n.beat < finisher.beat and n.beat + n.length > finisher.beat)
		if openers.any(func(n: ChartNote) -> bool: return n in notes) and openers.all(func(n: ChartNote) -> bool: return n in notes):
			finishers -= 1


static func combo_multiplier(combo: int) -> float:
	for needed: int in COMBO_STEPS:
		if combo >= needed:
			return COMBO_STEPS[needed]
	return 1.0


func accuracy(player: int, role: int) -> float:
	var p := players[player]
	return p.points[role] / p.possible[role] if p.possible[role] > 0.0 else 0.0


func overall_accuracy(player: int) -> float:
	var p := players[player]
	var possible := p.possible[0] + p.possible[1]
	return (p.points[0] + p.points[1]) / possible if possible > 0.0 else 0.0


## How good this player is at *both* jobs.
func mastery(player: int) -> float:
	var p := players[player]
	var total := p.possible[0] + p.possible[1]
	if total <= 0.0:
		return 0.0
	var by_role: Array[float] = []
	for role in 2:
		var value := accuracy(player, role)
		if p.possible[role] / total < MIN_ROLE_SHARE:
			value = minf(value, AVOIDED_ROLE_CAP)
		by_role.append(value)
	return minf(by_role[0], by_role[1]) * MASTERY_WEAK + maxf(by_role[0], by_role[1]) * MASTERY_STRONG


## The parts of the Link Score, each from 0 to 1.
func link_parts() -> Dictionary:
	return {
		"opened": _ratio(parries_clean, parries),
		"cleared": _ratio(finishers_cleared, finishers),
		"twins": _ratio(twins_struck, twins),
		"resonance": _ratio(resonance_credit, resonances),
		"swaps": _ratio(swap_points, swap_possible),
	}


func link_score() -> float:
	var parts := link_parts()
	return (parts.opened * WEIGHT_OPENED + parts.cleared * WEIGHT_CLEARED + parts.twins * WEIGHT_TWINS
			+ parts.resonance * WEIGHT_RESONANCE + parts.swaps * WEIGHT_SWAPS)


func rank_value() -> float:
	return link_score() * 0.5 + mastery(0) * 0.25 + mastery(1) * 0.25


## A boss that is still running caps the rank at D.
func rank(boss_dead: bool) -> String:
	if not boss_dead:
		return "D"
	for step: Array in RANKS:
		if rank_value() >= step[0]:
			return step[1]
	return "D"


## Average press error in milliseconds. Positive means late. Useful for setting the input offset.
func average_error_ms(player: int) -> float:
	var p := players[player]
	return p.error_sum / p.error_count * 1000.0 if p.error_count > 0 else 0.0


func _on_note_hit(note: ChartNote) -> void:
	var p := players[note.player]
	p.error_sum += note.error
	p.error_count += 1
	if note.kind == ChartNote.Kind.PARRY and note.judgement <= Judgement.GREAT:
		parries_clean += 1
	_count(note, note.judgement)


func _on_note_missed(note: ChartNote) -> void:
	_count(note, Judgement.MISS)


## Every hit, miss, and end of a hold goes through here once.
func _count(note: ChartNote, judgement: int) -> void:
	var p := players[note.player]
	var points := float(Judgement.POINTS[judgement])
	p.counts[judgement] += 1
	p.points[note.role] += points
	p.possible[note.role] += Judgement.POINTS[Judgement.PERFECT]
	if _follows_swap(note.beat):
		swap_points += points
		swap_possible += Judgement.POINTS[Judgement.PERFECT]

	if judgement == Judgement.MISS:
		if p.combo > 0:
			combo_broken.emit(note.player, p.combo)
		p.combo = 0
		link_combo = 0
	else:
		p.combo += 1
		p.best_combo = maxi(p.best_combo, p.combo)
		link_combo += 1
		best_link_combo = maxi(best_link_combo, link_combo)
		p.score += roundi(points * combo_multiplier(p.combo) * _link.score_multiplier(note))
	combo_changed.emit(note.player, p.combo)
	link_combo_changed.emit(link_combo)


func _follows_swap(beat: float) -> bool:
	for swap in _roles.swaps:
		if beat >= swap.beat - 0.01 and beat < swap.beat + SWAP_WATCH + 0.01:
			return true
	return false


static func _ratio(value: float, total: float) -> float:
	return clampf(value / total, 0.0, 1.0) if total > 0.0 else 1.0
