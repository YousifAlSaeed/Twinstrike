extends TestSuite
## The same as test_pads.gd, with the CLASSIC layout. Each role has four buttons of its own here.


func test_two_classic_gamepads() -> void:
	for type: ControlScheme.Type in [ControlScheme.Type.GAMEPAD]:
		ControlScheme.pick(type, ControlScheme.Preset.CLASSIC)
	await InputRobot.check_full_song(self, [
		ControlScheme.create(ControlScheme.Type.GAMEPAD, 0), ControlScheme.create(ControlScheme.Type.GAMEPAD, 1)])
	ControlScheme.load_bound({})
