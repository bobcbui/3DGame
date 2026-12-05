extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")
## Carried trial lantern, mantle rewards, and the trial chest.

const MANTLE_COLORS := {
	"snowstride_mantle": [Color("345875"), Color("202e48"), Color("d4e8fb"), Color("b9dae9")],
	"sealed_mantle": [Color("b65d32"), Color("713d39"), Color("f3cd83"), Color("e2a367")],
	"lantern_mantle": [Color("ebf5ed"), Color("8aadae"), Color("d4f5e6"), Color("3e7979")],
}
# Width, height, and depth in the upper chest's bind-pose coordinates.
const MANTLE_ROWS := [
	Vector3(0.093, 0.103, 0.052), Vector3(0.184, 0.057, 0.100),
	Vector3(0.226, -0.063, 0.143), Vector3(0.247, -0.238, 0.187),
	Vector3(0.265, -0.421, 0.226), Vector3(0.292, -0.590, 0.275),
	Vector3(0.287, -0.704, 0.325),
]
const CHEST_OPEN_TINT := Color("ffe39a")
const CHEST_SEAL_TINT := Color("b4dcec")

static func mount_lantern(skeleton: Skeleton3D) -> BoneAttachment3D:
	var holder := _attach(skeleton, "J_Bip_C_Hips", "TrialLantern")
	if holder == null:
		return null
	var lamp := Node3D.new()
	lamp.name = "Lamp"
	lamp.position = Vector3(-0.26, -0.02, 0.188)
	holder.add_child(lamp)
	var frame := _material(Color("60493e"))
	var brass := _material(Color("c98e51"))
	var clip_anchor := Vector3(0.106, 0.108, -0.083)
	var clip_tip := Vector3(0.014, 0.154, -0.024)
	var clip_span := clip_tip - clip_anchor
	var strap := _block(lamp, clip_anchor.lerp(clip_tip, 0.5), Vector3(0.026, clip_span.length(), 0.014), frame)
	strap.basis = Basis(Quaternion(Vector3.UP, clip_span.normalized()))
	_spindle(lamp, Vector3.UP * 0.077, 0.070, 0.090, 0.057, brass)
	_spindle(lamp, Vector3.DOWN * 0.072, 0.087, 0.057, 0.034, frame)
	_spindle(lamp, Vector3.DOWN * 0.057, 0.087, 0.086, 0.012, brass)
	var handle := TorusMesh.new()
	handle.outer_radius = 0.042
	handle.inner_radius = 0.030
	handle.rings = 12
	handle.ring_segments = 8
	_mesh(lamp, handle, Vector3.UP * 0.123, brass).rotation.x = PI / 2.0
	for index in 6:
		var angle := TAU * index / 6.0
		var spoke := Vector3(cos(angle), 0, sin(angle)) * 0.077
		_block(lamp, spoke, Vector3(0.010, 0.135, 0.010), frame)
	var flame := _spindle(lamp, Vector3.ZERO, 0.051, 0.058, 0.125, _material(Color("ffe9a0"), true))
	flame.name = "Flame"
	var ash := _spindle(lamp, Vector3.DOWN * 0.033, 0.032, 0.049, 0.049, _material(Color("373344")))
	ash.name = "Ash"
	ash.hide()
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = Color("ffc468")
	light.light_energy = 0.65
	light.omni_range = 1.35
	light.omni_attenuation = 1.7
	lamp.add_child(light)
	return holder

static func extinguish_lantern(attachment: BoneAttachment3D) -> void:
	if not is_instance_valid(attachment):
		return
	(attachment.get_node("Lamp/Flame") as Node3D).hide()
	(attachment.get_node("Lamp/Glow") as Node3D).hide()
	(attachment.get_node("Lamp/Ash") as Node3D).show()

static func mount_mantle(skeleton: Skeleton3D, id: String) -> BoneAttachment3D:
	if not MANTLE_COLORS.has(id):
		return null
	var holder := _attach(skeleton, "J_Bip_C_UpperChest", "TrialMantle")
	if holder == null:
		return null
	var colors: Array = MANTLE_COLORS[id]
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	const PANELS := 12
	for row in PANELS:
		for column in PANELS:
			var uv := Vector2(2.0 * column / PANELS - 1.0, float(row) / PANELS)
			var size := Vector2(2.0 / PANELS, 1.0 / PANELS)
			for point: Vector2 in [uv, uv + Vector2(size.x, 0), uv + size, uv, uv + size, uv + Vector2(0, size.y)]:
				var dye: Color = colors[0].lerp(colors[1], smoothstep(0.05, 1.0, point.y))
				cloth.set_color(dye.darkened((0.5 + 0.5 * cos(point.x * TAU * 1.05 + point.y * 2.0)) * 0.11))
				cloth.add_vertex(_cloth_point(point))
	cloth.index()
	cloth.generate_normals()
	var fabric := _material(Color.WHITE)
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	_mesh(holder, cloth.commit(), Vector3.ZERO, fabric).name = "Fabric"
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_stripe(trim, Vector2(side * 0.967, 0.026), Vector2(side * 0.967, 0.969), 0.025, colors[2], 18)
	_stripe(trim, Vector2(-0.945, 0.97), Vector2(0.945, 0.97), 0.014, colors[2], 24)
	_stripe(trim, Vector2(-0.918, 0.915), Vector2(0.918, 0.915), 0.007, colors[3], 24)
	if id == "snowstride_mantle":
		for offset: float in [-0.20, 0.0, 0.20]:
			_diamond(trim, Vector2(offset, 0.60 + absf(offset) * 0.16), Vector2(0.11, 0.058), 0.013, colors[3])
		_stripe(trim, Vector2(-0.22, 0.72), Vector2(0.22, 0.72), 0.014, colors[2], 14)
	else:
		_diamond(trim, Vector2(0.0, 0.635), Vector2(0.33, 0.117), 0.018, colors[3])
		_diamond(trim, Vector2(0.0, 0.635), Vector2(0.175, 0.058), 0.011, colors[2])
	trim.generate_normals()
	var thread := _material(Color.WHITE)
	thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	thread.vertex_color_use_as_albedo = true
	thread.vertex_color_is_srgb = true
	_mesh(holder, trim.commit(), Vector3.ZERO, thread).name = "Embroidery"
	return holder

static func create_reward_chest(ready := true) -> Node3D:
	var chest := Node3D.new()
	chest.name = "TrialChest"
	preload("res://games/cultivation/cultivation_prop_models.gd").place(chest, "trial_chest")
	var gold := _material(CHEST_OPEN_TINT, true)
	chest.set_meta("chest_trim", gold)
	for side: float in [-1.0, 1.0]:
		_block(chest, Vector3(0, 0.251, side * 0.296), Vector3(0.057, 0.057, 0.014), gold).rotation.z = PI / 4.0
	var seal := Node3D.new()
	seal.name = "ChestSeal"
	chest.add_child(seal)
	_build_chest_seal(seal)
	_chest_ring(chest, "ChestGlow", 0.65, _material(CHEST_OPEN_TINT, true))
	var status := Label3D.new()
	status.name = "ChestStatus"
	status.font = preload("res://assets/ui_font.ttc")
	status.font_size = 42
	status.pixel_size = 0.009
	status.outline_size = 9
	status.outline_modulate = Color("17262c")
	status.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	status.position.y = 1.20
	status.visibility_range_end = 27.0
	chest.add_child(status)
	set_reward_chest_ready(chest, ready)
	return chest

static func set_reward_chest_ready(chest: Node3D, ready: bool) -> void:
	if not is_instance_valid(chest) or bool(chest.get_meta("reward_ready", not ready)) == ready:
		return
	chest.set_meta("reward_ready", ready)
	var tint := CHEST_OPEN_TINT if ready else CHEST_SEAL_TINT
	var trim: StandardMaterial3D = chest.get_meta("chest_trim")
	trim.albedo_color = tint
	(chest.get_node("ChestSeal") as Node3D).visible = not ready
	(chest.get_node("ChestGlow") as Node3D).visible = ready
	var status := chest.get_node("ChestStatus") as Label3D
	status.text = "F 开匣" if ready else "宝匣封印"
	status.modulate = tint

static func _build_chest_seal(seal: Node3D) -> void:
	var enamel := _material(Color("44747e"), true)
	var ice := _material(CHEST_SEAL_TINT, true)
	_chest_ring(seal, "SealRing", 0.61, enamel)
	var shackle := TorusMesh.new()
	shackle.outer_radius = 0.087
	shackle.inner_radius = 0.058
	shackle.rings = 16
	shackle.ring_segments = 8
	for side: float in [-1.0, 1.0]:
		var buckle := Vector3(0.0, 0.285, side * 0.343)
		_mesh(seal, shackle, buckle + Vector3.UP * 0.097, ice).rotation.x = PI * 0.5
		_block(seal, buckle, Vector3(0.172, 0.117, 0.041), enamel)
		_block(seal, buckle + Vector3(0.0, 0.011, side * 0.025), Vector3(0.036, 0.036, 0.010), ice).rotation.z = PI * 0.25

static func _chest_ring(parent: Node3D, name: String, radius: float, skin: Material) -> void:
	var band := TorusMesh.new()
	band.outer_radius = radius
	band.inner_radius = radius - 0.031
	band.rings = 40
	band.ring_segments = 6
	var ring := _mesh(parent, band, Vector3.UP * 0.031, skin)
	ring.name = name
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _attach(skeleton: Skeleton3D, bone: String, part: String) -> BoneAttachment3D:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	holder.name = part
	skeleton.add_child(holder)
	return holder

static func _cloth_point(uv: Vector2, loft := 0.0) -> Vector3:
	var last := MANTLE_ROWS.size() - 1
	var progress := uv.y * last
	var index := mini(floori(progress), last - 1)
	var start: Vector3 = MANTLE_ROWS[index]
	var row := start.cubic_interpolate(MANTLE_ROWS[index + 1], MANTLE_ROWS[maxi(0, index - 1)], MANTLE_ROWS[mini(last, index + 2)], progress - index)
	var width := absf(uv.x)
	var hem := smoothstep(0.74, 1.0, uv.y) * (0.055 * pow(width, 4) + 0.038 * (1.0 - smoothstep(0, 0.27, width)))
	var drape := 0.036 * (1.0 - width * width) + 0.013 * cos(uv.x * TAU * 1.05 + uv.y * 2.0)
	return Vector3(row.x * uv.x, row.y + hem, row.z + drape + loft)

static func _stripe(tool: SurfaceTool, start: Vector2, end: Vector2, thickness: float, tint: Color, steps: int) -> void:
	var span := end - start
	var offset := Vector2(-span.y, span.x).normalized() * thickness * 0.5
	tool.set_color(tint)
	for segment in steps:
		var from := start + span * (float(segment) / steps)
		var to := start + span * (float(segment + 1) / steps)
		for uv: Vector2 in [from + offset, to + offset, to - offset, from + offset, to - offset, from - offset]:
			tool.add_vertex(_cloth_point(uv, 0.006))

static func _diamond(tool: SurfaceTool, center: Vector2, span: Vector2, thickness: float, tint: Color) -> void:
	var points := [Vector2(0, -span.y), Vector2(span.x, 0), Vector2(0, span.y), Vector2(-span.x, 0)]
	for i in points.size():
		_stripe(tool, center + points[i], center + points[(i + 1) % points.size()], thickness, tint, 6)

static func _spindle(parent: Node3D, center: Vector3, top: float, bottom: float, height: float, skin: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 6
	shape.rings = 0
	return _mesh(parent, shape, center, skin)

static func _block(parent: Node3D, center: Vector3, size: Vector3, skin: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), center, skin)

static func _mesh(parent: Node3D, shape: Mesh, center: Vector3, skin: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.position = center
	instance.material_override = skin
	parent.add_child(instance)
	return instance

static func _material(color: Color, luminous := false) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	skin.roughness = 0.89
	if luminous:
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return skin
