extends Node
## Runs the tests without opening a window:
##   godot --headless --path . res://tests/test_runner.tscn
## Add suite names to run only some of them:
##   godot --headless --path . res://tests/test_runner.tscn -- chart link

const SUITES := {
	"chart": "res://tests/test_chart.gd",
	"roles": "res://tests/test_roles.gd",
	"judge": "res://tests/test_judge.gd",
	"link": "res://tests/test_link.gd",
	"input": "res://tests/test_input.gd",
	"menus": "res://tests/test_menus.gd",
	"calibration": "res://tests/test_calibration.gd",
	"fuzz": "res://tests/test_fuzz.gd",
	"lesson": "res://tests/test_lesson.gd",
	"playthrough": "res://tests/test_playthrough.gd",
	"playthrough2": "res://tests/test_playthrough_2.gd",
	"playthrough3": "res://tests/test_playthrough_3.gd",
	"shared": "res://tests/test_shared.gd",
	"sharedfights": "res://tests/test_shared_fights.gd",
	"sharedfights2": "res://tests/test_shared_fights_2.gd",
	"sharedfights3": "res://tests/test_shared_fights_3.gd",
	"online": "res://tests/test_online.gd",
	"onlinewaits": "res://tests/test_online_waits.gd",
	"onlinemenus": "res://tests/test_online_menus.gd",
	"twogames": "res://tests/test_two_games.gd",
	"twogames2": "res://tests/test_two_games_2.gd",
	"twogames3": "res://tests/test_two_games_3.gd",
	"twogames4": "res://tests/test_two_games_4.gd",
	"twogameslong": "res://tests/test_two_games_long.gd",
	"scenes": "res://tests/test_scenes.gd",
	"board": "res://tests/test_board.gd",
	"feedback": "res://tests/test_feedback.gd",
	"fulllesson": "res://tests/test_fullsong_lesson.gd",
	"fullsong": "res://tests/test_fullsong.gd",
	"fullsong2": "res://tests/test_fullsong_2.gd",
	"fullsong3": "res://tests/test_fullsong_3.gd",
	"keys": "res://tests/test_keys.gd",
	"pads": "res://tests/test_pads.gd",
	"keys2": "res://tests/test_keys_2.gd",
	"pads2": "res://tests/test_pads_2.gd",
}


func _ready() -> void:
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 1  # without a window Godot naps 7 ms after every frame
	Session.is_pinned = true
	Session.has_warned = true  # nobody ever calibrated here, and only one test wants to hear about it
	Records.path = "user://test_records_%d.cfg" % OS.get_process_id()  # suites and other copies of the project run at the same time
	Session.song_path = Session.SONGS[1]  # a real fight, not the lesson
	var wanted := OS.get_cmdline_user_args()
	var failed := 0
	for suite_name: String in SUITES:
		if wanted.is_empty() or suite_name in wanted:
			failed += await _run(suite_name)
	for ending: String in ["", Records.COPY, Records.DAMAGED]:
		DirAccess.remove_absolute(Records.path + ending)
	print("ALL PASSED" if failed == 0 else "%d FAILED" % failed)
	for voice: AudioStreamPlayer in Sfx.get_children():
		voice.stop()  # Godot reports sounds that are still ringing at exit as errors
	var quiet_at := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < quiet_at:  # a timer would count the last frame too, and that one can be longer than this
		await get_tree().process_frame
	get_tree().quit(0 if failed == 0 else 1)


func _run(suite_name: String) -> int:
	var suite: TestSuite = (load(SUITES[suite_name]) as GDScript).new()
	add_child(suite)
	var tests := 0
	var done: Dictionary[String, bool] = {}   # a test that overrides another is listed twice
	for method in suite.get_method_list():
		if method.name.begins_with("test_") and not done.has(method.name):
			done[method.name] = true
			tests += 1
			suite.current = method.name
			@warning_ignore("redundant_await")
			await suite.call(method.name)
	print("%-12s %3d tests, %5d checks, %d failed" % [suite_name, tests, suite.checks, suite.failures.size()])
	for message in suite.failures:
		print("    FAIL ", message)
	var failed := suite.failures.size()
	if tests == 0:
		print("    FAIL no tests found: the script probably has an error")
		failed = 1
	suite.queue_free()
	return failed
