class_name Role
extends RefCounted
## The two jobs. Nobody *is* a Striker, they are only the Striker right now.
## Ask RoleManager who holds which role at a given beat.

enum { STRIKER, WARDEN }

## In the place of a role, for a press of a button that both roles use. The Judge works out which one was meant.
const EITHER := 2


static func other(role: int) -> int:
	return 1 - role


static func title(role: int) -> String:
	return "STRIKER" if role == STRIKER else "WARDEN"
