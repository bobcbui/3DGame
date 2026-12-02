extends SceneTree
## Run with the Compatibility renderer to compare actual MultiMesh transforms.
const Avatar = preload("res://scripts/rigged_avatar.gd")
const Field = preload("res://games/cultivation/fantasy_world.gd")
const Island := preload("res://games/cultivation/cultivation_world.gd")
const NativeMesh := preload("res://games/cultivation/cultivation_native_mesh.gd")
const Water := preload("res://games/cultivation/cultivation_water_view.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")
const Outfit = preload("res://scripts/outfit_clearance.gd")
const KERNEL := &"MorphClothKernel"
var times := {}
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func record(label: String, native: bool, start: int) -> void:
	var key := label + (" zig" if native else " reference")
	if not times.has(key):
		times[key] = []
	times[key].append(Time.get_ticks_usec() - start)

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true

func _run() -> void:
	if not ClassDB.class_exists(KERNEL) or not ClassDB.class_has_method(KERNEL, &"morph_vertices"):
		printerr("The updated Zig extension is required.")
		quit(1)
		return
	var field := Field.new()
	var tuft := BoxMesh.new()
	if DisplayServer.get_name() == "headless":
		printerr("Run with the Compatibility renderer to verify GPU mesh and MultiMesh data.")
		quit(1)
		return
	if ClassDB.class_has_method(KERNEL, &"island_grid"):
		_compare_island()
	if ClassDB.class_has_method(KERNEL, &"glyph_rgba"):
		_compare_glyphs()
	if "--island-only" in OS.get_cmdline_user_args():
		check(ClassDB.class_has_method(KERNEL, &"island_grid") and ClassDB.class_has_method(KERNEL, &"island_grass"),
			"The current Zig island extension is required")
		field.free()
		_print_times()
		quit(1 if failed else 0)
		return
	var thumbnail: Texture2D = load("res://assets/characters/Victoria_Rubin-thumbnail.png")
	var image := thumbnail.get_image()
	if image.is_compressed():
		image.decompress()
	image.resize(535,508,Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGBA8)
	for style in [0,1,2]:
		var avatars: Array[Node3D] = []
		for native: bool in [false,true]:
			var avatar := Avatar.new()
			avatar.native_geometry = native
			avatar.motion.outfit.use_native_binding = native
			root.add_child(avatar)
			var data := Avatar.defaults()
			data.bangs = style
			avatar.build(data)
			avatars.append(avatar)
		for trial in 6:
			var value := [0., 100., 23., 80., 42., 65.][trial] as float
			for index: int in ([0,1] if trial % 2 == 0 else [1,0]):
				var avatar = avatars[index]
				var data: Dictionary = avatar.settings.duplicate()
				for key in data:
					if data[key] is float:
						data[key] = value
				var start := Time.get_ticks_usec()
				avatar.build(data)
				record("build%d" % style, index != 0, start)
				var outfit = avatar.motion.outfit
				start = Time.get_ticks_usec()
				outfit.fit(avatar.skeleton, avatar.sources)
				record("bind%d" % style, index != 0, start)
				check(outfit.native_binding == (index != 0), "garment binding backend")
				start = Time.get_ticks_usec()
				for src in avatar.sources:
					for i in src.roles.size():
						if src.roles[i].contains("_HAIR_"):
							var arrays: Array = src.arrays[i].duplicate()
							avatar._taper_hair_tips(arrays)
				record("locks%d" % style, index != 0, start)
			if trial < 3:
				_compare_avatar(avatars[0], avatars[1])
		for avatar in avatars:
			avatar.free()
	for trial in 7:
		for index: int in ([0,1] if trial % 2 == 0 else [1,0]):
			var native := index != 0
			field.native_geometry = native
			var start := Time.get_ticks_usec()
			var ground: Mesh = field._native_grid(false) if native else field._terrain_mesh()
			record("terrain", native, start)
			start = Time.get_ticks_usec()
			var mountain: Mesh = field._native_grid(true) if native else field._mountain_mesh()
			record("mountains", native, start)
			field.random.seed = 231116
			start = Time.get_ticks_usec()
			for row in range(-6,5):
				for col in range(-6,6):
					field._grass_tile(col,row,tuft)
			record("grass",native,start)
			start = Time.get_ticks_usec()
			var png: PackedByteArray
			if native:
				var batch: Array = ClassDB.class_call_static(KERNEL,&"portrait_png",image.get_data(),image.get_width(),image.get_height())
				if batch.size() == 1:
					png = batch[0]
			else:
				png = image.save_png_to_buffer()
			record("portrait", native, start)
			if trial == 0:
				var decoded := Image.new()
				check(decoded.load_png_from_buffer(png) == OK and decoded.get_data() == image.get_data(), "RGBA PNG round trip")
				print("PNG bytes ", native, " ", png.size())
				if native:
					_compare_mesh(field._terrain_mesh(), ground, "terrain")
					_compare_mesh(field._mountain_mesh(), mountain, "mountains")
	_compare_grass(field, tuft)
	field.free()
	_print_times()
	quit(1 if failed else 0)

func _print_times() -> void:
	for label in times:
		var samples: Array = times[label]
		samples.sort()
		var median := (int(samples[(samples.size() - 1) / 2]) + int(samples[samples.size() / 2])) / 2
		print(label, " median_us=", median, " n=", samples.size())

func _compare_island() -> void:
	var island := Island.new()
	var tests := {
		"island_floor": [island._terrain_mesh.bind(80), NativeMesh.island_grid.bind(80, 1.4)],
		"island_water": [Water._build_water_mesh.bind(island.ground_height),
			NativeMesh.island_grid.bind(Water.GRID, Water.STEP, Water.HORIZON)],
		"island_horizon": [Water._build_islands, NativeMesh.offshore.bind(PackedVector4Array(Water.ISLANDS))],
	}
	for label: String in tests:
		var pair: Array = tests[label]
		for trial in 3:
			var meshes: Array[ArrayMesh] = []
			for backend in pair.size():
				var start := Time.get_ticks_usec()
				var mesh: ArrayMesh = pair[backend].call()
				record(label, backend == 1, start)
				meshes.append(mesh)
			check(meshes[0] != null and meshes[1] != null, label + " missing mesh")
			if trial == 0 and meshes[0] != null and meshes[1] != null:
				# The polar mesh welds the peak and seam, smoothing normals at those shared points.
				_compare_mesh(meshes[0], meshes[1], label, 0.18 if label == "island_horizon" else 0.001)
	if ClassDB.class_has_method(KERNEL, &"island_grass"):
		_compare_island_grass(island)
	island.free()

func _compare_island_grass(island: Island) -> void:
	island.native_geometry = true
	island.random.seed = 231116
	var cells := island._grass_cells()
	var buffers: Array[PackedFloat32Array] = []
	for cell in cells:
		buffers.append(island._grass_buffer(cell.x, cell.y))
	var reference: Array[PackedFloat32Array] = []
	for backend in [false, true]:
		island.native_geometry = backend
		var outputs: Array[PackedFloat32Array] = []
		var start := Time.get_ticks_usec()
		for index in cells.size():
			var cell := cells[index]
			outputs.append(island._filter_grass(cell.x, cell.y, buffers[index]))
		record("island_grass_filter", backend, start)
		if backend:
			check(outputs == reference, "Island grass transform or clearing differs")
		else:
			reference = outputs

func _compare_glyphs() -> void:
	var names := {"map": true, "help": true, "jump": true, "empty": true, "journal": true, "bag": true}
	for art: Dictionary in Glyphs.Data.SKILLS.values():
		names[art.effect] = true
	for name: String in names:
		var ink := Glyphs.Ink.new()
		Glyphs._draw(ink, name)
		var start := Time.get_ticks_usec()
		var reference := ink.render(false)
		record("glyph_raster", false, start)
		start = Time.get_ticks_usec()
		var native := ink.render(true)
		record("glyph_raster", true, start)
		check(native.get_data() == reference.get_data(), "HUD glyph changed: " + name)

func _compare_avatar(a: Node3D, b: Node3D) -> void:
	var max_error := 0.0
	for k in a.sources.size():
		var ma: Mesh = a.sources[k].node.mesh
		var mb: Mesh = b.sources[k].node.mesh
		for i in ma.get_surface_count():
			var va: PackedVector3Array = ma.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var vb: PackedVector3Array = mb.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			check(va.size() == vb.size(), "avatar vertex count")
			for j in mini(va.size(), vb.size()):
				max_error = maxf(max_error, va[j].distance_to(vb[j]))
	check(max_error < 0.00001, "avatar maximum vertex difference %.8f" % max_error)

func _compare_mesh(a: Mesh, b: Mesh, label: String, normal_tolerance := 0.001) -> void:
	var ref := a.surface_get_arrays(0)
	var actual := b.surface_get_arrays(0)
	var vi: PackedInt32Array = ref[Mesh.ARRAY_INDEX] if ref[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var ni: PackedInt32Array = actual[Mesh.ARRAY_INDEX]
	var count: int = ref[Mesh.ARRAY_VERTEX].size() if vi.is_empty() else vi.size()
	check(count == ni.size(), label + " triangle count")
	var errors := Vector3.ZERO
	for i in mini(count, ni.size()):
		var r: int = i if vi.is_empty() else vi[i]
		var n := ni[i]
		errors.x = maxf(errors.x, ref[Mesh.ARRAY_VERTEX][r].distance_to(actual[Mesh.ARRAY_VERTEX][n]))
		errors.y = maxf(errors.y, ref[Mesh.ARRAY_NORMAL][r].distance_to(actual[Mesh.ARRAY_NORMAL][n]))
		if ref[Mesh.ARRAY_COLOR] != null:
			var ca: Color = ref[Mesh.ARRAY_COLOR][r]
			var cb: Color = actual[Mesh.ARRAY_COLOR][n]
			errors.z = maxf(errors.z, maxf(maxf(absf(ca.r-cb.r),absf(ca.g-cb.g)),maxf(absf(ca.b-cb.b),absf(ca.a-cb.a))))
	print(label, " position/normal/color errors ", errors)
	check(errors.x < 0.0001 and errors.y < normal_tolerance and errors.z < 0.004, label + " mesh differs")

func _compare_grass(field: Node3D, tuft: Mesh) -> void:
	var source := RandomNumberGenerator.new()
	source.seed = 123456
	var max_error := 0.0
	for row in range(-6,5):
		for col in range(-6,6):
			var state := source.state
			field.random.state = state
			field.native_geometry = false
			var ref: MultiMesh = field._grass_tile(col,row,tuft)
			source.state = field.random.state
			field.random.state = state
			field.native_geometry = true
			var actual: MultiMesh = field._grass_tile(col,row,tuft)
			check(source.state == field.random.state, "grass generator state")
			if ref == null or actual == null:
				check(ref == actual, "empty grass tile")
				continue
			check(ref.instance_count == actual.instance_count, "grass instance count")
			for i in mini(ref.instance_count, actual.instance_count):
				var left := ref.get_instance_transform(i)
				var right := actual.get_instance_transform(i)
				max_error = maxf(max_error, left.origin.distance_to(right.origin))
				max_error = maxf(max_error, left.basis.x.distance_to(right.basis.x))
				max_error = maxf(max_error, left.basis.y.distance_to(right.basis.y))
				max_error = maxf(max_error, left.basis.z.distance_to(right.basis.z))
	print("grass maximum transform difference ", max_error)
	check(max_error < 0.00002, "grass placement differs")
