extends SceneTree

const Models := preload("res://engine/geometry/model_pipeline.gd")
const View := preload("res://engine/gaussian/gaussian_view.gd")
const Cloud := View.Cloud


func _initialize() -> void:
	create_timer(20.0, true, false, true).timeout.connect(func(): quit(1))
	_check.call_deferred()


func _sample(z: float, rgba: Array) -> PackedByteArray:
	var bytes := PackedFloat32Array([0.0, 0.0, z, .55, .15, .11]).to_byte_array()
	bytes.append_array(PackedByteArray(rgba + [255,128,128,128]))
	return bytes


func _check_order() -> void:
	var data := Cloud.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1123
	for i in 8192:
		var center := Vector3(rng.randi_range(-6, 6), rng.randi_range(-8, 8), rng.randi_range(-16, 16))
		assert(data._append(center, Vector3.ONE, Quaternion.IDENTITY, Color(float(i)/8192.0, .5, 1)))
	var axis := Vector3(.25, .5, 1.0)
	var start := Time.get_ticks_usec()
	var reference := data.sorted_buffer(axis, false)
	var script_us := Time.get_ticks_usec() - start
	if Cloud.Zig.supports(&"gaussian_sort"):
		start = Time.get_ticks_usec()
		var batch: Array = ClassDB.class_call_static(Cloud.Zig.KERNEL, &"gaussian_sort",
			data.records, PackedFloat32Array([axis.x, axis.y, axis.z]))
		var zig_us := Time.get_ticks_usec() - start
		assert(batch.size() == 1 and batch[0] == reference)
		assert(data.sorted_buffer(axis) == reference)
		print("GAUSSIAN_SORT_OK count=8192 script_us=", script_us, " zig_us=", zig_us)


func _check() -> void:
	_check_order()
	var base := "user://gs-%d" % OS.get_process_id()
	var splat := base + ".splat"
	var fixture := _sample(-4, [255,0,0,224]) + _sample(-5, [0,0,255,251])
	var file := FileAccess.open(splat, FileAccess.WRITE)
	file.store_buffer(fixture)
	file.close()
	_check_scene_pair(base)
	var cloud := Cloud.read(splat) as Cloud
	assert(cloud != null and cloud.centers.size() == 2)
	assert(cloud.sorted_buffer(Vector3.BACK)[11] == -5.0)
	assert(cloud.sorted_buffer(Vector3.FORWARD)[11] == -4.0)
	assert(cloud.bounds.has_point(Vector3(1.5,0,-4)))
	var bad := Cloud.new()
	assert(not bad.decode_splat(fixture.slice(0,31)))
	fixture.encode_float(0, NAN)
	assert(not bad.decode_splat(fixture))
	var ply := base + ".ply"
	file = FileAccess.open(ply, FileAccess.WRITE)
	file.store_string("ply\nformat binary_little_endian 1.0\nelement vertex 1\n")
	for key in Cloud.PLY_COMPONENTS:
		file.store_line("property float " + key)
	file.store_line("end_header")
	file.store_buffer(PackedFloat32Array([1,2,-3,0,0,0,0,log(.5),log(.25),0,1,0,0,0]).to_byte_array())
	file.close()
	var decoded := Cloud.read(ply) as Cloud
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ply))
	assert(decoded and decoded.centers[0] == Vector3(1,2,-3))
	assert(is_equal_approx(decoded.records[0], .5) and is_equal_approx(decoded.records[5], .25))
	assert(decoded.records[12] == .5 and decoded.records[15] == .5)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(256, 256)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 60
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color.BLACK
	viewport.add_child(camera)
	var recipe := Models.Recipe.new()
	recipe.kind = Models.Recipe.Kind.DISTANT_BUILDING
	recipe.scan_path = splat
	recipe.mesh = BoxMesh.new()
	var scenery := Node3D.new()
	viewport.add_child(scenery)
	var view := Models.new().spawn(scenery, "Scan", recipe) as View
	DirAccess.remove_absolute(ProjectSettings.globalize_path(splat))
	assert(view != null)
	await process_frame
	await process_frame
	assert(view.multimesh.instance_count == 2 and view.get_child_count() == 0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var center := image.get_pixel(128,128)
		print("Gaussian center ", center, " horizontal ", image.get_pixel(150,128), " vertical ", image.get_pixel(128,150))
		assert(center.r > .65 and center.b < .4)
		assert(image.get_pixel(150,128).r > image.get_pixel(128,150).r + .3)
		var wall := MeshInstance3D.new()
		wall.mesh = BoxMesh.new()
		wall.position = Vector3(0,0,-2)
		viewport.add_child(wall)
		await RenderingServer.frame_post_draw
		image = viewport.get_texture().get_image()
		assert(image.get_pixel(128,128).r < .15)
		_check_coastal_fallback(scenery)
		await RenderingServer.frame_post_draw
		print("GAUSSIAN_RENDER_OK")
	viewport.free()
	print("GAUSSIAN_DATA_OK")
	quit()


func _check_scene_pair(base: String) -> void:
	var parent := Node3D.new()
	var fallback := Node3D.new()
	var asset := PackedScene.new()
	assert(asset.pack(fallback) == OK)
	fallback.free()
	asset.take_over_path(base + ".tscn")
	var recipe := Models.Recipe.new()
	recipe.kind = Models.Recipe.Kind.COMPLEX_LANDSCAPE
	recipe.scene = asset
	var models := Models.new()
	assert(models.spawn(parent, "WithScan", recipe) is View)
	recipe.kind = Models.Recipe.Kind.INTERACTIVE
	assert(not models.spawn(parent, "Moving", recipe) is View)
	recipe.kind = Models.Recipe.Kind.STATIC_DECORATION
	recipe.scan_path = base + ".absent.splat"
	var instance := models.spawn(parent, "Fallback", recipe)
	assert(instance and not instance is View)
	parent.free()


## Exercise the real district materials on a graphics device alongside the
## generated 3DGS fixture. The dummy headless driver has no material storage.
func _check_coastal_fallback(parent: Node3D) -> void:
	const Coast := preload("res://games/princess/estate_coast.gd")
	var anchor := Vector3(12, .4, -18)
	var distant := Coast._distant_reef(Models.new(), parent, anchor)
	assert(distant.position == anchor and is_equal_approx(distant.rotation.y, 1.08))
	assert(distant.scale.is_equal_approx(Vector3.ONE * 1.16))
	assert(distant is View or (distant is MeshInstance3D and distant.mesh.get_surface_count()>0))
