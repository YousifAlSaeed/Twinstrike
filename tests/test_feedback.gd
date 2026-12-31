extends TestSuite
## What the players see: the boss, the lanes, the announcer and the screen effects.


## The furthest a boss is thrown by one full-strength hit, and where it is two seconds later.
func _throw_boss(frame: float) -> Vector2:
	var boss := IronCantor.new()
	boss._velocity = Vector2(0.0, -0.9 * 420.0)
	var furthest := 0.0
	var time := 0.0
	while time < 2.0:
		boss._swing_back(frame)
		furthest = maxf(furthest, boss._offset.length())
		time += frame
	var end := boss._offset.length()
	boss.free()
	return Vector2(furthest, end)


func test_a_stutter_does_not_throw_the_boss() -> void:
	var smooth := _throw_boss(1.0 / 60.0)
	check(smooth.x > 5.0, "a hit moves the boss")
	for frame: float in [1.0 / 240.0, 1.0 / 30.0, 1.0 / 12.0, 0.15, 1.0]:
		var thrown := _throw_boss(frame)
		check(thrown.x < smooth.x * 1.5, "frames of %.3f s throw it no further (%.1f, usually %.1f)" % [frame, thrown.x, smooth.x])
		check(thrown.y < 0.5, "and it comes back to rest (%.2f)" % thrown.y)


## The card that explains the role has to stay long enough to read, and be gone before the first note matters.
func test_the_intro_card_leaves_the_first_notes_alone() -> void:
	for path: String in Session.SONGS:
		var chart := Chart.load_from(path)
		var sim := BattleSim.new()
		add_child(sim)
		sim.setup(chart)
		var road := Highway.new()
		road.setup(0, sim, null, null)
		var clear := (chart.notes[0].beat - road._intro_end) * chart.sec_per_beat
		check(clear >= 1.49, "%s: the first note is in the clear for %.2f s" % [chart.id, clear])
		var shown := (road._intro_end - 1.0) * chart.sec_per_beat
		check(shown >= 2.4, "%s: the card can be read for %.2f s" % [chart.id, shown])
		road.free()
		sim.free()


# --- the announcer

func test_nothing_pushes_a_swap_warning_aside() -> void:
	var hud := Hud.new()
	hud.announce("EMERGENCY SWAP", Color.RED, 54.0, 1.0, Hud.Weight.SWAP)
	hud.announce("FINISHER X2", Color.WHITE)
	check_equal(hud._announcement.text, "EMERGENCY SWAP", "the warning stays")
	check_equal(hud._aside.text, "FINISHER X2", "the news is still shown, but small")
	hud.announce_over("SWAP", Color.WHITE, 72.0, 0.55)
	check_equal(hud._announcement.text, "SWAP", "the swap itself replaces it")
	hud.announce("CASCADE", Color.WHITE)
	check_equal(hud._announcement.text, "CASCADE", "and the name of the next part is shown in full")
	hud.free()


func test_an_order_makes_room_for_a_swap_warning() -> void:
	var hud := Hud.new()
	hud.announce("WINDOW OPEN", Color.WHITE)
	hud.announce("PARRY EVERYTHING", Color.WHITE, 34.0, 1.6, Hud.Weight.ORDER)
	check_equal(hud._announcement.text, "PARRY EVERYTHING", "an order replaces news")
	check(hud._aside.is_empty(), "and old news is simply gone")
	hud.announce("EMERGENCY SWAP", Color.RED, 54.0, 1.0, Hud.Weight.SWAP)
	check_equal(hud._announcement.text, "EMERGENCY SWAP", "a warning replaces an order")
	check_equal(hud._aside.text, "PARRY EVERYTHING", "but the order can still be read")
	hud.announce("WINDOW X2", Color.WHITE)
	check_equal(hud._aside.text, "PARRY EVERYTHING", "and news doesn't take its place")
	hud._aside = hud._older(hud._aside, 5.0)
	check(hud._aside.is_empty(), "until its time is up")
	hud.free()


## Janus, bar 38: a Finisher lands on the beat an emergency swap is announced.
func test_the_siren_is_always_named() -> void:
	Session.song_path = Session.SONGS[3]
	var seen := { "frames": 0, "wrong": 0, "aside": false }
	var look := func(battle: Battle) -> void:
		# On a slow computer the text would age faster than the song goes, so tell it what time it is.
		battle.hud.set_process(false)
		battle.hud._process(SceneDriver.FRAME)
		if battle.clock.song_beat > 149.2 and battle.clock.song_beat < 151.8:
			seen.frames += 1
			seen.wrong += int(battle.hud._announcement.get("text", "") != "EMERGENCY SWAP")
			seen.aside = seen.aside or not battle.hud._aside.is_empty()
	var battle := await SceneDriver.play(self, 0.012, 0.0, 0.6, look, func(beat: float) -> bool: return beat > 145.0 and beat < 153.0)
	check(battle.clock.song_beat > 152.0, "the song got that far")
	check(seen.frames > 20, "the warning was watched for %d frames" % seen.frames)
	check_equal(seen.wrong, 0, "and it was on screen in every one")
	check(seen.aside, "with the other news above it")
	battle.free()
	Session.song_path = Session.SONGS[1]


## Most parts of a song start with a swap, and their name comes one beat later.
func test_the_name_of_a_new_part_is_shown_in_full() -> void:
	var seen := { "main": false, "aside": false }
	var chart := Chart.load_from(Session.SONGS[1])
	var part: Dictionary = chart.phases.filter(func(p: Dictionary) -> bool: return p.name == "CASCADE")[0]
	var look := func(battle: Battle) -> void:
		seen.main = seen.main or battle.hud._announcement.get("text", "") == "CASCADE"
		seen.aside = seen.aside or battle.hud._aside.get("text", "") == "CASCADE"
	var battle := await SceneDriver.play(self, 0.012, 0.0, (part.beat + 3.0) / chart.total_beats, look,
			func(beat: float) -> bool: return beat > part.beat - 2.0)
	check(seen.main, "it is in the middle of the screen")
	check(not seen.aside, "and not in the small line")
	battle.free()


# --- LESS FLASHING

## How far each effect falls back from its brightest while the siren of an emergency swap is on, which is
## what makes a blink. For glitches: how strong they get.
func _watch_siren(calm: bool) -> Dictionary:
	Settings.reduced_flashing = calm
	Session.song_path = Session.SONGS[3]
	var peak := { "danger": 0.0, "glitch": 0.0, "eyes": 0.0 }
	var fall := { "danger": 0.0, "glitch": 0.0, "eyes": 0.0 }
	var look := func(battle: Battle) -> void:
		# Tests draw frames at another speed than the song goes, so tell the effects what time it is.
		battle.feedback.set_process(false)
		battle.feedback._process(SceneDriver.FRAME)
		if battle.clock.song_beat < 149.1 or battle.clock.song_beat > 151.8:
			return
		battle.boss._time = battle.clock.song_time
		var screen := battle.screen_fx.material as ShaderMaterial
		var now := {
			"danger": screen.get_shader_parameter("danger"), "glitch": screen.get_shader_parameter("glitch"), "eyes": battle.boss._siren_glow() }
		for effect: String in now:
			peak[effect] = maxf(peak[effect], now[effect])
			fall[effect] = maxf(fall[effect], peak[effect] - now[effect])
	var battle := await SceneDriver.play(self, 0.012, 0.0, 0.6, look, func(beat: float) -> bool: return beat > 146.0 and beat < 152.5)
	battle.free()
	Session.song_path = Session.SONGS[1]
	Settings.reduced_flashing = false
	return { "danger": fall.danger, "glitch": peak.glitch, "eyes": fall.eyes }


func test_less_flashing_keeps_the_siren_steady() -> void:
	var usual := await _watch_siren(false)
	check(usual.glitch > 0.3 and usual.eyes > 1.0, "usually it glitches (%.2f) and the eyes blink (%.2f)" % [usual.glitch, usual.eyes])
	check(usual.danger > 0.03, "and the red edge pulses (%.3f)" % usual.danger)
	var calm := await _watch_siren(true)
	check_near(calm.glitch, 0.0, "no glitches at all")
	check_near(calm.eyes, 0.0, "the eyes stay lit")
	check(calm.danger < 0.005, "the red edge doesn't pulse (%.3f)" % calm.danger)


func test_less_flashing_stops_the_stagger_flicker() -> void:
	var boss := IronCantor.new()
	boss._stagger = 1.0
	for calm: bool in [false, true]:
		Settings.reduced_flashing = calm
		var seen: Dictionary[float, bool] = {}
		for i in 120:
			boss._time = i / 60.0
			seen[boss._stagger_flicker()] = true
		check_equal(seen.size(), 1 if calm else 2, "steady" if calm else "flickering")
	Settings.reduced_flashing = false
	boss.free()


## A long Resonance Hold throws lightning between the players on every half beat.
func test_less_flashing_stops_the_lightning_of_a_hold() -> void:
	for calm: bool in [false, true]:
		Settings.reduced_flashing = calm
		var battle := await SceneDriver.play(self, 0.012, 0.0, 0.02)
		var pair: Array = battle.chart.notes.filter(func(n: ChartNote) -> bool: return n.kind == ChartNote.Kind.RESONANCE and n.role == Role.STRIKER)
		var note: ChartNote = pair[0]
		note.player = 0
		note.linked.player = 1
		note.linked.state = ChartNote.State.HOLDING
		battle.fx.clear()
		battle.feedback._on_hold_ticked(note)
		check_equal(battle.fx._beams.size(), 0 if calm else 1, "no bolts" if calm else "usually there is a bolt")
		battle.free()
	Settings.reduced_flashing = false


func test_the_lanes_stay_calm_when_everything_shakes() -> void:
	var battle := await SceneDriver.play(self, 0.012, 0.0, 0.02)
	var lanes := 0.0
	var boss := 0.0
	for i in 60:
		battle.feedback._shake = 2.0  # the explosion at the end, the strongest there is
		battle.feedback._process(0.0)
		lanes = maxf(lanes, battle.highways[0].global_position.length())
		boss = maxf(boss, battle.boss.global_position.distance_to(Boss.STANDS_AT))
	check(lanes > 0.5 and lanes < 8.5, "the lanes only tremble (%.1f pixels)" % lanes)
	check(boss > 15.0, "while the boss really shakes (%.1f pixels)" % boss)
	battle.free()
