extends TestSuite
## A robot plays the whole level by sending real gamepad events for both players.


func test_two_gamepads() -> void:
	await InputRobot.check_full_song(self, [
		ControlScheme.create(ControlScheme.Type.GAMEPAD, 0), ControlScheme.create(ControlScheme.Type.GAMEPAD, 1)])
