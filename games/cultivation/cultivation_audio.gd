extends Node

const BUS := &"Cultivation"
const Ridge := preload("res://games/cultivation/cultivation_yunling.gd")
const PLANK := preload("res://games/cultivation/assets/audio/bridge_plank.wav")
const STONE := preload("res://games/cultivation/assets/audio/bridge_stone.wav")
const CHAIN := preload("res://games/cultivation/assets/audio/bridge_chain.wav")
const RATE := 22050
const VOICE_COUNT := 4
const CAVE_LEVEL := -22.0
const CAVE_DUCKED := -40.0
const CAVE_SILENT := -60.0

enum Timbre { STRING, METAL, CRYSTAL, AIR, DRUM, WATER, CRACKLE }

# Each phrase sets its note pitches, timbre, note length, onset interval and pitch glide.
const PHRASES := {
	"old_bell_long": [[328.0], Timbre.METAL, 0.66, 0.0, -0.009],
	"old_bell_short": [[328.0], Timbre.METAL, 0.21, 0.0, -0.009],
	"jump": [[293.66, 554.37], Timbre.AIR, 0.16, 0.033, 0.23],
	"ember_shot": [[180.0, 78.0], Timbre.METAL, 0.11, 0.0, -0.76],
	"staff_orb": [[548.0, 822.0], Timbre.METAL, 0.23, 0.0, 0.18],
	"slash": [[540.0], Timbre.METAL, 0.14, 0.0, -0.62],
	"hit": [[169.0], Timbre.DRUM, 0.17, 0.0, -0.28],
	"foe": [[245.0, 122.5], Timbre.DRUM, 0.29, 0.096, -0.19],
	"hurt": [[232.0, 152.0], Timbre.CRACKLE, 0.25, 0.040, -0.38],
	"dash": [[254.0], Timbre.AIR, 0.23, 0.0, 0.66],
	"shadowstep": [[390.0, 210.0], Timbre.AIR, 0.20, 0.05, -0.50],
	"guard": [[277.18, 415.30], Timbre.METAL, 0.36, 0.065, 0.0],
	"barrier": [[233.08, 349.23], Timbre.DRUM, 0.41, 0.094, 0.0],
	"springwell": [[440.0, 554.37, 739.99], Timbre.WATER, 0.24, 0.071, 0.09],
	"rain": [[911.0, 713.0, 582.0], Timbre.WATER, 0.28, 0.061, -0.29],
	"thunder": [[137.0, 82.0], Timbre.CRACKLE, 0.43, 0.092, -0.24],
	"stars": [[466.16, 698.46, 1046.50, 1396.91], Timbre.CRYSTAL, 0.40, 0.059, 0.0],
	"fan": [[511.0, 680.0, 910.0], Timbre.METAL, 0.115, 0.029, -0.16],
	"frost": [[830.61, 987.77, 1244.51], Timbre.CRYSTAL, 0.39, 0.046, -0.036],
	"gust": [[253.0, 167.0], Timbre.AIR, 0.30, 0.083, -0.31],
	"water": [[336.0, 442.0], Timbre.WATER, 0.31, 0.088, 0.24],
	"quake": [[85.0, 111.0], Timbre.DRUM, 0.49, 0.106, -0.27],
	"wolf_gust": [[145.0, 111.0], Timbre.AIR, 0.43, 0.068, -0.41],
	"fire_seal": [[208.0, 328.0, 481.0], Timbre.CRACKLE, 0.32, 0.055, 0.21],
	"mark": [[698.46, 932.33], Timbre.STRING, 0.21, 0.066, 0.0],
	"discover": [[329.63, 493.88, 587.33, 659.25], Timbre.STRING, 0.43, 0.094, 0.0],
	"ferry": [[246.94, 369.99, 440.0], Timbre.WATER, 0.41, 0.115, 0.038],
	"treasure": [[493.88, 622.25, 830.61], Timbre.CRYSTAL, 0.37, 0.075, 0.0],
	"relic": [[369.99, 554.37, 659.25, 880.0, 1108.73], Timbre.CRYSTAL, 0.51, 0.091, 0.0],
	"road_bell": [[783.99, 622.25, 783.99], Timbre.METAL, 0.43, 0.139, 0.0],
	"return_bell": [[554.37, 739.99, 932.33], Timbre.METAL, 0.47, 0.099, 0.0],
}
const EMPHASIZED := ["wolf_howl", "road_bell", "return_bell", "discover", "ferry", "treasure", "relic"]
const CAVE_DUCK_CUES := ["wolf_howl", "wolf_gust", "fire_seal", "thunder", "quake", "hurt"]
const REPEAT_DELAY_MS := {"hit": 110, "slash": 115, "hurt": 190, "mark": 180, "wolf_howl": 1500}

static var _streams: Dictionary[String, AudioStreamWAV] = {}
static var _cave_stream: AudioStreamWAV
var _voices: Array[AudioStreamPlayer] = []
var _step: AudioStreamPlayer
var _chain: AudioStreamPlayer
var _chain_latched := false
var _accent: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _voice_cursor := 0
var _last_cue_ms: Dictionary[String, int] = {}
var _cave_wanted := false
var _duck_left := 0.0

static func bus_name() -> StringName:
	return BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"

func _ready() -> void:
	for index in VOICE_COUNT:
		_voices.append(_make_player("CueVoice%d" % (index + 1), -10.0))
	_step = _make_player("Footstep", -15.0)
	_chain = _make_player("BridgeChain", -23.0)
	_accent = _make_player("CueAccent", -8.0)
	_ambient = _make_player("CaveWind", CAVE_SILENT)
	set_cave(_cave_wanted)

func play_cue(id: String) -> void:
	if _voices.is_empty() or (id != "wolf_howl" and not PHRASES.has(id)):
		return
	var now := Time.get_ticks_msec()
	if now - _last_cue_ms.get(id, -2000) < REPEAT_DELAY_MS.get(id, 135):
		return
	_last_cue_ms[id] = now
	if _cave_wanted and id in CAVE_DUCK_CUES:
		_duck_left = maxf(_duck_left, 1.65 if id == "wolf_howl" else 0.75)
	if not _streams.has(id):
		if id == "wolf_howl":
			_streams[id] = _make_howl()
		else:
			var spec: Array = PHRASES[id]
			_streams[id] = _make_phrase(spec[0], spec[1], spec[2], spec[3], spec[4])
	var player := _accent if id in EMPHASIZED else _next_voice()
	player.stop()
	player.bus = bus_name()
	player.stream = _streams[id]
	player.play()

func bridge_footfall(position: Vector3, left: bool) -> void:
	var point := Vector2(position.x,position.z)
	var height := Ridge.bridge_floor(point)
	var on_deck := absf(position.y-height) < .52
	var approach := minf(point.distance_squared_to(Ridge.bridge_start),point.distance_squared_to(Ridge.bridge_end)) < 32.0
	if not on_deck:
		_chain_latched = false
		if not approach or absf(position.y-Ridge.floor_at(point)) > .60:
			return
	_step.stream = PLANK if on_deck else STONE
	_step.bus = bus_name()
	_step.pitch_scale = 1.035 if left else .965
	_step.play()
	if on_deck:
		var t := (point-Ridge.bridge_start).dot(Ridge.bridge_direction)/Ridge.bridge_span
		if t < .27 or t > .73:
			_chain_latched = false
		elif not _chain_latched and absf(t-.5) < .09:
			_chain_latched = true
			_chain.stream = CHAIN
			_chain.bus = bus_name()
			_chain.play()

func play_art(art: Dictionary) -> void:
	play_cue(_art_cue(art))

func set_cave(enabled: bool) -> void:
	_cave_wanted = enabled
	if not is_instance_valid(_ambient):
		return
	if enabled:
		if not _ambient.playing:
			if _cave_stream == null:
				_cave_stream = _make_cave_wind()
			_ambient.bus = bus_name()
			_ambient.stream = _cave_stream
			_ambient.volume_db = CAVE_SILENT
			_duck_left = 0.0
			_ambient.play()
	elif not _ambient.playing:
		_duck_left = 0.0
	set_process(_ambient.playing)

func _process(delta: float) -> void:
	_duck_left = maxf(0.0, _duck_left - delta)
	var target := CAVE_DUCKED if _duck_left > 0.0 else CAVE_LEVEL
	if not _cave_wanted:
		target = CAVE_SILENT
	var change_speed := 88.0 if target < _ambient.volume_db else 34.0
	_ambient.volume_db = move_toward(_ambient.volume_db, target, change_speed * delta)
	if not _cave_wanted and _ambient.volume_db <= CAVE_SILENT:
		_ambient.stop()
		_duck_left = 0.0
		set_process(false)

func _make_player(id: String, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = id
	player.bus = bus_name()
	player.volume_db = volume
	add_child(player)
	return player

func _next_voice() -> AudioStreamPlayer:
	for offset in _voices.size():
		var index := (_voice_cursor + offset) % _voices.size()
		if not _voices[index].playing:
			_voice_cursor = (index + 1) % _voices.size()
			return _voices[index]
	var oldest := _voices[_voice_cursor]
	_voice_cursor = (_voice_cursor + 1) % _voices.size()
	return oldest

static func _art_cue(art: Dictionary) -> String:
	if art.get("family", "") == "firearm":
		return "ember_shot"
	if art.get("family", "") == "staff":
		return "staff_orb"
	var family: String = art.get("family", "")
	match art.get("effect", ""):
		"dash":
			return "shadowstep" if art.get("retreat", false) else "dash"
		"shadowstep":
			return "shadowstep"
		"chain", "storm_canon", "fold":
			return "thunder"
		"bolt", "starfall", "sandseal":
			return "stars"
		"pierce":
			return "slash"
		"tide_pool", "moon_confluence", "tide_blade":
			return "water"
		"wave":
			return "rain"
		"waves":
			return "rain" if family == "tide" else "stars"
		"heal", "healing_field", "drain", "springwell":
			return "springwell"
		"ward", "guard":
			return "guard"
		"counter", "reactive_counter":
			return "barrier"
		"sun_lance", "hearth":
			return "fire_seal"
		"nova", "mountain_cleave", "mountain_quake", "earth_verdict":
			return "quake"
		"bamboo_gale", "willow_retreat", "gust", "hushbell":
			return "gust"
		"mirrorleaf", "fan":
			return "fan"
		"willow_flurry", "spear_hook", "spear_thrust", "line":
			match family:
				"tide": return "water"
				"spear": return "fire_seal"
			return "fan"
		"frost":
			return "frost"
		"root":
			match family:
				"saber": return "quake"
				"spear": return "fire_seal"
			return "frost" if float(art.get("reach", 0.0)) <= 0.0 else "gust"
		"ring":
			return "gust" if family == "flying" or art.has("trigger") else "quake"
		"burst":
			return "water" if float(art.get("reach", 0.0)) >= 11.0 else "barrier"
	return ""

static func _make_phrase(notes: Array, timbre: Timbre, length: float, spacing: float, glide: float) -> AudioStreamWAV:
	var end_time := length + spacing * (notes.size() - 1)
	var frames := ceili(RATE * end_time)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137 + roundi(float(notes[0]) * 10.0)
	var noise := 0.0
	var mixed_noise := timbre in [Timbre.AIR, Timbre.CRACKLE, Timbre.DRUM]
	for frame in frames:
		var time := float(frame) / RATE
		var sound := 0.0
		if mixed_noise:
			var white := rng.randf_range(-1.0, 1.0)
			noise = lerpf(noise, white, 0.24 if timbre == Timbre.AIR else 0.51)
		for index in notes.size():
			var age := time - index * spacing
			if age < 0.0 or age >= length:
				continue
			var progress := age / length
			var phase := TAU * float(notes[index]) * age * (1.0 + glide * 0.5 * progress)
			var attack := smoothstep(0.0, 0.018 if timbre == Timbre.AIR else 0.005, age)
			var body := attack * pow(1.0 - progress, 2.1)
			sound += _oscillator(timbre, phase, noise, progress) * body
		var fade := 1.0 - smoothstep(end_time - 0.025, end_time, time)
		pcm.encode_s16(frame * 2, roundi(tanh(0.47 * sound) * fade * 26000.0))
	return _wave(pcm, RATE)

static func _oscillator(timbre: Timbre, phase: float, noise: float, progress: float) -> float:
	var overtone := 1.0 - progress
	match timbre:
		Timbre.METAL:
			return sin(phase) * 0.67 + overtone * (sin(phase * 2.81) * 0.31 + sin(phase * 5.42) * 0.13)
		Timbre.CRYSTAL:
			return sin(phase) * 0.86 + sin(phase * 2.02) * 0.23 + overtone * sin(phase * 3.86) * 0.14
		Timbre.AIR:
			return sin(phase) * 0.26 + noise * (0.62 + sin(progress * PI) * 0.74)
		Timbre.DRUM:
			return sin(phase) * 0.84 + sin(phase * 1.53) * 0.25 + noise * overtone * 0.44
		Timbre.WATER:
			return sin(phase + 0.92 * overtone * cos(phase * 1.57)) * 0.78 + cos(phase * 2.43) * 0.16
		Timbre.CRACKLE:
			return sin(phase) * 0.58 + absf(sin(phase * 1.11)) * noise * (1.05 + overtone * 0.7)
	return sin(phase) * 0.78 + sin(phase * 2.0) * 0.21 + overtone * cos(phase * 3.01) * 0.15

static func _make_howl() -> AudioStreamWAV:
	const LENGTH := 1.92
	var frames := roundi(RATE * LENGTH)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var phase := 0.0
	for frame in frames:
		var time := float(frame) / RATE
		var rise := smoothstep(0.0, 0.47, time)
		var fall := smoothstep(0.53, LENGTH, time)
		var pitch := lerpf(156.0, 302.0, rise) - 124.0 * fall + sin(TAU * 4.28 * time) * 4.2
		phase += TAU * pitch / RATE
		var breath := sin(phase) * 0.58 + sin(phase * 1.998 + sin(time * 2.2)) * 0.23 + sin(phase * 3.17) * 0.10
		var envelope := rise * (1.0 - fall) * (0.91 + sin(TAU * 2.7 * time) * 0.09)
		pcm.encode_s16(frame * 2, roundi(breath * envelope * 21700.0))
	return _wave(pcm, RATE)

static func _make_cave_wind() -> AudioStreamWAV:
	const WIND_RATE := 12000
	const WIND_SECONDS := 6
	var frames := WIND_RATE * WIND_SECONDS
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 162843
	var breeze := 0.0
	var low := 0.0
	for frame in frames:
		var cycle := float(frame) / frames
		breeze = lerpf(breeze, rng.randf_range(-1.0, 1.0), 0.047)
		low = lerpf(low, breeze, 0.016)
		var edge := smoothstep(0.0, 0.055, cycle) * (1.0 - smoothstep(0.945, 1.0, cycle))
		var swell := 0.76 + sin(TAU * (cycle * 2.0 + 0.19)) * 0.19
		var low_resonance := sin(TAU * cycle * 191.0 + sin(TAU * cycle * 3.0) * 0.52) * 0.033
		pcm.encode_s16(frame * 2, roundi((edge * swell * (breeze - low) + low_resonance) * 28900.0))
	var stream := _wave(pcm, WIND_RATE)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = frames
	return stream

static func _wave(pcm: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	return stream
