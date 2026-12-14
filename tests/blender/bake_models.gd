extends SceneTree
## Run once with "capture DIR", process surfaces with rigid_geometry.py, then "pack DIR".

const Starter := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Wish := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const IslandFit := preload("res://games/cultivation/cultivation_costume_fit.gd")
const IslandCostumes := preload("res://games/cultivation/cultivation_wardrobe_data.gd")
const Gear := preload("res://tests/blender/accessory_source.gd")
const Beast := preload("res://tests/blender/beast_source.gd")
const Gun := preload("res://tests/blender/carbine_source.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Fitted := preload("res://tests/blender/fitted_source.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const Blades := preload("res://games/cultivation/cultivation_weapon_view.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const HarborCar := preload("res://tests/blender/harbor_car_source.gd")
const Kart := preload("res://tests/blender/kart_source.gd")
const Bike := preload("res://tests/blender/bike_source.gd")
const Runner := preload("res://tests/blender/runner_source.gd")
const Defense := preload("res://games/defense/defense_board.gd")
const Rules := preload("res://games/defense/defense_rules.gd")
const ISLAND := "res://games/cultivation/assets/models/"
const CLOSET := "res://assets/characters/equipment/"
var stream: FileAccess
var packing: bool
var corners: PackedVector3Array
var surface_id := 0
var mesh_id := 0
var painted_materials := {}
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() in [2, 3] and args[0] in ["capture", "pack"])
	packing = args[0] == "pack"
	corners = FileAccess.get_file_as_bytes(args[1].path_join("chamfer.bin")).to_vector3_array()
	assert(not corners.is_empty())
	stream = FileAccess.open(args[1].path_join("lods.bin" if packing else "surfaces.bin"),
		FileAccess.READ if packing else FileAccess.WRITE)
	assert(stream != null)
	if args.size() == 3:
		assert(args[2] == "harbor_car")
		_harbor_car()
		_finish(args[0])
		return
	var gear := MeshLibrary.new()
	for slot in ["hat", "backpack", "glasses"]:
		for row: Array in Wardrobe.ITEMS[slot]:
			_item(gear, row[0], Gear.mesh(slot, row[0]))
	_save(gear, CLOSET + "accessories.res")
	for style in 2:
		var avatar := Avatar.new()
		var profile := Avatar.defaults()
		profile.outfit_base = style
		profile.bangs = style
		root.add_child(avatar)
		avatar.build(profile)
		var body: Dictionary
		for source: Dictionary in avatar.sources:
			if String(source.node.name).begins_with("Body"):
				body = source
				break
		var garments := MeshLibrary.new()
		for slot in ["top", "pants", "shoes"]:
			for row: Array in Wardrobe.ITEMS[slot]:
				var mesh := Fitted._tailor(avatar.skeleton, body, slot, row[0], row[2], row[3], style == 1)
				_item(garments, row[0], mesh, true)
		_save(garments, CLOSET + ("shino.res" if style else "victoria.res"))
		avatar.free()
	var ornaments := MeshLibrary.new()
	for cosmetic: String in IslandCostumes.ITEMS:
		if cosmetic in IslandFit.Fabric:
			continue
		if Starter.SLOTS.has(cosmetic):
			_item(ornaments, cosmetic, Starter._make_model(cosmetic))
		elif Wish.Cosmetics.ITEMS.has(cosmetic):
			_item(ornaments, cosmetic, Wish._shape(cosmetic))
	_save(ornaments, ISLAND + "ornaments.res")
	var props := MeshLibrary.new()
	for id: String in Props.THINGS + Props.CERAMIC.keys():
		for variant in (3 if id in ["dew", "herb", "sage"] else 1):
			_item(props, "%s_%d" % [id, variant], Props.source_mesh(id, variant))
	_save(props, ISLAND + "props.res")
	var field := MeshLibrary.new()
	for kind in Field.NAMES.size():
		for variant in Field.VARIANTS:
			_item(field, "%s_%d" % [Field.NAMES[kind], variant], Field.source_mesh(kind, variant))
	_save(field, ISLAND + "landscape.res")
	var weapons := MeshLibrary.new()
	for family: String in Blades.PALETTES:
		_item(weapons, family, Blades.source_mesh(family))
	for id: String in Equipment.WEAPONS:
		var weapon := Equipment.weapon(id)
		var palette: Array = weapon.get("palette", [])
		if palette.size() == 2:
			var key := Blades.palette_key(weapon.family, palette)
			if weapons.find_item_by_name(key) == -1:
				_item(weapons, key, Blades.source_mesh(weapon.family, palette))
	_save(weapons, ISLAND + "weapons.res")
	for species in ["wolf", "crane", "stag", "serpent", "golem"]:
		var animal := Beast.make(species, args[1])
		_bake_scene(animal, ISLAND + species + ".scn", false)
	var gun := Gun.new()
	gun.name = "TrainingCarbine"
	gun.build()
	gun.set_script(preload("res://games/shooter/shooter_weapon_model.gd"))
	_bake_scene(gun, "res://games/shooter/assets/models/carbine.scn", true)
	_vehicles()
	_course_and_defense()
	_finish(args[0])

func _finish(mode: String) -> void:
	if packing and stream.get_position() != stream.get_length():
		failed = true
		push_error("Unused Blender surfaces")
	stream.close()
	print("MODEL_BAKE ", mode, " surfaces=", surface_id, " success=", not failed)
	quit(1 if failed else 0)

func _harbor_car() -> void:
	var car := HarborCar.new()
	car.name = "CarBody"
	car.build(Color.WHITE)
	_name_parts(car.front_wheels, "Steer")
	_name_parts(car.rollers, "Roll")
	_name_parts(car.brake_lamps, "Brake")
	car.set_script(null)
	_bake_scene(car, "res://games/harbor/assets/models/car.scn", true)

func _vehicles() -> void:
	_harbor_car()
	var kart := Kart.new()
	kart.name = "KartBody"
	kart.build(Color.WHITE)
	_name_parts(kart.front, "Steer")
	_name_parts(kart.wheels, "Roll")
	_name_parts(kart.jets, "Jet")
	kart.set_script(null)
	_bake_scene(kart, "res://games/racing/assets/models/kart.scn", true)
	var bike := Bike.new()
	for i in 3:
		_bake_scene(bike.bike(i), "res://games/courier/assets/models/bike%d.scn" % i, false)
	_bake_scene(bike.cargo_model(), "res://games/courier/assets/models/cargo.scn", false)
	bike.free()

func _name_parts(parts: Array, prefix: String) -> void:
	for i in parts.size():
		var node: Node3D = parts[i]
		node.name = "%s%d" % [prefix, i]
		if node is MeshInstance3D:
			node.set_meta("keep_separate", true)

func _course_and_defense() -> void:
	var course := MeshLibrary.new()
	var shapes := Runner.shapes()
	for label: String in shapes:
		_item(course, label, shapes[label])
	_save(course, "res://games/runner/assets/models/course.res")
	var board := Defense.new()
	var units := MeshLibrary.new()
	for kind: String in Rules.TRAPS:
		var tint: Color = Rules.TRAPS[kind].color
		for tier in range(1, 4):
			_unit(units, "%s_%d_%s" % [kind, tier, tint.to_html()], board.source_trap(kind, 0, tint, tier))
	for spec: Dictionary in Rules.ENEMIES.values():
		_unit(units, spec.color.to_html(), board.source_enemy(spec.color, 1.0))
	board.free()
	_save(units, "res://games/defense/assets/models/units.res")

func _unit(lib: MeshLibrary, label: String, model: Node3D) -> void:
	_merge(model, model, false)
	var id := lib.get_last_unused_item_id()
	lib.create_item(id)
	lib.set_item_name(id, label)
	lib.set_item_mesh(id, model.get_node("Geometry").mesh)
	model.free()

func _save(resource: Resource, path: String) -> void:
	if not packing:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if ResourceSaver.save(resource, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Could not save " + path)
		failed = true

func _item(lib: MeshLibrary, label: String, mesh: ArrayMesh, skinned := false) -> void:
	var id := lib.get_last_unused_item_id()
	lib.create_item(id)
	lib.set_item_name(id, label)
	# A fitted garment keeps the exact skin weights and textile shader UV2.
	lib.set_item_mesh(id, mesh if skinned else _optimized(mesh))

func _optimized(source: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.resource_name = source.resource_name
	mesh_id += 1
	for i in source.get_surface_count():
		var tool := SurfaceTool.new()
		tool.create_from(source, i)
		tool.deindex()
		tool.index()
		tool.optimize_indices_for_cache()
		var arrays := tool.commit_to_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var levels := {}
		# Index and position checksum rejects a stale or out-of-order bake.
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var key := hash([points, indices, normals]) & 0xffffffff
		var paint := source.surface_get_material(i)
		if packing:
			assert(stream.get_position() < stream.get_length() and stream.get_32() == key, "Stale Blender mesh stream")
			var shade := stream.get_buffer(points.size())
			_apply_contact(arrays, paint, shade)
			paint = _painted(paint)
			for n in stream.get_32():
				var error := stream.get_float()
				levels[error] = stream.get_buffer(4 * stream.get_32()).to_int32_array()
		else:
			stream.store_32(mesh_id)
			stream.store_32(key)
			stream.store_32(points.size())
			stream.store_32(indices.size())
			stream.store_buffer(points.to_byte_array())
			stream.store_buffer(indices.to_byte_array())
			stream.store_buffer(normals.to_byte_array())
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels)
		result.surface_set_material(i, paint)
		surface_id += 1
	if packing and (source.resource_name.begins_with("StoneCluster_") or source.resource_name == "Golem"):
		# The rock strata deliberately split vertices at paint and normal seams.
		# Simplify the fitted, painted surface with the importer's attribute-aware reducer.
		var stone := ImporterMesh.new()
		for i in result.get_surface_count():
			stone.add_surface(Mesh.PRIMITIVE_TRIANGLES, result.surface_get_arrays(i), [], {}, result.surface_get_material(i))
		stone.generate_lods(55.0, 0.2, [])
		result = stone.get_mesh()
		result.resource_name = source.resource_name
	return result

func _apply_contact(arrays: Array, paint: Material, shading: PackedByteArray) -> void:
	var colors := PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] != null and (not paint is StandardMaterial3D or paint.vertex_color_use_as_albedo):
		colors = arrays[Mesh.ARRAY_COLOR]
	else:
		colors.resize(shading.size())
		colors.fill(Color.WHITE)
	for i in colors.size():
		var k := shading[i] / 255.0
		if paint is StandardMaterial3D and paint.vertex_color_is_srgb:
			k = pow(k, 1.0 / 2.2)
		var c := colors[i]
		colors[i] = Color(c.r*k, c.g*lerpf(k, 1.0, 0.03), c.b*lerpf(k, 1.0, 0.10), c.a)
	arrays[Mesh.ARRAY_COLOR] = colors

func _painted(source: Material) -> Material:
	if not source is StandardMaterial3D or source.vertex_color_use_as_albedo:
		return source
	if not painted_materials.has(source):
		var paint := source.duplicate() as StandardMaterial3D
		paint.resource_name = source.resource_name
		paint.vertex_color_use_as_albedo = true
		painted_materials[source] = paint
	return painted_materials[source]

func _bake_scene(node: Node3D, path: String, chamfer: bool) -> void:
	_merge(node, node, chamfer)
	var scene := PackedScene.new()
	assert(scene.pack(node) == OK)
	_save(scene, path)
	node.free()

func _merge(parent: Node3D, owner_node: Node3D, chamfer: bool) -> void:
	var groups := {}
	var shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node3D in parent.get_children():
		if not child is MeshInstance3D:
			child.owner = owner_node
			_merge(child, owner_node, chamfer)
			continue
		var part := child as MeshInstance3D
		if part.has_meta("keep_separate"):
			part.remove_meta("keep_separate")
			part.owner = owner_node
			continue
		for attachment: Node3D in part.get_children():
			var local := part.transform * attachment.transform
			part.remove_child(attachment)
			parent.add_child(attachment)
			attachment.transform = local
			attachment.owner = owner_node
		shadows = part.cast_shadow
		var normal_basis := part.basis.inverse().transposed()
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i)
			var arrays := part.mesh.surface_get_arrays(i)
			var rounded := chamfer and part.mesh is BoxMesh
			# SurfaceTool fixes its attribute layout when the first vertex is written.
			var layout := [paint, not rounded and arrays[Mesh.ARRAY_TEX_UV] != null,
				not rounded and arrays[Mesh.ARRAY_COLOR] != null]
			if not groups.has(layout):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.set_material(paint)
				groups[layout] = surface
			var builder: SurfaceTool = groups[layout]
			if rounded:
				_rounded_box(builder, part)
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array
			if arrays[Mesh.ARRAY_INDEX] != null:
				indices = arrays[Mesh.ARRAY_INDEX]
			else:
				indices = PackedInt32Array(range(vertices.size()))
			for start in range(0, indices.size(), 3):
				var a := vertices[indices[start]]
				var face := (vertices[indices[start + 2]] - a).cross(vertices[indices[start + 1]] - a).normalized()
				for corner in 3:
					var v := indices[start + corner]
					var normal: Vector3 = face if arrays[Mesh.ARRAY_NORMAL] == null else arrays[Mesh.ARRAY_NORMAL][v]
					if arrays[Mesh.ARRAY_TEX_UV] != null:
						builder.set_uv(arrays[Mesh.ARRAY_TEX_UV][v])
					if arrays[Mesh.ARRAY_COLOR] != null:
						builder.set_color(arrays[Mesh.ARRAY_COLOR][v])
					builder.set_normal((normal_basis * normal).normalized())
					builder.add_vertex(part.transform * vertices[v])
		part.free()
	if not groups.is_empty():
		var joined := ArrayMesh.new()
		if parent == owner_node and parent.name == &"Golem":
			joined.resource_name = "Golem"
		for surface: SurfaceTool in groups.values():
			surface.commit(joined)
		var visual := MeshInstance3D.new()
		visual.name = "Geometry"
		visual.cast_shadow = shadows
		visual.mesh = _optimized(joined)
		parent.add_child(visual)
		visual.owner = owner_node

func _rounded_box(surface: SurfaceTool, part: MeshInstance3D) -> void:
	var size: Vector3 = part.mesh.size
	var radius := minf(0.0025, size[size.min_axis_index()] * 0.18)
	for i in range(0, corners.size(), 3):
		var face := PackedVector3Array()
		for j in 3:
			var v := corners[i + j]
			var corner := v.sign() * 0.5
			face.append(part.transform * (corner * size + (v - corner) * (radius / 0.1)))
		var n := (face[2] - face[0]).cross(face[1] - face[0]).normalized()
		for p in face:
			surface.set_normal(n)
			surface.add_vertex(p)
