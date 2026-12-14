extends SceneTree
## Standalone process so no creator or other avatar pins the donor textures.
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const BASE := "res://assets/characters/Meadow.scn"
const DONOR := "res://assets/characters/Academy.scn"

func _initialize() -> void:
	create_timer(30., true, false, true).timeout.connect(quit.bind(1))
	_check.call_deferred()

func _check() -> void:
	var avatar := Avatar.new()
	root.add_child(avatar)
	var original := Profile.defaults()
	var straight := original.merged({"bangs":1, "hair_style":1}, true)
	avatar.build(original)
	var base: PackedScene = Avatar.model_scenes[BASE]
	var base_hair := avatar.model.find_child("Hair001", true, false) as MeshInstance3D
	assert(base_hair.visible and not Avatar.model_scenes.has(DONOR))

	# Hold one local reference to reproduce the previous retained state.
	# Weak probes for the other meshes and textures never keep them alive.
	var donor := load(DONOR) as PackedScene
	var scene_probe: WeakRef = weakref(donor)
	var probes := _inspect(donor)
	avatar.build(straight)
	var alternate := avatar.skeleton.get_node("Hair001Alternate") as MeshInstance3D
	var template: Mesh = Avatar._hair_templates[1].mesh
	assert(template == probes.hair.get_ref())
	assert(alternate.skin.get_bind_bone(0) == avatar.skeleton.find_bone("J_Bip_C_Head"))
	assert(not base_hair.visible and alternate.visible)
	await process_frame
	var held := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	donor = null
	await process_frame
	await process_frame
	var released := held - int(Performance.get_monitor(Performance.MEMORY_STATIC))
	assert(not Avatar.model_scenes.has(DONOR) and not scene_probe.get_ref())
	assert(not probes.body.get_ref() and not probes.face.get_ref())
	for texture: WeakRef in probes.unused.values():
		assert(not texture.get_ref())
	assert(probes.unused.is_empty(), "Procedural surfaces must not load source atlases")
	var shape := _check_hair(alternate, template)

	avatar.build(original)
	assert(base_hair.visible and not alternate.visible)
	avatar.build(straight)
	assert(_check_hair(alternate, template) == shape)
	var other := Avatar.new()
	root.add_child(other)
	other.build(straight)
	var copy := other.skeleton.get_node("Hair001Alternate") as MeshInstance3D
	assert(Avatar._hair_templates[1].mesh == template and _check_hair(copy, template) == shape)
	assert(copy.get_active_material(0) != alternate.get_active_material(0))
	assert(not ResourceLoader.has_cached(DONOR))

	# Request the complete second body. Its alternate hair now comes from
	# the first avatar's still-live scene, which must stay reusable.
	other.build(original.merged({"outfit_base":1}, true))
	assert(Avatar.model_scenes.has(DONOR) and Avatar.model_scenes[BASE] == base)
	var borrowed: Mesh = Avatar._hair_templates[0].mesh
	var primary := base.instantiate()
	assert((primary.find_child("Hair001", true, false) as MeshInstance3D).mesh == borrowed)
	primary.free()
	other.free()
	avatar.free()
	print("ALTERNATE_HAIR_CACHE_OK donor_scenes_freed=1 meshes_freed=2 textures_freed=",
		probes.unused.size(), " static_delta_bytes=", released)
	quit()

func _inspect(scene: PackedScene) -> Dictionary:
	var instance := scene.instantiate()
	var probes := {"unused":{}}
	for part: MeshInstance3D in instance.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"Hair001":
			probes.hair = weakref(part.mesh)
			continue
		probes[String(part.name).to_lower()] = weakref(part.mesh)
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i) as StandardMaterial3D
			if material and material.albedo_texture:
				var tex := material.albedo_texture
				probes.unused[tex.resource_path] = weakref(tex)
	instance.free()
	return probes

func _check_hair(part: MeshInstance3D, template: Mesh) -> int:
	assert(part.visible and part.mesh.get_surface_count() == template.get_surface_count())
	for i in template.get_surface_count():
		var source := template.surface_get_material(i) as StandardMaterial3D
		var paint := part.get_active_material(i) as ShaderMaterial
		assert(paint and paint.get_shader_parameter("hair_material"))
		assert(paint.get_shader_parameter("albedo_tex") == source.albedo_texture)
	return hash(part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
