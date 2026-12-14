extends Node
class_name SfxPlayer

## Procedural 16-bit PCM AudioStreamWAV sound synthesizer & polyphonic player pool.
## Works natively on both Windows Desktop and Godot 4 Web (HTML5) exports.

const SAMPLE_RATE := 22050
const POOL_SIZE := 12

var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer] = []
var pool_idx: int = 0
var last_played_ms: Dictionary = {}
var _build_queue: Array[String] = [
	"ui_click", "wave_start", "build", "shoot_sniper", "shoot_cannon",
	"hit", "explosion", "pickup", "demolish", "heal", "victory",
]

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		pool.append(p)
	# Synthesize 1 stream per frame during startup/intro so WebGL boot doesn't stall
	set_process(true)

func _process(_delta: float) -> void:
	if _build_queue.is_empty():
		set_process(false)
		return
	var next_name: String = _build_queue.pop_front()
	_ensure_stream(next_name)

func _ensure_stream(sound_name: String) -> void:
	if streams.has(sound_name):
		return
	match sound_name:
		"shoot_sniper": streams[sound_name] = _gen_sweep(0.10, 980.0, 240.0, 0.25, 0.65)
		"shoot_cannon": streams[sound_name] = _gen_sweep(0.19, 190.0, 46.0, 0.45, 0.85)
		"hit":          streams[sound_name] = _gen_sweep(0.075, 290.0, 95.0, 0.30, 0.55)
		"explosion":    streams[sound_name] = _gen_explosion(0.36)
		"pickup":       streams[sound_name] = _gen_arpeggio([784.0, 1174.66], 0.11, 0.65)
		"build":        streams[sound_name] = _gen_arpeggio([440.0, 659.25], 0.065, 0.55)
		"ui_click":     streams[sound_name] = _gen_arpeggio([680.0, 1020.0], 0.04, 0.45)
		"demolish":     streams[sound_name] = _gen_sweep(0.14, 520.0, 190.0, 0.15, 0.50)
		"heal":         streams[sound_name] = _gen_arpeggio([659.25, 880.0], 0.09, 0.40)
		"wave_start":   streams[sound_name] = _gen_horn(0.55)
		"victory":      streams[sound_name] = _gen_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.65)

func play(sound_name: String, volume_db_offset: float = 0.0, pitch_jitter: float = 0.05, min_interval_ms: int = 45) -> void:
	_ensure_stream(sound_name)
	if not streams.has(sound_name):
		return
	var now: int = Time.get_ticks_msec()
	var prev: int = int(last_played_ms.get(sound_name, 0))
	if now - prev < min_interval_ms:
		return
	last_played_ms[sound_name] = now

	var p := pool[pool_idx]
	pool_idx = (pool_idx + 1) % POOL_SIZE
	p.stream = streams[sound_name]
	p.volume_db = -6.0 + volume_db_offset
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()

func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

func _gen_sweep(duration: float, f_start: float, f_end: float, noise_amt: float, amp: float) -> AudioStreamWAV:
	var n: int = int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var lp_noise: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var freq: float = lerpf(f_start, f_end, sqrt(t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.6)
		var raw_noise: float = randf_range(-1.0, 1.0)
		lp_noise = lerpf(lp_noise, raw_noise, 0.25)
		var sig: float = sin(phase) * (1.0 - noise_amt) + lp_noise * noise_amt
		samples[i] = sig * env * amp
	return _make_wav(samples)

func _gen_explosion(duration: float) -> AudioStreamWAV:
	var n: int = int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		var freq: float = lerpf(135.0, 34.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.4)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18)
		var sig: float = sin(phase) * 0.45 + lp * 0.75
		samples[i] = clampf(sig * env * 0.85, -1.0, 1.0)
	return _make_wav(samples)

func _gen_arpeggio(notes: Array, step_dur: float, amp: float) -> AudioStreamWAV:
	var step_samples: int = int(step_dur * SAMPLE_RATE)
	var total: int = step_samples * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	for idx in range(notes.size()):
		var freq: float = float(notes[idx])
		var phase: float = 0.0
		for j in range(step_samples):
			var t: float = float(j) / float(step_samples)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env: float = minf(1.0, t * 18.0) * pow(1.0 - t, 1.3)
			var sig: float = sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
			samples[idx * step_samples + j] = sig * env * amp
	return _make_wav(samples)

func _gen_horn(duration: float) -> AudioStreamWAV:
	var n: int = int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(n)
		p1 += TAU * 220.0 / float(SAMPLE_RATE)
		p2 += TAU * 329.63 / float(SAMPLE_RATE)
		var attack: float = minf(1.0, t * 7.0)
		var release: float = pow(1.0 - t, 0.85)
		var s1: float = sin(p1) * 0.55 + sin(p1 * 2.0) * 0.22 + sin(p1 * 3.0) * 0.12
		var s2: float = sin(p2) * 0.45 + sin(p2 * 2.0) * 0.15
		samples[i] = (s1 + s2) * 0.5 * attack * release * 0.75
	return _make_wav(samples)
