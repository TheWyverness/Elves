extends Node
## Every sound is made in code, so there are no audio files to manage.
## To use a recording instead, replace an entry in _streams with a loaded file.

const Replicator := preload("res://scripts/net/replicator.gd")

const RATE := 22050
const VOICES := 12

static var _instance: Node

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_instance = self
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -8.0
		add_child(player)
		_players.append(player)
	_build()


static func play(sound: String, pitch := 1.0) -> void:
	Replicator.record(["sound", sound, pitch])
	play_local(sound, pitch)


## For sounds that each computer makes for itself, such as victory or defeat.
static func play_local(sound: String, pitch := 1.0) -> void:
	if not is_instance_valid(_instance):
		return
	var player: AudioStreamPlayer = _instance._players[_instance._next]
	_instance._next = (_instance._next + 1) % VOICES
	player.stream = _instance._streams.get(sound)
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.play()


func _build() -> void:
	_streams = {
		"swing": _noise(0.18, 0.25, 0.5),
		# Swapping weapons: a bright rising ring for the blade, a low falling
		# pluck for the bow, so the ear can tell which is in hand.
		"draw_blade": _notes([1175, 1760], 0.045, 0.3, false),
		"draw_bow": _notes([392, 262], 0.06, 0.45, true),
		"cleave": _noise(0.35, 0.12, 0.8),
		"dash": _noise(0.25, 0.4, 0.6),
		"wing": _noise(0.2, 0.05, 0.9),
		"shot": _tone(0.15, 420, 160, 0.5, 0.2),
		"prism_shot": _tone(0.2, 900, 1500, 0.3, 0.05),
		"hit": _tone(0.18, 160, 60, 0.8, 0.5),
		"block": _tone(0.2, 520, 480, 0.5, 0.35),
		"parry": _tone(0.45, 1400, 1380, 0.5, 0.05),
		"yip": _tone(0.13, 620, 1100, 0.35, 0.0),
		"fire": _noise(0.45, 0.08, 0.9),
		"frost": _tone(0.4, 1800, 900, 0.3, 0.3),
		"slam": _tone(0.6, 90, 35, 0.9, 0.4),
		"mend": _notes([523, 659, 784, 1047], 0.09, 0.3, false),
		"rain": _noise(0.6, 0.35, 0.45),
		"inferno": _noise(1.4, 0.06, 0.9),
		"bash": _tone(0.25, 240, 80, 0.9, 0.55),
		"zap": _tone(0.3, 2200, 300, 0.5, 0.7),
		"horn": _notes([196, 196, 294], 0.3, 0.35, true),
		"victory": _notes([392, 523, 659, 784], 0.18, 0.35, true),
		"defeat": _notes([392, 330, 262, 196], 0.25, 0.35, true),
	}


## A tone sliding from one pitch to another, with some grit mixed in.
func _tone(length: float, from: float, to: float, volume: float, grit: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var count := int(length * RATE)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from, to, t) / RATE
		var value := sin(phase) * (1.0 - grit) + randf_range(-1, 1) * grit * (1.0 - t)
		samples.append(value * volume * minf(i / 80.0, 1.0) * pow(1.0 - t, 2.0))
	return _wav(samples)


## Filtered noise that swells and fades. A lower brightness sounds deeper.
func _noise(length: float, brightness: float, volume: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var count := int(length * RATE)
	var smooth := 0.0
	for i in count:
		smooth = lerpf(smooth, randf_range(-1, 1), brightness)
		samples.append(smooth * volume * sin(PI * i / count) * 1.6)
	return _wav(samples)


func _notes(pitches: Array, each: float, volume: float, brassy: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	for n in pitches.size():
		var length := each * (3.0 if n == pitches.size() - 1 else 1.0)
		var count := int(length * RATE)
		for i in count:
			var phase: float = TAU * pitches[n] * i / RATE
			var value := sin(phase)
			if brassy:
				value = (value + sin(phase * 2) * 0.5 + sin(phase * 3) * 0.3) / 1.6
			var envelope := minf(i / 300.0, 1.0) * minf((count - i) / 900.0, 1.0)
			samples.append(value * volume * envelope)
	return _wav(samples)


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
