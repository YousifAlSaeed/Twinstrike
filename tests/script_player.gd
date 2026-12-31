class_name ScriptPlayer
extends RefCounted
## Plays a list of button events against a BattleSim at any frame rate, in the order the real game
## does it: first everything that was pressed since the last frame, then the frame itself.

enum { UP, DOWN, LINK }

## One event: [time, player, role, lane, what, beat]. A player of -1 means "whoever has this role on that beat".


## Presses for every note in the chart. `error` and `keep` get the note and return the press error in
## seconds and whether to play it at all.
static func plan(chart: Chart, error: Callable, keep: Callable = Callable()) -> Array:
	var events := []
	for note in chart.notes:
		if keep.is_valid() and not keep.call(note):
			continue
		var at: float = note.time + error.call(note)
		var held := note.length * chart.sec_per_beat + 0.04 if note.is_hold() else 0.07
		events.append([at, -1, note.role, note.lane, DOWN, note.beat])
		events.append([maxf(at, note.time) + held, -1, note.role, note.lane, UP, note.beat])
	sort(events)
	return events


static func sort(events: Array) -> void:
	events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## `frame` returns the length of the next frame. `lag` is how long a press takes to reach the game,
## which the PRESS DELAY option is there to cancel out.
static func run(sim: BattleSim, events: Array, frame: Callable, until: float, lag: float = 0.0, on_step: Callable = Callable()) -> void:
	var next := 0
	var held := {}
	while sim.time < until and not sim.is_over():
		var now: float = minf(sim.time + frame.call(), until)
		while next < events.size() and events[next][0] + lag <= now:
			send(sim, events[next], held)
			next += 1
		sim.step(now)
		if on_step.is_valid():
			on_step.call(sim)


## A button that is already down can't go down again, the same as in PlayerInput.
static func send(sim: BattleSim, event: Array, held: Dictionary) -> void:
	var player: int = event[1] if event[1] >= 0 else sim.roles.player_for(event[2], event[5])
	if event[4] != LINK:
		var button: int = player * 8 + event[2] * 4 + event[3]
		if held.get(button, false) == (event[4] == DOWN):
			return
		held[button] = event[4] == DOWN
	match event[4]:
		DOWN: sim.press(player, event[2], event[3], event[0])
		UP: sim.release(player, event[2], event[3], event[0])
		LINK: sim.press_link(player, event[0])
