extends Node
## Music: CC-BY 4.0 tracks in assets/music (credits in assets/music/CREDITS.txt), one per map,
## crossfaded on map changes. Short interface tones are synthesized in-engine.

const TRACKS = {
	"menu": "hymn", "spring": "windswept", "summer": "meditation", "autumn": "heartbreaking",
	"winter": "snowfall", "final": "hiraeth", "ending": "hymn",
}
const FADE = 2.5

var music: AudioStreamPlayer          # the player currently fading in / playing
var _other: AudioStreamPlayer         # the one fading out
var master = 0.8
var music_level = 0.45
var enabled = true
var streams: Dictionary = {}
var current = ""
var duck = 1.0                        # 1 = full, lower while a screen like the rebirth card is up
var _mix = 1.0                        # crossfade position of `music` (0..1)
var _cache = {}

func _ready() -> void:
	music = AudioStreamPlayer.new()
	_other = AudioStreamPlayer.new()
	add_child(music)
	add_child(_other)
	if not ResourceLoader.exists("res://assets/music/hymn.ogg") and not WorldState.test_mode:
		# Fallback bed if the music files are missing.
		music.stream = _make_ambience()
		music.play()
	apply_levels()

## Crossfade to the track for a mood key in TRACKS ("menu", "spring", ...).
func play_track(key: String) -> void:
	var file = TRACKS.get(key, "")
	if file == "" or file == current or WorldState.test_mode:
		return
	var path = "res://assets/music/%s.ogg" % file
	if not ResourceLoader.exists(path):
		return
	if not _cache.has(file):
		var stream = load(path)
		stream.loop = true
		_cache[file] = stream
	current = file
	var swap = _other
	_other = music
	music = swap
	music.stream = _cache[file]
	music.play()
	_mix = 0.0

func set_duck(value: float) -> void:
	duck = value

func _process(delta: float) -> void:
	if _mix < 1.0:
		_mix = minf(1.0, _mix + delta / FADE)
		if _mix >= 1.0 and _other.playing:
			_other.stop()
	apply_levels()

func apply_levels() -> void:
	if not music:
		return
	var level = master * music_level * 0.8 * duck
	music.volume_db = linear_to_db(maxf(0.0001, level * _mix))
	_other.volume_db = linear_to_db(maxf(0.0001, level * (1.0 - _mix)))
	var paused = not enabled or master <= 0 or music_level <= 0
	music.stream_paused = paused
	_other.stream_paused = paused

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
