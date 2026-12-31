extends Node
## Plays one-shot sounds by file name: Sfx.play("parry"). Autoloaded as `Sfx`.
## Every .wav in res://audio/sfx is loaded at startup, so the first hit of a song never stutters.

const FOLDER := "res://audio/sfx/"
const VOICES := 24

## Loudness of each sound in decibels. Anything not listed plays at 0.
const LEVELS := {
	"strike": -11.0, "strike_perfect": -10.0, "heavy": -7.0, "block": -10.0, "parry": -8.0,
	"redirect": -11.0, "cover": -9.0, "twin": -17.0, "finisher": -4.0, "breaker": -3.0,
	"window_open": -9.0, "window_up": -9.0, "collapse": -6.0, "miss": -9.0, "hurt": -7.0, "jam": -9.0,
	"count": -8.0, "warning": -8.0, "siren": -12.0, "swap": -5.0,
	"resonance": -7.0, "resonance_break": -8.0, "charge_full": -9.0, "stagger": -8.0,
	"roar": -6.0, "core": -8.0, "boss_die": -2.0, "severed": -4.0,
	"link_call": -10.0, "wrong": -16.0, "ui_move": -16.0, "ui_ok": -12.0,
}

var _sounds: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".wav"):
			_sounds[file.get_basename()] = load(FOLDER + file)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)


func play(sound: String, pitch: float = 1.0, extra_db: float = 0.0) -> void:
	if not _sounds.has(sound):
		push_warning("No sound called '%s' in %s" % [sound, FOLDER])
		return
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.pitch_scale = pitch
	voice.volume_db = LEVELS.get(sound, 0.0) + extra_db
	voice.play()
