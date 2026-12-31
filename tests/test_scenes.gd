extends TestSuite
## Loads every script and scene, and checks that the battle scene can be lost and paused.


func test_every_script_compiles() -> void:
	for path in _files_in("res://src", ".gd"):
		var script := load(path) as GDScript
		check(script != null and script.can_instantiate(), "%s compiles" % path)


func test_every_scene_opens() -> void:
	for path in _files_in("res://scenes", ".tscn"):
		var scene := load(path) as PackedScene
		check(scene != null and scene.can_instantiate(), "%s loads" % path)


func test_terrible_bots_get_severed() -> void:
	var battle := await SceneDriver.play(self, 0.02, 0.6, 1.0)
	check_equal(battle.state, Battle.State.SEVERED, "the Link was severed")
	check(not battle.clock.is_running, "the clock stopped")
	battle.queue_free()


func test_pause_and_resume() -> void:
	var battle := await SceneDriver.play(self, 0.012, 0.0, 0.1)
	var before := battle.sim.time
	battle._pause()
	check_equal(battle.state, Battle.State.PAUSED, "paused")
	await get_tree().create_timer(0.1).timeout
	check_near(battle.sim.time, before, "nothing moves while paused")
	battle.queue_free()


func test_a_resume_can_be_called_off() -> void:
	var battle := await SceneDriver.play(self, 0.012, 0.0, 0.05)
	var escape := InputEventAction.new()
	escape.action = &"ui_cancel"
	escape.pressed = true
	battle._pause()
	battle._resume()
	check(not battle.menu.visible, "the count runs")
	battle._unhandled_input(escape)
	check(battle.menu.visible, "Esc stops the count")
	battle._resume()
	battle._on_scheme_changed(0)
	check(battle.menu.visible and not battle.menu.notice.is_empty(), "so does a gamepad that comes loose")
	await get_tree().create_timer(battle.clock.sec_per_beat * 3.5).timeout
	check_equal(battle.state, Battle.State.PAUSED, "and the old counts don't start the fight")
	battle._resume()
	await get_tree().create_timer(battle.clock.sec_per_beat * 3.5).timeout
	check_equal(battle.state, Battle.State.PLAYING, "but a new one does")
	battle.queue_free()


func _files_in(folder: String, ending: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_files_in(folder.path_join(sub), ending))
	return found
