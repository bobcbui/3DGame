extends RefCounted
## A hairstyle follows the same head bone in the studio, game and guest avatars.
## Meshes are reusable, while colours and secondary motion belong to the wearer.

const Shapes := preload("res://engine/character/hairstyle_shapes.gd")
const Surfaces := preload("res://engine/rendering/surfaces.gd")
const Toon := preload("res://engine/rendering/sdf_avatar_toon.gdshader")
const CACHE_LIMIT := 48
static var _meshes := {}
static var _hidden_tail: ShaderMaterial

var attachment: BoneAttachment3D
var strands: MeshInstance3D
var _paint: ShaderMaterial
var _offset := Vector3.ZERO
var _velocity := Vector3.ZERO
var _strength := 0.0

func fit(rig) -> void:
	var data: Dictionary = rig.settings
	var style := int(data.get("hair_style", 0))
	var skeleton: Skeleton3D = rig.skeleton
	if not rig.masculine and int(data.bangs) != 1:
		_set_side_tail(rig.sources, style < 3)
	if style < 3:
		if is_instance_valid(attachment):
			attachment.free()
		_paint = null
		_strength = 0.0
		return
	var bone := skeleton.find_bone("J_Bip_C_Head")
	var rest := skeleton.get_bone_global_rest(bone)
	if not is_instance_valid(attachment) or attachment.get_parent() != skeleton:
		attachment = BoneAttachment3D.new()
		attachment.name = "StyledHair"
		attachment.bone_idx = bone
		skeleton.add_child(attachment)
		strands = MeshInstance3D.new()
		strands.name = "SweptHair"
		strands.layers = rig.render_layer
		strands.extra_cull_margin = 0.13
		strands.basis = rest.basis.inverse()
		attachment.add_child(strands)
		_paint = Surfaces.npr(Toon, {"strand_material": true})
		strands.material_override = _paint
	var bounds: AABB = rig.headwear.face_bounds()
	bounds.position -= rest.origin
	var eye: float = rig.eye_y - rest.origin.y
	var opening: Vector4 = rig.headwear.hair_opening()
	var rim := maxf(0.0, opening.z - eye) if opening != Vector4.ZERO else 0.0
	var pack := _pack_bounds(skeleton, rig.wardrobe_nodes.get("backpack"))
	var key := [style, data.gender, bounds, eye, rim, pack]
	if not _meshes.has(key):
		if _meshes.size() >= CACHE_LIMIT: _meshes.erase(_meshes.keys()[0])
		_meshes[key] = Shapes.generate(style, data, bounds, eye, rim, pack)
	if strands.mesh != _meshes[key]:
		strands.mesh = _meshes[key]
		_offset = Vector3.ZERO
		_velocity = Vector3.ZERO
	_paint.set_shader_parameter("fringe_height", eye + 0.084)
	var dye := Color(data.hair_color)
	_paint.set_shader_parameter("tint", dye)
	# Shift the lower layers relative to the chosen dye, including custom colours.
	var tips := dye
	match style:
		20: tips = Color.from_hsv(fposmod(dye.h + .075, 1.), dye.s * .8, dye.v)
		21: tips = Color.from_hsv(fposmod(dye.h - .077, 1.), dye.s, minf(1., dye.v * 1.6))
		22: tips = Color.from_hsv(dye.h, minf(1., dye.s * 1.45), minf(1., dye.v * 1.38))
		23: tips = dye.lerp(Color("#819ce2"), .48)
	_paint.set_shader_parameter("portrait_cut", style in [20, 21, 22, 23])
	_paint.set_shader_parameter("strand_tips", tips)
	_paint.set_shader_parameter("gradient_depth", .31 if style == 21 else .096)
	_paint.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, data.hair_sheen * 0.01))
	_paint.set_shader_parameter("strand_light_gain", rig.direct_light_gain)
	_strength = 0.18 if style in [11, 12, 13] else 0.78 if style in [8, 9, 10, 18] else 1.0
	_paint.set_shader_parameter("tip_displacement", _offset)
	_paint.set_shader_parameter("strand_lead", _strand_lead())

# The middle follows the head slightly earlier than the swinging tips.
func _strand_lead() -> Vector3:
	return (_velocity * .022).limit_length(.012 * _strength)

# The fitted pack and its straps share a mesh. Exclude hip pouches and
# measure in skeleton rest space so cached shapes are independent of pose.
func _pack_bounds(skeleton: Skeleton3D, holder: BoneAttachment3D) -> AABB:
	if not is_instance_valid(holder) or holder.get_meta("item_id") in ["herb_lilac", "herb_mugwort"]:
		return AABB()
	var piece := holder.get_child(0) as MeshInstance3D
	var local := skeleton.get_bone_global_rest(holder.bone_idx) * piece.transform
	local.origin -= skeleton.get_bone_global_rest(attachment.bone_idx).origin
	return local * piece.mesh.get_aabb()

func _set_side_tail(sources: Array, show: bool) -> void:
	# Victoria shares a paint between her bangs and side ponytail. Override
	# only the tail and tie surfaces, never the base material or skeleton.
	for source: Dictionary in sources:
		var node: MeshInstance3D = source.node
		if not node.visible or not node.name.begins_with("Hair001"): continue
		if not show and not _hidden_tail:
			_hidden_tail = ShaderMaterial.new()
			_hidden_tail.shader = preload("res://assets/anime_toon.gdshader")
			_hidden_tail.set_shader_parameter("wardrobe_hidden", true)
		for i in range(2, node.mesh.get_surface_count()):
			node.set_surface_override_material(i, null if show else _hidden_tail)
		return

func advance(delta: float, motion, vertical_speed: float, swim_depth := 0.0) -> void:
	if _strength == 0.0 or delta <= 0.0: return
	var stride: float = motion.phase * TAU - 0.85
	var run: float = motion.run_blend
	var ground: float = motion.ground_blend
	var impact: float = motion.impact * (1.0 - smoothstep(0.0, 0.22, motion.landing_age))
	var target := Vector3(
		sin(stride) * ground * lerpf(0.018, 0.034, run) - motion.turn * 0.24,
		cos(stride * 2.0) * ground * lerpf(0.006, 0.014, run)
			+ clampf(-vertical_speed * 0.004, -0.021, 0.034) - impact * 0.029,
		maxf(0.0, ground * lerpf(0.011, 0.056, run) + motion.lean * 0.11 + motion.airborne * 0.020))
	if swim_depth > 0.65:
		var stroke: float = motion.swim_phase
		var buoyancy := Vector3(sin(stroke) * 0.023, 0.048 + cos(stroke * 2.0) * 0.008, 0.079)
		target = target.lerp(buoyancy, smoothstep(0.65, 1.37, swim_depth))
	target *= _strength
	if target == Vector3.ZERO and _offset == Vector3.ZERO and _velocity == Vector3.ZERO: return

	# Exact damped spring step. Only the per-wearer vector changes at runtime.
	const DAMPING := 11.0
	const FREQUENCY := 14.0
	var decay := exp(-DAMPING * delta)
	var s := sin(FREQUENCY * delta) / FREQUENCY
	var c := cos(FREQUENCY * delta)
	var error := _offset - target
	var next := target + decay * (error * (c + DAMPING * s) + _velocity * s)
	_velocity = decay * (_velocity * (c - DAMPING * s)
		- error * (FREQUENCY * FREQUENCY + DAMPING * DAMPING) * s)
	if next.z < 0.:
		next.z = 0.
		_velocity.z = maxf(0., _velocity.z)
	if next.is_zero_approx() and target.is_zero_approx() and _velocity.length_squared() < .000001:
		next = Vector3.ZERO
		_velocity = Vector3.ZERO
	_offset = next
	_paint.set_shader_parameter("tip_displacement", _offset)
	_paint.set_shader_parameter("strand_lead", _strand_lead())
