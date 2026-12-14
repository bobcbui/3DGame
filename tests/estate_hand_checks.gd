extends SceneTree

const Hand := preload("res://games/princess/estate_hand.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const Rig := preload("res://scripts/rigged_avatar.gd")

class Session:
	var character: MorphAvatar
	var holstered := true

func _initialize() -> void:
	create_timer(25.0).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	for gender in ["female", "male"]:
		var game := Session.new()
		var data := Rig.defaults()
		data.gender = gender
		game.character = Rig.spawn_in_world(stage, data, 0.0, 2)
		var hand := Hand.new()
		var avatar := game.character
		var bow_span := check_gear_fit(avatar)
		var stowed := BoneAttachment3D.new()
		stowed.bone_name = "J_Bip_C_Chest"
		avatar.skeleton.add_child(stowed)
		var children := avatar.skeleton.get_child_count()
		for id: String in Hand.Craft.NAMES:
			hand.equip(game, id)
			hand.swing(game)
			assert(avatar.motion.combat.kind == Hand.ACTIONS.get(id, "finch"))
			avatar.animate(.12, 0)
			if id.is_empty():
				assert(hand.grip == null)
				continue
			assert(hand.grip.bone_name == "J_Bip_R_Hand" and avatar.motion._right_weapon == hand.grip)
			assert(avatar.skeleton.get_child_count() == children + 1)
			var model: Node3D = hand.grip.get_child(0)
			if id == "bow":
				assert(absf(span(model) - bow_span) < .001)
				check_bow(avatar, model)
			assert(model.position.is_equal_approx(Hand.Motion.RIGHT_WEAPON_GRIP.origin))
			assert(model.basis.y.is_equal_approx(Hand.Motion.RIGHT_WEAPON_GRIP.basis.y))
			var parts := hand.grip.find_children("*", "MeshInstance3D", true, false)
			assert(not parts.is_empty())
			for part: MeshInstance3D in parts:
				assert(part.layers == avatar.render_layer and part.mesh.get_surface_count() > 0)
				assert(part.get_aabb().size.is_finite() and part.get_aabb().get_longest_axis_size() > .01)
			hand.equip(game, id)
			assert(hand.grip.get_child(0) == model)
			avatar.animate(.48, 0)
			assert(avatar.motion.combat.kind.is_empty())
		hand.equip(game, "")
		assert(avatar.motion._right_weapon == null and avatar.skeleton.get_child_count() == children)
		hand.equip(game, "pickaxe")
		game.holstered = false
		stowed.bone_name = "J_Bip_R_Hand"
		avatar.motion.set_right_weapon(stowed)
		hand.equip(game, "axe")
		assert(hand.item.is_empty() and hand.grip == null and avatar.motion._right_weapon == stowed)
		avatar.free()
	print("ESTATE_HAND_OK")
	quit()

func check_bow(actor: MorphAvatar, model: Node3D) -> void:
	var bow := model.get_child(0) as Hand.Bow
	var hand: int = actor.motion.limbs[1].hand
	for speed: float in [0., 6.]:
		for frame in 38: actor.animate(1./60., speed)
		var held := actor.skeleton.get_bone_global_pose(hand) * model.transform
		assert((held * bow.transform).basis.z.normalized().z > .77)
		for yaw: float in [0., -.88, .88]:
			actor.play_combat_pose("bow_release", -1., yaw)
			for frame in 9: actor.animate(1./60., speed)
			bow.sync_pose()
			held = actor.skeleton.get_bone_global_pose(hand) * model.transform
			var pose := held * bow.transform
			var forward := Vector3.FORWARD.rotated(Vector3.UP, yaw * .82)
			var arrow := pose * bow.arrow.transform
			assert(bow.arrow.visible and arrow.basis.y.normalized().dot(forward) > .95)
			assert(pose.basis.z.normalized().dot(forward) < -.95)
			var tail := arrow * (Vector3.DOWN * .222)
			assert((tail - pose.origin).dot(forward) < -.15)
			for line in bow.strings:
				var contact: Vector3 = pose * line.transform * (Vector3.UP * .5)
				assert(contact.distance_to(tail) < .001)
			if yaw == 0. and speed == 0.:
				var finger := actor.skeleton.get_bone_global_pose(actor.motion.limbs[0].finger_joints[1])
				assert(finger.origin.distance_to(tail) < .025)
			actor.animate(.068, speed)
			bow.sync_pose()
			assert(not bow.arrow.visible and bow.arrow.position.is_equal_approx(Hand.Bow.REST + Vector3.FORWARD * .222))
			actor.animate(.4, speed)
			bow.sync_pose()
	bow.stow()
	assert(is_equal_approx(bow.rotation.y, Hand.Bow.HELD) and not bow.arrow.visible)

func span(model: Node3D) -> float:
	var piece := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	return (model.global_transform.affine_inverse() * piece.global_transform * piece.get_aabb()).size.y

func check_gear_fit(avatar: MorphAvatar) -> float:
	# Measure the actual visible base meshes independently of the eye-height estimate.
	var height := 0.
	for source: Dictionary in avatar.sources:
		var piece: MeshInstance3D = source.node
		if piece.is_visible_in_tree():
			var bounds := avatar.skeleton.global_transform.affine_inverse() * piece.global_transform * piece.get_aabb()
			height = maxf(height, bounds.end.y)
	var bow := Armory.model("bow", avatar)
	avatar.skeleton.add_child(bow)
	var bow_span := span(bow)
	assert(absf(bow_span / height - .58) < .01)
	bow.free()
	var staff := Armory.model("staff", avatar)
	avatar.skeleton.add_child(staff)
	staff.transform = Hand.Motion.RIGHT_WEAPON_GRIP
	assert(absf(span(staff) / height - .67) < .01)
	var wrap := (staff.get_child(0) as Node3D).transform * (Vector3.UP * .2845)
	assert(wrap.length() < .001)
	staff.free()
	return bow_span
