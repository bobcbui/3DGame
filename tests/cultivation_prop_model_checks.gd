extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const OathView := preload("res://games/cultivation/cultivation_oath_view.gd")
const Weapons := preload("res://games/cultivation/cultivation_weapon_view.gd")

var fixture := "user://island_props_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(32.0).timeout.connect(func():
		_clean()
		push_error("Island prop checks did not complete")
		quit(1))
	call_deferred("_check")

func _check() -> void:
	_check_meshes()
	var game := Session.new()
	game.profile_path = fixture
	game.character_data = Profile.defaults()
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await process_frame
	var world := game.landscape
	var guide: MorphAvatar = world.guide
	assert(guide.settings == Profile.seeded_character("guide", Data.GUIDE_APPEARANCE))
	assert(guide.skeleton.get_node("MountainHat") is BoneAttachment3D)
	assert(guide.skeleton.get_node("WardrobeNightRobe") is BoneAttachment3D)
	assert(world.actors.ferry.skeleton.get_node("ReedHat") is BoneAttachment3D)
	assert(world.actors.forge.skeleton.get_node("ForgeHammer") is BoneAttachment3D)
	for index in world.herbs.size():
		var plant := world.herbs[index].get_node("DewModel") as MeshInstance3D
		assert(plant.mesh == Props.mesh("dew", index) and plant.is_visible_in_tree())
	world.sync_progress(game.progress.stage, [0])
	assert(not world.herbs[0].visible and world.herbs[1].visible)
	world.sync_progress(game.progress.stage, [])
	assert(world.herbs[0].visible)

	game.journal.open_page("bag")
	_press(game.journal, "BagItem_pill")
	_check_preview(game.journal, "pill", Props.mesh("pill"))
	game.journal.close_page()
	game.journal.open_shop("forge")
	_press(game.journal, "ShopSelect_red_spear")
	var weapon := Data.Equipment.weapon("red_spear")
	var spear := Weapons.model(weapon.family, weapon.get("palette", []))
	_check_preview(game.journal, "red_spear", spear)
	var rig := game.character.skeleton
	var finger := rig.find_bone("J_Bip_R_Index2")
	var relaxed := rig.get_bone_pose_rotation(finger)
	var held := Weapons.equip(game.character, weapon)
	var spear_model := held.get_node("WeaponModel") as MeshInstance3D
	assert(spear_model.mesh == spear and held.bone_name == "J_Bip_R_Hand")
	await process_frame
	var hand := rig.global_transform * rig.get_bone_global_pose(held.bone_idx)
	var palm := hand.affine_inverse() * spear_model.to_global(Vector3.UP * Weapons.SPEAR_GRIP_HEIGHT)
	assert(palm.distance_to(Vector3(0.073, -0.022, 0.003)) < 0.002)
	assert(rig.get_bone_pose_rotation(finger).angle_to(relaxed) > 0.5)
	held.queue_free()
	assert(Weapons.equip(game.character, Data.Equipment.UNARMED) == null)
	assert(rig.get_bone_pose_rotation(finger).angle_to(relaxed) < 0.05)
	_clean()
	print("MORPH_ISLAND_PROP_MODELS_OK: cached items, harvesting visuals, NPC rigs, chest states, bag and shop previews, weapon attachment")
	quit()

func _check_meshes() -> void:
	for id: String in Props.THINGS + Props.CERAMIC.keys():
		var model := Props.mesh(id)
		assert(model == Props.mesh(id) and model.get_aabb().get_volume() > 0.0)
		var vertices := 0
		for surface in model.get_surface_count():
			vertices += model.surface_get_array_len(surface)
		assert(vertices > 0 and vertices < 4000, id)
	var silhouettes := {}
	for family: String in Weapons.PALETTES:
		var weapon := Weapons.model(family)
		assert(weapon == Weapons.model(family) and not silhouettes.has(weapon.get_aabb()))
		silhouettes[weapon.get_aabb()] = true
	var chest := OathView.create_reward_chest(false)
	assert((chest.get_node("TrialChestModel") as MeshInstance3D).mesh == Props.mesh("trial_chest"))
	assert(chest.get_node("ChestSeal").visible and not chest.get_node("ChestGlow").visible)
	OathView.set_reward_chest_ready(chest, true)
	assert(not chest.get_node("ChestSeal").visible and chest.get_node("ChestGlow").visible)
	chest.free()

func _check_preview(journal: Control, id: String, model: ArrayMesh) -> void:
	var preview := journal.find_child("ItemModelPreview", true, false) as PanelContainer
	assert(preview != null and preview.get_meta("prop_id") == id)
	assert((preview.find_child("DisplayMesh", true, false) as MeshInstance3D).mesh == model)

func _press(screen: Node, name: String) -> void:
	var button := screen.find_child(name, true, false) as Button
	assert(button != null and button.is_visible_in_tree())
	button.pressed.emit()

func _clean() -> void:
	for suffix in [".json", ".cultivation.json", ".cultivation.settings.cfg"]:
		DirAccess.remove_absolute(fixture.get_basename() + suffix)
