extends Node
## Recorded sound effects from assets/sounds (all CC0, see CREDITS.txt there).
## Each sound has one or more takes, named <sound>_1.wav, <sound>_2.wav and so
## on. To change a sound, replace its files or add more numbered ones.

const Replicator := preload("res://scripts/net/replicator.gd")

const FOLDER := "res://assets/sounds/"
const NAMES: Array[String] = [
	"swing", "draw_blade", "draw_bow", "cleave", "dash", "wing", "shot", "prism_shot",
	"hit", "block", "parry", "yip", "grunt", "fire", "frost", "slam", "mend", "rain",
	"inferno", "bash", "zap", "start", "ambush", "spotted", "victory", "defeat", "chest", "portal", "forge",
]
## Music and signals, which would sound out of tune if their pitch wandered.
const STEADY: Array[String] = ["start", "ambush", "spotted", "victory", "defeat"]
const VOICES := 16

static var _instance: Node

var _streams := {}  # sound -> Array of takes
var _last := {}     # sound -> the take played last
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instance = self
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -6.0
		add_child(player)
		_players.append(player)
	_load()


static func play(sound: String, pitch := 1.0) -> void:
	Replicator.record(["sound", sound, pitch])
	play_local(sound, pitch)


## For sounds that each computer makes for itself, such as victory or defeat.
static func play_local(sound: String, pitch := 1.0) -> void:
	if not is_instance_valid(_instance) or not _instance._streams.has(sound):
		return
	var player: AudioStreamPlayer = _instance._free_player()
	player.stream = _instance._take(sound)
	player.pitch_scale = pitch if sound in STEADY else pitch * randf_range(0.96, 1.04)
	player.play()


## A silent player if there is one, so long sounds are not cut off. When all are
## busy, the next in turn is taken over.
func _free_player() -> AudioStreamPlayer:
	for i in VOICES:
		var index := (_next + i) % VOICES
		if not _players[index].playing:
			_next = (index + 1) % VOICES
			return _players[index]
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	return player


## One of the takes, never the same twice running.
func _take(sound: String) -> AudioStream:
	var takes: Array = _streams[sound]
	var index := randi() % takes.size()
	if takes.size() > 1 and index == _last.get(sound, -1):
		index = (index + 1) % takes.size()
	_last[sound] = index
	return takes[index]


func _load() -> void:
	for sound in NAMES:
		var takes: Array[AudioStream] = []
		while ResourceLoader.exists("%s%s_%d.wav" % [FOLDER, sound, takes.size() + 1]):
			takes.append(load("%s%s_%d.wav" % [FOLDER, sound, takes.size() + 1]))
		if takes.is_empty():
			push_warning("No recording for the sound '%s'" % sound)
		else:
			_streams[sound] = takes
