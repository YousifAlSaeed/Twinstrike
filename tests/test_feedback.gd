extends TestSuite
## What the players see: the boss, the lanes, the announcer and the screen effects.


## The furthest a boss is thrown by one full-strength hit, and where it is two seconds later.
func _throw_boss(frame: float) -> Vector2:
	var boss := IronCantor.new()
	boss._velocity = Vector2(0.0, -0.9 * 420.0)
	var furthest := 0.0
	var time := 0.0
	while time < 2.0:
		boss._swing_back(frame)
		furthest = maxf(furthest, boss._offset.length())
		time += frame
	var end := boss._offset.length()
	boss.free()
	return Vector2(furthest, end)


func test_a_stutter_does_not_throw_the_boss() -> void:
	var smooth := _throw_boss(1.0 / 60.0)
	check(smooth.x > 5.0, "a hit moves the boss")
	for frame: float in [1.0 / 240.0, 1.0 / 30.0, 1.0 / 12.0, 0.15, 1.0]:
		var thrown := _throw_boss(frame)
		check(thrown.x < smooth.x * 1.5, "frames of %.3f s throw it no further (%.1f, usually %.1f)" % [frame, thrown.x, smooth.x])
		check(thrown.y < 0.5, "and it comes back to rest (%.2f)" % thrown.y)
