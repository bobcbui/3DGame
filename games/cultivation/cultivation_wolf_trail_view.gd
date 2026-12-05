extends RefCounted

const Sound := preload("res://games/cultivation/cultivation_audio.gd")
const FONT := preload("res://assets/ui_font.ttc")
const SNOW := Color("d4e9e8")
const ICE := Color("91cddf")
const LIGHT := Color("aff0fb")
const ROCK := Color("526170")
const IRON := Color("43505b")
const WOOD := Color("795b48")
const HOWL_RATE := 22050
const HOWL_SECONDS := 1.90

static var _howl: AudioStreamWAV
static var _paints: Dictionary = {}
static var _sphere: SphereMesh
static var _cube := BoxMesh.new()

static func build(parent: Node3D, ground: Vector3, clue_id: String, title: String) -> Node3D:
	var clue := _anchor(parent, "WolfTrailClue", ground)
	clue.set_meta("clue_id", clue_id)
	match clue_id:
		"wheel":
			_build_wheel(clue)
			_caption(clue, title, Vector3(0.0, 1.64, -0.14))
		"prints", "tracks":
			_build_prints(clue)
			_caption(clue, title, Vector3(0.0, 1.02, 0.0))
		"howl":
			_build_omen(clue)
			_caption(clue, title, Vector3(0.0, 1.47, 0.0))
		"hunter":
			_build_hunter_gear(clue)
			_caption(clue, title, Vector3(0.95, 1.20, -0.37))
		_:
			_caption(clue, title, Vector3.UP)
	return clue

static func build_medicine_rack(parent: Node3D, ground: Vector3) -> Node3D:
	var rack := _anchor(parent, "WolfMedicineRack", ground)
	var timber := WOOD.darkened(0.14)
	for x: float in [-0.71, 0.71]:
		for z: float in [-0.31, 0.31]:
			_box(rack, Vector3(x, 0.61, z), Vector3(0.09, 1.22, 0.09), timber)
			_box(rack, Vector3(x, 0.045, z), Vector3(0.14, 0.09, 0.14), ROCK)
		var brace := _box(rack, Vector3(x, 0.35, 0), Vector3(0.057, 0.67, 0.045), WOOD)
		brace.rotation.x = 0.96
	_box(rack, Vector3(0, 1.14, 0.31), Vector3(1.62, 0.075, 0.075), WOOD)
	var tray_wood := Color("a5835e")
	for shelf: int in 2:
		var tray := _anchor(rack, "DryingTray", Vector3(0.0, 0.50 + shelf * 0.47, 0.0))
		for slat: int in 7:
			_box(tray, Vector3(0, 0, (slat - 3) * 0.092), Vector3(1.50, 0.039, 0.075), tray_wood)
		for x: float in [-0.76, 0.76]:
			_box(tray, Vector3(x, 0.027, 0.0), Vector3(0.047, 0.083, 0.68), WOOD)
		for z: float in [-0.33, 0.33]:
			_box(tray, Vector3(0, 0.027, z), Vector3(1.53, 0.083, 0.045), WOOD)
		var leaves := Color("9ca767") if shelf == 0 else Color("769865")
		_dried_herbs(tray, Vector3(-0.46, 0.05, -0.07), leaves, 0.22)
		_dried_herbs(tray, Vector3(-0.04, 0.05, 0.08), leaves.lightened(0.15), -0.35)
		_dried_herbs(tray, Vector3(0.42, 0.05, -0.07), Color("af7552"), 0.48)
	var cloth := _anchor(rack, "RinsingCloth", Vector3(0.40, 1.145, 0.361))
	for fold: int in 4:
		var strip := _box(cloth, Vector3(fold * 0.064, -0.139, 0.008 * (fold % 2)),
			Vector3(0.066, 0.30 - 0.012 * (fold % 2), 0.028), Color("b89973").lightened(0.06 * (fold % 2)))
		strip.rotation.x = -0.12
	_box(cloth, Vector3(0.096, -0.248, 0.032), Vector3(0.255, 0.030, 0.018), Color("6d8a73"))
	_caption(rack, "晒药架", Vector3(0.0, 1.46, 0.0))
	return rack

static func _dried_herbs(tray: Node3D, at: Vector3, tint: Color, angle: float) -> void:
	var bundle := _anchor(tray, "DriedHerbs", at)
	bundle.rotation.y = angle
	for stem: int in 3:
		var sprig := _oval(bundle, Vector3(0.053, 0.0, (stem - 1) * 0.051),
			Vector3(0.32 - stem * 0.029, 0.042, 0.074), tint.darkened(0.10 * (stem % 2)))
		sprig.rotation.y = (stem - 1) * 0.27
	_box(bundle, Vector3(-0.093, 0.005, 0.0), Vector3(0.14, 0.023, 0.050), Color("91674e"))
	_box(bundle, Vector3(-0.033, 0.017, 0.0), Vector3(0.033, 0.023, 0.136), Color("d8b37e"))

static func play_howl(parent: Node) -> void:
	if _howl == null:
		_howl = _synthesize_howl()
	var player := AudioStreamPlayer.new()
	player.name = "WolfHowl"
	player.bus = Sound.bus_name()
	player.stream = _howl
	player.volume_db = -14.0
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

static func _build_wheel(clue: Node3D) -> void:
	var wheel := _anchor(clue, "FrozenWheel", Vector3(0.02, 0.65, -0.18))
	wheel.rotation = Vector3(-0.28, 0.31, -0.08)
	var radius := 0.52
	for index in 18:
		if index in [1, 2, 3, 4]:
			continue
		var angle := float(index) * TAU / 18.0
		var radial := Vector3(cos(angle), sin(angle), 0)
		var rim := _box(wheel, radial * radius, Vector3(0.195, 0.106, 0.13), WOOD)
		rim.rotation.z = angle + PI * 0.5
		var bound := _box(wheel, radial * (radius + 0.053), Vector3(0.195, 0.039, 0.144), IRON)
		bound.rotation.z = rim.rotation.z
	var hub := _drum(wheel, Vector3.ZERO, 0.13, 0.14, 0.157, IRON, 8)
	hub.rotation.x = PI * 0.5
	for index in 7:
		var angle := 0.06 + TAU * float(index) / 7.0
		var direction := Vector3(cos(angle), sin(angle), 0)
		var span := 0.31 if index in [1, 2] else 0.49
		var spoke := _box(wheel, direction * (0.12 + span * 0.5) * 0.84,
			Vector3(0.081, span, 0.081), WOOD.lightened(0.09))
		spoke.rotation.z = angle - PI * 0.5
		if index in [1, 2, 4, 6]:
			var chip := direction * (span - 0.03) + Vector3(0, 0, 0.05)
			_shard(wheel, chip, chip + direction * 0.18 + Vector3(0.05, 0.03, 0.08), 0.045, ICE)
			_shard(wheel, chip, chip - direction * 0.11 + Vector3(-0.04, 0.07, 0.12), 0.027, LIGHT)
	for point: Vector3 in [Vector3(-0.42, 0.058, 0.19), Vector3(0.39, 0.062, 0.31), Vector3(0.66, 0.062, 0.14)]:
		_oval(clue, point, Vector3(0.23, 0.042, 0.19), ICE)
		_shard(clue, point, point + Vector3(0.04, 0.10, 0.10), 0.043, LIGHT)

static func _build_prints(clue: Node3D) -> void:
	var bed := _anchor(clue, "FrostedMud", Vector3.ZERO)
	for index in 5:
		var side := -1.0 if index % 2 == 0 else 1.0
		var point := Vector3(side * 0.19, 0.04, (float(index) - 2.0) * 0.48)
		var step := _anchor(bed, "PawPrint", point)
		step.rotation.y = side * 0.18
		_oval(step, Vector3.ZERO, Vector3(0.36, 0.024, 0.44), SNOW)
		_paw(step, Vector3(0, 0.013, 0), 1.0, Color("4f5962"))
	for point: Vector3 in [Vector3(-0.37, 0.041, -0.7), Vector3(0.41, 0.042, 0.34), Vector3(-0.32, 0.044, 0.68)]:
		_oval(bed, point, Vector3(0.17, 0.032, 0.12), ICE)
	var stake := _anchor(clue, "PawStake", Vector3(0.61, 0, -0.28))
	stake.rotation.z = 0.13
	_box(stake, Vector3.UP * 0.33, Vector3(0.085, 0.72, 0.10), WOOD)
	_box(stake, Vector3(0, 0.62, -0.012), Vector3(0.35, 0.25, 0.09), IRON)
	var stamp := _anchor(stake, "PawStamp", Vector3(0, 0.62, 0.045))
	stamp.rotation.x = -PI * 0.5
	_paw(stamp, Vector3.ZERO, 0.61, LIGHT)

static func _paw(parent: Node3D, origin: Vector3, scale: float, tint: Color) -> void:
	_oval(parent, origin + Vector3(0, 0, -0.045) * scale, Vector3(0.139, 0.018, 0.112) * scale, tint)
	for index in 4:
		var x := (float(index) - 1.5) * 0.051
		var z := 0.095 - 0.033 * absf(float(index) - 1.5)
		_oval(parent, origin + Vector3(x, 0.002, z) * scale, Vector3(0.051, 0.018, 0.062) * scale, tint)

static func _build_omen(clue: Node3D) -> void:
	var cairn := _anchor(clue, "IceCairn", Vector3(-0.61, 0, -0.31))
	_oval(cairn, Vector3(0, 0.16, 0), Vector3(0.83, 0.35, 0.55), ROCK).rotation.z = -0.12
	_oval(cairn, Vector3(0.085, 0.36, 0.02), Vector3(0.57, 0.29, 0.42), ROCK.lightened(0.13)).rotation.y = 0.45
	_oval(cairn, Vector3(0.17, 0.50, -0.03), Vector3(0.40, 0.21, 0.35), SNOW)
	for index in 5:
		var angle := 0.82 + index * 1.18
		var size := 0.26 + 0.31 * (1.0 - float(index) / 5.0)
		var offset := Vector3(cos(angle) * 0.28, 0.15 + 0.08 * (index % 2), sin(angle) * 0.21)
		var tip := offset + Vector3(cos(angle) * 0.22, size, sin(angle) * 0.25)
		_shard(cairn, offset, tip, 0.105 - float(index) * 0.008, ICE)
		_shard(cairn, tip - Vector3.UP * 0.11, tip + Vector3.UP * 0.028, 0.032, LIGHT)
	for index in 4:
		var point := Vector3(0.17 + index * 0.12, 0.065, -0.35 + index * 0.29)
		_oval(clue, point, Vector3(0.17, 0.039, 0.24), SNOW)
		_shard(clue, point, point + Vector3(0.056, 0.082 - index * 0.013, 0.044), 0.044, LIGHT)

static func _build_hunter_gear(clue: Node3D) -> void:
	var gear := _anchor(clue, "HunterGear", Vector3(0.91, 0, -0.27))
	_box(gear, Vector3(0, 0.25, -0.16), Vector3(0.63, 0.10, 0.42), WOOD)
	for x: float in [-0.22, 0.22]:
		_box(gear, Vector3(x, 0.13, -0.16), Vector3(0.075, 0.29, 0.35), WOOD.darkened(0.17))
	_oval(gear, Vector3(0.05, 0.37, -0.17), Vector3(0.43, 0.23, 0.35), Color("877b5d"))
	_box(gear, Vector3(0.05, 0.38, 0.001), Vector3(0.07, 0.17, 0.047), IRON)
	_box(gear, Vector3(0.40, 0.26, -0.39), Vector3(0.075, 0.55, 0.075), WOOD)
	_drum(gear, Vector3(0.40, 0.54, -0.39), 0.078, 0.113, 0.16, Color("efbf82"), 6)
	_drum(gear, Vector3(0.40, 0.64, -0.39), 0.025, 0.121, 0.08, IRON, 6)

static func _synthesize_howl() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = HOWL_RATE
	var length := roundi(HOWL_RATE * HOWL_SECONDS)
	var pcm := PackedByteArray()
	pcm.resize(length * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 43051
	var phase := 0.0
	var breath := 0.0
	for frame in length:
		var time := float(frame) / HOWL_RATE
		var frequency := 180.0 + 142.0 * smoothstep(0.025, 0.51, time) - 127.0 * smoothstep(0.54, 1.76, time)
		frequency += 3.4 * sin(time * TAU * 3.7) + 1.8 * sin(time * TAU * 5.3)
		phase += TAU * frequency / HOWL_RATE
		breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.16)
		var voiced := 0.57 * sin(phase) + 0.19 * sin(phase * 2.0 + 0.55) + 0.085 * sin(phase * 3.0)
		var envelope := smoothstep(0.0, 0.24, time) * (1.0 - smoothstep(0.94, HOWL_SECONDS, time))
		pcm.encode_s16(frame * 2, roundi((voiced + breath * 0.10) * envelope * 24000.0))
	wave.data = pcm
	return wave

static func _caption(parent: Node3D, content: String, at: Vector3) -> void:
	if content.is_empty():
		return
	var label := CultivationNearbyCaption.new()
	label.name = "ClueLabel"
	label.font = FONT
	label.text = content
	label.font_size = 38
	label.pixel_size = 0.006
	label.outline_size = 8
	label.modulate = SNOW
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = 38.0
	parent.add_child(label)

static func _shard(parent: Node3D, start: Vector3, tip: Vector3, width: float, tint: Color) -> void:
	var axis := tip - start
	var crystal := _drum(parent, start.lerp(tip, 0.5), 0.008, width, axis.length(), tint, 5)
	crystal.quaternion = Quaternion(Vector3.UP, axis.normalized())

static func _drum(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		tint: Color, sides: int) -> MeshInstance3D:
	var drum := CylinderMesh.new()
	drum.rings = 0
	drum.top_radius = top
	drum.bottom_radius = bottom
	drum.height = height
	drum.radial_segments = sides
	return _part(parent, drum, at, tint)

static func _oval(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radial_segments = 9
		_sphere.rings = 4
	var oval := _part(parent, _sphere, at, tint)
	oval.scale = dimensions
	return oval

static func _box(parent: Node3D, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var cube := _part(parent, _cube, at, tint)
	cube.scale = dimensions
	return cube

static func _part(parent: Node3D, geometry: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	if not _paints.has(tint):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = tint
		paint.roughness = 0.84
		if tint == LIGHT:
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paints[tint] = paint
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = _paints[tint]
	part.position = at
	parent.add_child(part)
	return part

static func _anchor(parent: Node3D, title: String, at: Vector3) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = title
	anchor.position = at
	parent.add_child(anchor)
	return anchor
