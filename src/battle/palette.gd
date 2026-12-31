class_name Palette
extends RefCounted
## Every colour in the game. Colour always means the same thing:
## orange is the Striker, blue is the Warden, gold is an open Window, violet is Resonance, red is danger.
## Shape carries the same meaning too, so the game can be read without seeing colour.

const INK := Color(0.027, 0.031, 0.055)
const PANEL := Color(0.055, 0.066, 0.11)
const LINE := Color(0.30, 0.36, 0.50)
const TEXT := Color(0.90, 0.93, 1.0)
const DIM := Color(0.52, 0.58, 0.72)

const STRIKER := Color(1.0, 0.46, 0.12)
const WARDEN := Color(0.16, 0.70, 1.0)
const WINDOW := Color(1.0, 0.82, 0.26)
const RESONANCE := Color(0.72, 0.52, 1.0)
const DANGER := Color(1.0, 0.16, 0.30)
const SAFE := Color(0.36, 1.0, 0.70)
const STEEL := Color(0.16, 0.19, 0.27)
const STATIC := Color(0.45, 0.48, 0.55)

const JUDGEMENTS: Array[Color] = [
	Color(1.0, 0.95, 0.70), Color(0.45, 1.0, 0.72), Color(0.62, 0.72, 0.90), Color(1.0, 0.25, 0.36),
]


static func role(which: int) -> Color:
	return STRIKER if which == Role.STRIKER else WARDEN


## Brighter than the screen can show. The glow effect picks up anything above 1.0.
## A plain multiply would turn orange into yellow and blue into cyan once a channel is full, and here
## those colours mean different things. So past full brightness only the strongest channel grows.
static func hot(color: Color, strength: float = 1.8) -> Color:
	var peak := maxf(color.r, maxf(color.g, color.b))
	var bright := peak * strength
	if bright <= 1.0:
		return Color(color.r * strength, color.g * strength, color.b * strength, color.a)
	return Color(_grow(color.r / peak, bright), _grow(color.g / peak, bright), _grow(color.b / peak, bright), color.a)


static func _grow(channel: float, bright: float) -> float:
	return channel * lerpf(1.0, bright, pow(channel, 16.0))


static func fade(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)
