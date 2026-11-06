extends Node
## Music is a local generated asset; the short interface tones are synthesized in-engine.

var music: AudioStreamPlayer
var master = 0.8
var music_level = 0.45
var enabled = true
var streams: Dictionary = {}

func _ready() -> void:
	music = AudioStreamPlayer.new()
	add_child(music)
	var path = "res://assets/audio/forest_music.ogg"
	if ResourceLoader.exists(path):
		music.stream = load(path)
		music.finished.connect(func(): music.play())
		music.play()
	elif not WorldState.test_mode:
		# A quiet procedural bed keeps audio controls useful when the optional music
		# download is unavailable; this is engine synthesis, not a claimed AI track.
		music.stream = _make_ambience()
		music.play()
	apply_levels()

func apply_levels() -> void:
	if music:
		music.volume_db = linear_to_db(maxf(0.001, master * music_level * 0.65))
		music.stream_paused = not enabled or master <= 0 or music_level <= 0

func shutdown() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	streams.clear()

func _exit_tree() -> void:
	shutdown()

func tone(kind: String = "click") -> void:
	if not enabled or master <= 0 or WorldState.test_mode:
		return
	if not streams.has(kind):
		streams[kind] = _make_tone(kind)
	var player = AudioStreamPlayer.new()
	player.stream = streams[kind]
	player.volume_db = linear_to_db(master * (0.11 if kind == "step" else 0.18))
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _make_tone(kind: String) -> AudioStreamWAV:
	var rate = 22050
	var duration = 0.10
	var base = 520.0
	if kind == "shift":
		duration = 0.70
		base = 290
	elif kind == "pickup":
		duration = 0.55
		base = 660
	elif kind == "echo":
		duration = 0.75
		base = 185
	elif kind == "step":
		duration = 0.065
		base = 125
	var buffer = PackedByteArray()
	buffer.resize(int(rate * duration) * 2)
	for i in int(rate * duration):
		var t = float(i) / rate
		var envelope = sin(PI * t / duration) * exp(-t / duration * 3.0)
		var pitch = base * (1.0 + t / duration * 0.55 if kind in ["shift", "pickup"] else 1.0)
		var value = (sin(TAU * pitch * t) + sin(TAU * pitch * 1.5 * t) * 0.23) * envelope * 0.48
		buffer.encode_s16(i * 2, int(clampf(value, -1, 1) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = buffer
	return stream

func _make_ambience() -> AudioStreamWAV:
	var rate = 16000
	var length = rate * 16
	var buffer = PackedByteArray()
	buffer.resize(length * 2)
	for i in length:
		var t = float(i) / rate
		var breath = 0.66 + 0.34 * sin(TAU * t / 16)
		var wave = sin(TAU * 146.8125 * t) * 0.50 + sin(TAU * 220.0 * t) * 0.21 + sin(TAU * 293.625 * t) * 0.13 + sin(TAU * 349.25 * t) * 0.08
		buffer.encode_s16(i * 2, int(wave * breath * 0.075 * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = buffer
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = length
	return stream
