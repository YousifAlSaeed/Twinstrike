extends Node
## Player preferences, saved to user://settings.cfg. Autoloaded as `Settings`.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
const SAVED := [
	"audio_offset_ms", "input_offset_ms", "note_speed", "music_volume", "sfx_volume",
	"no_fail", "reduced_flashing", "fullscreen", "show_hints",
]

var audio_offset_ms: float = 0.0     ## raise this if the picture is ahead of the sound (Bluetooth, some TVs)
var input_offset_ms: float = 0.0     ## raise this if your hits keep reading as late
var note_speed: float = 175.0        ## pixels per beat
var music_volume: float = 0.9
var sfx_volume: float = 0.8
var no_fail: bool = false
var reduced_flashing: bool = false   ## tones down flashes, glitches and screen shake
var fullscreen: bool = false
var show_hints: bool = true

var _can_save: bool = true


func _ready() -> void:
	Input.use_accumulated_input = false  # deliver every press on its own, never merged
	# Tests and recordings must not depend on, or change, the player's own settings.
	_can_save = DisplayServer.get_name() != "headless" and not OS.has_feature("movie")
	if _can_save:
		_load()
	apply()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and (key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed)):
		fullscreen = not fullscreen
		commit()


## Call after changing any value.
func commit() -> void:
	apply()
	changed.emit()
	if not _can_save:
		return
	var file := ConfigFile.new()
	for key: String in SAVED:
		file.set_value(SECTION, key, get(key))
	file.save(PATH)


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


func _load() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	for key: String in SAVED:
		set(key, file.get_value(SECTION, key, get(key)))


func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_linear(index, volume)
		AudioServer.set_bus_mute(index, volume <= 0.001)
