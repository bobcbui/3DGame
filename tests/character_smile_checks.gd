extends SceneTree
## Check the projected mouth corners on the studio rig and preserve the
## previous choice exactly through save, reselect, undo and redo.
const Profile := preload("res://scripts/character_profile.gd")
const Studio := preload("res://scripts/studio.gd")

func _initialize() -> void:
	_run.call_deferred()

func _rise(actor: MorphAvatar) -> float:
	for part in actor.sources:
		if part.node != actor.expression_face: continue
		for i in part.roles.size():
			if not part.roles[i].ends_with("_SKIN"): continue
			var face := actor.expression_face.mesh.surface_get_arrays(i)
			var uv: PackedVector2Array = face[Mesh.ARRAY_TEX_UV]
			var points: PackedVector3Array = face[Mesh.ARRAY_VERTEX]
			var height := PackedFloat32Array()
			for x in [.45, .50, .55]:
				var target := Vector2(x, .754)
				var distance := INF
				var y := 0.
				for k in uv.size():
					var gap := target.distance_squared_to(uv[k])
					if gap < distance:
						distance = gap
						y = points[k].y
				height.append(y)
			return (height[0] + height[2]) * .5 - height[1]
	return NAN

func _run() -> void:
	for style in 3:
		var studio := (load("res://tests/studio_preview.tscn") as PackedScene).instantiate() as Studio
		studio.managed = true
		studio.editing = true
		studio.save_path = "user://smile-%d-%d.json" % [OS.get_process_id(), style]
		var look := Profile.defaults("male" if style == 2 else "female")
		look.outfit_base = mini(style, 1)
		look.merge(Profile.PREVIOUS_SMILE, true)
		studio.data = look.duplicate(true)
		root.add_child(studio)
		studio.set_process(false)
		studio._select_category(Studio.Pane.FEATURES)
		var soft := studio.parameters.find_child("Feature2_1", true, false) as Button
		var neutral := studio.parameters.find_child("Feature2_0", true, false) as Button
		assert(soft.get_meta("active") and studio.data == look)
		var earlier := _rise(studio.avatar)
		soft.pressed.emit()
		assert(studio.undo_stack.is_empty() and studio.data == look)
		neutral.pressed.emit()
		var resting := _rise(studio.avatar)
		soft.pressed.emit()
		var lifted := _rise(studio.avatar)
		print("rig=", style, " edge rise mm=", (lifted - resting) * 1000.)
		assert(lifted > earlier and lifted - resting > .0007 and lifted - resting < .002)
		assert(studio.data.smile == Profile.SOFT_SMILE.smile)
		studio._undo()
		studio._undo()
		assert(studio.data == look and soft.get_meta("active"))
		soft.pressed.emit()
		assert(studio.redo_stack.size() == 2)
		studio._redo()
		studio._redo()
		assert(studio.data.smile == Profile.SOFT_SMILE.smile and is_equal_approx(_rise(studio.avatar), lifted))
		assert(studio._save_character() and Profile.read(studio.save_path) == studio.data)
		DirAccess.remove_absolute(studio.save_path)
		studio.free()
		await process_frame
	print("CHARACTER_SMILE_OK")
	quit()
