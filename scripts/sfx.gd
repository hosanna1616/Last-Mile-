class_name Sfx
extends Node
## Procedural sound effects - generated in code, so no audio files are needed.
## Usage from anywhere:  Sfx.play("pickup")

const RATE := 22050

static var _inst: Sfx = null
static var muted := false


static func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	if not muted:
		play("chat")
	var m := Engine.get_main_loop()
	if m is SceneTree:
		(m as SceneTree).call_group("main", "notify", "Sound OFF" if muted else "Sound ON")

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


static func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if _inst != null and is_instance_valid(_inst):
		_inst._play(sound, pitch, volume_db)


func _ready() -> void:
	_inst = self
	AudioServer.set_bus_mute(0, muted)
	_rng.seed = 12345
	_build_sounds()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _play(sound: String, pitch: float, volume_db: float) -> void:
	if not _streams.has(sound) or _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func _build_sounds() -> void:
	_streams["pickup"] = _wav(_tone(380.0, 760.0, 0.12, 0.5))
	_streams["drop"] = _wav(_tone(160.0, 55.0, 0.22, 0.7, 0.35))
	_streams["throw"] = _wav(_tone(300.0, 120.0, 0.28, 0.45, 0.85))
	_streams["jump"] = _wav(_tone(260.0, 620.0, 0.16, 0.4))
	_streams["hit"] = _wav(_tone(140.0, 60.0, 0.2, 0.8, 0.7))
	_streams["tick"] = _wav(_tone(1200.0, 1200.0, 0.04, 0.3))
	_streams["whistle"] = _wav(_tone(1500.0, 2300.0, 0.35, 0.35))
	_streams["fail"] = _wav(_tone(220.0, 110.0, 0.4, 0.5, 0.0, 1))
	_streams["boom"] = _wav(_tone(120.0, 25.0, 0.7, 0.95, 0.8))
	_streams["shout"] = _wav(_tone(520.0, 260.0, 0.35, 0.6, 0.25, 1))
	_streams["zap"] = _wav(_tone(1800.0, 300.0, 0.18, 0.5, 0.3, 1))
	_streams["honk"] = _wav(_tone(420.0, 400.0, 0.35, 0.45, 0.05, 1))
	_streams["splash"] = _wav(_tone(300.0, 90.0, 0.35, 0.55, 0.95))
	_streams["chat"] = _wav(_tone(700.0, 900.0, 0.08, 0.35))
	_streams["grunt"] = _wav(_tone(90.0, 70.0, 0.25, 0.7, 0.2, 1))
	_streams["roar"] = _wav(_tone(140.0, 60.0, 0.6, 0.9, 0.55, 1))
	# funny panic noises
	var scream := _tone(700.0, 2100.0, 0.22, 0.55)
	scream.append_array(_tone(2100.0, 900.0, 0.35, 0.55, 0.12))
	scream.append_array(_tone(900.0, 1800.0, 0.2, 0.5))
	_streams["scream"] = _wav(scream)
	var boing := _tone(300.0, 900.0, 0.1, 0.5)
	boing.append_array(_tone(900.0, 200.0, 0.3, 0.5))
	_streams["boing"] = _wav(boing)
	_streams["hiss"] = _wav(_tone(3000.0, 2500.0, 0.7, 0.45, 0.95))
	_streams["squeak"] = _wav(_tone(1400.0, 2600.0, 0.12, 0.45))
	var deliver := _tone(523.0, 523.0, 0.09, 0.5)
	deliver.append_array(_tone(659.0, 659.0, 0.09, 0.5))
	deliver.append_array(_tone(784.0, 784.0, 0.09, 0.5))
	deliver.append_array(_tone(1047.0, 1047.0, 0.25, 0.5))
	_streams["deliver"] = _wav(deliver)
	var start := _tone(392.0, 392.0, 0.1, 0.5)
	start.append_array(_tone(523.0, 523.0, 0.1, 0.5))
	start.append_array(_tone(659.0, 659.0, 0.2, 0.5))
	_streams["start"] = _wav(start)


## Raw 16-bit mono samples: frequency sweep f0->f1, optional noise mix and square wave.
func _tone(f0: float, f1: float, dur: float, vol: float, noise: float = 0.0, shape: int = 0) -> PackedByteArray:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var lp := 0.0
	var attack := RATE * 0.005
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * lerpf(f0, f1, t) / RATE
		var s := sin(phase)
		if shape == 1:
			s = 1.0 if s > 0.0 else -1.0
		lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.25)   # low-passed noise
		s = lerpf(s, lp, noise)
		var env := minf(1.0, float(i) / attack) * pow(1.0 - t, 2.0)
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	return data


## Seamless looping engine hum (0 = car, 1 = boat).
static func loop_stream(kind: int) -> AudioStreamWAV:
	var n := 2205
	var data := PackedByteArray()
	data.resize(n * 2)
	var base := 4.0 if kind == 0 else 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + kind
	var lp := 0.0
	for i in n:
		var t := float(i) / float(n)
		var s := sin(TAU * t * base) * 0.5 + sin(TAU * t * base * 2.0) * 0.28 + sin(TAU * t * base * 3.0) * 0.14
		if kind == 1:
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.3)
			s = s * 0.6 + lp * 0.4
		s = signf(s) * pow(absf(s), 0.8)
		data.encode_s16(i * 2, int(clampf(s * 0.5, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = n
	return w


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
