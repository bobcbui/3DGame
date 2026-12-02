extends AudioStreamPlayer

const Kernels = preload("res://games/courier/native/kernels.gd")
const RATE := 22050
var cues := {}
var use_native := false

func _ready() -> void:
	volume_db = -13
	use_native = Kernels.available()
	cues["start"] = _chime([392.0, 493.88, 587.33], 0.072)
	cues["pickup"] = _chime([587.33, 783.99], 0.052)
	cues["delivery"] = _chime([523.25, 659.25, 783.99], 0.075)
	cues["paid"] = _chime([392.0, 493.88, 587.33, 783.99], 0.105)
	cues["close"] = _chime([349.23, 293.66], 0.130)

func hear(cue: String) -> void:
	stream = cues[cue]
	play()

func _chime(notes: Array, spacing: float) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	if use_native:
		pcm = ClassDB.class_call_static(&"StreetKernels", &"synth_chime", PackedFloat64Array(notes), spacing, RATE)
	if pcm.is_empty():
		pcm = _synthesize_script(notes, spacing)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	return wav

func _synthesize_script(notes: Array, spacing: float) -> PackedByteArray:
	var tail := 0.36
	var samples := int((spacing * (notes.size() - 1) + tail) * RATE)
	var pcm := PackedByteArray()
	pcm.resize(samples * 2)
	for i in samples:
		var elapsed := float(i) / RATE
		var value := 0.0
		for n in notes.size():
			var t := elapsed - n * spacing
			if t < 0.0 or t >= tail:
				continue
			var phase := TAU * float(notes[n]) * t
			var envelope := minf(t / 0.006, 1.0) * exp(-t * 16.5)
			value += envelope * (sin(phase) + 0.18 * sin(phase * 2.0)) * 0.34
		pcm.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767))
	return pcm
