extends TestSuite
## A robot plays the whole level by sending real keyboard events for both players.


func test_two_people_on_one_keyboard() -> void:
	await InputRobot.check_full_song(self, [
		ControlScheme.create(ControlScheme.Type.KEYBOARD_LEFT), ControlScheme.create(ControlScheme.Type.KEYBOARD_RIGHT)])
