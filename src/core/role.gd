class_name Role
extends RefCounted
## The two jobs. Nobody *is* a Striker, they are only the Striker right now.
## Ask RoleManager who holds which role at a given beat.

enum { STRIKER, WARDEN }


static func other(role: int) -> int:
	return 1 - role


static func title(role: int) -> String:
	return "STRIKER" if role == STRIKER else "WARDEN"
