extends RefCounted
## Companion locks and a fine fringe in the animated head frame.
## Only the geometry is shared. Colour, motion and attachments are per actor.

const Rig := preload("res://scripts/rigged_avatar.gd")
const Mesher := preload("res://engine/geometry/sdf_mesher.gd")
const Hair := preload("res://engine/character/sdf_hair_recipe.gd")
const Surfaces := preload("res://engine/rendering/surfaces.gd")
const Toon := preload("res://engine/rendering/sdf_avatar_toon.gdshader")
const CACHE_LIMIT := 32
static var _cache: Dictionary = {}

var attachment: BoneAttachment3D
var strands: MeshInstance3D
var _paint: ShaderMaterial
var _offset := Vector3.ZERO
var _strength := 1.0

func fit(rig: Rig, seed_value: int) -> void:
	var skeleton := rig.skeleton
	var bone := skeleton.find_bone("J_Bip_C_Head")
	var rest := skeleton.get_bone_global_rest(bone)
	if not is_instance_valid(attachment) or attachment.get_parent() != skeleton:
		attachment = BoneAttachment3D.new()
		attachment.name = "TempleLocks"
		attachment.bone_idx = bone
		skeleton.add_child(attachment)
		strands = MeshInstance3D.new()
		strands.name = "SweptLocks"
		strands.layers = rig.render_layer
		strands.extra_cull_margin = 0.02
		# The base hairstyle keeps the silhouette at a distance.
		strands.visibility_range_end = 18.0
		strands.visibility_range_end_margin = 2.0
		strands.basis = rest.basis.inverse()
		attachment.add_child(strands)
		_paint = Surfaces.npr(Toon, {"strand_material": true})
		strands.material_override = _paint
	var data := rig.settings
	var bounds := rig.headwear.face_bounds()
	bounds.position -= rest.origin
	var eye := rig.eye_y - rest.origin.y
	var hatted: bool = data.wardrobe.has("hat")
	var glasses: bool = data.wardrobe.has("glasses")
	var authored: bool = rig._uses_crown(data)
	var key := [authored, data.gender, data.bangs, data.hair_length, data.hair_volume, bounds, eye, hatted, glasses, seed_value]
	if not _cache.has(key):
		if _cache.size() >= CACHE_LIMIT: _cache.erase(_cache.keys()[0])
		_cache[key] = _generate(data, bounds, eye, hatted, glasses, seed_value, authored)
	strands.mesh = _cache[key]
	_paint.set_shader_parameter("fringe_height", eye + 0.084)
	_paint.set_shader_parameter("tint", Color(data.hair_color))
	_paint.set_shader_parameter("graphic_highlight", lerpf(0.02, 0.08, data.hair_sheen * 0.01))
	_paint.set_shader_parameter("strand_light_gain", rig.direct_light_gain)
	_strength = 0.28 if rig.masculine else lerpf(0.42, 1.0, data.hair_length * 0.01)
	_offset = Vector3.ZERO
	_paint.set_shader_parameter("tip_displacement", _offset)

static func _generate(data: Dictionary, bounds: AABB, eye: float, hatted: bool, glasses: bool, seed_value: int, authored := false) -> ArrayMesh:
	var male: bool = data.gender == "male"
	var short_cut: bool = data.bangs == (1 if male else 2)
	var volume := lerpf(0.89, 1.10, data.hair_volume * 0.01)
	var length := lerpf(0.014, 0.036, data.hair_length * 0.01) if male else lerpf(0.10, 0.19, data.hair_length * 0.01)
	if authored: length = .031 if male else .049
	elif short_cut: length *= 0.72
	var width := bounds.size.x * (0.45 if male else 0.49)
	var center := Vector3(0, eye + 0.021, bounds.position.z + 0.111)
	var cheek := {"op":"ellipsoid", "offset":center, "radii":Vector3(width, 0.123, 0.103)}
	var locks := []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for side: float in [-1.0, 1.0]:
		for layer in 2:
			var along := length * (1.0 - 0.21 * layer + rng.randf_range(-0.06, 0.06))
			var x := width * (0.87 + layer * 0.075) * lerpf(1.0, volume, 0.4)
			var depth := center.z - 0.079 + 0.014 * layer
			if glasses: x += 0.005
			var start := eye + (0.030 if hatted else (0.072 if male else 0.107))
			var path: Array[Vector3]
			if male:
				# Short sideburns grow immediately ahead of the ears. The short
				# silhouette needs its own bend, not a scaled-down long lock.
				depth = center.z - 0.016 - layer * 0.009
				x = width * (1.04 - layer * 0.032) * lerpf(1.0, volume, 0.38)
				path = [Vector3(side * x * 0.87, start, depth - 0.012),
					Vector3(side * x, eye + 0.022, depth - 0.003),
					Vector3(side * x, eye + 0.002, depth),
					Vector3(side * x * 0.94, eye - along, depth - 0.005)]
			else:
				# Sweep both roots from under the parting instead of cutting
				# straight through the silhouette at the temple.
				path = [Vector3(side * x * 0.74, start, depth + 0.016),
					Vector3(side * x * 0.96, lerpf(start, eye, 0.40), depth + 0.004),
					Vector3(side * x, eye + 0.009, depth),
					Vector3(side * (x + 0.003), eye - along * 0.48, depth + 0.005),
					Vector3(side * (x + layer * 0.006 - 0.005), eye - along * 0.80, depth - 0.004),
					Vector3(side * (x - 0.016 + layer * 0.033), eye - along, depth - 0.015 + layer * 0.017)]
			var radius := (0.007 if layer == 0 else 0.003) * volume * (0.80 if male else 1.0)
			var lock := Hair.curve_lock(path, radius, radius * 0.46, locks.size(), center)
			# Push the swept centre far enough out for the entire section. Leave
			# the upper root embedded in the cap, underneath the existing bangs.
			for i in range(3, lock.spine.size()):
				var p: Vector3 = lock.spine[i]
				var clearance := float(lock.radii[i].x) + 0.0015
				var correction := (clearance - Mesher.distance(cheek, p)) * smoothstep(2.0, 8.0, i)
				if correction > 0.0:
					var normal: Vector3 = ((p - center) / (cheek.radii * cheek.radii)).normalized()
					lock.spine[i] = p + normal * correction
			locks.append(lock)
	if not hatted and not authored:
		_fringe(locks, data, center, eye, volume, rng)
	return Mesher.build_mesh({"op":"strand_group", "children":locks, "indexed":true}, AABB(), 0.0027)

static func _fringe(locks: Array, data: Dictionary, center: Vector3, eye: float,
		volume: float, rng: RandomNumberGenerator) -> void:
	# Fine clumps cross the larger authored bangs, breaking up the hairline.
	# Each row is root X, tip X, clearance above the eyes, and half width.
	var male: bool = data.gender == "male"
	var part := -1.0 if male and data.bangs == 2 else 1.0
	var short_cut: bool = male and data.bangs == 1
	var rows := [
		Vector4(-0.061, -0.076, 0.010, 0.006),
		Vector4(-0.048, -0.041, 0.046, 0.005),
		Vector4(-0.036,  0.009, 0.028, 0.010),
		Vector4(-0.033,  0.022, 0.037, 0.003),
		Vector4(-0.015,  0.049, 0.048, 0.007),
		Vector4( 0.004,  0.070, 0.021, 0.004),
	] if male else [
		Vector4(-0.063,-0.068, 0.021, 0.004),
		Vector4(-0.026, 0.004, 0.023, 0.003),
		Vector4(-0.010, 0.015, 0.035, 0.002),
		Vector4( 0.046, 0.071, 0.009, 0.004),
	]
	for row: Vector4 in rows:
		var start := row.x * part * volume
		var end := row.y * part * volume
		var depth := (0.107 if male else 0.101) - end * end * 5.6
		var clearance := row.z + rng.randf_range(-0.003, 0.003) + (0.031 if short_cut else 0.0)
		var path := [
			Vector3(start, eye + 0.121, -0.048),
			Vector3(lerpf(start,end,0.24), eye + 0.107, -depth * 0.89),
			Vector3(lerpf(start,end,0.76), eye + lerpf(0.107,clearance,0.55), -depth - 0.010),
			Vector3(end, eye + clearance, -depth - 0.008)]
		locks.append(Hair.curve_lock(path, row.w * volume, row.w * 0.46, locks.size(), center))

func advance(delta: float, motion, vertical_speed: float) -> void:
	var swing := sin(motion.phase * TAU - 0.7) * float(motion.ground_blend)
	var lateral := clampf(swing * 0.005 - motion.turn * 0.04, -0.010, 0.010)
	var target := _strength * Vector3(lateral, clampf(-vertical_speed * 0.0008, -0.005, 0.005), motion.run_blend * 0.005)
	var damped := _offset.lerp(target, 1.0 - exp(-13.0 * delta))
	if _offset.is_equal_approx(damped): return
	_offset = damped
	_paint.set_shader_parameter("tip_displacement", _offset)
