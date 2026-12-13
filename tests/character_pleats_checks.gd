extends SceneTree
## Preserve the pleated hem while changing body, outfit and gait in place.
const Profile := preload("res://scripts/character_profile.gd")
const Hybrid := preload("res://engine/character/hybrid_rig.gd")
var samples := 0

func _initialize() -> void:
	create_timer(15.).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var actor := Hybrid.new()
	root.add_child(actor)
	var profile := Profile.defaults("female")
	profile.outfit_base = 1
	for gear in [{}, {"top": "mint_jacket"}, {"pants": "cargo"}, {}]:
		profile.wardrobe = gear
		actor.build(Profile.validate(profile))
		assert(actor.motion.pleated_skirt == not gear.has("pants"))
		_check_materials(actor, true)
		await process_frame
	for turn in [0., -3., 3.]:
		_stride(actor, turn)
	profile.outfit_base = 0
	actor.build(Profile.validate(profile))
	assert(not actor.motion.pleated_skirt)
	_check_materials(actor, false)
	actor.build(Profile.defaults("male"))
	assert(not actor.motion.pleated_skirt)
	_check_materials(actor, false)
	print("CHARACTER_PLEATS_OK panels=", samples)
	quit()

func _check_materials(actor: MorphAvatar, shino: bool) -> void:
	var layers := 0
	for source in actor.sources:
		for i in source.roles.size():
			var paint: ShaderMaterial = source.materials[i]
			if not paint: continue
			var pleat := shino and String(source.roles[i]).contains("_Bottoms_")
			for layer: ShaderMaterial in [paint, paint.next_pass]:
				if not layer: continue
				assert((layer.get_shader_parameter("pleated_short_skirt") == true) == pleat)
				if pleat: layers += 1
	if shino: assert(layers >= 2)

func _stride(actor: MorphAvatar, turn: float) -> void:
	var rig := actor.skeleton
	var m = actor.motion
	var lifted := {}
	for frame in 120:
		m.advance(1. / 60., 6.75, true, 0., turn)
		for panel in m.skirt_panels:
			var space := rig.get_bone_global_pose(m.pelvis).affine_inverse() * rig.get_bone_global_pose(panel.parent)
			var pitch := rig.get_bone_pose_rotation(panel.thigh).get_euler().x
			m.pleated_skirt = false
			m._pose_skirt(panel, 0., 1.)
			var base := rig.get_bone_pose_position(panel.bone)
			m.pleated_skirt = true
			m._pose_skirt(panel, 0., 1.)
			var offset := space.basis * (rig.get_bone_pose_position(panel.bone) - base)
			assert(absf(offset.y) < .0001)
			if panel.section == "Front" or pitch >= -.22:
				assert(offset.length() < .0001)
			elif pitch < -.605:
				if panel.section == "Back":
					assert(offset.z > .041 and offset.z < .046)
				else:
					assert(-offset.x * panel.side > .007)
				lifted[panel.bone] = true
			samples += 1
	assert(lifted.size() >= 4)
