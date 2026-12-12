extends SceneTree
## Check the geometry actually bound to the playable character, including its LODs.

const EXPECTED := {"Victoria_Rubin": [57856, 89934], "Sendagaya_Shino": [62423, 96786]}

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
	for style in 2:
		var base: String = EXPECTED.keys()[style]
		var expected: Array = EXPECTED[base]
		var scene := (load("res://assets/characters/" + base + ".glb") as PackedScene).instantiate()
		var imported := Vector2i.ZERO
		for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			assert(part.mesh.get_meta("character_detail_version", 0) == 2)
			var part_counts := count_mesh(part.mesh)
			if part.name == &"Face":
				assert(part_counts.y == 12600)
			imported += part_counts
		scene.free()
		# Surfaces left intact by a pass can switch straight to an earlier LOD.
		assert(imported.y == expected[1] and absi(imported.x - expected[0]) < expected[0] / 100, base + str(imported))
		var avatar := MorphAvatar.new()
		root.add_child(avatar)
		var look := MorphAvatar.defaults()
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
		avatar.free()
		var suffix := "shino" if style == 1 else "victoria"
		for path: String in ["res://assets/characters/equipment/" + suffix + ".res", "res://games/cultivation/assets/models/wardrobe_" + suffix + ".res"]:
			var library := load(path) as MeshLibrary
			for id in library.get_item_list():
				var mesh := library.get_item_mesh(id) as ArrayMesh
				assert(mesh.get_meta("character_detail_version", 0) == 2)
				var counts := count_mesh(mesh)
				# The first fallback may already use an older LOD on unchanged fine panels.
				assert(counts.x > 0 and counts.x < counts.y and counts.y + 2 >= counts.x * 1.5, library.get_item_name(id) + str(counts))
				wardrobe_total += counts
				items += 1
		print(base, " LOD / near ", fitted)
	assert(items == 58 and wardrobe_total.y == 1354835, str(wardrobe_total))
	assert(wardrobe_total.x <= 903212 and wardrobe_total.x > 451600, str(wardrobe_total))
	print("CHARACTER_DETAIL_RUNTIME_OK garments=", items, " LOD / near ", wardrobe_total)
	quit()
