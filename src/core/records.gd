class_name Records
extends RefCounted
## The best result on every level, saved to user://records.cfg. Playing with the CPU has its own record,
## because an Ace at your side makes a good rank easier to get.
##
## Every save writes two files, a copy and the real one, and never starts with the only good one. If the game or the computer stops in the middle of a save, one of
## the two is still whole. Deleting records.cfg starts over: the copy is only used for a file that is damaged.

const SECTION := "best"
const COPY := ".backup"
const DAMAGED := ".damaged"       ## a file that couldn't be read is kept under this name, never thrown away

static var path: String = "user://records.cfg"     ## the tests and the snapshot tool use another file


static func key_for(level: String, with_cpu: bool) -> String:
	return level + ("_cpu" if with_cpu else "")


## { "rank": "A", "value": 0.91, "link_score": 0.94 }, or empty if this level was never beaten.
static func best(level: String, with_cpu: bool) -> Dictionary:
	var found: Variant = _load().get_value(SECTION, key_for(level, with_cpu), {})
	if found is Dictionary and found.get("rank") is String and found.get("value") is float and found.get("link_score") is float:
		return found
	return {}


## Keeps a result if it is a win and beats the old one. No-fail runs don't count, and neither does a
## fight without a person in it. Returns true for a new best.
static func submit(level: String, with_cpu: bool, result: Dictionary) -> bool:
	if not result.won or result.no_fail or result.players.all(func(p: Dictionary) -> bool: return p.is_cpu):
		return false
	if result.value <= best(level, with_cpu).get("value", -1.0):
		return false
	var file := _load()
	var order := [path + COPY, path]
	if FileAccess.file_exists(path) and not _is_whole(path):
		DirAccess.copy_absolute(path, path + DAMAGED)
		order.reverse()  # the copy may be the only whole file there is, so it is written last
	file.set_value(SECTION, key_for(level, with_cpu), { "rank": result.rank, "value": result.value, "link_score": result.link_score })
	return order.all(func(to: String) -> bool: return file.save(to) == OK)


## All records there are. From a damaged file with no good copy, whatever can still be read.
static func _load() -> ConfigFile:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(path):
		return file
	if not _is_whole(path) and _is_whole(path + COPY):
		file.load(path + COPY)
	else:
		file.load(path)
	return file


## A save that was cut short can leave an empty file, and Godot reads that without complaint.
static func _is_whole(from: String) -> bool:
	var file := ConfigFile.new()
	return FileAccess.file_exists(from) and file.load(from) == OK and file.has_section(SECTION)
