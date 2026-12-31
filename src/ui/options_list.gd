class_name OptionsList
extends RefCounted
## What is in the options: the rows of every tab, what they do, and a line of help for each.
## The page itself is in title.gd, the values are in Settings.

enum Tab { GAME, DISPLAY, AUDIO, CONTROLS, CALIBRATION }   ## their names are on the screen

## [the layout, how it is called on its row and on its page]
const LAYOUTS := {
	&"gamepad": [ControlScheme.Type.GAMEPAD, "GAMEPAD BUTTONS"],
	&"keyboard_left": [ControlScheme.Type.KEYBOARD_LEFT, "KEYBOARD, LEFT SIDE"],
	&"keyboard_right": [ControlScheme.Type.KEYBOARD_RIGHT, "KEYBOARD, RIGHT SIDE"],
	&"keyboard_both": [ControlScheme.Type.KEYBOARD_BOTH, "KEYBOARD, TWO HANDS"],
}

const HELP := {
	&"no_fail": "YOU CAN'T LOSE. GOOD FOR LEARNING THE SONG",
	&"note_speed": "FASTER NOTES ARE FURTHER APART AND EASIER TO TELL APART",
	&"hints": "SHORT TIPS UNDER YOUR LANES WHILE YOU PLAY",
	&"display_mode": "F11 SWITCHES BETWEEN THE WINDOW AND THE REST",
	&"resolution": "HOW BIG THE WINDOW IS. WITHOUT A WINDOW IT IS ALWAYS AS SHARP AS YOUR SCREEN",
	&"vsync": "OFF CAN BE A LITTLE FASTER, BUT THE PICTURE MAY TEAR. CALIBRATE AGAIN AFTER A CHANGE",
	&"max_fps": "A LIMIT KEEPS THE COMPUTER COOL AND QUIET. HIGHER FEELS QUICKER",
	&"show_fps": "HOW MANY PICTURES PER SECOND YOU GET, IN THE TOP RIGHT CORNER",
	&"shake": "HOW MUCH THE SCREEN SHAKES WHEN SOMETHING BIG HAPPENS",
	&"flashing": "SOFTER FLASHES, NO BLINKING, NO GLITCHES, LESS SHAKE",
	&"output": "WHERE THE SOUND COMES OUT. CALIBRATE AGAIN AFTER A CHANGE",
	&"master": "HOW LOUD EVERYTHING IS",
	&"music": "HOW LOUD THE SONG IS",
	&"sfx": "HOW LOUD HITS, PARRIES AND WARNINGS ARE",
	&"mute": "NO SOUND WHILE YOU ARE IN ANOTHER WINDOW",
	&"gamepad": "SEE AND CHANGE THE BUTTONS. THEY ARE THE SAME ON EVERY GAMEPAD",
	&"keyboard_left": "SEE AND CHANGE THE KEYS OF PLAYER 1, WHEN TWO SHARE A KEYBOARD",
	&"keyboard_right": "SEE AND CHANGE THE KEYS OF PLAYER 2, WHEN TWO SHARE A KEYBOARD",
	&"keyboard_both": "SEE AND CHANGE THE KEYS FOR PLAYING ALONE",
	&"shared": "WHETHER YOUR HANDS STAY OR MOVE WHEN THE SONG SWAPS YOUR ROLES",
	&"rumble": "HOW STRONG GAMEPADS SHAKE IN YOUR HANDS",
	&"calibrate": "LINES UP SOUND, PICTURE AND YOUR PRESSES. ONE PERSON IS ENOUGH, HALF A MINUTE",
	&"sound_delay": "ONE FOR THE WHOLE COMPUTER. RAISE IT IF YOU SEE THE BEAT BEFORE YOU HEAR IT",
	&"press_delay_1": "FOR PLAYER 1'S BUTTONS: A WIRELESS GAMEPAD IS LATER THAN A KEYBOARD. RAISE IT IF YOU ARE OFTEN LATE",
	&"press_delay_2": "FOR PLAYER 2'S BUTTONS. THE SAME AS PLAYER 1, UNLESS YOU BOTH TOOK PART OR CHANGE IT HERE",
}


## In the form that MenuList.open() wants.
static func rows(tab: Tab) -> Array:
	match tab:
		Tab.GAME:
			return [
				[&"no_fail", "NO-FAIL", func() -> String: return on_off(Settings.no_fail)],
				[&"note_speed", "NOTE SPEED", func() -> String: return "%d" % Settings.note_speed],
				[&"hints", "HINTS", func() -> String: return on_off(Settings.show_hints)],
			]
		Tab.DISPLAY:
			return [
				[&"display_mode", "DISPLAY MODE", func() -> String: return ["WINDOW", "BORDERLESS", "FULL SCREEN"][display_mode()], MenuList.Kind.ONE_BY_ONE],
				[&"resolution", "RESOLUTION", _resolution, MenuList.Kind.ONE_BY_ONE],
				[&"vsync", "V-SYNC", func() -> String: return on_off(Settings.vsync)],
				[&"max_fps", "FPS LIMIT", func() -> String: return "%d" % Settings.max_fps if Settings.max_fps > 0 else "NO LIMIT", MenuList.Kind.ONE_BY_ONE],
				[&"show_fps", "SHOW FPS", func() -> String: return on_off(Settings.show_fps)],
				[&"shake", "SCREEN SHAKE", func() -> String: return _percent(Settings.shake_strength)],
				[&"flashing", "LESS FLASHING", func() -> String: return on_off(Settings.reduced_flashing)],
			]
		Tab.AUDIO:
			return [
				[&"output", "OUTPUT", func() -> String: return device_label(_device_now()), MenuList.Kind.ONE_BY_ONE],
				[&"master", "MASTER VOLUME", func() -> String: return _percent(Settings.master_volume)],
				[&"music", "MUSIC", func() -> String: return _percent(Settings.music_volume)],
				[&"sfx", "EFFECTS", func() -> String: return _percent(Settings.sfx_volume)],
				[&"mute", "MUTE IN BACKGROUND", func() -> String: return on_off(Settings.mute_in_background)],
			]
		Tab.CONTROLS:
			var all := []
			for id: StringName in LAYOUTS:
				all.append([id, LAYOUTS[id][1], preset_name.bind(LAYOUTS[id][0]), MenuList.Kind.PICK])
			return all + [[&"rumble", "RUMBLE", func() -> String: return _percent(Settings.rumble)]]
	return [
		[&"calibrate", "CALIBRATE"],
		[&"sound_delay", "SOUND DELAY", func() -> String: return "%+d MS" % roundi(Settings.sound_delay_ms)],
		[&"press_delay_1", "PRESS DELAY P1", func() -> String: return "%+d MS" % roundi(Settings.press_delay_p1_ms)],
		[&"press_delay_2", "PRESS DELAY P2", func() -> String: return "%+d MS" % roundi(Settings.press_delay_p2_ms)],
	]


## Left or right on a row. The caller saves it with Settings.commit(). `pad` is the gamepad that was used, or below 0.
static func adjust(id: StringName, direction: int, pad: int = -1) -> void:
	match id:
		&"no_fail": Settings.no_fail = not Settings.no_fail
		&"note_speed": Settings.nudge("note_speed", 5.0 * direction)
		&"hints": Settings.show_hints = not Settings.show_hints
		&"display_mode":
			var mode := posmod(display_mode() + direction, 3)
			Settings.fullscreen = mode > 0
			if mode > 0:
				Settings.borderless = mode == 1
		&"resolution":
			if not Settings.fullscreen:
				var heights := Settings.window_heights(_screen_room())
				Settings.window_height = _next(heights, Settings.window_height, direction)
		&"vsync": Settings.vsync = not Settings.vsync
		&"max_fps": Settings.max_fps = _next(Settings.FRAME_LIMITS, Settings.max_fps, direction)
		&"show_fps": Settings.show_fps = not Settings.show_fps
		&"shake": _nudge_percent("shake_strength", 0.1 * direction)
		&"flashing": Settings.reduced_flashing = not Settings.reduced_flashing
		&"output": Settings.output_device = _next(AudioServer.get_output_device_list(), _device_now(), direction)
		&"master": _nudge_percent("master_volume", 0.05 * direction)
		&"music": _nudge_percent("music_volume", 0.05 * direction)
		&"sfx": _nudge_percent("sfx_volume", 0.05 * direction)
		&"mute": Settings.mute_in_background = not Settings.mute_in_background
		&"rumble":
			_nudge_percent("rumble", 0.1 * direction)
			if pad >= 0 and Settings.rumble > 0.0:
				Input.start_joy_vibration(pad, 0.5 * Settings.rumble, 0.9 * Settings.rumble, 0.2)  # to feel what it means
		&"sound_delay": Settings.nudge("sound_delay_ms", 5.0 * direction)
		&"press_delay_1": Settings.nudge("press_delay_p1_ms", direction)
		&"press_delay_2": Settings.nudge("press_delay_p2_ms", direction)


static func preset_name(of_type: ControlScheme.Type) -> String:
	return ControlScheme.Preset.keys()[ControlScheme.picked(of_type)]


## What the layout that is in use is good for.
static func preset_help(of_type: ControlScheme.Type) -> String:
	match ControlScheme.picked(of_type):
		ControlScheme.Preset.MODERN: return "EVERY LANE HAS ITS OWN FINGER, IN THE SAME ORDER AS ON THE SCREEN"
		ControlScheme.Preset.CLASSIC: return "LEFT, DOWN, UP, RIGHT, LIKE IN A DANCE GAME"
	return "YOUR OWN BUTTONS. PICK ANY ROW BELOW TO CHANGE IT"


static func on_off(value: bool) -> String:
	return "ON" if value else "OFF"


## 0 for a window, 1 for borderless, 2 for full screen.
static func display_mode() -> int:
	return 0 if not Settings.fullscreen else 1 if Settings.borderless else 2


## Windows calls a device "Headphones (2- Arctis 7+)". Long names lose what is in the brackets, then their end.
static func device_label(device: String, room: int = 30) -> String:
	if device == Settings.DEFAULT_DEVICE:
		return "SAME AS THE COMPUTER"
	var text := device.to_upper()
	if text.length() > room and text.find(" (") > 0:
		text = text.left(text.find(" ("))
	var can_be_drawn := ""
	for letter in text:
		if letter == " " or VectorFont.SHAPES.has(letter):
			can_be_drawn += letter
	can_be_drawn = can_be_drawn.strip_edges()
	if can_be_drawn.length() < 3:
		return "DEVICE %d" % AudioServer.get_output_device_list().find(device)
	return can_be_drawn if can_be_drawn.length() <= room else can_be_drawn.left(room - 2).strip_edges() + ".."


## What is really in use. The saved one may be unplugged.
static func _device_now() -> String:
	return Settings.output_device if Settings.output_device in AudioServer.get_output_device_list() else Settings.DEFAULT_DEVICE


static func _resolution() -> String:
	if Settings.fullscreen:
		return "YOUR SCREEN"
	var heights := Settings.window_heights(_screen_room())
	var size := Settings.window_size(mini(Settings.window_height, heights[-1]))
	return "%d X %d" % [size.x, size.y]


static func _screen_room() -> Vector2i:
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


static func _nudge_percent(key: String, by: float) -> void:
	Settings.set(key, clampf(snappedf(Settings.get(key) + by, absf(by)), 0.0, 1.0))


## The next entry of a list, around the end. From a value that isn't in the list it goes to one that is.
static func _next(list: Array, now: Variant, direction: int) -> Variant:
	var at := list.find(now)
	return list[0] if at < 0 else list[posmod(at + direction, list.size())]
