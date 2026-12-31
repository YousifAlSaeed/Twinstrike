class_name Wire
extends RefCounted
## Turns messages into bytes and back. Whatever comes in may have been made by anybody, so every message has
## a fixed layout, and anything that doesn't fit it exactly is refused as a whole.

enum Say {
	HELLO,    ## protocol, fingerprint of the rules, fingerprint of the levels
	SETUP,    ## the host's lobby: song, part, no-fail
	FIGHT,    ## load this fight: number, song, part, no-fail
	LOADED,   ## fight
	BEGIN,    ## fight, host's clock when the song is at its start
	PAUSE,    ## fight, how many pauses there were
	READY,    ## fight, pause, song time where I stopped
	RESUME,   ## fight, pause, host's clock, song time at that moment
	ASK,      ## the guest wants: fight, 1 for a fight or 0 for the lobby, part
	LOBBY,    ## back to the lobby
	PING,     ## my clock
	PONG,     ## your clock when you asked, my clock
	INPUT,    ## fight, then a SharedFight.Packet
	SONG,     ## fight, pause, my clock, song time at that moment
	SURE,     ## a number, then another message. Sent again and again until the partner says GOT
	GOT,      ## everything up to this number has arrived
}

const MAGIC := 0x54574E53      ## "TWNS", so a stray program on this port is not taken for the game
const BIGGEST := 1000          ## bytes. Fits into one network packet
const PRESS_SIZE := 9
const INPUT_HEAD := 31       ## bytes before the first press
const SURE_HEAD := 5         ## bytes before the message inside

## b, w, d and q are whole numbers of 1, 2, 4 and 8 bytes, t is a time in seconds.
const LAYOUT := {
	Say.HELLO: "dwdd", Say.SETUP: "bbb", Say.FIGHT: "wbbb", Say.LOADED: "w", Say.BEGIN: "wq", Say.PAUSE: "ww",
	Say.READY: "wwt", Say.RESUME: "wwqt", Say.ASK: "wbb", Say.LOBBY: "", Say.PING: "q", Say.PONG: "qq",
	Say.GOT: "d", Say.SONG: "wwqt",
}
const SIZES := { "b": 1, "w": 2, "d": 4, "q": 8, "t": 8 }


static func pack(say: Say, values: Array = []) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_u8(say)
	var layout: String = LAYOUT[say]
	for i in layout.length():
		match layout[i]:
			"b": out.put_u8(values[i])
			"w": out.put_u16(values[i])
			"d": out.put_u32(values[i])
			"q": out.put_64(values[i])
			"t": out.put_double(values[i])
	return out.data_array


## [what, value, value...], or an empty array for anything this game would never send.
static func unpack(bytes: PackedByteArray) -> Array:
	if bytes.is_empty() or bytes.size() > BIGGEST or not LAYOUT.has(bytes[0]):
		return []
	var layout: String = LAYOUT[bytes[0]]
	var size := 1
	for letter in layout:
		size += SIZES[letter]
	if bytes.size() != size:
		return []
	var from := StreamPeerBuffer.new()
	from.data_array = bytes
	var out := [from.get_u8()]
	for letter in layout:
		match letter:
			"b": out.append(from.get_u8())
			"w": out.append(from.get_u16())
			"d": out.append(from.get_u32())
			"q": out.append(from.get_64())
			"t":
				out.append(from.get_double())
				if not is_finite(out[-1]):
					return []
	return out


static func pack_sure(number: int, message: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([Say.SURE, 0, 0, 0, 0])
	out.encode_u32(1, number)
	return out + message


static func is_sure(bytes: PackedByteArray) -> bool:
	return bytes.size() > SURE_HEAD and bytes[0] == Say.SURE


static func number_of(bytes: PackedByteArray) -> int:
	return bytes.decode_u32(1)


static func inside_of(bytes: PackedByteArray) -> PackedByteArray:
	return bytes.slice(SURE_HEAD)


static func is_input(bytes: PackedByteArray) -> bool:
	return bytes.size() >= INPUT_HEAD and bytes[0] == Say.INPUT


static func pack_input(fight: int, packet: SharedFight.Packet) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_u8(Say.INPUT)
	out.put_u16(fight)
	out.put_double(packet.known)
	out.put_u32(packet.got)
	out.put_u32(packet.first)
	out.put_32(packet.check_tick)
	out.put_u32(packet.check)
	out.put_u32(packet.presses.size())
	for press in packet.presses:
		out.put_double(press.at)
		out.put_u8(press.what << 4 | press.role << 2 | press.lane)
	return out.data_array


static func fight_of(bytes: PackedByteArray) -> int:
	return bytes.decode_u16(1)


## Null if the bytes make no sense. Whether the presses do is for SharedFight.receive() to say.
static func unpack_input(bytes: PackedByteArray) -> SharedFight.Packet:
	if not is_input(bytes) or bytes.size() > BIGGEST:
		return null
	var from := StreamPeerBuffer.new()
	from.data_array = bytes
	from.seek(3)
	var packet := SharedFight.Packet.new()
	packet.known = from.get_double()
	packet.got = from.get_u32()
	packet.first = from.get_u32()
	packet.check_tick = from.get_32()
	packet.check = from.get_u32()
	var count := from.get_u32()
	if count > SharedFight.PER_PACKET or bytes.size() != INPUT_HEAD + count * PRESS_SIZE:
		return null
	for i in count:
		var press := SharedFight.Press.new()
		press.at = from.get_double()
		var button := from.get_u8()
		press.what = (button >> 4) as SharedFight.What
		press.role = button >> 2 & 3
		press.lane = button & 3
		packet.presses.append(press)
	return packet
