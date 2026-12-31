class_name ChartNote
extends RefCounted
## One note on one role's track.
##
## The first group of fields comes from the chart file and never changes.
## The second group is written by Judge and LinkSystem while the song plays.

enum Kind {
	STRIKE, HEAVY, DRILL, FINISHER,        # Striker
	BLOCK, PARRY, CATCH, THROW, BRACE,     # Warden (CATCH + THROW together are a Redirect)
	COVER, RESONANCE, TWIN_FINISHER,       # either role
}

## VOID means the note was taken off the table and is worth nothing to anyone:
## its lane was jammed, its catch was missed, or its partner let go of a shared hold.
enum State { PENDING, HOLDING, DONE, MISSED, VOID }

# --- from the chart
var id: int = -1
var role: int = Role.STRIKER
var kind: Kind = Kind.STRIKE
var lane: int = 0                ## 0 to 3
var beat: float = 0.0
var time: float = 0.0            ## the same moment in seconds
var place: String = ""           ## the same moment in words, for messages
var length: float = 0.0          ## in beats: how long a hold lasts, or how long a Parry's Window stays open
var linked: ChartNote = null     ## CATCH and THROW point at each other. So do the two halves of a shared note.
var twin: bool = false           ## the other role has a note on this exact beat

# --- while playing
var state: State = State.PENDING
var player: int = -1             ## who is responsible. Fixed when judged, so a swap can't move a hold halfway through.
var judgement: int = -1
var error: float = 0.0           ## seconds; negative is early
var judged_at: float = 0.0       ## song time of the press or the miss
var jammed: bool = false
var next_tick: float = 0.0       ## beat of the next hold tick


## What happened to the same note in another copy of this chart.
func copy_from(other: ChartNote) -> void:
	state = other.state
	player = other.player
	judgement = other.judgement
	error = other.error
	judged_at = other.judged_at
	jammed = other.jammed
	next_tick = other.next_tick


func is_hold() -> bool:
	return kind == Kind.DRILL or kind == Kind.BRACE or kind == Kind.RESONANCE


func is_shared() -> bool:
	return kind == Kind.RESONANCE or kind == Kind.TWIN_FINISHER


func end_beat() -> float:
	return beat + length if is_hold() else beat


## True once nothing more can happen to this note.
func is_settled() -> bool:
	return state != State.PENDING and state != State.HOLDING


func landed() -> bool:
	return state == State.DONE or state == State.HOLDING


func _to_string() -> String:
	return "%s %s lane %d at %s" % [Role.title(role), Kind.keys()[kind], lane + 1, place]
