extends Node3D
## A small, fully native 3D meadow with wind, ruins, mountains and flowers.
const FieldModels := preload("res://games/cultivation/cultivation_field_models.gd")
const NativeMesh := preload("res://games/cultivation/cultivation_native_mesh.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")

var random := RandomNumberGenerator.new()
var crystal: Node3D
var defer_construction := false
var native_geometry := ClassDB.class_has_method(&"MorphClothKernel", &"meadow_grid") if ClassDB.class_exists(&"MorphClothKernel") else false

static func height_at(x: float, z: float) -> float:
	return sin(x * 0.075) * cos(z * 0.06) * 1.4 + sin(z * 0.14 + x * 0.05) * 0.4

func ground_height(x: float, z: float) -> float:
	return height_at(x, z)

func material(hex: String, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func add_mesh(mesh: Mesh, mat: Material, pos: Vector3, dimensions := Vector3.ONE, collision := false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.scale = dimensions
	add_child(n)
	if collision:
		n.create_trimesh_collision()
	return n

func _ready() -> void:
	if not defer_construction:
		await build_world()

func build_world(cover: LoadingScreen = null) -> void:
	random.seed = 231116
	_environment()
	if cover != null:
		await cover.stage(36, "正在铺设萝莉宗、云岭山脉与水系")
	_terrain()
	await _ruins(cover)
	if cover != null:
		await cover.stage(71, "正在布置植被与远岛")
	_vegetation()
	_mountains()

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://games/cultivation/assets/meadow_sky.gdshader")
	sky_material.set_shader_parameter("painted_horizon", preload("res://games/cultivation/assets/yunling_horizon.png"))
	sky.sky_material = sky_material
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_sky_contribution = 0.0
	e.ambient_light_color = Color("d9e6f6")
	e.ambient_light_energy = 0.77
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true
	e.fog_light_color = Color("a9cbdf")
	e.fog_density = 0.0020
	e.fog_sun_scatter = 0.16
	e.fog_sky_affect = 0.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43, -133, 0)
	sun.light_color = Color("fff0d7")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.91
	sun.shadow_bias = 0.09
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 68
	add_child(sun)

func _terrain() -> void:
	var grass := preload("res://games/cultivation/assets/meadow_ground.tres")
	var mesh := _native_grid(false) if native_geometry else null
	if mesh == null:
		mesh = _terrain_mesh()
	var ground := add_mesh(mesh, grass, Vector3.ZERO, Vector3.ONE, true)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _native_grid(mountain: bool) -> ArrayMesh:
	return NativeMesh.from_batch(ClassDB.class_call_static(&"MorphClothKernel", &"meadow_grid", int(mountain)))

func _terrain_sample_height(x: float, z: float) -> float:
	return ground_height(x, z)

func _terrain_mesh(half_cells := 50, inner_cells := 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-half_cells, half_cells):
		for x in range(-half_cells, half_cells):
			if x >= -inner_cells and x < inner_cells and z >= -inner_cells and z < inner_cells:
				continue
			for offset in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var xx: float = (x + offset.x) * 1.4
				var zz: float = (z + offset.y) * 1.4
				var path := exp(-pow((xx + sin(zz * 0.08) * 4.0) / 2.3, 2))
				var shade := 0.94 + sin(xx * 0.3 + zz * 0.2) * 0.06
				st.set_color(Color("659858").lerp(Color("c3b688"), path * 0.72) * shade)
				st.add_vertex(Vector3(xx, _terrain_sample_height(xx, zz), zz))
	st.generate_normals()
	return st.commit()

func _ruins(_cover: LoadingScreen = null) -> void:
	var stone := material("c5c9b5")
	var shade_stone := material("8e9c91")
	var gold := material("c7b578")
	var cylinder := CylinderMesh.new()
	cylinder.rings = 0
	cylinder.top_radius = 3.5
	cylinder.bottom_radius = 3.7
	cylinder.height = 0.24
	cylinder.radial_segments = 64
	add_mesh(cylinder, stone, Vector3(0, height_at(0, -9) + 0.08, -9), Vector3.ONE, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 3.14
	ring.outer_radius = 3.20
	ring.rings = 64
	ring.ring_segments = 8
	add_mesh(ring, gold, Vector3(0, height_at(0, -9) + 0.23, -9))
	var brick := BoxMesh.new()
	brick.size = Vector3(0.68, 1.0, 0.65)
	for side: int in [-1, 1]:
		for i in 4:
			add_mesh(brick, stone, Vector3(side * 2.65, height_at(0, -10) + i * 0.90 + 0.5, -10), Vector3(1.0 + 0.09 * (i % 2), 0.90, 1.0), true)
	var arch := SurfaceTool.new()
	arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := PI * i / 48.0
		var b := PI * (i + 1) / 48.0
		var ring_points: Array[Vector3] = []
		for depth in [-0.34, 0.34]:
			for radius in [2.37, 2.94]:
				for angle in [a, b]:
					ring_points.append(Vector3(cos(angle) * radius, 3.2 + sin(angle) * radius, depth))
		for index in [0, 1, 2, 1, 3, 2, 4, 6, 5, 5, 6, 7, 0, 4, 1, 1, 4, 5, 2, 3, 6, 3, 7, 6]:
			arch.add_vertex(ring_points[index])
	arch.generate_normals()
	add_mesh(arch.commit(), stone, Vector3(0, height_at(0, -10), -10))
	var pedestal := CylinderMesh.new()
	pedestal.rings = 0
	pedestal.top_radius = 0.6
	pedestal.bottom_radius = 0.9
	pedestal.height = 1.2
	pedestal.radial_segments = 6
	add_mesh(pedestal, shade_stone, Vector3(0, height_at(0, -9) + 0.7, -9), Vector3.ONE, true)
	crystal = Node3D.new()
	crystal.position = Vector3(0, height_at(0, -9) + 2.2, -9)
	add_child(crystal)
	var gem := PrismMesh.new()
	gem.size = Vector3(0.65, 1.1, 0.65)
	var gem_node := MeshInstance3D.new()
	gem_node.mesh = gem
	gem_node.material_override = material("8fe6dc", true)
	crystal.add_child(gem_node)
	for i in 12:
		var a := random.randf_range(0, TAU)
		var radius := random.randf_range(9, 25)
		var xx := sin(a) * radius
		var zz := cos(a) * radius
		var rock := SphereMesh.new()
		rock.radial_segments = 7
		rock.rings = 4
		var n := add_mesh(rock, shade_stone, Vector3(xx, height_at(xx, zz), zz), Vector3(random.randf_range(1.5, 3.6), random.randf_range(1, 2.5), random.randf_range(1, 2)), true)
		n.rotation.y = a

func clear_for_landmark(_site: Vector2) -> bool:
	return false

func clear_for_waterway(_site: Vector2) -> bool:
	return false

func _vegetation() -> void:
	var groves: Array[Vector2] = [Vector2(-7.8, -5.4), Vector2(9.5, -9.4), Vector2(-12.5, 4.5)]
	for i in 105:
		var location := Vector2(random.randf_range(-48, 48), random.randf_range(-52, 28))
		if absf(location.x + sin(location.y * 0.08) * 4.0) < 6.0 or location.distance_to(Vector2(0,-9)) < 7.0:
			continue
		var crowded := false
		for existing in groves:
			if existing.distance_squared_to(location) < 26.0:
				crowded = true
				break
		if not crowded:
			groves.append(location)
	for i in groves.size():
		var site := groves[i]
		if clear_for_landmark(site):
			continue
		var s := random.randf_range(0.76, 1.30)
		var facing := random.randf_range(0.0, TAU)
		# Keep the original random sequence when a new river bank excludes a tree.
		if clear_for_waterway(site) or _on_footpath(site):
			continue
		var pine := i % 3 != 0 if site.x < -4.5 else i % 3 == 0
		_plant_tree(site, FieldModels.Model.PINE if pine else FieldModels.Model.BROADLEAF, s, facing, i)
	# Small patches give the renderer a useful grass culling bound around each tile.
	for cell in _grass_cells():
		var tuft := FieldModels.mesh(FieldModels.Model.GRASS, cell.x + cell.y * 2)
		var grass := _grass_tile(cell.x, cell.y, tuft)
		if grass == null:
			continue
		var patch_node := MultiMeshInstance3D.new()
		patch_node.name = "FieldGrass"
		patch_node.multimesh = grass
		patch_node.material_override = _grass_material()
		patch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch_node.visibility_range_end = 38.0
		patch_node.visibility_range_end_margin = 4.0
		add_child(patch_node, true)
	_wildflowers()
	_scattered_stones()

func _grass_material() -> Material:
	return null

func _on_footpath(_point: Vector2) -> bool:
	return false

func _plant_tree(site: Vector2, model: FieldModels.Model, size: float, facing: float, variation: int) -> void:
	var position_3d := Vector3(site.x, ground_height(site.x, site.y), site.y)
	var view := FieldModels.place(self, model, position_3d, Vector3.ONE * size, facing, variation)
	var body := StaticBody3D.new()
	body.name = "TrunkCollision"
	var shape := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.height = 2.65
	trunk.radius = 0.27
	shape.shape = trunk
	shape.position.y = trunk.height * 0.5
	body.add_child(shape)
	view.add_child(body)

func _grass_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in range(-6, 5):
		for col in range(-6, 6):
			cells.append(Vector2i(col, row))
	return cells

func _grass_tile(col: int, row: int, tuft: Mesh) -> MultiMesh:
	var buffer := _filter_grass(col, row, _grass_buffer(col, row))
	if buffer.is_empty():
		return null
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = tuft
	grass.instance_count = buffer.size() / 12
	grass.buffer = buffer
	return grass

func _filter_grass(_col: int, _row: int, buffer: PackedFloat32Array) -> PackedFloat32Array:
	return buffer

func _grass_buffer(col: int, row: int) -> PackedFloat32Array:
	if native_geometry:
		var state := random.state
		random.randi()
		var data: Array = ClassDB.class_call_static(&"MorphClothKernel", &"grass_tile", col, row, state, random.state)
		if data.size() == 2:
			random.state = data[1].decode_s64(0)
			return data[0]
		random.state = state
	var buffer := PackedFloat32Array()
	for i in 245:
		var x := (col + random.randf()) * 8.0
		var z := (row + random.randf()) * 8.0
		var patch := sin(x * 0.63 + 0.9 * sin(z * 0.34)) * cos(z * 0.43)
		var path_edge := absf(x + sin(z * 0.08) * 4.0) + 0.29 * patch
		var cover := smoothstep(0.85, 2.35, path_edge)
		if random.randf() > cover * (0.80 + patch * 0.18) or Vector2(x, z + 9.0).length_squared() < 12.9:
			continue
		var s := random.randf_range(0.72, 1.34) * lerpf(0.48, 1.04, cover) * (1.0 + patch * 0.14)
		var basis := Basis(Vector3.UP, random.randf_range(0.0, TAU)).scaled(Vector3(s * 1.15, s, s * 1.15))
		buffer.append_array(PackedFloat32Array([
			basis.x.x, basis.y.x, basis.z.x, x,
			basis.x.y, basis.y.y, basis.z.y, height_at(x, z) - 0.025,
			basis.x.z, basis.y.z, basis.z.z, z,
		]))
	return buffer

func _wildflowers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 721309
	for variation in FieldModels.VARIANTS:
		var patches: Array[Transform3D] = []
		for i in 33:
			var center := Vector2(rng.randf_range(-34, 34), rng.randf_range(-34, 30))
			for flower in 5:
				var point := center + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(0.10, 1.08)
				if absf(point.x + sin(point.y * 0.08) * 4.0) < 1.8 or point.distance_squared_to(Vector2(0, -9)) < 15.0:
					continue
				if clear_for_waterway(point) or _on_footpath(point):
					continue
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.67, 1.10))
				patches.append(Transform3D(basis, Vector3(point.x, ground_height(point.x, point.y), point.y)))
		FieldModels.batch(self, FieldModels.Model.FLOWERS, patches, variation, 34.0)

func _scattered_stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 533159
	for variant in FieldModels.VARIANTS:
		var tiles: Dictionary[Vector2i, Array] = {}
		for i in 90:
			var point := Vector2(rng.randf_range(-69, 69), rng.randf_range(-73, 72))
			if absf(point.x + sin(point.y * 0.08) * 4.0) < 2.7 or point.distance_squared_to(Vector2(0, -9)) < 36.0:
				continue
			if clear_for_landmark(point) or clear_for_waterway(point) or _on_footpath(point):
				continue
			var size := rng.randf_range(0.55, 1.08)
			var angle := rng.randf_range(0, TAU)
			var cell := Vector2i((point / 36.0).floor())
			if not tiles.has(cell):
				var instances: Array[Transform3D] = []
				tiles[cell] = instances
			tiles[cell].append(_ground_stone(point, size, angle))
		for instances: Array[Transform3D] in tiles.values():
			FieldModels.batch(self, FieldModels.Model.STONES, instances, variant, 70.0)

func _ground_stone(point: Vector2, size: float, angle: float) -> Transform3D:
	var dx := ground_height(point.x + 0.5, point.y) - ground_height(point.x - 0.5, point.y)
	var dz := ground_height(point.x, point.y + 0.5) - ground_height(point.x, point.y - 0.5)
	return FieldModels.stone_placement(point, ground_height(point.x, point.y), Vector3(-dx,1,-dz).normalized(), angle, size)

func _mountains() -> void:
	var mesh := _native_grid(true) if native_geometry else null
	if mesh == null:
		mesh = _mountain_mesh()
	var mountain_mat := material("ffffff")
	mountain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mountain_mat.vertex_color_use_as_albedo = true
	add_mesh(mesh, mountain_mat, Vector3.ZERO, _mountain_scale())

func _mountain_scale() -> Vector3:
	return Vector3.ONE

func _mountain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 9:
		for sector in 160:
			for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var t: float = (ring + corner.y) / 9.0
				var a: float = TAU * (sector + corner.x) / 160.0
				var radius := 44 + 55 * t
				var peak := 7.0 + absf(sin(a * 3.0) * cos(a * 5.0)) * 13.0 + sin(a * 11.0) * 2.0
				var h := pow(sin(PI * t), 1.2) * peak - 1.5
				st.set_color(Color("5a9586").lerp(Color("8aafb2"), clampf(h / 18.0, 0, 1)))
				st.add_vertex(Vector3(sin(a) * radius, h, cos(a) * radius))
	st.generate_normals()
	return st.commit()

func _process(delta: float) -> void:
	if is_instance_valid(crystal):
		crystal.rotate_y(delta * 0.5)
		crystal.position.y += sin(Time.get_ticks_msec() * 0.0015) * delta * 0.1
