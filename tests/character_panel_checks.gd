extends SceneTree
## Isolate control invalidation from mesh generation and renderer warmup.
const Profile := preload("res://scripts/character_profile.gd")
const Studio := preload("res://scripts/studio.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var studio := (load("res://tests/studio_preview.tscn") as PackedScene).instantiate() as Studio
	studio.managed = true
	studio.editing = true
	studio.save_path = "user://panel-%d.json" % OS.get_process_id()
	root.add_child(studio)
	studio.set_process(false)
	await process_frame
	for gender: String in Profile.GENDERS:
		studio._set_gender(gender)
		var original := studio.data.duplicate(true)
		for pane in [Studio.Pane.FACE, Studio.Pane.FEATURES, Studio.Pane.BODY, Studio.Pane.COLORS, Studio.Pane.HAIR]:
			studio._select_category(pane)
			await process_frame
			var elapsed: Array[int] = []
			var rebuilt := 0
			for step in 48:
				var selection := {}
				match pane:
					Studio.Pane.FACE: selection = Profile.face_choice(gender, step % 6)
					Studio.Pane.FEATURES: selection = Profile.feature_choice(gender, (step / 4) % 4, step % 4)
					Studio.Pane.BODY: selection = Profile.build_choice(gender, step % 5)
					Studio.Pane.COLORS: selection = {"eye_color":studio.EYE_COLORS[step % 6]}
					Studio.Pane.HAIR: selection = Profile.hair_choice(gender, step % 20)
				studio.data.merge(selection, true)
				var old := studio.parameters
				var start := Time.get_ticks_usec()
				studio._rebuild_parameters()
				elapsed.append(Time.get_ticks_usec() - start)
				if old != studio.parameters: rebuilt += 1
				var active := 0
				var expected: int = {Studio.Pane.FACE:1, Studio.Pane.FEATURES:4, Studio.Pane.BODY:2}.get(pane, 0)
				for item: Button in studio._panel_choices[pane]:
					if item.get_meta("active"):
						var keys: Array = Profile.SHAPE_KEYS if pane == Studio.Pane.FACE else []
						assert(studio._matches(studio._panel_choices[pane][item], keys))
						active += 1
				if pane == Studio.Pane.HAIR:
					var card := studio.parameters.find_child("HairChoice%d" % studio.data.hair_style, true, false)
					assert(card.visible and card.get_meta("active"))
				elif pane == Studio.Pane.COLORS:
					var chosen := 0
					for swatch: Button in studio._panel_swatches[pane]:
						var option: Array = studio._panel_swatches[pane][swatch]
						if option[0] == "eye_color" and swatch.icon:
							assert(option[1].is_equal_approx(Color(studio.data.eye_color)))
							chosen += 1
					assert(chosen == 1)
				else:
					assert(active == expected)
				if step % 8 == 7: await process_frame
			assert(rebuilt == 0, "Editing must preserve panel nodes and their signal bindings")
			elapsed.sort()
			print(gender, " ", Studio.CATEGORIES[pane][1], " replacements=", rebuilt,
					" us p50=", elapsed[24], " p95=", elapsed[45])
			studio.data = original.duplicate(true)
	studio.free()
	await process_frame
	print("CHARACTER_PANEL_OK")
	quit()
