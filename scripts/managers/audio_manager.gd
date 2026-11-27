extends Node
## Sound effects, synthesised at startup (no audio files, no licensing issues).
## Short PCM buffers are generated once and played through a small player pool.

const MIX_RATE := 22050
const POOL_SIZE := 8

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build_sounds()


func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not SaveManager.get_setting("sound"):
		return
	if not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func has_sound(sound: String) -> bool:
	return _streams.has(sound)


func _build_sounds() -> void:
	_streams["click"] = _render(_tone(1500.0, 1500.0, 0.035, 0.18, 90.0))
	_streams["pick"] = _render(_tone(520.0, 820.0, 0.07, 0.22, 45.0))
	_streams["place"] = _render(_thock())
	_streams["invalid"] = _render(_tone(230.0, 150.0, 0.16, 0.22, 18.0, true))
	_streams["clear"] = _render(_arpeggio([659.25, 783.99, 1046.5], 0.055, 0.34, 0.24))
	_streams["perfect"] = _render(_arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.065, 0.55, 0.24))
	_streams["gameover"] = _render(_arpeggio([392.0, 329.63, 261.63], 0.17, 0.5, 0.22))
	_streams["unlock"] = _render(_arpeggio([783.99, 1174.66, 1567.98], 0.05, 0.4, 0.18))


## Sine (or soft square) with a frequency sweep and exponential decay.
func _tone(f0: float, f1: float, dur: float, vol: float, decay: float, soft_square: bool = false) -> PackedFloat32Array:
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var k := t / dur
		var f := lerpf(f0, f1, k)
		phase += f / MIX_RATE
		var s := sin(TAU * phase)
		if soft_square:
			s = tanh(s * 3.0) * 0.7
		var env := minf(1.0, t / 0.003) * exp(-t * decay)
		out[i] = s * env * vol
	return out


## Soft wooden "thock" for placing a piece.
func _thock() -> PackedFloat32Array:
	var dur := 0.11
	var n := int(dur * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 7
	for i in n:
		var t := float(i) / MIX_RATE
		var f := lerpf(210.0, 95.0, minf(1.0, t / 0.08))
		phase += f / MIX_RATE
		var body := sin(TAU * phase) * exp(-t * 38.0)
		var click := noise_rng.randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.25
		out[i] = (body + click) * 0.42 * minf(1.0, t / 0.002)
	return out


## Bell-like notes started one after another.
func _arpeggio(freqs: Array, step: float, dur: float, vol: float) -> PackedFloat32Array:
	var total := step * (freqs.size() - 1) + dur
	var n := int(total * MIX_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for idx in freqs.size():
		var f: float = freqs[idx]
		var start := int(idx * step * MIX_RATE)
		var note_len := int(dur * MIX_RATE)
		for j in note_len:
			var i := start + j
			if i >= n:
				break
			var t := float(j) / MIX_RATE
			var env := minf(1.0, t / 0.004) * exp(-t * 9.0)
			var s := sin(TAU * f * t) + 0.28 * sin(TAU * f * 2.0 * t) + 0.08 * sin(TAU * f * 3.0 * t)
			out[i] += s * env * vol * 0.75
	return out


func _render(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = bytes
	return s
