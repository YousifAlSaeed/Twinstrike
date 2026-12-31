class_name RoleSwap
extends RefCounted
## One moment where the two players trade jobs.

enum Kind {
	SCHEDULED,  ## end of a phase, long warning
	EMERGENCY,  ## boss attack. Notes behind it stay hidden until the warning starts
	MASTERY,    ## the rapid swaps in a final phase
	TACTICAL,   ## the players asked for it
}

const KIND_NAMES := {
	"scheduled": Kind.SCHEDULED,
	"emergency": Kind.EMERGENCY,
	"mastery": Kind.MASTERY,
}

var beat: float = 0.0
var kind: Kind = Kind.SCHEDULED
var warn: float = 4.0         ## beats of warning before it lands
var warned: bool = false
var done: bool = false
var last_count: int = 99      ## last number shown by the 4-3-2-1 countdown


func copy() -> RoleSwap:
	var twin := create(beat, kind, warn)
	twin.warned = warned
	twin.done = done
	twin.last_count = last_count
	return twin


static func create(at_beat: float, of_kind: Kind, warn_beats: float) -> RoleSwap:
	var swap := RoleSwap.new()
	swap.beat = at_beat
	swap.kind = of_kind
	swap.warn = warn_beats
	return swap
