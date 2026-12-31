class_name BeatManager
extends Node
## The song clock. Everything in the game reads the time from here, and it reads it from the audio.
##
## Asking the audio player for its position is not enough: that number only moves when the sound
## card asks for another block, so it jumps in steps of 10 ms or more. Instead the clock runs
## smoothly on frame time and is gently pulled toward the audio, so it never drifts and never
## goes backwards.

signal beat_passed(beat: int)
signal bar_passed(bar: int)      ## counts from 1, like the chart files
signal song_ended

const PULL := 8.0                ## how quickly small errors are corrected
const SNAP := 0.06               ## seconds of error (after a stutter) that are corrected at once
const LATENCY_CHECK_EVERY := 2.0

var song_time: float = 0.0       ## seconds into the song that the players are hearing right now
var song_beat: float = 0.0
var sec_per_beat: float = 0.5
var is_running: bool = false
var is_raw: bool = false         ## ignores the player's timing settings. Calibration measures with this on

var _music: AudioStreamPlayer
var _beats_per_bar: int = 4
var _latency: float = 0.0
var _latency_timer: float = 0.0
var _last_update_usec: int = 0
var _last_beat: int = -1
var _movie: bool = OS.has_feature("movie")


func _init() -> void:
	process_priority = -100  # update before anything that reads the clock


func start(music: AudioStreamPlayer, chart: Chart) -> void:
	_music = music
	sec_per_beat = chart.sec_per_beat
	_beats_per_bar = chart.beats_per_bar
	var start_time := chart.start_beat * sec_per_beat
	_last_beat = floori(chart.start_beat) - 1
	_latency = AudioServer.get_output_latency()
	song_time = start_time - _latency
	song_beat = song_time / sec_per_beat
	_last_update_usec = Time.get_ticks_usec()
	_music.play(start_time)
	is_running = true


func set_paused(paused: bool) -> void:
	_music.stream_paused = paused
	is_running = not paused
	_last_update_usec = Time.get_ticks_usec()


func stop() -> void:
	is_running = false


## 1.0 exactly on a beat, fading to 0 before the next one. Handy for anything that should pulse.
func pulse(sharpness: float = 3.0) -> float:
	return pow(1.0 - fposmod(song_beat, 1.0), sharpness)


## The song time to use for a button press that is being handled right now.
## Input is read once per frame, so a press happened at some moment since the last one: on average half way.
func input_time(player: int) -> float:
	var since_update := 0.0 if _movie else (Time.get_ticks_usec() - _last_update_usec) / 1_000_000.0
	var delay := 0.0 if is_raw else Settings.press_delay_ms(player) / 1000.0
	return song_time + since_update * 0.5 - delay


func _process(delta: float) -> void:
	if not is_running:
		return
	_latency_timer += delta
	if _latency_timer > LATENCY_CHECK_EVERY:
		_latency_timer = 0.0
		_latency = AudioServer.get_output_latency()

	var next := song_time + delta * _music.pitch_scale
	if _music.playing:
		var heard := _music.get_playback_position() - _latency
		if not is_raw:
			heard -= Settings.sound_delay_ms / 1000.0
		if not _movie:
			heard += minf(AudioServer.get_time_since_last_mix(), 0.1)
		var error := heard - next
		next += error if absf(error) > SNAP else error * minf(1.0, delta * PULL)
	move_to(next)
	if not _music.playing:
		is_running = false
		song_ended.emit()


## Moves the song forward and announces the beat. Happens every frame. The tests also call it
## directly, to play a song faster than real time.
func move_to(time: float) -> void:
	_last_update_usec = Time.get_ticks_usec()
	song_time = maxf(song_time, time)
	song_beat = song_time / sec_per_beat
	var whole := floori(song_beat)
	if whole > _last_beat:
		_last_beat = whole
		if whole >= 0:
			beat_passed.emit(whole)
			if whole % _beats_per_bar == 0:
				@warning_ignore("integer_division")
				bar_passed.emit(whole / _beats_per_bar + 1)
