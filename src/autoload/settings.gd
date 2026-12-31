extends Node
## Player preferences, saved to user://settings.cfg. Autoloaded as `Settings`.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
const SAVED := [
	"sound_delay_ms", "press_delay_p1_ms", "press_delay_p2_ms", "calibrated_on",
	"note_speed", "music_volume", "sfx_volume", "cpu_skill",
	"no_fail", "reduced_flashing", "fullscreen", "show_hints", "last_song", "last_host",
]
## Lowest and highest value of every number. The menus and a damaged file both have to stay inside.
const LIMITS := {
	"sound_delay_ms": [-200.0, 400.0], "press_delay_p1_ms": [-100.0, 300.0], "press_delay_p2_ms": [-100.0, 300.0],
	"note_speed": [110.0, 320.0], "music_volume": [0.0, 1.0], "sfx_volume": [0.0, 1.0], "cpu_skill": [0, 2],
}

# Timing. The calibration screen measures these, see src/core/tap_test.gd for how they fit together.
var sound_delay_ms: float = 0.0      ## how far the sound is behind the picture (Bluetooth). Below zero: the picture is behind
var press_delay_p1_ms: float = 0.0   ## how late each player's presses arrive
var press_delay_p2_ms: float = 0.0
var calibrated_on: String = ""       ## the date of the last calibration, empty if there never was one

var note_speed: float = 175.0        ## pixels per beat
var music_volume: float = 0.9
var sfx_volume: float = 0.8
var cpu_skill: int = 1               ## index into BotPlayer.SKILLS
var no_fail: bool = false
var reduced_flashing: bool = false   ## softer flashes, less shake, and no blinking or glitches
var fullscreen: bool = false
var show_hints: bool = true
var last_host: String = ""           ## the address that was joined most recently
var last_song: String = ""           ## the level that was started most recently, so the lobby opens on it

var _can_save: bool = true


func _ready() -> void:
	Input.use_accumulated_input = false  # deliver every press on its own, never merged
	# Tests and recordings must not depend on, or change, the player's own settings.
	_can_save = DisplayServer.get_name() != "headless" and not OS.has_feature("movie")
	if _can_save:
		load_from(PATH)
	apply()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and (key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed)):
		fullscreen = not fullscreen
		commit()


func press_delay_ms(player: int) -> float:
	return press_delay_p1_ms if player == 0 else press_delay_p2_ms


## Changes a number and keeps it inside its limits. Call commit() afterwards.
func nudge(key: String, by: float) -> void:
	set(key, _limited(key, get(key) + by))


## Call after changing any value.
func commit() -> void:
	apply()
	changed.emit()
	if _can_save:
		save_to(PATH)


func apply() -> void:
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	if _can_save:
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and (fullscreen or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(mode)


## Multiply any flash or shake by this.
func flash_scale() -> float:
	return 0.25 if reduced_flashing else 1.0


## For anything that blinks or flickers: what it shows right now, or one steady value with LESS FLASHING on.
func steady(blinking: float, calm: float) -> float:
	return calm if reduced_flashing else blinking


func save_to(path: String) -> void:
	var file := ConfigFile.new()
	for key: String in SAVED:
		file.set_value(SECTION, key, get(key))
	file.save(path)


## Anything missing, damaged or out of range keeps a sensible value, so a bad file can't break the game.
func load_from(path: String) -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key: String in SAVED:
		if not file.has_section_key(SECTION, key):
			continue
		var value: Variant = file.get_value(SECTION, key)
		if value is int and get(key) is float:
			value = float(value)
		if typeof(value) == typeof(get(key)):
			set(key, _limited(key, value))


func _limited(key: String, value: Variant) -> Variant:
	if not LIMITS.has(key):
		return value
	if not is_finite(value):
		return get(key)
	return clamp(value, LIMITS[key][0], LIMITS[key][1])


func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume)
		AudioServer.set_bus_mute(index, volume <= 0.001)
