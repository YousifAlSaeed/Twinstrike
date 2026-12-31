class_name FpsCounter
extends Node2D
## The number in the corner that says how many pictures per second there are. An option, off at first.


func _process(_delta: float) -> void:
	visible = Settings.show_fps
	if visible:
		queue_redraw()


func _draw() -> void:
	VectorFont.draw(self, "%d FPS" % roundi(Engine.get_frames_per_second()), Vector2(1896, 22), 17.0, Palette.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 0.13, 3.0)
