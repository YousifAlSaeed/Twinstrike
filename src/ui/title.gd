extends Node2D
## The title screen: who plays on what, a live test of every button, options, and a guide to the notes.

enum Page { MAIN, GUIDE, OPTIONS }

const CARD := Vector2(500, 424)
const CARD_AT: Array[Vector2] = [Vector2(48, 404), Vector2(1372, 404)]
const BPM := 126.0

const LOOP := [
	["parry", "1  THE WARDEN PARRIES", "A WINDOW OPENS"],
	["window", "2  THE STRIKER'S LANES TURN GOLD", "HITS COUNT X2, X3, X4"],
	["finisher", "3  A FINISHER CASHES IT IN", "MISS, AND IT IS LOST"],
	["heavy", "4  A CHARGED HEAVY IS A BREAKER", "NOW EVERY BLOCK IS A PARRY"],
]

## [what to draw, name, what to do]. See _draw_guide().
const GUIDE_STRIKER := [
	["strike", "STRIKE", "HIT IT ON THE BEAT"],
	["heavy", "HEAVY", "A BIG HIT IN GOLD. FULL CHARGE: BREAKER"],
	["finisher", "FINISHER", "CASHES IN THE WINDOW FOR ITS FULL WORTH"],
	["drill", "DRILL", "HOLD IT DOWN TO THE END"],
]
const GUIDE_WARDEN := [
	["block", "BLOCK", "STOP THE ATTACK"],
	["parry", "PARRY", "HIT IT CLEAN: THE STRIKER GETS A WINDOW"],
	["redirect", "REDIRECT", "CATCH IT, THEN THROW IT BACK"],
	["brace", "BRACE", "HOLD THE BEAM BACK TO THE END"],
]
const GUIDE_BOTH := [
	["cover", "COVER", "THE RIM IS YOUR PARTNER'S COLOUR: SAVE THEM"],
	["resonance", "RESONANCE", "BOTH HOLD TO THE END. SCORE AND DAMAGE GO UP"],
	["swap", "ROLE SWAP", "YOU TRADE JOBS ON THIS LINE. MOVE YOUR HANDS"],
	["link", "LINK", "BOTH PRESS IT ON BEAT 1 OR 3 TO SWAP EARLY"],
]

const HELP := {
	&"no_fail": "YOU CAN'T LOSE. GOOD FOR LEARNING THE SONG",
	&"note_speed": "FASTER NOTES ARE FURTHER APART AND EASIER TO TELL APART",
	&"audio_offset": "RAISE THIS IF YOU SEE THE BEAT BEFORE YOU HEAR IT. BLUETOOTH AND SOME TVS",
	&"input_offset": "RAISE THIS IF THE GAME KEEPS CALLING YOUR HITS LATE",
	&"music": "HOW LOUD THE SONG IS",
	&"sfx": "HOW LOUD HITS, PARRIES AND WARNINGS ARE",
	&"flashing": "SOFTER FLASHES, NO GLITCHES, LESS SCREEN SHAKE",
	&"hints": "SHORT TIPS UNDER YOUR LANES WHILE YOU PLAY",
	&"fullscreen": "ALSO ON F11",
}

var _page: Page = Page.MAIN
var _time: float = 0.0
var _beat: float = 0.0

@onready var _menu: MenuList = $Menu
@onready var _inputs: Array[PlayerInput] = [$Input1, $Input2]
@onready var _backdrop: ShaderMaterial = ($Backdrop as ColorRect).material
@onready var _music: AudioStreamPlayer = $Music


func _ready() -> void:
	_menu.chosen.connect(_on_chosen)
	_menu.adjusted.connect(_on_adjusted)
	_open(Page.MAIN)
	_music.finished.connect(_music.play)
	_music.play()


func _open(page: Page, start_at: int = 0) -> void:
	_page = page
	match page:
		Page.MAIN:
			_menu.position = Vector2(960, 444)
			_menu.open([
				[&"play", "FIGHT IRON CANTOR"],
				[&"player_1", "PLAYER 1", func() -> String: return Session.schemes[0].title()],
				[&"player_2", "PLAYER 2", func() -> String: return Session.schemes[1].title()],
				[&"guide", "HOW TO PLAY"],
				[&"options", "OPTIONS"],
				[&"quit", "QUIT"],
			], 0.15, start_at)
		Page.GUIDE:
			_menu.position = Vector2(960, 1018)
			_menu.open([[&"back", "BACK"]])
		Page.OPTIONS:
			_menu.position = Vector2(960, 330)
			_menu.open([
				[&"no_fail", "NO-FAIL", func() -> String: return _on_off(Settings.no_fail)],
				[&"note_speed", "NOTE SPEED", func() -> String: return "%d" % Settings.note_speed],
				[&"audio_offset", "SOUND DELAY", func() -> String: return "%+d MS" % Settings.audio_offset_ms],
				[&"input_offset", "PRESS DELAY", func() -> String: return "%+d MS" % Settings.input_offset_ms],
				[&"music", "MUSIC", func() -> String: return "%d%%" % roundi(Settings.music_volume * 100.0)],
				[&"sfx", "EFFECTS", func() -> String: return "%d%%" % roundi(Settings.sfx_volume * 100.0)],
				[&"flashing", "LESS FLASHING", func() -> String: return _on_off(Settings.reduced_flashing)],
				[&"hints", "HINTS", func() -> String: return _on_off(Settings.show_hints)],
				[&"fullscreen", "FULL SCREEN", func() -> String: return _on_off(Settings.fullscreen)],
				[&"back", "BACK"],
			])


func _process(delta: float) -> void:
	_time += delta
	for i in 2:
		_inputs[i].scheme = Session.schemes[i]
	if _page != Page.MAIN and Input.is_action_just_pressed("ui_cancel"):
		_go_back()
	_beat = (_music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * BPM / 60.0
	_backdrop.set_shader_parameter("beat", _beat)
	_backdrop.set_shader_parameter("pulse", _pulse() * 0.6)
	_backdrop.set_shader_parameter("energy", 0.45)
	queue_redraw()


func _pulse() -> float:
	return pow(1.0 - fposmod(_beat, 1.0), 2.0)


## A pad that nobody is using joins by pressing any button.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.is_pressed():
		var before := Session.schemes.duplicate()
		Session.claim_pad(event.device)
		if Session.schemes != before:
			Sfx.play("ui_ok")
			get_viewport().set_input_as_handled()


func _on_chosen(id: StringName) -> void:
	match id:
		&"play": Session.go_to(Session.BATTLE)
		&"guide": _open(Page.GUIDE)
		&"options": _open(Page.OPTIONS)
		&"back": _go_back()
		&"quit": get_tree().quit()


func _go_back() -> void:
	_open(Page.MAIN, 3 if _page == Page.GUIDE else 4)


func _on_adjusted(id: StringName, direction: int) -> void:
	match id:
		&"player_1": Session.cycle_scheme(0, direction)
		&"player_2": Session.cycle_scheme(1, direction)
		&"no_fail": Settings.no_fail = not Settings.no_fail
		&"note_speed": Settings.note_speed = clampf(Settings.note_speed + 5.0 * direction, 110.0, 320.0)
		&"audio_offset": Settings.audio_offset_ms = clampf(Settings.audio_offset_ms + 5.0 * direction, -100.0, 400.0)
		&"input_offset": Settings.input_offset_ms = clampf(Settings.input_offset_ms + direction, -100.0, 100.0)
		&"music": Settings.music_volume = clampf(snappedf(Settings.music_volume + 0.05 * direction, 0.05), 0.0, 1.0)
		&"sfx": Settings.sfx_volume = clampf(snappedf(Settings.sfx_volume + 0.05 * direction, 0.05), 0.0, 1.0)
		&"flashing": Settings.reduced_flashing = not Settings.reduced_flashing
		&"hints": Settings.show_hints = not Settings.show_hints
		&"fullscreen": Settings.fullscreen = not Settings.fullscreen
	Settings.commit()


func _on_off(value: bool) -> String:
	return "ON" if value else "OFF"


# --- drawing

func _draw() -> void:
	match _page:
		Page.MAIN:
			_draw_logo(Vector2(960, 196), 150.0)
			VectorFont.draw(self, "ONE STRIKES. ONE GUARDS. THEN YOU SWAP.", Vector2(960, 346), 24.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.12)
			for player in 2:
				_draw_card(player)
			VectorFont.draw(self, "GOT A GAMEPAD? PRESS ANY BUTTON TO JOIN", Vector2(960, 1010), 17.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		Page.GUIDE:
			_draw_guide()
		Page.OPTIONS:
			_draw_logo(Vector2(960, 130), 84.0)
			VectorFont.draw(self, HELP.get(_menu.selected_id(), ""), Vector2(960, 1000), 19.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)


func _draw_logo(at: Vector2, size: float) -> void:
	var twin := VectorFont.width("TWIN", size)
	var gap := size * 0.30
	var total := twin + gap + VectorFont.width("STRIKE", size)
	var left := at.x - total * 0.5
	var glow := 1.25 + 0.4 * _pulse()
	VectorFont.draw(self, "TWIN", Vector2(left, at.y), size, Palette.hot(Palette.STRIKER, glow), HORIZONTAL_ALIGNMENT_LEFT, 0.14, 6.0)
	VectorFont.draw(self, "STRIKE", Vector2(left + twin + gap, at.y), size, Palette.hot(Palette.WARDEN, glow), HORIZONTAL_ALIGNMENT_LEFT, 0.14, 6.0)
	# One cable under both words, orange meeting blue, with a pulse that runs along it every two beats.
	var y := at.y + size * 0.72
	var middle := left + twin + gap * 0.5
	draw_line(Vector2(left, y), Vector2(middle, y), Palette.hot(Palette.STRIKER, 1.2), 5.0)
	draw_line(Vector2(middle, y), Vector2(left + total, y), Palette.hot(Palette.WARDEN, 1.2), 5.0)
	var run := fposmod(_beat * 0.5, 1.0)
	draw_circle(Vector2(lerpf(left, left + total, run), y), 8.0, Palette.hot(Color.WHITE, 2.0))


func _draw_card(player: int) -> void:
	var scheme := Session.schemes[player]
	var area := Rect2(CARD_AT[player], CARD)
	var middle := area.get_center().x
	UiArt.panel(self, area, Palette.TEXT)
	VectorFont.draw(self, "PLAYER %d" % (player + 1), Vector2(middle, area.position.y + 48), 34.0, Palette.TEXT)
	VectorFont.draw(self, scheme.title(), Vector2(middle, area.position.y + 94), 18.0, Palette.DIM.lightened(0.15), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	if scheme.is_bot():
		VectorFont.draw(self, "PLAYS THIS SIDE FOR YOU,", Vector2(middle, area.position.y + 210), 19.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		VectorFont.draw(self, "BOTH ROLES, ALMOST NO MISSES", Vector2(middle, area.position.y + 246), 19.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		return
	for role in 2:
		var y := area.position.y + (184.0 if role == Role.STRIKER else 290.0)
		VectorFont.draw(self, "WHEN YOU ARE THE %s" % Role.title(role), Vector2(middle, y - 38.0), 14.0, Palette.role(role), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		for lane in 4:
			UiArt.button(self, Vector2(middle + (lane - 1.5) * 102.0, y), role, scheme.button_label(role, lane), _inputs[player].held[role][lane])
	VectorFont.draw(self, "LINK: %s" % scheme.link_label(), Vector2(middle, area.position.y + 366), 19.0, Palette.hot(Palette.RESONANCE, 1.1), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	VectorFont.draw(self, "TRY YOUR BUTTONS NOW", Vector2(middle, area.position.y + 398), 13.0, Palette.DIM, HORIZONTAL_ALIGNMENT_CENTER, 0.14)


func _draw_guide() -> void:
	_draw_loop(Rect2(90, 36, 1740, 170))
	_draw_guide_group("STRIKER", Palette.STRIKER, GUIDE_STRIKER, Rect2(90, 232, 850, 408), Role.STRIKER)
	_draw_guide_group("WARDEN", Palette.WARDEN, GUIDE_WARDEN, Rect2(980, 232, 850, 408), Role.WARDEN)
	_draw_guide_group("BOTH OF YOU", Palette.RESONANCE, GUIDE_BOTH, Rect2(90, 666, 1740, 258), Role.STRIKER, 2)


## How a fight works, in four steps from left to right.
func _draw_loop(area: Rect2) -> void:
	UiArt.panel(self, area, Palette.WINDOW)
	var step := area.size.x / LOOP.size()
	for i in LOOP.size():
		var middle := Vector2(area.position.x + step * (i + 0.5), area.position.y + 52.0)
		_draw_guide_icon(LOOP[i][0], middle, Role.STRIKER)
		VectorFont.draw(self, LOOP[i][1], middle + Vector2(0, 56), 16.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		VectorFont.draw(self, LOOP[i][2], middle + Vector2(0, 88), 15.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
		if i > 0:
			VectorFont.draw(self, ">", Vector2(area.position.x + step * i, middle.y), 26.0, Palette.DIM)


func _draw_guide_group(title: String, color: Color, rows: Array, area: Rect2, role: int, columns: int = 1) -> void:
	UiArt.panel(self, area, color)
	VectorFont.draw(self, title, area.position + Vector2(36, 42), 28.0, Palette.hot(color, 1.4), HORIZONTAL_ALIGNMENT_LEFT)
	@warning_ignore("integer_division")
	var per_column := rows.size() / columns
	for i in rows.size():
		@warning_ignore("integer_division")
		var column := i / per_column
		var y := area.position.y + 112.0 + (i % per_column) * 80.0
		var at := Vector2(area.position.x + 96.0 + column * 890.0, y)
		_draw_guide_icon(rows[i][0], at, role)
		VectorFont.draw(self, rows[i][1], Vector2(at.x + 90.0, y - 14.0), 21.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_LEFT)
		VectorFont.draw(self, rows[i][2], Vector2(at.x + 90.0, y + 16.0), 17.0, Palette.DIM.lightened(0.2), HORIZONTAL_ALIGNMENT_LEFT, 0.13)


func _draw_guide_icon(icon: String, at: Vector2, role: int) -> void:
	draw_set_transform(at, 0.0, Vector2(0.92, 0.92))
	match icon:
		"strike", "block": NoteArt.tap(self, role, 1.0)
		"heavy": NoteArt.heavy(self, false, _time, 1.0)
		"finisher": NoteArt.finisher(self, true, false, _time, 1.0)
		"window":
			draw_rect(Rect2(-52, -30, 104, 60), Palette.fade(Palette.WINDOW, 0.45))
			for x: float in [-52.0, 52.0]:
				draw_line(Vector2(x, -30), Vector2(x, 30), Palette.hot(Palette.WINDOW, 1.4), 5.0)
			NoteArt.tap(self, Role.STRIKER, 1.0)
		"parry": NoteArt.parry(self, _time, 1.0)
		"redirect":
			draw_set_transform(at + Vector2(-26, 14), 0.0, Vector2(0.62, 0.62))
			NoteArt.redirect(self, false, 1.0)
			draw_set_transform(at + Vector2(26, -14), 0.0, Vector2(0.62, 0.62))
			NoteArt.redirect(self, true, 1.0)
		"drill", "brace", "resonance":
			var color := Palette.RESONANCE if icon == "resonance" else Palette.role(role)
			draw_rect(Rect2(-24, -38, 48, 46), Palette.fade(color, 0.45))
			for x: float in [-24.0, 24.0]:
				draw_line(Vector2(x, -38), Vector2(x, 8), Palette.hot(color, 1.2), 4.0)
			var note := ChartNote.new()
			note.role = role
			note.kind = { "drill": ChartNote.Kind.DRILL, "brace": ChartNote.Kind.BRACE, "resonance": ChartNote.Kind.RESONANCE }[icon]
			draw_set_transform(at + Vector2(0, 10), 0.0, Vector2(0.72, 0.72))
			NoteArt.hold_head(self, note, _time, 1.0)
		"cover":
			draw_set_transform(at + Vector2(0, -15), 0.0, Vector2(0.7, 0.7))
			NoteArt.cover(self, Role.STRIKER, 1.0)
			draw_set_transform(at + Vector2(0, 19), 0.0, Vector2(0.7, 0.7))
			NoteArt.cover(self, Role.WARDEN, 1.0)
		"swap":
			draw_rect(Rect2(-52, -26, 104, 24), Palette.fade(Palette.WARDEN, 0.4))
			draw_rect(Rect2(-52, 2, 104, 24), Palette.fade(Palette.STRIKER, 0.4))
			draw_line(Vector2(-58, 0), Vector2(58, 0), Palette.hot(Color.WHITE, 1.6), 6.0)
		"link":
			draw_circle(Vector2(-34, 0), 14.0, Palette.hot(Palette.STRIKER, 1.2))
			draw_circle(Vector2(34, 0), 14.0, Palette.hot(Palette.WARDEN, 1.2))
			draw_line(Vector2(-18, 0), Vector2(18, 0), Palette.hot(Palette.RESONANCE, 1.4), 6.0)
	draw_set_transform(Vector2.ZERO)
