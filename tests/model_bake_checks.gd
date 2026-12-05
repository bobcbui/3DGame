extends SceneTree

const Kart := preload("res://games/racing/racing_kart.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const GunSource := preload("res://tests/blender/carbine_source.gd")
const Weapon := preload("res://games/shooter/shooter_weapon_model.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const BeastCoat := preload("res://games/cultivation/assets/beast_coat.gdshader")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var first := Kart.new()
	var second := Kart.new()
	root.add_child(first)
	root.add_child(second)
	first.build(Color.CORAL)
	second.build(Color.TEAL)
	assert(first.front.size() == 2 and first.wheels.size() == 4 and first.jets.size() == 2)
	var a := first.get_node("KartBody/Geometry") as MeshInstance3D
	var b := second.get_node("KartBody/Geometry") as MeshInstance3D
	assert(a.mesh == b.mesh)
	var paint_found := false
	for i in a.mesh.get_surface_count():
		if a.mesh.surface_get_material(i).resource_name == "BodyPaint":
			assert(a.get_active_material(i).albedo_color == Color.CORAL)
			assert(b.get_active_material(i).albedo_color == Color.TEAL)
			paint_found = true
	assert(paint_found)
	first.step(0.1, 4, 1, false, true)
	assert(first.jets[0].visible and not second.jets[0].visible)
	var car := Car.new()
	root.add_child(car)
	car.build(Color.WHITE)
	assert(car.front_wheels.size() == 2 and car.rollers.size() == 4 and car.brake_lamps.size() == 2)
	var source := GunSource.new()
	source.build()
	var gun := (load("res://games/shooter/assets/models/carbine.scn") as PackedScene).instantiate() as Weapon
	root.add_child(gun)
	var original_parts := source.find_children("*", "MeshInstance3D", true, false).size()
	var parts := gun.find_children("*", "MeshInstance3D", true, false).size()
	assert(parts == 4 and original_parts > 50)
	for label in ["TriggerGrip", "SupportGrip", "Muzzle", "Sight", "Carbine/Magazine/MagazineGrip"]:
		var before := source.get_node(label) as Marker3D
		var after := gun.get_node(label) as Marker3D
		assert(after.transform == before.transform)
	gun.set_flash(true)
	assert(gun.get_node("Muzzle/MuzzleFlash").visible)
	gun.set_magazine_pose(Vector3.DOWN * 0.1, Vector3.ZERO, false)
	assert(not gun.get_node("Carbine/Magazine").visible)
	source.free()
	for actor in [first, second, car, gun]:
		actor.free()
	_check_beasts()
	_check_landmark_paint()
	_check_garment_palette()
	print("MORPH_MODEL_BAKE_OK carbine mesh nodes ", original_parts, " -> ", parts, ", independent paint and pivots")
	quit()

func _check_garment_palette() -> void:
	for rig in ["victoria", "shino"]:
		var library := load("res://assets/characters/equipment/%s.res" % rig) as MeshLibrary
		for slot in ["top", "pants", "shoes"]:
			for definition: Array in Wardrobe.ITEMS[slot]:
				var item := Wardrobe.for_style(definition, int(rig == "shino"))
				var id := library.find_item_by_name(item[0])
				assert(id >= 0, "%s: %s" % [rig, item[0]])
				var mesh := library.get_item_mesh(id)
				for i in mesh.get_surface_count():
					var material := mesh.surface_get_material(i) as ShaderMaterial
					assert(material.get_shader_parameter("dye").is_equal_approx(item[2]), item[0])
					assert(material.get_shader_parameter("trim").is_equal_approx(item[3]), item[0])

func _check_landmark_paint() -> void:
	# A missing COLOR_0 material flag makes an entire landmark render white.
	for id: String in ["cultivation/assets/models/qinglan_gate", "defense/assets/models/maple",
			"runner/assets/models/processional_arch", "courier/assets/models/market_crates"]:
		var scene := load("res://games/%s.glb" % id) as PackedScene
		var model := scene.instantiate()
		var parts := model.find_children("*", "MeshInstance3D", true, false)
		assert(not parts.is_empty(), id)
		for part: MeshInstance3D in parts:
			for surface in part.mesh.get_surface_count():
				var material := part.get_active_material(surface) as StandardMaterial3D
				assert((part.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR, id)
				assert(material.vertex_color_use_as_albedo, id)
		model.free()

func _check_beasts() -> void:
	for species: String in ["stag", "wolf", "serpent", "crane"]:
		var scene := load("res://games/cultivation/assets/models/%s.scn" % species) as PackedScene
		var animal := scene.instantiate()
		var painted_surfaces := 0
		for part: MeshInstance3D in animal.find_children("*", "MeshInstance3D", true, false):
			for i in part.mesh.get_surface_count():
				var paint := part.mesh.surface_get_material(i) as ShaderMaterial
				if paint != null and paint.shader == BeastCoat:
					var format := (part.mesh as ArrayMesh).surface_get_format(i)
					assert(format & Mesh.ARRAY_FORMAT_COLOR and format & Mesh.ARRAY_FORMAT_TEX_UV)
					painted_surfaces += 1
		assert(painted_surfaces > 0, species + " needs painted coat geometry")
		animal.free()

	for realm: String in ["frost", "thunder"]:
		var spirit := Enemy.new()
		spirit.behavior = realm
		root.add_child(spirit)
		var geometry := spirit.body.get_child(0).get_node("Geometry") as MeshInstance3D
		var rune_found := false
		for i in geometry.mesh.get_surface_count():
			var material := geometry.get_active_material(i) as StandardMaterial3D
			if material != null and material.emission_enabled:
				rune_found = true
				assert(material.emission == Enemy.COLORS[realm])
		assert(rune_found, "Stone spirit needs a luminous heart")
		spirit.free()
