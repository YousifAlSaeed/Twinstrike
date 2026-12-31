extends TestSuite
## The same as test_keys.gd, with the CLASSIC layout. W A S D and the arrow keys: the same four keys for both roles.


func test_two_people_on_classic_keys() -> void:
	for type: ControlScheme.Type in [ControlScheme.Type.KEYBOARD_LEFT, ControlScheme.Type.KEYBOARD_RIGHT]:
		ControlScheme.pick(type, ControlScheme.Preset.CLASSIC)
	await InputRobot.check_full_song(self, [
		ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)])
	ControlScheme.load_bound({})
