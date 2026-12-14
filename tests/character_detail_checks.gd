extends SceneTree
## Check the geometry actually bound to the playable character, including its LODs.

const TEMPLATES := ["Meadow","Academy","Voyager"]

func _initialize() -> void:
	run.call_deferred()

func count_mesh(mesh: ArrayMesh) -> Vector2i:
	var counts := Vector2i.ZERO
	for surface: Dictionary in mesh.get("_surfaces"):
		var low := int(surface.index_count)
		var lods: Array = surface.get("lods", [])
		if not lods.is_empty():
			var width := 2 if int(surface.vertex_count) <= 65536 else 4
			var largest := 0
			for i in range(1, lods.size(), 2):
				var length: int = lods[i].size() / width
				assert(length < surface.index_count and length % 3 == 0)
				largest = maxi(largest, length)
			low = largest
		counts += Vector2i(low / 3, int(surface.index_count) / 3)
	return counts

func run() -> void:
	var wardrobe_total := Vector2i.ZERO
	var items := 0
	for style in 3:
		var base: String = TEMPLATES[style]
		var scene := (load("res://assets/characters/"+base+".scn") as PackedScene).instantiate()
		var rig := scene.get_node("Skeleton3D") as Skeleton3D
		assert(rig.get_bone_count() >= 80)
		var imported := Vector2i.ZERO
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			check_skin(part.mesh,part.skin,rig)
			var part_counts := count_mesh(part.mesh)
			if part.name == &"Face":
				assert(part_counts.y >= 12000 and part.mesh.get_blend_shape_count()==4)
			imported += part_counts
		scene.free()
		assert(imported.x > 0 and imported.x < imported.y and imported.y < 150000, base + str(imported))
		var avatar := MorphAvatar.new()
		root.add_child(avatar)
		var look := MorphAvatar.Profile.defaults("male" if style==2 else "female")
		if style<2:
			look.outfit_base = style
			look.bangs = style
		look.wardrobe = {"top": "mint_jacket", "pants": "cargo", "shoes": "cream_shoes"}
		avatar.build(look)
		look.face_width = 70.0
		avatar.build(look)
		var fitted := Vector2i.ZERO
		for source in avatar.sources:
			fitted += count_mesh(source.node.mesh)
		assert(fitted == imported, base + str(fitted))
		assert(avatar.expression_face.mesh.get_blend_shape_count() == 4 and avatar.wardrobe_nodes.size() == 3)
		var body_skin: Skin = avatar.sources[0].node.skin
		print(base, " LOD / near ", fitted)
		if style==2:
			avatar.free()
			continue
		var suffix := "shino" if style == 1 else "victoria"
		for path: String in ["res://assets/characters/equipment/" + suffix + ".res", "res://games/cultivation/assets/models/wardrobe_" + suffix + ".res"]:
			var library := load(path) as MeshLibrary
			for id in library.get_item_list():
				var mesh := library.get_item_mesh(id) as ArrayMesh
				check_skin(mesh,body_skin,avatar.skeleton)
				var counts := count_mesh(mesh)
				assert(counts.x > 0 and counts.x <= counts.y,library.get_item_name(id))
				wardrobe_total += counts
				items += 1
		avatar.free()
	assert(items == 58 and wardrobe_total.x < wardrobe_total.y)
	print("CHARACTER_DETAIL_RUNTIME_OK garments=", items, " LOD / near ", wardrobe_total)
	quit()

func check_skin(mesh: ArrayMesh, skin: Skin, rig: Skeleton3D) -> void:
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		assert(bones.size()==vertices.size()*4 and weights.size()==bones.size())
		for j in vertices.size():
			assert(vertices[j].is_finite())
			var total := 0.
			for k in range(j*4,j*4+4):
				assert(bones[k]>=0 and bones[k]<skin.get_bind_count())
				assert(rig.find_bone(skin.get_bind_name(bones[k]))>=0)
				total += weights[k]
			assert(absf(total-1.) < .0002)
