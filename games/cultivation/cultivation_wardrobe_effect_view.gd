extends RefCounted
## Small effects attached to the same avatar bones in preview and the world.

const Sound := preload("res://games/cultivation/cultivation_audio.gd")
const HEAD := "J_Bip_C_Head"
const SHOULDERS := "J_Bip_C_UpperChest"
const WAIST := "J_Bip_C_Hips"
const CHIME_RATE := 22050
const CHIME_LENGTH := 0.69
const CHIME_ATTACKS := [0.0, 0.054, 0.137]
const CHIME_NOTES := [832.0, 1048.0, 1248.0]

const EMITTERS := {
	"frost_crown": {
		"bone": HEAD, "point": Vector3(0.0, 0.094, -0.013), "extent": Vector3(0.118, 0.080, 0.079),
		"tint": Color("9ce5ff"), "shape": "crystal", "drift": Vector3.UP, "lift": -0.058, "count": 5,
	},
	"frost_mantle": {
		"bone": SHOULDERS, "point": Vector3(0.0, -0.04, 0.25), "extent": Vector3(0.236, 0.18, 0.073),
		"tint": Color("c2edfc"), "shape": "snow", "drift": Vector3(0, -0.28, 1), "lift": -0.12, "count": 9,
	},
	"snowstride_mantle": {
		"bone": SHOULDERS, "point": Vector3(0.0, 0.105, 0.238), "extent": Vector3(0.259, 0.057, 0.114),
		"tint": Color("d2f6ff"), "shape": "snow", "drift": Vector3(0, -1.0, 0.37), "lift": -0.093, "count": 11,
	},
	"crane_plume": {
		"bone": SHOULDERS, "point": Vector3(-0.155, 0.055, 0.272), "extent": Vector3(0.182, 0.124, 0.076),
		"tint": Color("ffb363"), "shape": "spark", "drift": Vector3(-0.36, 0.56, 0.88), "lift": -0.04, "count": 7,
	},
	"grove_robe": {
		"bone": WAIST, "point": Vector3(0, -0.28, 0), "extent": Vector3(0.282, 0.102, 0.238),
		"tint": Color("b1e790"), "shape": "leaf", "drift": Vector3.UP, "lift": 0.061, "count": 8,
	},
	"tide_halo": {
		"bone": SHOULDERS, "point": Vector3(0, -0.073, 0.314), "extent": Vector3(0.235, 0.18, 0.073),
		"tint": Color("8ee7ea"), "shape": "pearl", "drift": Vector3(0, 1, 0.28), "lift": 0.057, "count": 8,
	},
	"fox_mask": {
		"bone": WAIST, "point": Vector3(0, -0.627, 0.14), "extent": Vector3(0.214, 0.068, 0.178),
		"tint": Color("f0c783"), "shape": "grain", "drift": Vector3(0, 0.18, 0.97), "lift": -0.11, "count": 10,
	},
	"star_bells": {
		"bone": WAIST, "point": Vector3(-0.193, -0.058, -0.155), "extent": Vector3(0.090, 0.055, 0.06),
		"tint": Color("f0de8b"), "shape": "spark", "drift": Vector3(-0.78, 0.2, -0.17), "lift": -0.076, "count": 5,
	},
	"mirror_glass": {
		"bone": HEAD, "point": Vector3(0.133, 0.06, -0.11), "extent": Vector3(0.038, 0.062, 0.039),
		"tint": Color("a7dfff"), "shape": "sliver", "drift": Vector3(0.87, 0.48, -0.23), "lift": 0.028, "count": 4,
	},
	"ember_robe": {
		"bone": WAIST, "point": Vector3(0, -0.345, 0.065), "extent": Vector3(0.238, 0.155, 0.157),
		"tint": Color("ff9c5f"), "shape": "spark", "drift": Vector3.UP, "lift": 0.102, "count": 8,
	},
	"star_veil": {
		"bone": SHOULDERS, "point": Vector3(0, -0.254, 0.298), "extent": Vector3(0.236, 0.203, 0.09),
		"tint": Color("d7b5ff"), "shape": "star", "drift": Vector3(0, 0.28, 0.9), "lift": 0.035, "count": 7,
	},
}

static var _chime: AudioStreamWAV
static var _meshes: Dictionary = {}

static func mount(skeleton: Skeleton3D, id: String, render_layer := 1) -> Node3D:
	if skeleton == null or not EMITTERS.has(id):
		return null
	var effect: Dictionary = EMITTERS[id]
	var bone: String = effect.bone
	if skeleton.find_bone(bone) < 0:
		return null
	var attachment := BoneAttachment3D.new()
	attachment.name = "WardrobeMotif_" + id
	attachment.bone_name = bone
	skeleton.add_child(attachment)

	var particles := CPUParticles3D.new()
	particles.name = "Motif"
	particles.emitting = false
	particles.position = effect.point
	particles.layers = render_layer
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.mesh = _shape(effect.shape)
	particles.material_override = _particle_material()
	particles.amount = effect.count
	particles.lifetime = 1.55
	particles.preprocess = 0.72
	particles.fixed_fps = 30
	particles.local_coords = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = effect.extent
	particles.direction = effect.drift
	particles.spread = 47.0
	particles.gravity = Vector3.UP * float(effect.lift)
	particles.initial_velocity_min = 0.056
	particles.initial_velocity_max = 0.213
	particles.angular_velocity_min = -58.0
	particles.angular_velocity_max = 78.0
	particles.scale_amount_min = 0.53
	particles.scale_amount_max = 1.27
	particles.color_ramp = _particle_colors(effect.tint)
	attachment.add_child(particles)
	particles.emitting = true
	return attachment

static func play_chime(parent: Node) -> void:
	if _chime == null:
		_chime = _synthesize_chime()
	var player := AudioStreamPlayer.new()
	player.name = "WardrobeChime"
	player.bus = Sound.bus_name()
	player.stream = _chime
	player.volume_db = -13.0
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

static func _particle_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _particle_colors(tint: Color) -> Gradient:
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.14, 0.68, 1.0])
	colors.colors = PackedColorArray([
		Color(tint, 0.0), Color(tint.lightened(0.24), 0.94), Color(tint, 0.72), Color(tint, 0.0),
	])
	return colors

static func _shape(kind: String) -> Mesh:
	if not _meshes.has(kind):
		var shape: Mesh
		match kind:
			"pearl", "grain":
				var sphere := SphereMesh.new()
				sphere.radius = 0.015 if kind == "pearl" else 0.009
				sphere.height = sphere.radius * 2.0
				sphere.radial_segments = 7
				sphere.rings = 3
				shape = sphere
			"snow", "star":
				shape = _stellate(6, 0.033, 0.012) if kind == "snow" else _stellate(4, 0.036, 0.010)
			_:
				var stone := PrismMesh.new()
				match kind:
					"crystal": stone.size = Vector3(0.023, 0.063, 0.018)
					"leaf": stone.size = Vector3(0.040, 0.067, 0.010)
					"sliver": stone.size = Vector3(0.020, 0.052, 0.006)
					_: stone.size = Vector3(0.016, 0.041, 0.014)
				shape = stone
		_meshes[kind] = shape
	return _meshes[kind]

static func _stellate(tips: int, outer: float, inner: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in tips * 2:
		var a := Vector2.from_angle(PI * float(index) / tips) * (outer if index % 2 == 0 else inner)
		var b := Vector2.from_angle(PI * float(index + 1) / tips) * (inner if index % 2 == 0 else outer)
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3(a.x, a.y, 0.0))
		surface.add_vertex(Vector3(b.x, b.y, 0.0))
	surface.generate_normals()
	return surface.commit()

static func _synthesize_chime() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = CHIME_RATE
	var frames := roundi(CHIME_RATE * CHIME_LENGTH)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	for frame in frames:
		var time := float(frame) / CHIME_RATE
		var sound := 0.0
		for note in CHIME_NOTES.size():
			var relative_time := time - float(CHIME_ATTACKS[note])
			if relative_time < 0.0:
				break
			var attack := smoothstep(0.0, 0.003, relative_time)
			var angle := TAU * float(CHIME_NOTES[note]) * relative_time
			sound += attack * (
				0.36 * sin(angle) * exp(-10.8 * relative_time)
				+ 0.165 * sin(angle * 1.53) * exp(-17.0 * relative_time)
				+ 0.096 * sin(angle * 2.19) * exp(-24.0 * relative_time)
				+ 0.087 * sin(angle * 3.02) * exp(-48.0 * relative_time))
		sound *= 1.0 - smoothstep(CHIME_LENGTH - 0.14, CHIME_LENGTH, time)
		pcm.encode_s16(frame * 2, roundi(clampf(sound, -0.95, 0.95) * 28000.0))
	wave.data = pcm
	return wave
