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
	"playthrough": "res://tests/test_playthrough.gd",
}


func _ready() -> void:
	var wanted := OS.get_cmdline_user_args()
	var failed := 0
	for suite_name: String in SUITES:
		if wanted.is_empty() or suite_name in wanted:
			failed += await _run(suite_name)
	print("ALL PASSED" if failed == 0 else "%d FAILED" % failed)
	get_tree().quit(0 if failed == 0 else 1)


func _run(suite_name: String) -> int:
	var suite: TestSuite = (load(SUITES[suite_name]) as GDScript).new()
	add_child(suite)
	var tests := 0
	for method in suite.get_method_list():
		if method.name.begins_with("test_"):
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
