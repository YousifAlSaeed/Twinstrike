extends Node
## Player preferences, saved to user://settings.cfg. Autoloaded as `Settings`.

signal changed

const PATH := "user://settings.cfg"
const SECTION := "settings"
const SAVED := [
	"sound_delay_ms", "press_delay_p1_ms", "press_delay_p2_ms", "calibrated_on",
	"note_speed", "music_volume", "sfx_volume", "cpu_skill",
	"no_fail", "reduced_flashing", "fullscreen", "show_hints", "last_song", "last_host",
	"borderless", "window_height", "vsync", "max_fps", "show_fps", "shake_strength",
	"output_device", "master_volume", "mute_in_background", "rumble", "buttons", "skip_calibration_warning",
	"one_board", "board_letters", "timing_ball",
]
## Lowest and highest value of every number. The menus and a damaged file both have to stay inside.
const LIMITS := {
	"sound_delay_ms": [-200.0, 400.0], "press_delay_p1_ms": [-100.0, 300.0], "press_delay_p2_ms": [-100.0, 300.0],
	"note_speed": [110.0, 320.0], "music_volume": [0.0, 1.0], "sfx_volume": [0.0, 1.0], "cpu_skill": [0, 2],
	"window_height": [720, 4320], "max_fps": [0, 1000], "shake_strength": [0.0, 1.0], "master_volume": [0.0, 1.0], "rumble": [0.0, 1.0],
}
const WINDOW_HEIGHTS := [720, 900, 1080, 1440, 1800, 2160]   ## the game is always 16:9
const FRAME_LIMITS := [0, 60, 120, 144, 165, 240, 360]        ## 0 is no limit
const DEFAULT_DEVICE := "Default"                             ## Godot's name for whatever the system uses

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
var borderless: bool = true          ## what kind of full screen: a window without a frame, or the whole screen for the game alone
var window_height: int = 900         ## of the window, when it isn't full screen
var vsync: bool = true
var max_fps: int = 0                 ## 0 is no limit
var show_fps: bool = false
var shake_strength: float = 1.0
var output_device: String = DEFAULT_DEVICE
var master_volume: float = 1.0
var mute_in_background: bool = false
var rumble: float = 1.0
var skip_calibration_warning: bool = false
## Which layouts people picked, and the buttons they changed. ControlScheme has them and checks what comes out of a file.
var buttons: Dictionary:
	get: return ControlScheme.bound_to_save()
	set(saved): ControlScheme.load_bound(saved)
var show_hints: bool = true
var one_board: bool = false          ## both players' notes on one board, see SharedBoard. The next fight has it
var board_letters: bool = false      ## that board also says which button is for which lane
var timing_ball: bool = false        ## and its notes have a ball that has to be in a ring on the beat
var last_host: String = ""           ## the address that was joined most recently
var last_song: String = ""           ## the level that was started most recently, so the lobby opens on it

var _can_save: bool = true
## See _has_changed(). It starts with what the project settings do anyway.
var _applied: Dictionary = { "window_height": 900, "vsync": true, "output_device": DEFAULT_DEVICE }
var _is_in_background: bool = false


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_is_in_background = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_apply_mute()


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
	AudioServer.set_bus_volume_linear(0, master_volume)
	_apply_mute()
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	if not _can_save:
		return  # tests and recordings decide these for themselves
	_apply_window()
	if _has_changed("vsync"):
		# Mailbox shows the newest picture without waiting. Where there is none, Godot takes the normal kind.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_MAILBOX if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps
	if _has_changed("output_device") and output_device in AudioServer.get_output_device_list():
		AudioServer.output_device = output_device


func _apply_window() -> void:
	var mode := DisplayServer.WINDOW_MODE_WINDOWED
	if fullscreen:
		mode = DisplayServer.WINDOW_MODE_FULLSCREEN if borderless else DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var now := DisplayServer.window_get_mode()
	var was_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if now != mode and (fullscreen or was_full):
		DisplayServer.window_set_mode(mode)
	# Only when it was changed here: people can also drag the window to any size they like.
	if not fullscreen and (_has_changed("window_height") or was_full):
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var size := window_size(mini(window_height, window_heights(screen.size)[-1]))
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			@warning_ignore("integer_division")
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


static func window_size(height: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(height * 16 / 9, height)


## The window sizes that fit on this screen. There is always at least one.
static func window_heights(screen: Vector2i) -> Array:
	var fitting := WINDOW_HEIGHTS.filter(func(height: int) -> bool: return height <= screen.y and window_size(height).x <= screen.x)
	return fitting if not fitting.is_empty() else [WINDOW_HEIGHTS[0]]


## True whenever the setting is not what it was the last time somebody asked.
func _has_changed(key: String) -> bool:
	if _applied.get(key) == get(key):
		return false
	_applied[key] = get(key)
	return true


func _apply_mute() -> void:
	if _can_save:
		AudioServer.set_bus_mute(0, master_volume <= 0.001 or (mute_in_background and _is_in_background))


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
