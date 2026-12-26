class_name Sounds
extends RefCounted
## Erzeugt alle Geraeusche rechnerisch. So braucht das Spiel keine fremden Tondateien.

const RATE := 22050
static var _all := {}

static func all() -> Dictionary:
	if _all.is_empty():
		_all = {
			"mg": _noise(0.09, 0.0, 34.0, 0.55),
			"kanone": _boom(0.45, 150.0, 45.0, 9.0),
			"rakete": _noise(0.5, 0.82, 5.0, 0.7),
			"laser": _sweep(0.22, 1900.0, 420.0, 12.0),
			"blitz": _sweep(0.3, 260.0, 1400.0, 9.0, 0.5),
			"saeure": _sweep(0.35, 500.0, 120.0, 7.0, 0.6),
			"glocke": _bell(1.6, 110.0),
			"biss": _sweep(0.16, 300.0, 70.0, 16.0, 0.7),
			"bumm": _boom(1.1, 90.0, 28.0, 4.2),
			"puff": _boom(0.35, 120.0, 40.0, 11.0),
			"klick": _tone(0.05, [880.0], 50.0),
			"befehl": _tone(0.09, [520.0, 780.0], 30.0),
			"auswahl": _tone(0.07, [660.0], 40.0),
			"fertig": _melody([523.0, 659.0, 784.0], 0.11),
			"warnung": _melody([392.0, 311.0, 392.0, 311.0], 0.14),
			"nein": _melody([220.0, 180.0], 0.09),
			"super": _melody([196.0, 196.0, 294.0, 392.0], 0.2),
			"sieg": _melody([392.0, 523.0, 659.0, 784.0, 1046.0], 0.18),
			"pleite": _melody([392.0, 330.0, 262.0, 196.0], 0.24),
			"bau": _boom(0.5, 200.0, 70.0, 7.0),
		}
	return _all

static func _wrap(f: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(f.size() * 2)
	for i in f.size():
		bytes.encode_s16(i * 2, int(clampf(f[i], -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = bytes
	return s

static func _noise(dur: float, smooth: float, decay: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		last = lerpf(randf_range(-1, 1), last, smooth)
		f[i] = last * exp(-t * decay) * gain * minf(t * 200.0, 1.0) * (1.0 + smooth)
	return _wrap(f)

static func _boom(dur: float, f0: float, f1: float, decay: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	var ph := 0.0
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += lerpf(f0, f1, minf(t / dur * 2.0, 1.0)) / RATE * TAU
		last = lerpf(randf_range(-1, 1), last, 0.86)
		f[i] = (sin(ph) * 0.65 + last * 1.5 * exp(-t * decay * 1.6)) * exp(-t * decay) * 0.9
	return _wrap(f)

static func _sweep(dur: float, f0: float, f1: float, decay: float, rough := 0.0) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += lerpf(f0, f1, t / dur) / RATE * TAU
		f[i] = (signf(sin(ph)) * 0.3 + sin(ph) * 0.4) * (1.0 - rough + rough * randf()) * exp(-t * decay) * 0.6
	return _wrap(f)

static func _bell(dur: float, base: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for h in [[1.0, 1.0], [2.0, 0.6], [2.76, 0.5], [5.4, 0.25]]:
			v += sin(t * base * h[0] * TAU) * h[1] * exp(-t * 2.0 * h[0])
		f[i] = v * 0.4
	return _wrap(f)

static func _tone(dur: float, freqs: Array, decay: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	for i in n:
		var t := float(i) / RATE
		var fr: float = freqs[mini(int(t / dur * freqs.size()), freqs.size() - 1)]
		f[i] = sin(t * fr * TAU) * exp(-t * decay) * 0.5
	return _wrap(f)

static func _melody(freqs: Array, step: float) -> AudioStreamWAV:
	var n := int(step * (freqs.size() + 1.5) * RATE)
	var f := PackedFloat32Array()
	f.resize(n)
	for k in freqs.size():
		var s := int(k * step * RATE)
		for i in range(s, n):
			var t := float(i - s) / RATE
			if t > 0.7: break
			f[i] += (sin(t * freqs[k] * TAU) * 0.3 + signf(sin(t * freqs[k] * TAU)) * 0.06) * exp(-t * 7.0) * minf(t * 150.0, 1.0)
	return _wrap(f)
