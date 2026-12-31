class_name BattleMenu
extends Node2D
## The panel that stops the fight: paused, or Link severed.

signal resume_pressed
signal retry_pressed
signal practice_pressed          ## start again at the part of the song where they lost
signal quit_pressed

const MIDDLE := Vector2(960, 540)

var notice: String = ""          ## one line under the title of the pause menu, e.g. about a lost gamepad

var _title: String = ""
var _lines: Array[String] = []
var _color: Color = Color.WHITE
var _on_escape: StringName = &"quit"     ## what Esc does
var _age: float = 0.0

@onready var _list: MenuList = $List


func _ready() -> void:
	hide()
	_list.position = MIDDLE + Vector2(0, 70)
	_list.chosen.connect(_on_chosen)


func show_pause() -> void:
	notice = ""
	_open("PAUSED", [], Palette.TEXT, true, MenuList.LONG_LOCK)


## Online: this player wants to carry on, the other one hasn't said so yet.
func show_waiting() -> void:
	notice = "YOUR PARTNER IS READY" if Online.is_partner_ready() else "WAITING FOR YOUR PARTNER TO CARRY ON"
	_list.open([[&"ready", "READY"], [&"retry", "START AGAIN"], [&"quit", "LEAVE"]])
	_on_escape = &"ready"  # nothing more to do


## Online: the fight can't go on.
func show_stopped(title: String, message: String) -> void:
	notice = message
	_open(title, [], Palette.DANGER, false, MenuList.LONG_LOCK)
	_list.open([[&"quit", "LEAVE"]], MenuList.LONG_LOCK)


## `progress` is how far into the song they got, from 0 to 1. `part` is the name of the part they got to.
func show_severed(progress: float, advice: String, part: String = "") -> void:
	notice = ""  # an old one from a pause would cover the first line
	_open("LINK SEVERED", ["YOU GOT %d%% OF THE WAY" % floori(progress * 100.0), advice], Palette.DANGER, false, 0.7, part)


func _open(title: String, lines: Array[String], color: Color, can_resume: bool, lock: float, part: String = "") -> void:
	_title = title
	_lines = lines
	_color = color
	_on_escape = &"resume" if can_resume else &"quit"
	_age = 0.0
	var rows := [[&"retry", "TRY AGAIN"], [&"quit", "LEAVE"]]
	if can_resume:
		rows = [[&"resume", "CARRY ON"], [&"retry", "START AGAIN"], [&"quit", "LEAVE"]]
	elif not part.is_empty():
		rows.insert(1, [&"practice", "PRACTISE FROM %s" % part])
	_list.open(rows, lock)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	if not _list.is_locked() and Input.is_action_just_pressed("ui_cancel"):
		_on_chosen(_on_escape)
	queue_redraw()


## For the Start button. It never leaves: after a lost fight it does nothing.
func carry_on() -> void:
	if _on_escape == &"resume" and not _list.is_locked():
		_on_chosen(&"resume")


func _on_chosen(id: StringName) -> void:
	match id:
		&"resume": resume_pressed.emit()
		&"retry": retry_pressed.emit()
		&"practice": practice_pressed.emit()
		&"quit": quit_pressed.emit()


func _draw() -> void:
	var appear := clampf(_age * 5.0, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1920, 1080), Color(Palette.INK, 0.80 * appear))
	VectorFont.draw(self, _title, MIDDLE - Vector2(0, 170), 92.0 + 20.0 * (1.0 - appear), Palette.fade(_color, appear), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	if not notice.is_empty():
		VectorFont.draw(self, notice, MIDDLE - Vector2(0, 60), 19.0, Palette.fade(Palette.hot(Palette.WINDOW, 1.1), appear), HORIZONTAL_ALIGNMENT_CENTER, 0.13)
	for i in _lines.size():
		VectorFont.draw(self, _lines[i], MIDDLE + Vector2(0, -72 + 40 * i), 24.0 if i == 0 else 19.0, Palette.fade(Palette.TEXT if i == 0 else Palette.DIM, appear))
