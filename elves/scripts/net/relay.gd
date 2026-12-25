extends Node
## The share-code relay. A host asks for a room and gets a short code; friends
## join with the code; after that the relay only passes bytes between them.
## Nobody needs to open a port except whoever runs this.
##
## Text messages are between a client and the relay (JSON). Binary messages are
## game data: a guest's arrive at the host with the guest's number in front, and
## the host puts the number of the guest it means in front of its own (0 = all).

const CODE_LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # no 0/O, 1/I/L
const CODE_LENGTH := 5
const MAX_CLIENTS := 64
const MAX_ROOM := 4
const HANDSHAKE_MS := 5000  # to say "host" or "join" before being dropped
const GOODBYE_MS := 1000    # for a refused client to read why, before closing

class Client:
	var socket := WebSocketPeer.new()
	var code := ""   # empty until in a room
	var id := 0      # 0 is the room's host
	var since := Time.get_ticks_msec()
	var leaving := false

var _server := TCPServer.new()
var _clients: Array[Client] = []
var _rooms := {}  # code -> {"size": int, "members": {id: Client}}


func start(port: int) -> Error:
	process_mode = Node.PROCESS_MODE_ALWAYS
	return _server.listen(port)


func _exit_tree() -> void:
	_server.stop()


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var stream := _server.take_connection()
		if _clients.size() >= MAX_CLIENTS:
			stream.disconnect_from_host()
			continue
		stream.set_no_delay(true)
		var client := Client.new()
		client.socket.accept_stream(stream)
		_clients.append(client)

	for client: Client in _clients.duplicate():
		client.socket.poll()
		var state := client.socket.get_ready_state()
		while state == WebSocketPeer.STATE_OPEN and client.socket.get_available_packet_count() > 0:
			var packet := client.socket.get_packet()
			if client.leaving:
				continue
			if client.socket.was_string_packet():
				_command(client, packet.get_string_from_utf8())
			else:
				_forward(client, packet)
		var waited := Time.get_ticks_msec() - client.since
		if state == WebSocketPeer.STATE_CLOSED:
			_leave(client)
			_clients.erase(client)
		elif client.code == "" and waited > (GOODBYE_MS if client.leaving else HANDSHAKE_MS):
			# Refused clients normally hang up first; this is for any that do not.
			client.socket.close()
			if waited > HANDSHAKE_MS * 2:
				_clients.erase(client)


func _command(client: Client, text: String) -> void:
	var message: Variant = JSON.parse_string(text)
	if client.code != "" or not message is Dictionary:
		return
	match str(message.get("t")):
		"host":
			var code := _new_code()
			client.code = code
			client.id = 0
			var size: Variant = message.get("size", 2)
			_rooms[code] = {"size": clampi(int(size) if size is float else 2, 2, MAX_ROOM),
					"members": {0: client}}
			_tell(client, {"t": "hosted", "code": code})
		"join":
			var code := str(message.get("code")).strip_edges().to_upper()
			if not _rooms.has(code):
				_refuse(client, "No game has that code.")
				return
			var members: Dictionary = _rooms[code].members
			if members.size() >= _rooms[code].size:
				_refuse(client, "That game is full.")
				return
			var id := 1
			while members.has(id):
				id += 1
			client.code = code
			client.id = id
			members[id] = client
			_tell(client, {"t": "joined", "id": id})
			_tell(members[0], {"t": "peer", "id": id})


func _forward(client: Client, packet: PackedByteArray) -> void:
	if not _rooms.has(client.code) or packet.is_empty():
		return
	var members: Dictionary = _rooms[client.code].members
	if client.id != 0:
		var framed := PackedByteArray([client.id])
		framed.append_array(packet)
		_pass(members[0], framed)
		return
	var target := packet[0]
	var body := packet.slice(1)
	for id: int in members:
		if id != 0 and (target == 0 or target == id):
			_pass(members[id], body)


func _pass(to: Client, packet: PackedByteArray) -> void:
	if to.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		to.socket.put_packet(packet)


func _leave(client: Client) -> void:
	if not _rooms.has(client.code):
		return
	var members: Dictionary = _rooms[client.code].members
	members.erase(client.id)
	if client.id == 0:
		# The host is the game, so the room goes with her.
		for other: Client in members.values():
			other.code = ""
			_refuse(other, "The host left.")
		_rooms.erase(client.code)
	elif members.has(0):
		_tell(members[0], {"t": "left", "id": client.id})


func _refuse(client: Client, reason: String) -> void:
	_tell(client, {"t": "error", "reason": reason})
	client.leaving = true
	client.since = Time.get_ticks_msec()


func _tell(client: Client, message: Dictionary) -> void:
	if client.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		client.socket.send_text(JSON.stringify(message))


func _new_code() -> String:
	var code := ""
	while code == "" or _rooms.has(code):
		code = ""
		for i in CODE_LENGTH:
			code += CODE_LETTERS[randi() % CODE_LETTERS.length()]
	return code
