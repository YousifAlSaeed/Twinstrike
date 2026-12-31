extends Node
## The line to a partner on another computer. One hosts, the other joins by address. Meant for Tailscale, a
## private network that lets two computers reach each other directly, so there is no server in between.
## Autoloaded as `Online`.
##
## This only carries messages. The rules of a shared fight are in SharedFight, the layout of the messages is in
## Wire, and Session and Battle act on the signals. The host is always player 1.

signal changed                                         ## the state, the notice or the host's lobby is different now
signal ended(message: String)                          ## the partner is gone
signal fight_called                                    ## load the fight described by song, part and no_fail
signal lobby_called
signal begun(at_usec: int)                             ## my clock when the song has to be at its start
signal pause_came
signal ready_came                                      ## the partner wants to carry on after a pause
signal resumed(at_usec: int, song_time: float)         ## my clock when the song has to be at this time
signal song_came(at_usec: int, song_time: float)       ## where the partner's song was, at a moment on my clock
signal packet_came(packet: SharedFight.Packet)

enum State { OFF, HOSTING, JOINING, LINKED }
enum End { LOST, LEFT, FULL, VERSION, LEVELS, NONSENSE, APART, UNREACHABLE, UNKNOWN_NAME, BUSY, NO_TAILSCALE }

const PORT := 27185
const MESSAGES := {
	End.LOST: "CONNECTION LOST",
	End.LEFT: "YOUR PARTNER LEFT",
	End.FULL: "THAT GAME ALREADY HAS TWO PLAYERS",
	End.VERSION: "YOUR GAMES ARE DIFFERENT VERSIONS. BOTH NEED THE SAME ONE",
	End.LEVELS: "YOUR LEVELS ARE DIFFERENT. BOTH NEED THE SAME COPY OF THE GAME",
	End.NONSENSE: "STOPPED: THE OTHER GAME SENT SOMETHING THAT MAKES NO SENSE",
	End.APART: "STOPPED: THE TWO GAMES CAME TO DIFFERENT RESULTS",
	End.UNREACHABLE: "CAN'T REACH THAT COMPUTER. IS IT HOSTING, AND IS TAILSCALE ON?",
	End.UNKNOWN_NAME: "THERE IS NO COMPUTER WITH THAT NAME. TRY ITS ADDRESS, 100 AND SO ON",
	End.BUSY: "CAN'T HOST. IS THE GAME ALREADY HOSTING IN ANOTHER WINDOW?",
	End.NO_TAILSCALE: "TAILSCALE IS OFF ON THIS COMPUTER. TURN IT ON AND TRY AGAIN",
}
const CONTROL := 0                   ## channel where ENet itself makes sure that everything arrives: only for hello and goodbye
const STREAM := 1                    ## channel for the rest: a lost packet is made up for by the next one
const REPEAT_EVERY := 0.05           ## seconds between two tries to get an important message through
const AT_ONCE := 8                   ## important messages in one try
const MAX_CALLERS := 4               ## one partner, and room to tell others that it is full
const TIME_TO_JOIN := 8.0            ## seconds
const TIME_TO_GREET := 3.0
const LOST_AFTER := 10.0
const SEND_EVERY := 0.008
const GOODBYE_TIME := 1.0
const SONG_EVERY := 0.25             ## seconds between two messages about where the song is
const START_LEAD := 1.5              ## seconds between "both are ready" and the song
const RESUME_LEAD := 0.6             ## the same after a pause, plus the 3-2-1
const EVENTS_PER_FRAME := 200        ## more than any honest partner sends, few enough not to stop the game
const LONGEST_ADDRESS := 63

var state: State = State.OFF
var is_host: bool = false
var notice: String = ""              ## what went wrong last, for the title screen
var address: String = ""             ## the one I host on, or the one I try to join

# The host's lobby.
var song: int = 0
var part: int = 0
var no_fail: bool = false

var _net: ENetConnection
var _partner: ENetPacketPeer
var _callers: Dictionary[ENetPacketPeer, int] = {}    ## connected but not greeted yet: since when
var _leaving: ENetConnection                          ## says goodbye for a moment after the line is closed
var _leaving_until: int = 0
var _clock := NetClock.new()
var _since: int = 0
var _last_heard: int = 0
var _next_ping: int = 0
var _next_send: int = 0
var _next_song: int = 0
var _mail: Array[PackedByteArray] = []                ## important messages that the partner hasn't confirmed, oldest first
var _mail_number: int = 1                             ## the number of the first one
var _next_mail: int = 0
var _heard: int = 0                                   ## the number of the partner's last important message
var _lookup: int = IP.RESOLVER_INVALID_ID
var _port: int = PORT

var _fight: int = 0                  ## goes up with every fight, so late messages about an old one can be told apart
var _in_fight: bool = false
var _loaded: Array[bool] = [false, false]
var _pause: int = 0                  ## how many times this fight was paused
var _ready_at: Array[float] = [NAN, NAN]              ## per player: the song time they want to carry on from


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -200  # news from the partner first, then the clock, then the fight


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		_hang_up_now()


# --- questions

func is_linked() -> bool:
	return state == State.LINKED


## Which player I am.
func me() -> int:
	return 0 if is_host else 1


## The number of the fight that is on, or that is being loaded.
func fight_number() -> int:
	return _fight


## Milliseconds a message needs to the partner.
func lag_ms() -> float:
	return _clock.lag_ms()


## Seconds since anything was heard from the partner.
func quiet_for() -> float:
	return (Time.get_ticks_usec() - _last_heard) / 1_000_000.0


## This computer's own address in the Tailscale network, or nothing if it is off.
static func tailscale_address() -> String:
	return pick_address(IP.get_local_interfaces(), OS.get_name() == "macOS")


## Some internet providers use the same range of addresses, and nobody there should be able to knock. So the network
## has to be called Tailscale. Only a Mac gives it a name that says nothing, like utun4.
static func pick_address(networks: Array, is_mac: bool) -> String:
	for network: Dictionary in networks:
		var name := ("%s %s" % [network.name, network.friendly]).to_lower()
		if "tailscale" in name or (is_mac and "utun" in name):
			for one: String in network.addresses:
				if is_tailscale(one):
					return one
	return ""


## Tailscale gives every computer an address from 100.64.0.0 to 100.127.255.255.
static func is_tailscale(ip: String) -> bool:
	var parts := ip.split(".")
	return ip.is_valid_ip_address() and parts.size() == 4 and parts[0] == "100" and parts[1].to_int() >= 64 and parts[1].to_int() <= 127


## What is left of a typed or pasted address: letters, digits, dots and dashes.
static func clean(text: String) -> String:
	var out := ""
	for letter in text.strip_edges().to_lower():
		if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") or letter == "." or letter == "-":
			out += letter
	return out.left(LONGEST_ADDRESS)


# --- making the connection

## Waits for a partner. Only listens on the Tailscale address, so nobody outside that network can knock.
## The tests use 127.0.0.1 instead.
func host(on: String = tailscale_address(), port: int = PORT) -> void:
	_close(End.LEFT)
	notice = ""
	if on.is_empty():
		_fail(End.NO_TAILSCALE)
		return
	if _leaving != null:
		_leaving.destroy()  # it may still hold the port
		_leaving = null
	_net = ENetConnection.new()
	if _net.create_host_bound(on, port, MAX_CALLERS, 2) != OK:
		_net = null
		_fail(End.BUSY)
		return
	is_host = true
	address = on
	_enter(State.HOSTING)


func join(where: String, port: int = PORT) -> void:
	_close(End.LEFT)
	notice = ""
	is_host = false
	address = clean(where)
	if address.is_empty():
		_fail(End.UNREACHABLE)
		return
	_port = port
	_enter(State.JOINING)
	if address.is_valid_ip_address():
		_call(address)
	else:
		_lookup = IP.resolve_hostname_queue_item(address, IP.TYPE_IPV4)


func _call(ip: String) -> void:
	_net = ENetConnection.new()
	if _net.create_host(1, 2) != OK or _net.connect_to_host(ip, _port, 2) == null:
		_net = null
		_fail(End.UNREACHABLE)


func leave() -> void:
	notice = ""
	_close(End.LEFT)
	_enter(State.OFF)


func _enter(new_state: State) -> void:
	state = new_state
	_since = Time.get_ticks_usec()
	_last_heard = _since
	changed.emit()


## Something went wrong. Tells the partner why, if there is one.
func _fail(why: End) -> void:
	var was_linked := is_linked()
	_close(why)
	notice = MESSAGES[why]
	_enter(State.OFF)
	if was_linked:
		ended.emit(notice)


## The two sides of a fight came to different results.
func stop_apart() -> void:
	_fail(End.APART)


## The fight couldn't use a packet.
func stop_nonsense() -> void:
	_fail(End.NONSENSE)


## The connection stays for a moment, so the reason has time to arrive.
func _close(why: End) -> void:
	if _lookup != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_lookup)
		_lookup = IP.RESOLVER_INVALID_ID
	if _net != null:
		for peer in _net.get_peers():
			if peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
				if peer == _partner:
					for i in _mail.size():
						peer.send(CONTROL, Wire.pack_sure(_mail_number + i, _mail[i]), ENetPacketPeer.FLAG_RELIABLE)
				peer.peer_disconnect_later(why)
			else:
				peer.reset()
		if _leaving != null:
			_leaving.destroy()
		_leaving = _net
		_leaving_until = Time.get_ticks_usec() + int(GOODBYE_TIME * 1_000_000)
	_net = null
	_partner = null
	_callers.clear()
	_clock = NetClock.new()
	_in_fight = false
	_mail.clear()
	_mail_number = 1
	_heard = 0


func _hang_up_now() -> void:
	if _net != null:
		for peer in _net.get_peers():
			peer.peer_disconnect_now(End.LEFT)
		_net.flush()
		_net.destroy()
		_net = null
	if _leaving != null:
		_leaving.destroy()
		_leaving = null


# --- every frame

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _leaving != null:
		_leaving.service()
		if now > _leaving_until:
			_leaving.destroy()
			_leaving = null
	if _lookup != IP.RESOLVER_INVALID_ID:
		_check_lookup()
	for i in EVENTS_PER_FRAME:
		if _net == null:
			break
		var event := _net.service()
		if event[0] == ENetConnection.EVENT_NONE or event[0] == ENetConnection.EVENT_ERROR:
			break  # an error can be a network that is away for a moment. How long that may take is decided below
		_on_event(event[0], event[1], event[2])
	now = Time.get_ticks_usec()
	match state:
		State.JOINING:
			if now - _since > TIME_TO_JOIN * 1_000_000:
				_fail(End.UNREACHABLE)
		State.HOSTING, State.LINKED:
			for caller: ENetPacketPeer in _callers.keys():
				if now - _callers[caller] > TIME_TO_GREET * 1_000_000:
					_send_away(caller, End.NONSENSE)
	if is_linked():
		if now - _last_heard > LOST_AFTER * 1_000_000:
			_fail(End.LOST)
		elif now >= _next_ping:
			_next_ping = now + (50_000 if _clock.count() < 10 else 250_000)
			_say(Wire.Say.PING, [now])
		if is_linked() and now >= _next_mail:
			_send_mail()


func _check_lookup() -> void:
	match IP.get_resolve_item_status(_lookup):
		IP.RESOLVER_STATUS_DONE:
			var ip := IP.get_resolve_item_address(_lookup)
			IP.erase_resolve_item(_lookup)
			_lookup = IP.RESOLVER_INVALID_ID
			if ip.is_empty():
				_fail(End.UNKNOWN_NAME)
			else:
				_call(ip)
		IP.RESOLVER_STATUS_ERROR:
			_fail(End.UNKNOWN_NAME)


func _on_event(what: int, peer: ENetPacketPeer, data: int) -> void:
	match what:
		ENetConnection.EVENT_CONNECT:
			# ENet would hold packets back when the line gets slower. Ours are small and must not wait.
			peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
			# LOST_AFTER decides when a partner is lost. ENet would sometimes give up on a line that works again.
			peer.set_timeout(50_000, 60_000, 120_000)
			if is_host:
				_callers[peer] = Time.get_ticks_usec()
				if is_tailscale(address) and not is_tailscale(peer.get_remote_address()):
					_send_away(peer, End.NONSENSE)
			else:
				_partner = peer
				_greet()
		ENetConnection.EVENT_DISCONNECT:
			_callers.erase(peer)
			if peer == _partner:
				_partner = null
				var why: End = (data as End) if MESSAGES.has(data) else End.LOST
				_fail(End.UNREACHABLE if state == State.JOINING and why == End.LOST else why)
			elif not is_host:
				_fail(End.UNREACHABLE)  # nobody answered
		ENetConnection.EVENT_RECEIVE:
			var bytes := peer.get_packet()
			if peer == _partner:
				_last_heard = Time.get_ticks_usec()
				if not _hear(bytes):
					_fail(End.NONSENSE)
			elif _callers.has(peer):
				_hear_caller(peer, bytes)


func _greet() -> void:
	_send(Wire.pack(Wire.Say.HELLO, [Wire.MAGIC, SameGame.PROTOCOL, SameGame.rules(), SameGame.levels()]), CONTROL, ENetPacketPeer.FLAG_RELIABLE)


## LOST if this greeting is fine, otherwise what is wrong with it.
static func _judge_greeting(message: Array) -> End:
	if message.is_empty() or message[0] != Wire.Say.HELLO or message[1] != Wire.MAGIC:
		return End.NONSENSE
	if message[2] != SameGame.PROTOCOL or message[3] != SameGame.rules():
		return End.VERSION
	return End.LOST if message[4] == SameGame.levels() else End.LEVELS


func _hear_caller(caller: ENetPacketPeer, bytes: PackedByteArray) -> void:
	var wrong := _judge_greeting(Wire.unpack(bytes))
	if wrong == End.LOST and _partner != null:
		wrong = End.FULL
	if wrong != End.LOST:
		_send_away(caller, wrong)
		if wrong != End.FULL and state == State.HOSTING:
			notice = "SOMEONE TRIED TO JOIN: %s" % MESSAGES[wrong]
			changed.emit()
		return
	_callers.erase(caller)
	_partner = caller
	notice = ""
	_greet()
	share_lobby()
	_enter(State.LINKED)


func _send_away(caller: ENetPacketPeer, why: End) -> void:
	_callers.erase(caller)
	caller.peer_disconnect_later(why)


# --- messages

func _send(bytes: PackedByteArray, channel: int = STREAM, flags: int = ENetPacketPeer.FLAG_UNSEQUENCED) -> void:
	if _partner != null and _partner.get_state() == ENetPacketPeer.STATE_CONNECTED:
		_partner.send(channel, bytes, flags)


## For messages that may get lost.
func _say(what: Wire.Say, values: Array = []) -> void:
	_send(Wire.pack(what, values))


## For messages that must arrive, once and in order. ENet can do that too, but after a silence on the line it waits
## for many seconds before it tries again.
func _post(bytes: PackedByteArray) -> void:
	_mail.append(bytes)
	_send_mail()


func _send_mail() -> void:
	_next_mail = Time.get_ticks_usec() + int(REPEAT_EVERY * 1_000_000)
	for i in mini(_mail.size(), AT_ONCE):
		_send(Wire.pack_sure(_mail_number + i, _mail[i]))


func _on_sure(bytes: PackedByteArray) -> bool:
	if state == State.JOINING:
		return true  # it overtook the greeting, and will come again
	var number := Wire.number_of(bytes)
	var is_next := number == _heard + 1
	if is_next:
		_heard = number
	_say(Wire.Say.GOT, [_heard])
	return not is_next or (not Wire.is_sure(Wire.inside_of(bytes)) and _hear(Wire.inside_of(bytes)))


func _on_got(number: int) -> bool:
	if number >= _mail_number + _mail.size():
		return false  # I never sent that
	while _mail_number <= number:
		_mail.remove_at(0)
		_mail_number += 1
	return true


## Returns false for anything that this game would not have sent.
func _hear(bytes: PackedByteArray) -> bool:
	if Wire.is_sure(bytes):
		return _on_sure(bytes)
	if Wire.is_input(bytes):
		var packet := Wire.unpack_input(bytes)
		if packet == null or not is_linked():
			return false
		if _in_fight and Wire.fight_of(bytes) == _fight:
			packet_came.emit(packet)
		return true
	var message := Wire.unpack(bytes)
	if message.is_empty():
		return false
	if state == State.JOINING:
		if message[0] == Wire.Say.PING or message[0] == Wire.Say.GOT:
			return true  # it overtook the greeting
		var wrong := _judge_greeting(message)
		if wrong == End.LOST:
			_enter(State.LINKED)
		else:
			_fail(wrong)
		return true
	var values := message.slice(1)
	match message[0]:
		Wire.Say.PING:
			_say(Wire.Say.PONG, [values[0], Time.get_ticks_usec()])
			return true
		Wire.Say.GOT:
			return _on_got(values[0])
		Wire.Say.PONG:
			_clock.add(values[0], values[1], Time.get_ticks_usec())
			return true
		Wire.Say.PAUSE, Wire.Say.READY, Wire.Say.LOADED, Wire.Say.ASK, Wire.Say.BEGIN, Wire.Say.RESUME, Wire.Say.SONG:
			if values[0] != _fight or not _in_fight:
				return true  # about a fight that is over
	return _hear_from_host(message[0], values) if not is_host else _hear_from_guest(message[0], values)


func _hear_from_host(what: Wire.Say, values: Array) -> bool:
	match what:
		Wire.Say.SETUP:
			return _take_lobby(values[0], values[1], values[2])
		Wire.Say.FIGHT:
			if not _take_lobby(values[1], values[2], values[3]):
				return false
			_start_fight(values[0])
		Wire.Say.LOBBY:
			_in_fight = false
			lobby_called.emit()
		Wire.Say.BEGIN:
			begun.emit(_to_mine(values[1]))
		Wire.Say.RESUME:
			if values[1] == _pause:
				resumed.emit(_to_mine(values[2]), values[3])
		_:
			return _hear_from_both(what, values)
	return true


func _hear_from_guest(what: Wire.Say, values: Array) -> bool:
	match what:
		Wire.Say.LOADED:
			_loaded[1] = true
			_begin_if_loaded()
		Wire.Say.ASK:
			if values[1] == 0:
				call_lobby()
			elif _is_part(song, values[2]):
				call_fight(values[2])
			else:
				return false
		_:
			return _hear_from_both(what, values)
	return true


func _hear_from_both(what: Wire.Say, values: Array) -> bool:
	match what:
		Wire.Say.PAUSE:
			if values[1] > _pause:
				_pause = values[1]
				_ready_at = [NAN, NAN]
				pause_came.emit()
		Wire.Say.READY:
			if values[1] == _pause:
				_ready_at[1 - me()] = clampf(values[2], -10.0, 10000.0)
				ready_came.emit()
				_resume_if_ready()
		Wire.Say.SONG:
			if values[1] == _pause:
				song_came.emit(_to_mine(values[2]), values[3])
		_:
			return false
	return true


## The partner's clock is somewhere else. Nobody can make me wait for hours by sending a strange time.
## The moment may have passed already, if the message was stuck on its way.
func _to_mine(theirs: int) -> int:
	var now := Time.get_ticks_usec()
	return clampi(theirs - _clock.offset(), now - 15_000_000, now + 15_000_000)


# --- the lobby

## The host tells the guest which level it is.
func share_lobby() -> void:
	if is_host:
		song = maxi(0, Session.SONGS.find(Session.song_path))
		part = Session.start_phase
		no_fail = Settings.no_fail
		_post(Wire.pack(Wire.Say.SETUP, [song, part, int(no_fail)]))


func _take_lobby(new_song: int, new_part: int, new_no_fail: int) -> bool:
	if new_song >= Session.SONGS.size() or new_no_fail > 1 or not _is_part(new_song, new_part):
		return false
	song = new_song
	part = new_part
	no_fail = new_no_fail == 1
	changed.emit()
	return true


static func _is_part(of_song: int, number: int) -> bool:
	return number < Chart.peek(Session.SONGS[of_song]).phases.size()


# --- fights. Either player can ask for these, the host decides the moment

func call_fight(from_part: int) -> void:
	if not is_host:
		_post(Wire.pack(Wire.Say.ASK, [_fight, 1, from_part]))
		return
	Session.start_phase = from_part
	share_lobby()
	var next := (_fight + 1) % 65536
	_post(Wire.pack(Wire.Say.FIGHT, [next, song, part, int(no_fail)]))
	_start_fight(next)


func call_lobby() -> void:
	if not is_host:
		_post(Wire.pack(Wire.Say.ASK, [_fight, 0, 0]))
		return
	_in_fight = false
	_post(Wire.pack(Wire.Say.LOBBY))
	lobby_called.emit()


func _start_fight(number: int) -> void:
	_fight = number
	_in_fight = true
	_loaded = [false, false]
	_pause = 0
	_ready_at = [NAN, NAN]
	fight_called.emit()


## My side has loaded. `begun` follows when the partner's has too.
func tell_loaded() -> void:
	if is_host:
		_loaded[0] = true
		_begin_if_loaded()
	else:
		_post(Wire.pack(Wire.Say.LOADED, [_fight]))


func _begin_if_loaded() -> void:
	if _loaded == [true, true]:
		_loaded = [false, false]
		var at := Time.get_ticks_usec() + int(START_LEAD * 1_000_000)
		_post(Wire.pack(Wire.Say.BEGIN, [_fight, at]))
		begun.emit(at)


# --- pauses. The song only goes on when both players say so

func tell_pause() -> void:
	_pause += 1
	_ready_at = [NAN, NAN]
	_post(Wire.pack(Wire.Say.PAUSE, [_fight, _pause]))


## I want to carry on. My song stopped at `song_time`.
func tell_ready(song_time: float) -> void:
	_ready_at[me()] = song_time
	_post(Wire.pack(Wire.Say.READY, [_fight, _pause, song_time]))
	_resume_if_ready()


func is_partner_ready() -> bool:
	return not is_nan(_ready_at[1 - me()])


## The two songs never stop at exactly the same place. Whoever is behind starts first, and by the time their song
## reaches the other one's place, that one starts too.
func _resume_if_ready() -> void:
	if not is_host or is_nan(_ready_at[0]) or is_nan(_ready_at[1]):
		return
	var count_in: float = 3.0 * 60.0 / Chart.peek(Session.SONGS[song]).bpm
	var from := minf(_ready_at[0], _ready_at[1])
	var at := Time.get_ticks_usec() + int((RESUME_LEAD + count_in) * 1_000_000)
	_ready_at = [NAN, NAN]
	_post(Wire.pack(Wire.Say.RESUME, [_fight, _pause, at, from]))
	resumed.emit(at, from)


## Called every frame while the song plays, so that the partner knows whether the two songs are still together.
func tell_song(song_time: float) -> void:
	var now := Time.get_ticks_usec()
	if now >= _next_song:
		_next_song = now + int(SONG_EVERY * 1_000_000)
		_say(Wire.Say.SONG, [_fight, _pause, now, song_time])


# --- presses

## Called every frame of a fight. Sends as often as is useful.
func send_fight(fight: SharedFight) -> void:
	var now := Time.get_ticks_usec()
	if is_linked() and now >= _next_send:
		_next_send = now + int(SEND_EVERY * 1_000_000)
		_send(Wire.pack_input(_fight, fight.packet()))


## The last word about a fight. It has to arrive, because nobody will repeat it.
func send_last(fight: SharedFight) -> void:
	for packet in fight.last_packets():
		_post(Wire.pack_input(_fight, packet))
