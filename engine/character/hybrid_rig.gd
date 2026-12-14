extends "res://scripts/rigged_avatar.gd"
## Same animation, morph kernel and wardrobe as the lobby. Install the
## portrait and fringe before fitting the live morph and expression vertices.

const Eyewear := preload("res://engine/character/hybrid_eyewear.gd")
const DNA := preload("res://scripts/character_dna.gd")
const Locks := preload("res://engine/character/hybrid_locks.gd")
const DEFAULT_SEED := 10248
var sculpted := true
var locks := Locks.new()
var appearance_seed := DEFAULT_SEED

func _uses_crown(data: Dictionary) -> bool:
	return data.get("hair_style") in [20, 21, 22, 23] and not data.get("wardrobe", {}).has("hat")

func build(data: Dictionary) -> void:
	# Several designs use the same scalp and dye. Refresh the underlayer
	# even when only the procedural crown or hat has changed.
	if _uses_crown(settings) != _uses_crown(data) or settings.get("eye_tilt") != data.get("eye_tilt") \
			or settings.get("eyelid_open") != data.get("eyelid_open"):
		last_palette.clear()
	super.build(data)
	if get_parent() is CharacterBody3D:
		motion.follow_ground(get_parent())
	# Refit after the skeleton, headwear bounds and outfit have settled.
	locks.fit(self, appearance_seed)

func export_dna() -> Dictionary:
	return DNA.encode(settings, appearance_seed)

func animate(delta: float, speed := 0.0, grounded := true, vertical_speed := 0.0,
		turn_rate := 0.0, crouch := 0.0, floor_normal := Vector3.UP) -> void:
	super.animate(delta, speed, grounded, vertical_speed, turn_rate, crouch, floor_normal)
	locks.advance(delta, motion, vertical_speed)

func animate_swim(delta: float, speed: float, depth: float) -> void:
	super.animate_swim(delta, speed, depth)
	locks.advance(delta, motion, 0.0)

func _make_material(original: StandardMaterial3D, role: String, model_path: String) -> ShaderMaterial:
	# Configure the per-character copy only. The material template also
	# serves the old lobby and unrelated games.
	var material := super._make_material(original, role, model_path)
	if material.shader == TOON:
		material.set_shader_parameter("illustrated", true)
		if "CLOTH" in role: material.set_shader_parameter("masculine", masculine)
		if role.contains("Face") and role.ends_with("_SKIN"):
			material.set_shader_parameter("normal_depth", 0.11)
			material.next_pass = material.next_pass.duplicate()
			material.next_pass.set_shader_parameter("width", 0.00055)
			material.next_pass.set_shader_parameter("outline_color", Color("75434c"))
		elif role.ends_with("_SKIN") and material.next_pass:
			# A narrow contour avoids a thick dark stroke where a bent
			# elbow or a finger folds over itself. Skin is dyed per actor.
			material.next_pass = material.next_pass.duplicate()
			material.next_pass.set_shader_parameter("width", .0002)
	elif role.contains("EyeHighlight"):
		material.set_shader_parameter("catchlight", true)
	return material

func _update_color(material: ShaderMaterial, role: String) -> void:
	super._update_color(material, role)
	if "FaceEyeline" in role or "FaceEyelash" in role:
		material.set_shader_parameter("lid_ink", "FaceEyeline" in role)
		material.set_shader_parameter("lash_ink", "FaceEyelash" in role)
		material.set_shader_parameter("sweep", smoothstep(40., 88., settings.eye_tilt))
		material.set_shader_parameter("lid_weight", smoothstep(20., 80., settings.eyelid_open))
		material.set_shader_parameter("tint", Color("321d32"))
		material.set_shader_parameter("ink_opacity", 1.0)
	if ("HAIR" in role or "Face" in role) and material.shader == TOON:
		material.set_shader_parameter("crown_underlay", _uses_crown(settings))
	if role.ends_with("_SKIN"):
		material.set_shader_parameter("fringe_eye_height", eye_y)
		if "Face" in role and material.next_pass:
			var fit := _morph_coefficients()
			material.set_shader_parameter("fringe_scale",Vector2(fit[0],fit[1]))
			# A pale highlight on a dark profile reads as a bright seam.
			var value := Color(settings.skin_color).get_luminance()
			var ink := .67 * smoothstep(.19, .84, value)
			material.next_pass.set_shader_parameter("portrait_ink_mix", ink)
		elif material.next_pass:
			var outline := Color(settings.skin_color) * Color(.84, .68, .63)
			material.next_pass.set_shader_parameter("outline_color", outline)

func _fit_clothing(equipped: Dictionary) -> void:
	super._fit_clothing(equipped)
	for slot: String in ["top", "pants", "shoes"]:
		var piece := wardrobe_nodes.get(slot) as MeshInstance3D
		if is_instance_valid(piece):
			var fabric := piece.material_override as ShaderMaterial
			if fabric: fabric.set_shader_parameter("illustrated", true)

func _sync_shared_wardrobe() -> void:
	super._sync_shared_wardrobe()
	Eyewear.fit(self)
