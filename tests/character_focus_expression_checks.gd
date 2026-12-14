extends SceneTree
## Combat focus may layer a subtle authored expression, while blinks close
## completely and the selected facial preset is restored at rest.
const Profile = preload("res://scripts/character_profile.gd")
const Avatar = preload("res://scripts/rigged_avatar.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	for gender in ["female", "male"]:
		var actor := Avatar.new()
		root.add_child(actor)
		var face := Profile.defaults(gender)
		face.eyelid_open = 80.0
		face.brow_arch = 70.0
		actor.build(Profile.validate(face))
		assert(actor.expression_face != null)
		assert(actor.expression_face.mesh.get_blend_shape_count() >= 4)
		var authored := _expression(actor)
		actor._next_blink = 1.0
		actor._blink_clock = 1.0
		actor.motion.focus = 0.8
		actor._apply_expression()
		var focused := _expression(actor)
		assert(focused[0] > authored[0], "focus should raise the eyelids slightly")
		assert(focused[1] < authored[1], "focus should reduce the open-eye shape")
		assert(focused[2] != authored[2] or focused[3] != authored[3], "focus should adjust brows")
		actor._advance_blink(0.08)
		assert(is_equal_approx(actor.expression_face.get_blend_shape_value(0), 1.0), "blink must fully close during focused stance")
		actor.motion.focus = 0.0
		actor._advance_blink(0.32)
		var restored := _expression(actor)
		for i in authored.size():
			assert(is_equal_approx(restored[i], authored[i]), "saved face must restore after combat focus")
		actor.free()
		await process_frame
	print("CHARACTER_FOCUS_EXPRESSION_OK")
	quit()
func _expression(actor: Avatar) -> Array[float]:
	var values: Array[float] = []
	for i in 4:
		values.append(actor.expression_face.get_blend_shape_value(i))
	return values
