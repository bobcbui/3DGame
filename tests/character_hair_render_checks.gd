extends "res://tests/character_portrait_render_checks.gd"
## Compare each fringe against itself with sheen turned down, keeping the same
## pose. A painted highlight should cross adjacent cards without a white stripe.

func _run() -> void:
	var preview := _portrait_stage()
	var actor := preview.avatar
	for rig in 3:
		var profile := Profile.defaults("male" if rig == 2 else "female")
		profile.outfit_base = mini(rig, 1)
		for dye in ["#414650", "#e7d3a7"]:
			profile.hair_color = dye
			actor.build(profile)
			actor._next_blink = 60.
			actor.rotation.y = 0.
			preview.camera.position = Vector3(0., actor.eye_y * actor.model.scale.y - .045, 2.12 if rig == 2 else 1.92)
			for i in 54: actor.animate(1. / 60.)
			var id := "rig%d-%s" % [rig, dye.substr(1)]
			var lit := await _read(id)
			actor.build(profile.merged({"hair_sheen":0.}, true))
			var matte := await _read("")
			var values := _measure(lit, matte)
			print(id, " weak=", values.weak, " gap=", values.gap, " variation=%.2f mean=%.2f" % [values.delta, values.mean])
			if dye == "#414650" and (values.gap > 10 or values.mean > 55.): problems += 1
			if values.mean < 4.: problems += 1
	print("frames=", count, " failures=", problems)
	viewport.free()
	await process_frame
	if problems == 0: print("CHARACTER_HAIR_RENDER_OK")
	quit(int(problems > 0))

func _read(tag: String) -> Image:
	for tick in 3: await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	assert(image.get_size() == viewport.size)
	if not output.is_empty() and not tag.is_empty():
		var path := output.path_join(tag + ".png")
		assert(not FileAccess.file_exists(path))
		assert(image.save_png(path) == OK)
	count += 1
	return image

func _measure(lit: Image, matte: Image) -> Dictionary:
	var weak := 0
	var gap := 0
	var run := 0
	var delta := 0.
	var mean := 0.
	var last := -1.
	for x in range(230, 460):
		var samples := PackedFloat32Array()
		var peak := 0.
		var sum := 0.
		for y in range(155, 273):
			var diff := (lit.get_pixel(x, y) - matte.get_pixel(x, y)).get_luminance() * 255.
			samples.append(diff)
			sum += diff
			if samples.size() > 5: sum -= samples[-6]
			peak = maxf(peak, sum / 5.)
		if peak < 8.:
			weak += 1
			run += 1
			gap = maxi(gap, run)
		else:
			run = 0
		if last >= 0.: delta += absf(last - peak)
		last = peak
		mean += peak
	return {"weak":weak, "gap":gap, "delta":delta / 229., "mean":mean / 230.}
