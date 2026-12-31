class_name Records
extends RefCounted
## The best result on every level, saved to user://records.cfg. Playing with the CPU has its own record,
## because an Ace at your side makes a good rank easier to get.

static var path: String = "user://records.cfg"     ## the tests and the snapshot tool use another file


static func key_for(level: String, with_cpu: bool) -> String:
	return level + ("_cpu" if with_cpu else "")


## { "rank": "A", "value": 0.91, "link_score": 0.94 }, or empty if this level was never beaten.
static func best(level: String, with_cpu: bool) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return {}
	var found: Variant = file.get_value("best", key_for(level, with_cpu), {})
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
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("best", key_for(level, with_cpu), { "rank": result.rank, "value": result.value, "link_score": result.link_score })
	return file.save(path) == OK
