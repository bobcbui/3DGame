extends BoneAttachment3D
## One attachment travels with the character. The fitted child keeps its
## original scale, finish and pivot when the weapon is drawn or stowed.

const Armory := preload("res://games/princess/estate_armory.gd")
const Motion := preload("res://scripts/character_motion.gd")
const BACK := "J_Bip_C_Chest"
const HAND := "J_Bip_R_Hand"

var _actor: MorphAvatar
var _model: Node3D
var _bow: Armory.Hand.Bow
var _first_person_layer := 0

func equip(actor: MorphAvatar, id: String, stowed: bool, finish: String, hand_layer := 0) -> void:
	_actor = actor
	name = "RoyalWeaponGrip"
	set_meta("item_id", id)
	set_meta("finish", finish)
	bone_name = BACK if stowed else HAND
	actor.skeleton.add_child(self)
	_model = Armory.model(id, actor)
	Armory.apply_finish(_model, finish)
	if id == "bow": _bow = _model.get_child(0) as Armory.Hand.Bow
	if id == "sword": _first_person_layer = hand_layer
	add_child(_model)
	actor.clothing_fit_changed.connect(_fit_back)
	set_stowed(stowed)

func set_stowed(stowed: bool) -> void:
	bone_name = BACK if stowed else HAND
	# Skeleton updates can run later in the frame. A cast on the very
	# first tick after drawing must already sample the hand, not the back.
	transform = _actor.skeleton.get_bone_global_pose(bone_idx)
	if stowed:
		# A gathering tool may already be using the other attachment.
		var held: BoneAttachment3D = _actor.motion._right_weapon
		if held == self or not is_instance_valid(held) or held.is_queued_for_deletion():
			_actor.motion.set_right_weapon(null)
		if _bow: _bow.stow()
		_fit_back()
	else:
		_model.transform = Motion.RIGHT_WEAPON_GRIP
		if _bow: _bow.hold(_actor)
		_actor.motion.set_right_weapon(self, Vector3.UP, Vector3.ZERO, Vector3.ZERO, get_meta("item_id"))
	var mask := _actor.render_layer | (0 if stowed else _first_person_layer)
	for piece: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		piece.layers = mask
	reset_physics_interpolation()

func _fit_back() -> void:
	if bone_name != BACK or not is_inside_tree(): return
	# +Z is the back in both rigs. The chest sits about 3 cm forward of
	# the hips. Keep the entire silhouette behind the shoulder and waist.
	var depth := (.335 if _actor._wearing_pack() else .18) + .016 * _actor.body_shape.last_shape.z
	var pose := Transform3D(Basis(Vector3.BACK, -.66), Vector3(0., -.03, depth))
	match get_meta("item_id"):
		"sword":
			# The sword pivots at its handle. Leave the hilt over the shoulder.
			pose.basis = Basis(Vector3.BACK, PI + .66)
			pose.origin -= pose.basis.y * .32
		"staff":
			# Center the shaft, keeping the lantern above the shoulder.
			pose.origin -= pose.basis.y * .15
		"bow":
			# The bow's held quarter-turn already puts the string in the back plane.
			pose.origin += pose.basis.x * .028
	_model.transform = pose
