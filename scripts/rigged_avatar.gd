class_name MorphAvatar
extends Node3D
## Textured, rigged CC0 character with continuous geometry deformation.
## The original meshes stay cached; slider changes never mutate source assets.

const Profile = preload("res://scripts/character_profile.gd")
const TOON = preload("res://assets/anime_toon.gdshader")
const FACE_INK = preload("res://assets/anime_face_ink.gdshader")
const DRESS_EMBROIDERY = preload("res://assets/dress_embroidery.svg")
const VEST_EMBROIDERY = preload("res://assets/uniform_embroidery.svg")
const OUTLINE = preload("res://assets/anime_outline.gdshader")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const WardrobeAccessories := preload("res://scripts/wardrobe_accessories.gd")
const WardrobeFitted := preload("res://scripts/wardrobe_fitted_mesh.gd")
var model: Node3D
var settings: Dictionary
var render_layer := 1
var skeleton: Skeleton3D
var sources: Array[Dictionary] = []
var current_style := -1
var direct_light_gain := 1.0
var eye_y := 1.48
var eye_x := 0.042
var mouth_y := 1.41
var head_y := 1.50
var motion = preload("res://scripts/character_motion.gd").new()
var native_geometry := ClassDB.class_has_method(&"MorphClothKernel", &"morph_vertices") if ClassDB.class_exists(&"MorphClothKernel") else false
var last_coefficients := PackedFloat64Array()
var last_palette := []
var wardrobe_nodes: Dictionary[String, Node3D] = {}
var _wardrobe_signature := []
var _wardrobe_overlays: Array[String] = []
# Keep the two imported scenes available across creator and exploration instances.
static var model_scenes: Dictionary[String, PackedScene] = {}
static var _imported_surfaces: Dictionary[Mesh, Array] = {}
static var _material_templates: Dictionary = {}

static func defaults() -> Dictionary:
	return Profile.defaults()

static func spawn_in_world(parent: Node3D, data: Dictionary, facing := 0.0, layer_mask := 1) -> MorphAvatar:
	var avatar := MorphAvatar.new()
	# Leave room for sky fill on light skin and cloth in the sun's shadowed pass.
	avatar.direct_light_gain = 0.36
	avatar.scale = Vector3.ONE * 0.55
	avatar.rotation.y = facing
	avatar.render_layer = layer_mask
	parent.add_child(avatar)
	avatar.build(Profile.validate(data))
	return avatar

func build(data: Dictionary) -> void:
	settings = data.duplicate(true)
	var style := int(data.bangs)
	if style != current_style or not is_instance_valid(model):
		_setup_model(style)
	var coefficients := _morph_coefficients()
	var shape_changed := coefficients != last_coefficients
	var palette := [data.hair_color, data.eye_color, data.skin_color, data.outfit_color, data.blush]
	var recolor := palette != last_palette
	for source in sources:
		var instance: MeshInstance3D = source.node
		var stream: bool = native_geometry and source.has("live_mesh") and source.live_mesh == instance.mesh
		var deformed: ArrayMesh = instance.mesh if stream else ArrayMesh.new()
		for i in source.arrays.size():
			var role: String = source.roles[i]
			var material: ShaderMaterial = source.materials[i]
			if not stream or recolor:
				_update_color(material, role)
			if stream and not shape_changed:
				continue
			var original: Array = source.arrays[i]
			var vertices: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
			var batch: Array = []
			if native_geometry:
				var flags := int(role.contains("HAIR")) | (int(role.contains("FaceBrow")) << 1)
				batch = ClassDB.class_call_static(&"MorphClothKernel", &"morph_vertices", vertices, coefficients, flags)
			if batch.size() == 1:
				vertices = batch[0]
			else:
				vertices = vertices.duplicate()
				for j in vertices.size():
					vertices[j] = _deform(vertices[j], role)
			if stream:
				deformed.surface_update_vertex_region(i, 0, vertices.to_byte_array())
			else:
				var arrays := original.duplicate()
				arrays[Mesh.ARRAY_VERTEX] = vertices
				var flags := Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if native_geometry and DisplayServer.get_name() != "headless" else 0
				deformed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
				deformed.surface_set_material(i, material)
		if not stream:
			instance.mesh = deformed
			if native_geometry and DisplayServer.get_name() != "headless":
				# Only positions change. Retain the authored UVs, normals, weights and indices.
				# Grow culling bounds to cover slider extremes beyond the initial bind positions.
				instance.extra_cull_margin = maxf(instance.extra_cull_margin, 0.5)
				source.live_mesh = deformed
	last_coefficients = coefficients
	last_palette = palette
	_sync_shared_wardrobe()

func _setup_model(style: int) -> void:
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	sources.clear()
	wardrobe_nodes.clear()
	_wardrobe_signature.clear()
	current_style = style
	var model_path := "res://assets/characters/" + ("Sendagaya_Shino" if style == 1 else "Victoria_Rubin")
	if not model_scenes.has(model_path):
		model_scenes[model_path] = load(model_path + ".glb")
	model = model_scenes[model_path].instantiate()
	# VRM 0.x faces -Z. Present the character facing the +Z camera.
	model.rotation.y = PI
	model.scale = Vector3.ONE * 2.35
	add_child(model)
	_collect(model, model_path, {})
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
	motion.bind_skeleton(skeleton, sources, model_path)

func _sync_shared_wardrobe() -> void:
	var equipped := Wardrobe.clean(settings.get("wardrobe"))
	var signature := [equipped, settings.outfit_color if current_style != 1 and equipped.has("top") != equipped.has("pants") else ""]
	if signature != _wardrobe_signature:
		var body := {}
		for source: Dictionary in sources:
			if String(source.node.name).begins_with("Body"):
				body = source
				break
		for old in wardrobe_nodes.values():
			if is_instance_valid(old):
				old.hide()
				old.queue_free()
		wardrobe_nodes.clear()
		if not body.is_empty():
			_update_base_clothes(body, equipped)
			if current_style != 1 and equipped.has("top") != equipped.has("pants"):
				var skirt := WardrobeFitted.original_dress(skeleton, body, equipped.has("top"), render_layer)
				if skirt:
					wardrobe_nodes["original"] = skirt
		for slot: String in equipped:
			var id: String = equipped[slot]
			var piece: Node3D
			if WardrobeAccessories.BONES.has(slot):
				piece = WardrobeAccessories.mount(skeleton, slot, id, render_layer)
			elif not body.is_empty():
				piece = WardrobeFitted.fitted(skeleton, body, current_style, slot, id, render_layer)
			if piece:
				wardrobe_nodes[slot] = piece
		_wardrobe_signature = signature
		set_wardrobe_overlays(_wardrobe_overlays)
	var glasses: Node3D = wardrobe_nodes.get("glasses")
	if is_instance_valid(glasses):
		var holder := glasses as BoneAttachment3D
		var convert := skeleton.get_bone_global_rest(holder.bone_idx).basis.inverse()
		var width := lerpf(0.91, 1.11, float(settings.face_width) / 100.0)
		var eye_adjust := (float(settings.eye_height) - 50.0) * 0.00014
		(glasses.get_child(0) as Node3D).transform = Transform3D(convert.scaled_local(Vector3(width, 1, 1)),
			convert * Vector3(0, eye_y - head_y + eye_adjust, -0.005))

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

func set_wardrobe_overlays(slots: Array[String]) -> void:
	_wardrobe_overlays = slots.duplicate()
	for slot: String in wardrobe_nodes:
		wardrobe_nodes[slot].visible = slot not in _wardrobe_overlays

func _collect(node: Node, model_path: String, material_cache: Dictionary) -> void:
	if node is Skeleton3D:
		skeleton = node
	if node is MeshInstance3D:
		node.layers = render_layer
		var source := {"node": node, "arrays": [], "roles": [], "materials": []}
		for surface: Dictionary in _read_surfaces(node.mesh):
			var original: StandardMaterial3D = surface.material
			var role: String = surface.role
			if not material_cache.has(original):
				material_cache[original] = _make_material(original, role, model_path)
			source.arrays.append(surface.arrays)
			source.roles.append(role)
			source.materials.append(material_cache[original])
		sources.append(source)
	for child in node.get_children():
		_collect(child, model_path, material_cache)

func _read_surfaces(imported: Mesh) -> Array:
	if _imported_surfaces.has(imported):
		return _imported_surfaces[imported]
	var surfaces: Array[Dictionary] = []
	for i in imported.get_surface_count():
		var original := imported.surface_get_material(i) as StandardMaterial3D
		var role := original.resource_name if original else ""
		var arrays := imported.surface_get_arrays(i)
		if role.contains("_HAIR_"):
			_taper_hair_tips(arrays)
		arrays.make_read_only()
		surfaces.append({"arrays": arrays, "material": original, "role": role})
	_imported_surfaces[imported] = surfaces
	return surfaces

## Each lock has a UV strip running from crown to tip. Round off its final
## cross-section in bind space so the end follows the same bones as the lock.
func _taper_hair_tips(arrays: Array) -> void:
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if native_geometry:
		var batch: Array = ClassDB.class_call_static(&"MorphClothKernel", &"taper_locks", vertices, uv)
		if batch.size() == 1:
			arrays[Mesh.ARRAY_VERTEX] = batch[0]
			return
	var tip := Vector3.ZERO
	var upper := Vector3.ZERO
	var tip_count := 0
	var upper_count := 0
	for i in uv.size():
		if uv[i].y >= 0.98:
			tip += vertices[i]
			tip_count += 1
		elif uv[i].y >= 0.68 and uv[i].y <= 0.89:
			upper += vertices[i]
			upper_count += 1
	if tip_count == 0 or upper_count == 0:
		return
	tip /= tip_count
	var direction := (tip - upper / upper_count).normalized()
	if direction.is_zero_approx():
		return
	var radius := 0.0
	for i in uv.size():
		if uv[i].y >= 0.98:
			radius = maxf(radius, (vertices[i] - tip).slide(direction).length())
	if radius < 0.001:
		return
	vertices = vertices.duplicate()
	for i in uv.size():
		var weight := smoothstep(0.84, 1.0, uv[i].y)
		if weight > 0.0:
			var lateral := (vertices[i] - tip).slide(direction)
			var edge := clampf(lateral.length() / radius, 0.0, 1.0)
			var end_curve := minf(radius, 0.009) * (0.14 - 0.70 * edge * edge)
			vertices[i] += (direction * end_curve - lateral * 0.21) * weight
	arrays[Mesh.ARRAY_VERTEX] = vertices

func _make_material(original: StandardMaterial3D, role: String, model_path: String) -> ShaderMaterial:
	if not _material_templates.has(original):
		_material_templates[original] = _make_material_template(original, role, model_path)
	var material: ShaderMaterial = _material_templates[original].duplicate()
	if role.contains("CLOTH") and material.next_pass:
		# Garment visibility also controls the outline on this avatar only.
		material.next_pass = material.next_pass.duplicate()
	material.set_shader_parameter("direct_light_gain", direct_light_gain)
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
	var card := hair and not role.contains("HairBack")
	material.set_shader_parameter("face_material", skin or role.contains("Face") or role.contains("Eye"))
	material.set_shader_parameter("skin_material", skin)
	material.set_shader_parameter("face_skin", skin and role.contains("Face"))
	material.set_shader_parameter("iris_material", role.contains("EyeIris"))
	material.set_shader_parameter("hair_material", hair)
	material.set_shader_parameter("hair_card", card)
	material.set_shader_parameter("cloth_material", cloth)
	material.set_shader_parameter("satin_material", role.contains("AccessoryNeck"))
	if skin or hair:
		var map_stem := role.trim_suffix("_SKIN")
		if hair:
			map_stem = "F00_000_Hair_00" if card else "F00_000_HairBack_00"
		material.set_shader_parameter("normal_tex", load(model_path + "_" + map_stem + "_nml.png"))
		material.set_shader_parameter("normal_depth", 0.64 if hair else 0.27)
	if card:
		material.set_shader_parameter("strand_gloss", load(model_path + "_F00_000_Hair_00_spe.png"))
	if role.contains("Tops") and cloth:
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

func _update_color(material: ShaderMaterial, role: String) -> void:
	if material.shader == FACE_INK:
		if role.contains("FaceBrow"):
			material.set_shader_parameter("tint", Color(settings.hair_color).darkened(0.27))
		return
	var tint := Color.WHITE
	if role.contains("HAIR"):
		tint = Color(settings.hair_color)
	elif role.contains("EyeIris"):
		tint = Color(settings.eye_color)
	elif role.contains("SKIN"):
		var requested := Color(settings.skin_color)
		var reference := Color("f9dacb")
		tint = Color(requested.r / reference.r, requested.g / reference.g, requested.b / reference.b)
	elif role.contains("CLOTH"):
		tint = Color.WHITE.lerp(Color(settings.outfit_color).lightened(0.18), 0.40)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("blush_strength", float(settings.blush) / 100.0)

func _morph_coefficients() -> PackedFloat64Array:
	return PackedFloat64Array([
		lerpf(0.90, 1.12, settings.hair_volume / 100.0),
		lerpf(0.62, 1.20, settings.hair_length / 100.0) * (0.52 if current_style == 2 else 1.0),
		head_y, eye_y, eye_x, mouth_y,
		(settings.eye_size - 55) * 0.004, (settings.eye_space - 50) * 0.00015,
		(settings.eye_height - 50) * 0.00014, (settings.eye_tilt - 55) * 0.003,
		(settings.brow - 50) * 0.00013, (settings.nose_height - 45) * 0.00012,
		(settings.nose_size - 40) * 0.00010, (settings.mouth_width - 45) * 0.004,
		(settings.smile - 60) * 0.003, (settings.jaw - 42) * 0.0017,
		(settings.chin - 45) * 0.00017, (settings.face_width - 50) * 0.0018,
		(settings.face_length - 50) * 0.0018])

func _deform(original: Vector3, role: String) -> Vector3:
	var p := original
	var is_hair := role.contains("HAIR")
	if is_hair:
		p.x *= lerpf(0.90, 1.12, settings.hair_volume / 100.0)
		var anchor := eye_y + 0.07
		if p.y < anchor:
			var length_scale := lerpf(0.62, 1.20, settings.hair_length / 100.0)
			if current_style == 2:
				length_scale *= 0.52
			p.y = anchor + (p.y - anchor) * length_scale
	if p.y < head_y - 0.03 or absf(p.x) > 0.25:
		return p
	var face_weight := smoothstep(head_y - 0.03, head_y + 0.05, p.y)
	var ex := absf(p.x) - eye_x
	var ey := p.y - eye_y
	var eye_weight := exp(-pow(ex / 0.048, 4) - pow(ey / 0.036, 4))
	var size_delta := (float(settings.eye_size) - 55) * 0.004
	p.x += signf(p.x) * (ex * size_delta + (float(settings.eye_space) - 50) * 0.00015) * eye_weight
	p.y += (ey * size_delta + (float(settings.eye_height) - 50) * 0.00014 + ex * (float(settings.eye_tilt) - 55) * 0.003) * eye_weight
	if role.contains("FaceBrow"):
		p.y += (float(settings.brow) - 50) * 0.00013
	var nose_y := lerpf(mouth_y, eye_y, 0.55)
	var nose_weight := exp(-pow(p.x / 0.020, 2) - pow((p.y - nose_y) / 0.024, 2))
	p.y += (float(settings.nose_height) - 45) * 0.00012 * nose_weight
	p.z -= (float(settings.nose_size) - 40) * 0.00010 * nose_weight
	var mouth_weight := exp(-pow(p.x / 0.034, 4) - pow((p.y - mouth_y) / 0.020, 4))
	p.x *= 1.0 + (float(settings.mouth_width) - 45) * 0.004 * mouth_weight
	p.y += absf(p.x) * (float(settings.smile) - 60) * 0.003 * mouth_weight
	var lower := 1.0 - smoothstep(mouth_y, eye_y - 0.02, p.y)
	p.x *= 1.0 + (float(settings.jaw) - 42) * 0.0017 * lower
	p.y -= (float(settings.chin) - 45) * 0.00017 * lower
	p.x *= 1.0 + (float(settings.face_width) - 50) * 0.0018 * face_weight
	p.y += (p.y - eye_y) * (float(settings.face_length) - 50) * 0.0018 * face_weight
	return p

func animate(delta: float, speed: float = 0.0, grounded := true, vertical_speed := 0.0, turn_rate := 0.0, crouch := 0.0, floor_normal := Vector3.UP) -> void:
	motion.advance(delta, speed, grounded, vertical_speed, turn_rate, crouch, floor_normal)

func animate_swim(delta: float, speed: float, depth: float) -> void:
	motion.swim(delta, speed, depth)

func play_combat_pose(kind: String, remaining := -1.0, heading := 0.0) -> void:
	motion.combat.play(kind, remaining, heading)

func clear_combat_pose() -> void:
	motion.combat.clear()
