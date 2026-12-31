class_name SameGame
extends RefCounted
## Two computers can only share a fight if they have the same rules and the same levels. These numbers are equal
## on both exactly when that is so.

const PROTOCOL := 2          ## raise this with every change to the messages, or to how the rules in src/core work

static var RULES: Array[GDScript] = [LinkSystem, Judge, Judgement, RoleManager, ScoreKeeper, NoteSpawner, Chart, ChartNote, RoleSwap, SharedFight]

static var _rules: int = 0
static var _levels: int = 0


## Every constant of the rules. Finds a changed number even if nobody raised PROTOCOL.
static func rules() -> int:
	if _rules == 0:
		var all := ""
		for script in RULES:
			var constants := script.get_script_constant_map()
			for name in names_in(constants):
				if not constants[name] is Object:
					all += "%s=%s\n" % [name, var_to_str(constants[name])]
		_rules = _fingerprint(all)
	return _rules


## From A to Z. As StringNames they would be sorted by where they are in memory.
static func names_in(constants: Dictionary) -> Array[String]:
	var names: Array[String] = []
	names.assign(constants.keys())
	names.sort()
	return names


## The levels as the game reads them. Line endings and spaces in the files don't matter: Git may change those.
static func levels() -> int:
	if _levels == 0:
		var all := ""
		for path: String in Session.SONGS:
			all += JSON.stringify(JSON.parse_string(FileAccess.get_file_as_string(path)), "", true)
		_levels = _fingerprint(all)
	return _levels


static func _fingerprint(text: String) -> int:
	return text.sha256_buffer().decode_u32(0)
