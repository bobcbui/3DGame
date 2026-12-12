extends RefCounted
## A hairstyle follows the same head bone in the studio, game and guest avatars.
## Meshes are reusable, while colours and secondary motion belong to the wearer.

const Shapes := preload("res://games/sdf/hairstyle_shapes.gd")
const Toon := preload("res://games/sdf/sdf_avatar_toon.gdshader")
const CACHE_LIMIT := 48
static var _meshes := {}
static var _hidden_tail: ShaderMaterial

var attachment: BoneAttachment3D
var strands: MeshInstance3D
var _paint: ShaderMaterial
var _offset := Vector3.ZERO
var _strength := 0.0

func fit(rig) -> void:
	var data: Dictionary = rig.settings
	var style := int(data.get("hair_style", 0))
	var skeleton: Skeleton3D = rig.skeleton
	if not rig.masculine and rig.current_style != 1:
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
		strands.extra_cull_margin = 0.05
		strands.basis = rest.basis.inverse()
		attachment.add_child(strands)
		_paint = ShaderMaterial.new()
		_paint.shader = Toon
		_paint.set_shader_parameter("strand_material", true)
		strands.material_override = _paint
	var bounds: AABB = rig.headwear.face_bounds()
	bounds.position -= rest.origin
	var eye: float = rig.eye_y - rest.origin.y
	var hat: bool = data.wardrobe.has("hat")
	var key := [style, data.gender, bounds, eye, hat, data.wardrobe.has("backpack")]
	if not _meshes.has(key):
		if _meshes.size() >= CACHE_LIMIT: _meshes.erase(_meshes.keys()[0])
		_meshes[key] = Shapes.generate(style, data, bounds, eye, hat)
	strands.mesh = _meshes[key]
	_paint.set_shader_parameter("fringe_height", eye + 0.084)
	_paint.set_shader_parameter("tint", Color(data.hair_color))
	_paint.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, data.hair_sheen * 0.01))
	_strength = 0.18 if style in [11, 12, 13] else 1.0
	_offset = Vector3.ZERO
	_paint.set_shader_parameter("tip_displacement", _offset)

func _set_side_tail(sources: Array, show: bool) -> void:
	# Victoria shares a paint between her bangs and side ponytail. Override
	# only the tail and tie surfaces, never the base material or skeleton.
	for source: Dictionary in sources:
		var node: MeshInstance3D = source.node
		if node.name != &"Hair001": continue
		if not show and not _hidden_tail:
			_hidden_tail = ShaderMaterial.new()
			_hidden_tail.shader = preload("res://assets/anime_toon.gdshader")
			_hidden_tail.set_shader_parameter("wardrobe_hidden", true)
		for i in range(2, node.mesh.get_surface_count()):
			node.set_surface_override_material(i, null if show else _hidden_tail)
		return

func advance(delta: float, motion, vertical_speed: float) -> void:
	if _strength == 0.0: return
	var swing := sin(motion.phase * TAU - 0.85) * float(motion.ground_blend)
	var target := _strength * Vector3(clampf(swing * 0.012 - motion.turn * 0.07, -0.026, 0.026),
		clampf(-vertical_speed * 0.0016, -0.012, 0.012), motion.run_blend * 0.016)
	var next := _offset.lerp(target, 1.0 - exp(-10.0 * delta))
	if _offset.is_equal_approx(next): return
	_offset = next
	_paint.set_shader_parameter("tip_displacement", _offset)
