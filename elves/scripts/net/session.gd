extends Node
## This game's connection to the relay: hosting or joining by share code, and
## sending game data. It knows nothing about the rules of the game.

signal hosted(code: String)
signal joined
signal peer_joined(id: int)
signal peer_left(id: int)
signal received(from: int, message: Array)
signal closed(reason: String)

const Relay := preload("res://scripts/net/relay.gd")

const VERSION := 10  # raise when messages change, so old copies are refused
const CONNECT_MS := 8000
const BACKLOG_BYTES := 32768

var is_host := false
var code := ""
var id := 0  # 0 is the host

var _socket := WebSocketPeer.new()
var _hello := {}
var _greeted := false
var _ready_to_play := false
var _done := false
var _started := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## If the relay address is this computer, the host runs the relay herself.
func host(url: String, room_size: int) -> void:
	is_host = true
	var address := url.trim_prefix("ws://").get_slice("/", 0)
	if address.get_slice(":", 0) in ["127.0.0.1", "localhost"]:
		var relay := Relay.new()
		add_child(relay)
		var port := int(address.get_slice(":", 1)) if ":" in address else 80
		if relay.start(port) != OK:
			relay.queue_free()  # probably one is already running, so use that
	_open(url, {"t": "host", "size": room_size})


func join(url: String, share_code: String) -> void:
	is_host = false
	code = share_code.strip_edges().to_upper()
	_open(url, {"t": "join", "code": code})


func _open(url: String, hello: Dictionary) -> void:
	_hello = hello
	_started = Time.get_ticks_msec()
	if _socket.connect_to_url(url) != OK:
		_fail.call_deferred("That server address is not valid.")


func close() -> void:
	_done = true
	_socket.close()


## The host sends to one guest or, with 0, to all of them. Guests send to the host.
func send(message: Array, to := 0) -> void:
	if _done or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var bytes := var_to_bytes(message)
	if is_host:
		var framed := PackedByteArray([to])
		framed.append_array(bytes)
		bytes = framed
	_socket.put_packet(bytes)


## True while the connection cannot keep up, so optional data should wait.
func is_backed_up() -> bool:
	return _socket.get_current_outbound_buffered_amount() > BACKLOG_BYTES


func _process(_delta: float) -> void:
	if _done:
		return
	_socket.poll()
	var state := _socket.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _greeted:
		_greeted = true
		_socket.set_no_delay(true)
		_socket.send_text(JSON.stringify(_hello))
	while not _done and _socket.get_available_packet_count() > 0:
		var packet := _socket.get_packet()
		if _socket.was_string_packet():
			_from_relay(packet.get_string_from_utf8())
		else:
			_from_peer(packet)
	if _done:
		return
	if state == WebSocketPeer.STATE_CLOSED:
		_fail("Lost the connection." if _ready_to_play else "Could not reach the server.")
	elif not _ready_to_play and Time.get_ticks_msec() - _started > CONNECT_MS:
		_fail("The server did not answer.")


func _from_relay(text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if not message is Dictionary:
		return
	match str(message.get("t")):
		"hosted":
			_ready_to_play = true
			code = str(message.code)
			hosted.emit(code)
		"joined":
			_ready_to_play = true
			id = int(message.id)
			joined.emit()
		"peer":
			peer_joined.emit(int(message.id))
		"left":
			peer_left.emit(int(message.id))
		"error":
			_fail(str(message.reason))


func _from_peer(packet: PackedByteArray) -> void:
	var from := 0
	if is_host:
		if packet.size() < 2:
			return
		from = packet[0]
		packet = packet.slice(1)
	# bytes_to_var never creates objects, so a message cannot carry code.
	var message: Variant = bytes_to_var(packet)
	if message is Array and not message.is_empty():
		received.emit(from, message)


func _fail(reason: String) -> void:
	if _done:
		return
	close()
	closed.emit(reason)
