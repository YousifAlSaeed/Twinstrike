extends TestSuite
## Starts the game twice, as two separate programs, and lets them play a fight together over a bad line: from the
## title screen to the results. Runs in real time, because the point is that two real clocks agree.

const PATIENCE := 100.0
## Seconds that the two songs may be apart. Without a window Godot has no real sound card. The pretend one starts
## a song up to 0.093 s late, also after a pause, and then runs a little slow, a different little in each game.
## With real sound cards they were 0.02 s apart at most.
const SAME_MOMENT := 0.3
const STUTTER := 0.2             ## seconds that the sound gets stuck in online_game.gd

var line: BadLine
var logs: Array[String] = []
var stories: Array[String] = []    ## what each game went through

var _pids: Array[int] = []


## Plays with these options and returns what the host and the guest had to say. `during` gets the seconds since the start.
func _run(host_options: Array, guest_options: Array, both: Array, during: Callable = Callable(), patience: float = PATIENCE) -> Array:
	var port := BadLine.free_port()
	line = BadLine.new(port + 1, port, 0.04, 0.03, 0.08)
	add_child(line)
	var files: Array[String] = []
	logs.clear()
	stories.clear()
	_pids.clear()
	for role: String in ["host", "guest"]:
		var file := ProjectSettings.globalize_path("user://two_games_%d_%s" % [port, role])
		files.append(file + ".txt")
		logs.append(file + ".log")
		var arguments := ["--headless", "--audio-driver", OS.get_environment("TWIN_AUDIO") if OS.has_environment("TWIN_AUDIO") else "Dummy", "--path", ProjectSettings.globalize_path("res://"), "--log-file", logs[-1], "res://tests/online_game.tscn", "--",
				"role=" + role, "port=%d" % (port if role == "host" else port + 1), "out=" + files[-1]]
		_pids.append(OS.create_process(OS.get_executable_path(), arguments + both + (host_options if role == "host" else guest_options)))
	var time := 0.0
	while _pids.any(func(pid: int) -> bool: return OS.is_process_running(pid)) and time < patience:
		await get_tree().process_frame
		time += get_process_delta_time()
		if during.is_valid():
			during.call(time)
	var told := []
	for i in 2:
		if OS.is_process_running(_pids[i]):
			OS.kill(_pids[i])
		check(FileAccess.file_exists(files[i]), "game %d got to an end" % (i + 1))
		told.append(str_to_var(FileAccess.get_file_as_string(files[i])) if FileAccess.file_exists(files[i]) else {})
		stories.append(FileAccess.get_file_as_string(logs[i]))
		for text in stories[i].split("\n"):
			check(not text.contains("ERROR"), "game %d: %s" % [i + 1, text])
		if told[i].is_empty():
			print("game %d:\n%s" % [i + 1, stories[i]])
		for file: String in [files[i], logs[i]]:
			DirAccess.remove_absolute(file)
	line.free()
	return told


## How far apart the two songs were, in seconds: the worst moment between two pauses, in this part of the song.
func _apart(told: Array, from: float = 0.0, until: float = INF) -> float:
	var worst := 0.0
	for one: Array in told[0].samples:
		for other: Array in told[1].samples:
			if one[1] >= from and one[1] < until and one[2] == other[2] and absf(one[0] - other[0]) < 0.3:
				worst = maxf(worst, absf((one[1] - one[0]) - (other[1] - other[0])))
	return worst


func _check_same_result(told: Array) -> void:
	if told[0].is_empty() or told[1].is_empty():
		return
	for i in 2:
		check(told[i].end == "results", "game %d got to the results, not: %s %s\n%s" % [i + 1, told[i].end, told[i].stopped, stories[i]])
		if told[i].end != "results":
			return
	check_equal(told[1].fingerprint, told[0].fingerprint, "both games know the same fight")
	var results: Array = told.map(func(one: Dictionary) -> Dictionary: return one.result)
	for key: String in results[0]:
		if key != "players":
			check_equal(results[1].get(key), results[0][key], "the same %s" % key)
	for i in 2:
		for key: String in results[0].players[i]:
			if key != "is_here":
				check_equal(results[1].players[i][key], results[0].players[i][key], "player %d: the same %s" % [i + 1, key])
		var counts: Array = results[0].players[i].counts
		check(counts[0] + counts[1] + counts[2] > 5 * counts[3], "player %d's key presses counted (%s)" % [i + 1, counts])
	check(results[0].players[0].is_here and not results[0].players[1].is_here, "the host was player 1")


## With a pause in the middle, a swap that both ask for, and a moment in which the guest's sound gets stuck.
func test_a_fight_to_the_results() -> void:
	var told := await _run([], ["pause=300", "stutter=315"], ["level=3", "part=7", "link=308"])
	_check_same_result(told)
	if not told[0].is_empty() and not told[1].is_empty():
		check(told[0].pauses == 1 and told[1].pauses == 1, "one pause stopped both games (%d and %d)" % [told[0].pauses, told[1].pauses])
		var apart := _apart(told)
		print("    the songs were at most %.0f ms apart, and the truth %.0f ms behind" % [apart * 1000.0, maxf(told[0].worst_lag, told[1].worst_lag) * 1000.0])
		var before := _apart(told, 0.0, 312.0 * 60.0 / 175.0)
		check(before < SAME_MOMENT, "both heard the same song at the same moment (%.3f s apart)" % before)
		check(apart < SAME_MOMENT + STUTTER, "the stutter puts them no further apart than it lasts (%.3f s)" % apart)
		var later := _apart(told, 365.0 * 60.0 / 175.0)
		check(later < 0.1, "and got back together after the stutter (%.3f s apart)" % later)
