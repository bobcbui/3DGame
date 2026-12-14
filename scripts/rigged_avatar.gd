class_name MorphAvatar
extends Node3D
## Shared textured character with per-player facial morphology and fitted clothes.

signal clothing_fit_changed
## Emitted after a new skeleton, body and wardrobe are ready. External
## attachments belonged to the previous model and must be fitted again.
signal skeleton_rebuilt

const Zig := preload("res://engine/native/zig_kernel.gd")
const Profile = preload("res://scripts/character_profile.gd")
const TOON = preload("res://assets/anime_toon.gdshader")
const FACE_INK = preload("res://assets/anime_face_ink.gdshader")
const DRESS_EMBROIDERY = preload("res://assets/dress_embroidery.svg")
const VEST_EMBROIDERY = preload("res://assets/uniform_embroidery.svg")
const OUTLINE = preload("res://assets/anime_outline.gdshader")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const WardrobeAccessories := preload("res://scripts/wardrobe_accessories.gd")
const WardrobeFitted := preload("res://scripts/wardrobe_fitted_mesh.gd")
# Bind-space sculpt shared by the CPU and native morph paths (model units are metres).
const NOSE_PROJECTION := 0.0024
const CHEEK_PROJECTION := 0.0013
const LIP_RELIEF := 0.075

var model: Node3D
var settings: Dictionary
var render_layer := 1
var skeleton: Skeleton3D
var _gaze := preload("res://engine/character/gaze_stabilizer.gd").new()
var hair_accessory := preload("res://engine/character/hairstyle_attachment.gd").new()
var headwear := preload("res://scripts/avatar_headwear.gd").new()
var _overlay_hat_id := ""
var _overlay_hat: MeshInstance3D
var _overlay_hair: MeshInstance3D
var body_shape := preload("res://scripts/avatar_body_shape.gd").new()
var sources: Array[Dictionary] = []
var current_style := -1
var masculine := false
var masculine_hair := -1
var _active_cut := -1
var _alternate_loaded := false
var direct_light_gain := 1.0
var outdoor_fabric := false
var sunlit_skin_limit := INF
var eye_y := 1.48
var eye_x := 0.042
var mouth_y := 1.41
var head_y := 1.50
var motion = preload("res://scripts/character_motion.gd").new()
var native_geometry := Zig.supports(&"morph_vertices")
var last_coefficients := PackedFloat64Array()
var last_palette := []
var expression_face: MeshInstance3D
var _blink_clock := 0.0
var _next_blink := -1.0
var _blink_amount := 0.0
var _applied_focus := 0.0
var _blink_random := RandomNumberGenerator.new()
var wardrobe_nodes: Dictionary[String, Node3D] = {}
var _wardrobe_signature := {}
var _last_clothing_shape := Vector3(INF, INF, INF)
var _wardrobe_overlays: Array[String] = []
# Keep the two imported scenes available across creator and exploration instances.
static var model_scenes: Dictionary[String, PackedScene] = {}
static var _imported_surfaces: Dictionary[Mesh, Array] = {}
static var _material_templates: Dictionary = {}
static var _hair_templates := {}

static func defaults() -> Dictionary:
	return Profile.defaults()

static func spawn_in_world(parent: Node3D, data: Dictionary, facing := 0.0, layer_mask := 1,
		avatar: MorphAvatar = null) -> MorphAvatar:
	if avatar == null:
		avatar = MorphAvatar.new()
	# World lighting includes sky fill as well as the sun.
	avatar.direct_light_gain = 0.65
	avatar.sunlit_skin_limit = 0.40
	avatar.scale = Vector3.ONE * preload("res://engine/character/locomotion.gd").WORLD_SCALE
	avatar.rotation.y = facing
	avatar.render_layer = layer_mask
	parent.add_child(avatar)
	avatar.build(Profile.validate(data))
	return avatar

func build(data: Dictionary) -> void:
	settings = data.duplicate(true)
	var male: bool = data.get("gender") == "male"
	var style := Profile.fit_style(data)
	var new_skeleton := style != current_style or male != masculine or not is_instance_valid(model)
	if new_skeleton:
		_setup_model(style,male)
		_gaze.bind(skeleton)
	var haircut := int(data.bangs) if male else int(data.bangs == 1)
	var haircut_changed := haircut != _active_cut
	_active_cut = haircut
	masculine_hair = haircut if male else -1
	if not male and haircut != current_style and not _alternate_loaded:
		_add_alternate_hair(haircut)
	model.scale = Vector3.ONE * 2.35 * Profile.height_factor(data)
	body_shape.apply(data)
	var coefficients := _morph_coefficients()
	# Only the first two morph coefficients (volume and length) are specific
	# to hair. Head and facial edits can affect the fit of both kinds of mesh.
	var fit_changed := coefficients != last_coefficients
	var head_changed := fit_changed and coefficients.slice(2) != last_coefficients.slice(2)
	var hair_changed := fit_changed or haircut_changed
	var dynamic := native_geometry and DisplayServer.get_name() != "headless"
	var streamed_vertices := false
	var palette := [_wearing_pack(), data.hair_color, data.eye_color, data.skin_color, data.outfit_color, data.blush,
		data.get("hair_sheen", 48.0), data.get("pupil_size", 50.0), data.get("lip_color", "#bb747e"), data.get("lip_tint", 42.0), data.get("freckles", 0.0),
		data.get("brow_density", 50.0), data.get("iris_gloss", 50.0), data.get("iris_pattern", 0.0)]
	var recolor := palette != last_palette or haircut_changed
	for source in sources:
		var instance: MeshInstance3D = source.node
		var hair_variant: int = source.get("hair_variant", -1)
		if hair_variant >= 0:
			instance.visible = hair_variant == haircut
		# Hidden variants can be stale when brought back. Refit them even
		# when the selected cut happens to have identical coefficients.
		var needs_fit := head_changed or (hair_changed and (hair_variant >= 0 or source.has("hair")))
		if (hair_variant >= 0 and not instance.visible) or (not needs_fit and source.get("fitted_mesh") == instance.mesh):
			if not recolor and not hair_changed: continue
			for i in source.roles.size():
				var role: String = source.roles[i]
				# Hybrid faces shade the forehead from the current fringe profile.
				if recolor or (hair_changed and "Face" in role and role.ends_with("_SKIN")):
					_update_color(source.materials[i], role)
			continue
		if head_changed: source.erase("body_fit")
		var stream: bool = dynamic and source.get("dynamic", false) and source.get("fitted_mesh") == instance.mesh
		streamed_vertices = streamed_vertices or stream
		var deformed: ArrayMesh = instance.mesh if stream else ArrayMesh.new()
		if instance == expression_face:
			deformed.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
			for pose: StringName in source.pose_names:
				deformed.add_blend_shape(pose)
		for i in source.arrays.size():
			var role: String = source.roles[i]
			var material: ShaderMaterial = source.materials[i]
			if not stream or recolor:
				_update_color(material, role)
			var original: Array = source.arrays[i]
			# Some templates pack a small scalp surface with the entire body.
			# Don't stream or morph the other surfaces for a hair-only edit.
			var body_part := hair_variant < 0 and source.has("hair") and not "HAIR" in role
			if stream and body_part and not head_changed: continue
			var vertices: PackedVector3Array
			if body_part and not head_changed and source.has("body_fit") and source.body_fit.has(i):
				vertices = source.body_fit[i]
			else:
				vertices = _fit_vertices(original[Mesh.ARRAY_VERTEX], role, coefficients)
				# The non-streaming fallback needs these CPU buffers again when
				# assembling the mixed mesh. Dynamic meshes keep them on the GPU.
				if body_part and not dynamic:
					if not source.has("body_fit"): source.body_fit = {}
					source.body_fit[i] = vertices
				headwear.observe_surface(role, vertices)
			if stream:
				deformed.surface_update_vertex_region(i, 0, vertices.to_byte_array())
			else:
				var arrays := original.duplicate()
				arrays[Mesh.ARRAY_VERTEX] = vertices
				var flags := Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if dynamic else 0
				var fitted_poses: Array[Array] = []
				for pose: Array in source.poses[i]:
					var fitted := pose.duplicate()
					if pose[Mesh.ARRAY_VERTEX] == null:
						fitted[Mesh.ARRAY_VERTEX] = vertices
					else:
						fitted[Mesh.ARRAY_VERTEX] = _fit_vertices(pose[Mesh.ARRAY_VERTEX], role, coefficients)
					fitted_poses.append(fitted)
				if arrays[Mesh.ARRAY_CUSTOM0] != null:
					flags |= WardrobeFitted.REST_POSITION_FORMAT
				deformed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, fitted_poses, source.lods[i], flags)
				deformed.surface_set_material(i, material)
		if not stream:
			instance.mesh = deformed
			source.fitted_mesh = deformed
			source.dynamic = instance != expression_face and dynamic
			if dynamic:
				# Only positions change. Retain the authored UVs, normals, weights and indices.
				# Grow culling bounds to cover slider extremes beyond the initial bind positions.
				instance.extra_cull_margin = maxf(instance.extra_cull_margin, 0.5)
	if streamed_vertices:
		# Refresh skinned vertex buffers even in a stationary wardrobe or comparison view.
		var head := skeleton.find_bone("J_Bip_C_Head")
		skeleton.set_bone_pose(head, skeleton.get_bone_pose(head))
	last_coefficients = coefficients
	last_palette = palette
	_sync_shared_wardrobe()
	hair_accessory.fit(self)
	if _next_blink < 0.0:
		_blink_random.seed = String(data.get("name", "")).hash() ^ get_instance_id()
		_next_blink = _blink_random.randf_range(1.0, 4.6)
	_apply_expression()
	if new_skeleton:
		skeleton_rebuilt.emit()

func _fit_vertices(original: PackedVector3Array, role: String, coefficients: PackedFloat64Array) -> PackedVector3Array:
	var fitted := PackedVector3Array()
	if native_geometry and Zig.supports(&"morph_vertices"):
		fitted = Zig.morph(original, coefficients, role)
	if fitted.is_empty():
		fitted = original.duplicate()
		for j in fitted.size():
			fitted[j] = _deform(fitted[j], role)
	return fitted

func _apply_expression() -> void:
	if not is_instance_valid(expression_face):
		return
	var opening := (float(settings.get("eyelid_open", 50.0)) - 50.0) / 50.0
	var resting := maxf(-opening, 0.0) * 0.42
	var arch := (float(settings.get("brow_arch", 50.0)) - 50.0) / 50.0
	# Layer a brief focused expression over the saved face. Blinking still
	# closes the lids fully and the user's exact expression returns at rest.
	var intent: float = motion.focus
	_applied_focus = intent
	resting = lerpf(resting, 1.0, .085 * intent)
	arch = lerpf(arch, -1.0, .38 * intent)
	expression_face.set_blend_shape_value(0, lerpf(resting, 1.0, _blink_amount))
	expression_face.set_blend_shape_value(1, maxf(opening, 0.0) * 0.55 * (1.0 - _blink_amount) * (1.0 - .65 * intent))
	expression_face.set_blend_shape_value(2, maxf(arch, 0.0) * 0.55)
	expression_face.set_blend_shape_value(3, maxf(-arch, 0.0) * 0.48)

func prepare_portrait() -> void:
	# A paused comparison or a saved still should show the authored lids and
	# brows, even if the player pressed the button during a blink. Leave the
	# next interval and the walking/gesture animation untouched.
	if _next_blink - _blink_clock < .35:
		_blink_clock = 0.
		_next_blink = maxf(.8, _next_blink)
	if _blink_amount > 0.:
		_blink_amount = 0.
		_apply_expression()

func _advance_blink(delta: float) -> void:
	var previous_phase := _blink_clock - _next_blink
	_blink_clock += delta
	if _blink_clock < _next_blink:
		if _applied_focus != motion.focus: _apply_expression()
		return
	var phase := _blink_clock - _next_blink
	if phase < 0.08:
		_blink_amount = smoothstep(0.0, 0.08, phase)
	elif phase < 0.24:
		# A throttled NPC tick can step over the entire closed-eye interval.
		# Sample the peak once without extending the blink or replaying a stale one.
		var skipped_peak := previous_phase < 0.08 and phase > 0.105
		_blink_amount = 1.0 if skipped_peak else 1.0 - smoothstep(0.105, 0.24, phase)
	else:
		_blink_amount = 0.0
		_blink_clock = 0.0
		_next_blink = _blink_random.randf_range(2.8, 5.6)
	_apply_expression()

func _setup_model(style: int,male := false) -> void:
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	_overlay_hat = null
	_overlay_hair = null
	_overlay_hat_id = ""
	_wardrobe_overlays.clear()
	sources.clear()
	expression_face = null
	wardrobe_nodes.clear()
	_wardrobe_signature.clear()
	# The old shape describes the materials on the previous model only.
	_last_clothing_shape = Vector3.INF
	_active_cut = -1
	_alternate_loaded = false
	current_style = style
	masculine = male
	var model_path := "res://assets/characters/" + ("Sendagaya_Shino" if style == 1 else "Victoria_Rubin")
	var mesh_path := "res://assets/characters/Rosewatch_Adventurer.glb" if male else model_path + ".glb"
	if not model_scenes.has(mesh_path):
		model_scenes[mesh_path] = load(mesh_path)
	model = model_scenes[mesh_path].instantiate()
	# VRM 0.x faces -Z. Present the character facing the +Z camera.
	model.rotation.y = PI
	add_child(model)
	_collect(model, model_path, {})
	body_shape.bind(skeleton, sources)
	headwear.bind(skeleton, sources)
	var landmarks := WardrobeFitted.landmarks(skeleton)
	for source in sources:
		for i in source.roles.size():
			var cut := WardrobeFitted.original_cut(source.roles[i], current_style)
			if cut >= 0:
				var paint: ShaderMaterial = source.materials[i]
				for layer: ShaderMaterial in [paint, paint.next_pass]:
					if not layer:
						continue
					layer.set_shader_parameter("original_cut", cut)
					if cut == 8 and current_style == 1 and not masculine:
						layer.set_shader_parameter("pleated_short_skirt", true)
					layer.set_shader_parameter("fit_landmarks", landmarks)
					if source.roles[i].begins_with("Rosewatch_Wear_Tops_"):
						layer.set_shader_parameter("shoulder_room", .024)
	var head_bone := skeleton.find_bone("J_Bip_C_Head")
	var iris_vertices := PackedVector3Array()
	var mouth_vertices := PackedVector3Array()
	for source in sources:
		for i in source.roles.size():
			if source.roles[i].contains("EyeIris"):
				iris_vertices.append_array(source.arrays[i][Mesh.ARRAY_VERTEX])
			if source.roles[i].contains("FaceMouth"):
				mouth_vertices.append_array(source.arrays[i][Mesh.ARRAY_VERTEX])
	if not iris_vertices.is_empty():
		eye_y = 0
		eye_x = 0
		for v in iris_vertices:
			eye_y += v.y / iris_vertices.size()
			eye_x += absf(v.x) / iris_vertices.size()
	if not mouth_vertices.is_empty():
		mouth_y = 0
		for v in mouth_vertices:
			mouth_y += v.y / mouth_vertices.size()
	head_y = skeleton.get_bone_global_rest(head_bone).origin.y

func _sync_shared_wardrobe() -> void:
	var equipped := Wardrobe.clean(settings.get("wardrobe"))
	# Keep independent slots mounted. Victoria's one-piece dress has a split
	# section only when exactly one half is replaced. Its tint belongs to it.
	var signature := equipped.duplicate()
	if current_style == 0 and equipped.has("top") != equipped.has("pants"):
		signature.original = [equipped.has("top"), settings.outfit_color]
	var outfit_changed := signature != _wardrobe_signature
	var pack_changed: bool = _last_clothing_shape != body_shape.last_shape or (
		signature.get("backpack") != _wardrobe_signature.get("backpack") or
		signature.get("top") != _wardrobe_signature.get("top"))
	if outfit_changed:
		var body := {}
		for source: Dictionary in sources:
			if String(source.node.name).begins_with("Body"):
				body = source
				break
		for slot: String in wardrobe_nodes.keys():
			if signature.get(slot) == _wardrobe_signature.get(slot):
				continue
			var old := wardrobe_nodes[slot]
			if is_instance_valid(old):
				old.hide()
				old.queue_free()
			wardrobe_nodes.erase(slot)
		if not body.is_empty():
			_update_base_clothes(body, equipped)
		for slot: String in signature:
			if wardrobe_nodes.has(slot):
				continue
			var piece: Node3D
			if WardrobeAccessories.BONES.has(slot):
				piece = WardrobeAccessories.mount(skeleton, slot, equipped[slot], render_layer)
			elif not body.is_empty():
				if slot == "original":
					piece = WardrobeFitted.original_dress(skeleton, body, equipped.has("top"), render_layer)
				else:
					piece = WardrobeFitted.fitted(skeleton, body, current_style, slot, equipped[slot], render_layer)
			if piece:
				wardrobe_nodes[slot] = piece
		_wardrobe_signature = signature
		_show_shared_slots()
	if outfit_changed or _last_clothing_shape != body_shape.last_shape:
		_fit_clothing(equipped)
		motion.pleated_skirt = current_style == 1 and not masculine and not equipped.has("pants")
		if _last_clothing_shape == Vector3.INF:
			# The first pose also needs the current body and visible clothes.
			motion.bind_skeleton(skeleton, sources, model.scene_file_path, wardrobe_nodes, body_shape.last_shape)
		else:
			motion.outfit.sync_clothing(skeleton, sources, wardrobe_nodes, body_shape.last_shape)
		_last_clothing_shape = body_shape.last_shape
		clothing_fit_changed.emit()
	_fit_headwear()
	var backpack := wardrobe_nodes.get("backpack") as BoneAttachment3D
	if pack_changed and is_instance_valid(backpack):
		if _wearing_pack():
			WardrobeAccessories.fit_pack(backpack, body_shape.last_shape, current_style, masculine, equipped.get("top", ""))
		else:
			var convert := skeleton.get_bone_global_rest(backpack.bone_idx).basis.inverse()
			var offset := Vector3(.146 + body_shape.last_shape.y*.012, -.012, -.085-body_shape.last_shape.z*.016)
			(backpack.get_child(0) as Node3D).position = convert * offset
	var glasses: Node3D = wardrobe_nodes.get("glasses")
	if is_instance_valid(glasses):
		var holder := glasses as BoneAttachment3D
		var convert := skeleton.get_bone_global_rest(holder.bone_idx).basis.inverse()
		var width := lerpf(0.91, 1.11, float(settings.face_width) / 100.0)
		var eye_adjust := (float(settings.eye_height) - 50.0) * 0.00014
		(glasses.get_child(0) as Node3D).transform = Transform3D(convert.scaled_local(Vector3(width, 1, 1)),
			convert * Vector3(0, eye_y - head_y + eye_adjust, -0.005))

func enable_outdoor_fabric() -> void:
	outdoor_fabric = true

	for source in sources:
		for paint: ShaderMaterial in source.materials:
			if paint.shader == TOON:
				paint.set_shader_parameter("outdoor_fabric", true)
	for slot: String in ["top", "pants", "shoes", "original"]:
		var piece:= wardrobe_nodes.get(slot) as MeshInstance3D
		if is_instance_valid(piece):
			for index in piece.mesh.get_surface_count():
				(piece.get_active_material(index) as ShaderMaterial).set_shader_parameter("outdoor_fabric", true)

func _fit_clothing(equipped: Dictionary) -> void:
	var shape := body_shape.last_shape
	var waistband: float = WardrobeFitted.WAISTBANDS.get(equipped.get("pants", ""), 0.0)
	for source in sources:
		for i in source.roles.size():
			if WardrobeFitted.original_cut(source.roles[i], current_style) >= 0:
				WardrobeFitted.apply_fit(source.materials[i], shape, waistband)
	for slot: String in ["top", "pants", "shoes", "original"]:
		var piece := wardrobe_nodes.get(slot) as MeshInstance3D
		if is_instance_valid(piece):
			for i in piece.mesh.get_surface_count():
				var paint:= piece.get_active_material(i) as ShaderMaterial
				paint.set_shader_parameter("outdoor_fabric", outdoor_fabric)
				paint.set_shader_parameter("masculine", masculine)
				if slot == "top" and current_style == 0:
					paint.set_shader_parameter("over_skirt", not equipped.has("pants"))
				WardrobeFitted.apply_fit(paint, shape, waistband)

func _update_base_clothes(body: Dictionary, equipped: Dictionary) -> void:
	for i in body.roles.size():
		var role: String = body.roles[i]
		var hide := false
		if role.contains("_Tops_"):
			hide = equipped.has("top") or (current_style != 1 and equipped.has("pants"))
		elif role.contains("_AccessoryNeck_"):
			hide = equipped.has("top")
		elif role.contains("_Bottoms_"):
			hide = equipped.has("pants")
		elif role.contains("_Shoes_"):
			hide = equipped.has("shoes")
		else:
			continue
		var surface: ShaderMaterial = body.materials[i]
		surface.set_shader_parameter("wardrobe_hidden", hide)
		if surface.next_pass:
			(surface.next_pass as ShaderMaterial).set_shader_parameter("wardrobe_hidden", hide)

func set_wardrobe_overlays(slots: Array[String], hat_id := "", hat: MeshInstance3D = null, hair: MeshInstance3D = null) -> void:
	_wardrobe_overlays = slots.duplicate()
	_overlay_hat_id = hat_id
	_overlay_hat = hat
	_overlay_hair = hair
	_show_shared_slots()
	var previous := headwear.hair_opening()
	_fit_headwear()
	if previous != headwear.hair_opening():
		hair_accessory.fit(self)

func _fit_headwear() -> void:
	var id := _overlay_hat_id
	var hat: MeshInstance3D
	if "hat" in _wardrobe_overlays:
		if is_instance_valid(_overlay_hat):
			hat = _overlay_hat
	elif wardrobe_nodes.has("hat"):
		var holder := wardrobe_nodes.hat as BoneAttachment3D
		hat = holder.get_child(0)
		id = holder.get_meta("item_id")
	var hair: MeshInstance3D = _overlay_hair if is_instance_valid(_overlay_hair) else null
	headwear.fit(id, hat, hair, eye_y)

func _show_shared_slots() -> void:
	for slot: String in wardrobe_nodes:
		wardrobe_nodes[slot].visible = slot not in _wardrobe_overlays

# HairJoint names are unique to each imported model. The foreign cap follows
# the active head without importing a second skeleton or changing bind poses
# on the shared resource. The original scalp remains part of the body.
func _add_alternate_hair(cut: int) -> void:
	var path := "res://assets/characters/" + ("Sendagaya_Shino" if cut == 1 else "Victoria_Rubin")
	var scene := path + ".glb"
	if not _hair_templates.has(cut):
		# Borrow an existing character when available. A haircut alone only
		# needs to keep the hair mesh and the donor's head rest transform.
		var donor_scene: PackedScene = model_scenes.get(scene)
		if not donor_scene:
			donor_scene = load(scene)
		var donor := donor_scene.instantiate()
		var hair := donor.find_child("Hair001", true, false) as MeshInstance3D
		var origin := hair.get_node(hair.skeleton) as Skeleton3D
		_hair_templates[cut] = {"mesh":hair.mesh,
			"head":origin.get_bone_global_rest(origin.find_bone("J_Bip_C_Head"))}
		donor.free()
	var template: Dictionary = _hair_templates[cut]
	var head := skeleton.find_bone("J_Bip_C_Head")
	var target := skeleton.get_bone_global_rest(head)
	var align: Transform3D = target * template.head.affine_inverse()
	var alternate := MeshInstance3D.new()
	alternate.name = "Hair001Alternate"
	alternate.mesh = template.mesh
	alternate.skin = Skin.new()
	alternate.skin.add_bind(head, target.affine_inverse())
	alternate.skeleton = NodePath("..")
	skeleton.add_child(alternate)
	_collect(alternate, path, {})
	var source: Dictionary = sources.back()
	for i in source.arrays.size():
		var buffer: Array = source.arrays[i].duplicate()
		var rest: PackedVector3Array = align * buffer[Mesh.ARRAY_VERTEX]
		buffer[Mesh.ARRAY_VERTEX] = rest
		buffer[Mesh.ARRAY_CUSTOM0] = rest.to_byte_array().to_float32_array()
		var indices := PackedInt32Array()
		indices.resize(buffer[Mesh.ARRAY_BONES].size())
		buffer[Mesh.ARRAY_BONES] = indices
		buffer.make_read_only()
		source.arrays[i] = buffer
	_alternate_loaded = true
	headwear.include_hair(source)

func _collect(node: Node, model_path: String, material_cache: Dictionary) -> void:
	if node is Skeleton3D:
		skeleton = node
	if node is MeshInstance3D:
		node.layers = render_layer
		var source := {"node": node, "arrays": [], "roles": [], "materials": [], "poses": [], "pose_names": [], "lods": []}
		var part_name := String(node.name)
		if part_name.begins_with("Hair001"):
			source.hair_variant = int(model_path.ends_with("Sendagaya_Shino"))
		elif part_name.begins_with("MasculineHair"):
			source.hair_variant = int(part_name.trim_prefix("MasculineHair"))
		var mesh := node.mesh as ArrayMesh
		if mesh.get_blend_shape_count() == 4 and mesh.get_blend_shape_name(0) == &"Blink":
			expression_face = node
			for index in mesh.get_blend_shape_count():
				source.pose_names.append(mesh.get_blend_shape_name(index))
		for surface: Dictionary in _read_surfaces(node.mesh):
			var original: StandardMaterial3D = surface.material
			var role: String = surface.role
			if "HAIR" in role: source.hair = true
			if not material_cache.has(original):
				material_cache[original] = _make_material(original, role, model_path)
			source.arrays.append(surface.arrays)
			source.poses.append(surface.poses)
			source.lods.append(surface.lods)
			source.roles.append(role)
			source.materials.append(material_cache[original])
		sources.append(source)
	for child in node.get_children():
		_collect(child, model_path, material_cache)

func _read_surfaces(imported: ArrayMesh) -> Array:
	if _imported_surfaces.has(imported):
		return _imported_surfaces[imported]
	var surfaces: Array[Dictionary] = []
	var levels: Array = imported.get_meta("character_lods", [])
	for i in imported.get_surface_count():
		var original := imported.surface_get_material(i) as StandardMaterial3D
		var role := original.resource_name if original else ""
		var arrays := imported.surface_get_arrays(i)
		if WardrobeFitted.original_cut(role, current_style) >= 0 or ("HAIR" in role and not "HairBack" in role):
			var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			arrays[Mesh.ARRAY_CUSTOM0] = rest.to_byte_array().to_float32_array()
		arrays.make_read_only()
		var poses: Array[Array] = []
		if imported.get_blend_shape_count() == 4 and imported.get_blend_shape_name(0) == &"Blink":
			poses = imported.surface_get_blend_shape_arrays(i)
			for pose in poses:
				# A pose often moves just one facial layer. Reuse the fitted base elsewhere.
				if pose[Mesh.ARRAY_VERTEX] == arrays[Mesh.ARRAY_VERTEX]:
					pose[Mesh.ARRAY_VERTEX] = null
		surfaces.append({"arrays": arrays, "material": original, "role": role, "poses": poses, "lods": levels[i] if i < levels.size() else {}})
	_imported_surfaces[imported] = surfaces
	return surfaces

func _make_material(original: StandardMaterial3D, role: String, model_path: String) -> ShaderMaterial:
	if not _material_templates.has(original):
		_material_templates[original] = _make_material_template(original, role, model_path)
	var material: ShaderMaterial = _material_templates[original].duplicate()
	if role.contains("CLOTH") and material.next_pass:
		# Garment visibility also controls the outline on this avatar only.
		material.next_pass = material.next_pass.duplicate()
	material.set_shader_parameter("direct_light_gain", direct_light_gain)
	if material.shader == TOON:
		material.set_shader_parameter("outdoor_fabric", outdoor_fabric)
		material.set_shader_parameter("sunlit_skin_gain", minf(direct_light_gain, sunlit_skin_limit))
	return material

func _make_material_template(original: StandardMaterial3D, role: String, model_path: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var is_ink := role.contains("FaceBrow") or role.contains("FaceEyeline") or role.contains("FaceEyelash") or role.contains("EyeHighlight") or role.contains("EyeExtra")
	material.shader = FACE_INK if is_ink else TOON
	if original and original.albedo_texture:
		material.set_shader_parameter("albedo_tex", original.albedo_texture)
	if is_ink:
		material.set_shader_parameter("tint", original.albedo_color)
		# Ordered color layers still depth-test against the solid face and bangs.
		material.render_priority = 2 if role.contains("EyeHighlight") or role.contains("FaceEyelash") else 1
		return material
	var skin := role.contains("SKIN")
	var hair := role.contains("HAIR")
	var cloth := role.contains("CLOTH")
	var tailored := role.begins_with("Rosewatch_Wear_")
	if tailored:
		material.set_meta(&"authored_tint", original.albedo_color)
		material.set_shader_parameter("satin_material", role.contains("Leather") or role.contains("Piping"))

	var clip:= not masculine and model_path.ends_with("Sendagaya_Shino") and role.ends_with("_HAIR_02")
	var card:= hair and not role.contains("HairBack") and not clip
	material.set_shader_parameter("face_material", skin or role.contains("Face") or role.contains("Eye"))
	material.set_shader_parameter("skin_material", skin)
	material.set_shader_parameter("face_skin", skin and role.contains("Face"))
	material.set_shader_parameter("masculine_face", masculine and skin and role.contains("Face"))
	material.set_shader_parameter("masculine_mouth", masculine and role.contains("FaceMouth"))
	material.set_shader_parameter("iris_material", role.contains("EyeIris"))
	material.set_shader_parameter("hair_material", hair)
	material.set_shader_parameter("hair_card", card)
	material.set_shader_parameter("hair_clip", clip)
	material.set_shader_parameter("cloth_material", cloth)
	if not tailored:
		material.set_shader_parameter("satin_material", role.contains("AccessoryNeck"))
	if card:
		material.set_shader_parameter("strand_map", preload("res://assets/characters/hair_strands.png"))
		material.set_shader_parameter("normal_depth", 0.28 if role.begins_with("Rosewatch_") else 0.43)
		material.set_shader_parameter("sculpted_hair", role.begins_with("Rosewatch_"))
	elif skin or (hair and not clip):
		var map_stem := "F00_000_HairBack_00" if hair else role.trim_suffix("_SKIN")
		var prefix := "res://assets/characters/Sendagaya_Shino" if hair or role.contains("Face") else model_path
		material.set_shader_parameter("normal_tex", load(prefix + "_" + map_stem + "_nml.png"))
		material.set_shader_parameter("normal_depth", 0.48 if hair else (0.24 if role.contains("Face") else 0.20))
	if role.contains("Tops") and cloth and not tailored:
		var vest := current_style == 1
		material.set_shader_parameter("embroidery_tex", VEST_EMBROIDERY if vest else DRESS_EMBROIDERY)
		# Both garment layouts are expressed in the original atlas' 600-unit artboard.
		var rect := Vector4(225, 215, 165, 135) if vest else Vector4(0, 145, 600, 415)
		material.set_shader_parameter("embroidery_rect", rect / 600.0)
	if skin or cloth:
		var outline := ShaderMaterial.new()
		outline.shader = OUTLINE
		outline.set_shader_parameter("width", 0.0004 if skin else 0.0007)
		outline.set_shader_parameter("outline_color", Color("634b53") if skin else Color("393244"))
		if original and original.albedo_texture:
			outline.set_shader_parameter("albedo_tex", original.albedo_texture)
		material.next_pass = outline
	return material

func _wearing_pack() -> bool:
	return settings.get("wardrobe", {}).get("backpack", "") in ["forest_pack", "sand_pack", "violet_pack"]

func _update_color(material: ShaderMaterial, role: String) -> void:
	if material.shader == FACE_INK:
		if role.contains("FaceBrow"):
			var density:= float(settings.get("brow_density", 50.0)) / 100.0
			material.set_shader_parameter("tint", Color(settings.hair_color).darkened(0.54 * density))
			material.set_shader_parameter("ink_opacity", lerpf(0.42, 1.0, minf(2.0 * density, 1.0)))
		elif role.contains("EyeHighlight"):
			material.set_shader_parameter("ink_opacity", minf(1.0, 0.22 + 1.56 * float(settings.get("iris_gloss", 50.0)) / 100.0))
		elif masculine and (role.contains("FaceEyeline") or role.contains("FaceEyelash")):
			material.set_shader_parameter("tint", Color("40302d"))
			material.set_shader_parameter("ink_opacity", 0.14 if role.contains("FaceEyelash") else 0.88)
		elif masculine and role.contains("EyeExtra"):
			material.set_shader_parameter("ink_opacity", .30)
		return
	var tint := Color.WHITE
	if role.contains("HAIR"):
		tint = Color(settings.hair_color)
		material.set_shader_parameter("wearing_pack", _wearing_pack() and not masculine and settings.bangs == 1)
		material.set_shader_parameter("fringe_eye_height", eye_y)
		material.set_shader_parameter("hair_sheen", float(settings.get("hair_sheen", 48.0)) / 100.0)
	elif role.contains("EyeIris"):
		tint = Color(settings.eye_color)
		material.set_shader_parameter("iris_pattern", float(settings.get("iris_pattern", 0.0)) / 100.0)
		material.set_shader_parameter("iris_gloss", float(settings.get("iris_gloss", 50.0)) / 100.0)
		material.set_shader_parameter("pupil_size", float(settings.get("pupil_size", 50.0)) / 100.0)
	elif role.contains("SKIN"):
		if role.contains("Face"):
			material.set_shader_parameter("freckles", float(settings.get("freckles", 0.0)) / 100.0)
			material.set_shader_parameter("lip_color", Color(settings.get("lip_color", "#bb747e")))
			material.set_shader_parameter("lip_tint", float(settings.get("lip_tint", 42.0)) / 100.0)
		var requested := Color(settings.skin_color)
		var reference := Color("f9dacb")
		tint = Color(requested.r / reference.r, requested.g / reference.g, requested.b / reference.b)
	elif material.has_meta(&"authored_tint"):
		tint = material.get_meta(&"authored_tint")
		if role.contains("_Tops_Wool_"):
			tint = tint.lerp(Color(settings.outfit_color), .22)
	elif role.contains("CLOTH"):
		tint = Color.WHITE.lerp(Color(settings.outfit_color).lightened(0.18), 0.40)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("blush_strength", float(settings.blush) / 100.0)

func _morph_coefficients() -> PackedFloat64Array:
	return PackedFloat64Array([
		lerpf(0.90, 1.12, settings.hair_volume / 100.0),
		lerpf(0.62, 1.20, settings.hair_length / 100.0) * (0.52 if not masculine and settings.bangs == 2 else 1.0),
		head_y, eye_y, eye_x, mouth_y,
		(settings.eye_size - 55) * 0.004, (settings.eye_space - 50) * 0.00015,
		(settings.eye_height - 50) * 0.00014, (settings.eye_tilt - 55) * 0.003,
		(settings.brow - 50) * 0.00013, (settings.nose_height - 45) * 0.00012,
		NOSE_PROJECTION + (settings.nose_size - 40) * 0.00010, (settings.mouth_width - 45) * 0.004,
		(settings.smile - 60) * 0.003, (settings.jaw - 42) * 0.0017,
		(settings.chin - 45) * 0.00017, (settings.face_width - 50) * 0.0018,
		(settings.face_length - 50) * 0.0018,
		CHEEK_PROJECTION + (settings.get("cheek_fullness", 50.0) - 50.0) * 0.00023,
		(settings.get("nose_width", 50.0) - 50.0) * 0.009,
		LIP_RELIEF + (settings.get("lip_fullness", 50.0) - 50.0) * 0.010, NOSE_PROJECTION,
		_eye_span()])

func _eye_span() -> float:
	return (float(settings.get("eye_width", 50.0)) - 50.0) * .0052

func _deform(original: Vector3, role: String) -> Vector3:
	var p := original
	var is_hair := role.contains("HAIR")
	if is_hair:
		p.x *= lerpf(0.90, 1.12, settings.hair_volume / 100.0)
		var anchor := eye_y + 0.07
		if p.y < anchor:
			var length_scale := lerpf(0.62, 1.20, settings.hair_length / 100.0)
			if not masculine and settings.bangs == 2:
				length_scale *= 0.52
			p.y = anchor + (p.y - anchor) * length_scale
	# The jaw extends below the head joint's influence on all three rigs.
	# Cull non-face geometry here, but keep the chin joined to the cheeks.
	var facial_surface := role.contains("Face") or role.contains("Eye")
	if (not facial_surface and p.y < head_y - 0.03) or absf(p.x) > 0.25:
		return p
	var face_weight := smoothstep(head_y - 0.03, head_y + 0.05, p.y)
	var ex := absf(p.x) - eye_x
	var ey := p.y - eye_y
	var eye_weight := exp(-pow(ex / 0.048, 4) - pow(ey / 0.036, 4))
	# Opposite eye offsets must meet smoothly on the bridge of the nose.
	eye_weight *= smoothstep(.001, .013, absf(p.x))
	var size_delta := (float(settings.eye_size) - 55) * 0.004
	var width := _eye_span() * smoothstep(.014, .034, absf(p.x)) if facial_surface else 0.0
	p.x += signf(p.x) * (ex * (size_delta + width) + (float(settings.eye_space) - 50) * 0.00015) * eye_weight
	p.y += (ey * size_delta + (float(settings.eye_height) - 50) * 0.00014 + ex * (float(settings.eye_tilt) - 55) * 0.003) * eye_weight
	if role.contains("FaceBrow"):
		p.y += (float(settings.brow) - 50) * 0.00013
	var nose_y := lerpf(mouth_y, eye_y, 0.55)
	var nose_weight := exp(-pow(p.x / 0.020, 2) - pow((p.y - nose_y) / 0.024, 2))
	# Keep the shared nose foundation. Fade only the selected preset above the lip.
	var nose_mask := smoothstep(.001, .019, original.y - mouth_y)
	p.y += (float(settings.nose_height) - 45) * 0.00012 * nose_mask * nose_weight
	p.z -= (NOSE_PROJECTION + (float(settings.nose_size) - 40) * 0.00010 * nose_mask) * nose_weight
	var mouth_weight := exp(-pow(p.x / 0.034, 4) - pow((p.y - mouth_y) / 0.020, 4))
	# Use the bind height so changing a nose preset cannot move the lip falloff.
	mouth_weight *= 1.0 - smoothstep(.003, .021, original.y - mouth_y)
	p.x *= 1.0 + (float(settings.mouth_width) - 45) * 0.004 * mouth_weight
	p.y += absf(p.x) * (float(settings.smile) - 60) * 0.003 * mouth_weight
	if facial_surface and original.z < -0.032:
		var front := smoothstep(0.032, 0.072, -original.z)
		var cheek := exp(-pow((absf(original.x) - 0.061) / 0.032, 2) - pow((original.y - mouth_y - 0.019) / 0.029, 2))
		var fullness := (CHEEK_PROJECTION + (float(settings.get("cheek_fullness", 50.0)) - 50.0) * 0.00023) * cheek * front
		p.x += signf(original.x) * fullness
		p.z -= 0.63 * fullness
		var wings := exp(-pow(original.x / 0.026, 2) - pow((original.y - lerpf(mouth_y, eye_y, 0.40)) / 0.014, 2))
		p.x += original.x * (float(settings.get("nose_width", 50.0)) - 50.0) * 0.009 * wings * nose_mask * front
		var lip := (LIP_RELIEF + (float(settings.get("lip_fullness", 50.0)) - 50.0) * 0.010) * mouth_weight * front
		p.y += (original.y - mouth_y) * lip
		p.z -= 0.006 * lip
	var lower := 1.0 - smoothstep(mouth_y, eye_y - 0.02, p.y)
	p.x *= 1.0 + (float(settings.jaw) - 42) * 0.0017 * lower
	p.y -= (float(settings.chin) - 45) * 0.00017 * lower
	p.x *= 1.0 + (float(settings.face_width) - 50) * 0.0018 * face_weight
	p.y += (p.y - eye_y) * (float(settings.face_length) - 50) * 0.0018 * face_weight
	return p

func animate(delta: float, speed: float = 0.0, grounded := true, vertical_speed := 0.0, turn_rate := 0.0, crouch := 0.0, floor_normal := Vector3.UP) -> void:
	motion.advance(delta, speed, grounded, vertical_speed, turn_rate, crouch, floor_normal)
	_advance_blink(delta)
	_gaze.advance(skeleton, delta, _blink_amount)
	hair_accessory.advance(delta, motion, vertical_speed)

func animate_swim(delta: float, speed: float, depth: float) -> void:
	motion.swim(delta, speed, depth)
	_advance_blink(delta)
	_gaze.advance(skeleton, delta, _blink_amount)
	hair_accessory.advance(delta, motion, 0.0, depth)

func play_combat_pose(kind: String, remaining := -1.0, heading := 0.0) -> void:
	motion.play_combat_pose(kind, remaining, heading)

func play_dodge_pose(world_direction: Vector3, duration: float) -> void:
	motion.play_dodge_pose(world_direction, duration)

func clear_combat_pose() -> void:
	motion.combat.clear()
