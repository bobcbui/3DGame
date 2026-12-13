extends SceneTree
## Comparing must never hold a transient blink for as long as the button is down.
const Profile := preload("res://scripts/character_profile.gd")
const Studio := preload("res://scripts/studio.gd")

func _initialize() -> void:
	_run.call_deferred()

func _eyes(actor: MorphAvatar) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	var face := actor.expression_face
	for shape in face.mesh.get_blend_shape_count():
		values.append(face.get_blend_shape_value(shape))
	return values

func _run() -> void:
	var failures := 0
	for index in 3:
		var editor := (load("res://tests/studio_preview.tscn") as PackedScene).instantiate() as Studio
		editor.managed = true
		editor.editing = true
		editor.save_path = "user://portrait-pose-%d-%d.json" % [OS.get_process_id(), index]
		var base := Profile.defaults("male" if index == 2 else "female")
		base.outfit_base = mini(1, index)
		base.merge(Profile.feature_choice(base.gender, 0, 2), true)
		editor.data = base.duplicate(true)
		root.add_child(editor)
		editor.set_process(false)
		var actor := editor.avatar
		var original := _eyes(actor)
		var change := base.merged(Profile.feature_choice(base.gender, 0, 1), true)
		editor._apply_state(change)
		var new_pose := _eyes(actor)
		assert(original != new_pose)
		for phase in [.0, .04, .09, .15, .23]:
			actor._blink_clock = 1.0
			actor._next_blink = 1.0
			editor._process(phase)
			if phase == .09: assert(_eyes(actor)[0] == 1.)
			var clock := editor.fit_clock
			editor.compare_button.button_down.emit()
			for i in 180: editor._process(1. / 60.)
			assert(editor.comparing and editor.fit_clock == clock and actor.settings == base)
			if _eyes(actor) != original: failures += 1
			editor.compare_button.button_up.emit()
			assert(not editor.comparing and editor.data == change and actor.settings == change)
			if _eyes(actor) != new_pose: failures += 1
			editor._process(.30)
			assert(_eyes(actor) == new_pose)
		assert(editor.undo_stack.size() == 1)
		var blinked := false
		for i in 420:
			editor._process(1. / 60.)
			blinked = blinked or _eyes(actor)[0] == 1.
		assert(blinked)
		editor.free()
		await process_frame
	print("rigs=3 phases=5 held=3s failures=", failures)
	if failures == 0: print("CHARACTER_PORTRAIT_POSE_OK")
	quit(int(failures > 0))
