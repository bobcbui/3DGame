extends Node3D
## A small, fully native 3D meadow with wind, ruins, mountains and flowers.
var random := RandomNumberGenerator.new()
var crystal: Node3D
var native_geometry := ClassDB.class_has_method(&"MorphClothKernel", &"meadow_grid") if ClassDB.class_exists(&"MorphClothKernel") else false

static func height_at(x: float, z: float) -> float:
	return sin(x * 0.075) * cos(z * 0.06) * 1.4 + sin(z * 0.14 + x * 0.05) * 0.4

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
	random.seed = 231116
	_environment()
	_terrain()
	_ruins()
	_vegetation()
	_mountains()

func _environment() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://assets/meadow_sky.gdshader")
	sky.sky_material = sky_material
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.38
	e.ambient_light_color = Color("cadbf2")
	e.ambient_light_energy = 0.52
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.fog_enabled = true
	e.fog_light_color = Color("b4cddd")
	e.fog_density = 0.0048
	e.fog_sun_scatter = 0.16
	e.fog_sky_affect = 0.0
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, -139, 0)
	sun.light_color = Color("ffe6c7")
	sun.light_energy = 0.59
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.91
	sun.shadow_bias = 0.09
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 48
	add_child(sun)

func _terrain() -> void:
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://assets/meadow_floor.gdshader")
	var mesh := _native_grid(false) if native_geometry else null
	if mesh == null:
		mesh = _terrain_mesh()
	var ground := add_mesh(mesh, grass, Vector3.ZERO, Vector3.ONE, true)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _native_grid(mountain: bool) -> ArrayMesh:
	var data: Array = ClassDB.class_call_static(&"MorphClothKernel", &"meadow_grid", int(mountain))
	if data.size() != 4:
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data[0]
	arrays[Mesh.ARRAY_NORMAL] = data[1]
	arrays[Mesh.ARRAY_COLOR] = data[2]
	arrays[Mesh.ARRAY_INDEX] = data[3]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _terrain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in 100:
		for x in 100:
			for offset in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var xx: float = (x + offset.x - 50) * 1.4
				var zz: float = (z + offset.y - 50) * 1.4
				var path := exp(-pow((xx + sin(zz * 0.08) * 4.0) / 2.3, 2))
				var shade := 0.94 + sin(xx * 0.3 + zz * 0.2) * 0.06
				st.set_color(Color("659858").lerp(Color("c3b688"), path * 0.72) * shade)
				st.add_vertex(Vector3(xx, height_at(xx, zz), zz))
	st.generate_normals()
	return st.commit()

func _ruins() -> void:
	var stone := material("c5c9b5")
	var shade_stone := material("8e9c91")
	var gold := material("c7b578")
	var cylinder := CylinderMesh.new()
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

func _vegetation() -> void:
	var library := preload("res://assets/meadow_plants.glb").instantiate()
	var tree_material := ShaderMaterial.new()
	tree_material.shader = preload("res://assets/meadow_tree.gdshader")
	var tree_meshes: Array[Mesh] = []
	for i in 3:
		var specimen: MeshInstance3D = library.find_child("Oak%d" % i, true, false)
		tree_meshes.append(specimen.mesh)
	var tuft: Mesh = library.find_child("GrassTuft", true, false).mesh
	var grass_material := ShaderMaterial.new()
	grass_material.shader = preload("res://assets/grass.gdshader")
	tuft.surface_set_material(0, grass_material)
	library.free()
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
		var s := random.randf_range(0.76, 1.30)
		var oak := add_mesh(tree_meshes[i % tree_meshes.size()], tree_material, Vector3(site.x, height_at(site.x, site.y), site.y), Vector3.ONE * s)
		oak.rotation.y = random.randf_range(0.0, TAU)
		var body := StaticBody3D.new()
		body.position = oak.position
		var shape := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.height = 2.65 * s
		trunk.radius = 0.27 * s
		shape.shape = trunk
		shape.position.y = trunk.height * 0.5
		body.add_child(shape)
		add_child(body)
	# Small patches give the renderer a useful grass culling bound around each tile.
	for row in range(-6, 5):
		for col in range(-6, 6):
			var grass := _grass_tile(col, row, tuft)
			if grass == null:
				continue
			var patch_node := MultiMeshInstance3D.new()
			patch_node.multimesh = grass
			patch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch_node.visibility_range_end = 38.0
			patch_node.visibility_range_end_margin = 4.0
			add_child(patch_node)
	_wildflowers()

func _grass_tile(col: int, row: int, tuft: Mesh) -> MultiMesh:
	if native_geometry:
		var state := random.state
		random.randi()
		var data: Array = ClassDB.class_call_static(&"MorphClothKernel", &"grass_tile", col, row, state, random.state)
		if data.size() == 2:
			random.state = data[1].decode_s64(0)
			var buffer: PackedFloat32Array = data[0]
			if buffer.is_empty():
				return null
			var tile := MultiMesh.new()
			tile.transform_format = MultiMesh.TRANSFORM_3D
			tile.mesh = tuft
			tile.instance_count = buffer.size() / 12
			tile.buffer = buffer
			return tile
		random.state = state
	var placements: Array[Transform3D] = []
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
		placements.append(Transform3D(basis, Vector3(x, height_at(x, z) - 0.025, z)))
	if placements.is_empty():
		return null
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = tuft
	grass.instance_count = placements.size()
	for i in placements.size():
		grass.set_instance_transform(i, placements[i])
	return grass

func _wildflowers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A short stalk and an open five-petal corolla sit just above the tuft.
	for v in [Vector3(-0.008,0,0), Vector3(0.008,0,0), Vector3(0.025,0.23,0)]:
		st.set_color(Color("789655"))
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	for i in 5:
		var a := TAU * i / 5.0
		var axis := Vector3(cos(a),0,sin(a))
		var side := Vector3(-axis.z,0,axis.x)
		var center := Vector3(0.025,0.23,0)
		var left := center + axis * 0.031 + side * 0.018 + Vector3.UP * 0.012
		var right := left - side * 0.036
		var tip := center + axis * 0.051 + Vector3.UP * 0.019
		for v in [center,left,right,left,tip,right]:
			st.set_color(Color("f4cd65") if v == center else Color("fff4cc"))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var flowers := MultiMesh.new()
	flowers.transform_format = MultiMesh.TRANSFORM_3D
	flowers.mesh = st.commit()
	var flower_mat := material("ffffff")
	flower_mat.vertex_color_use_as_albedo = true
	flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flowers.mesh.surface_set_material(0, flower_mat)
	flowers.instance_count = 90 * 5
	var count := 0
	for i in 90:
		var center := Vector2(random.randf_range(-27,27), random.randf_range(-30,23))
		for j in 5:
			var p := center + Vector2.from_angle(random.randf_range(0,TAU)) * random.randf_range(0,0.75)
			if absf(p.x + sin(p.y * 0.08) * 4) < 1.6 or Vector2(p.x,p.y+9).length() < 3.8:
				continue
			var b := Basis(Vector3.UP,random.randf_range(0,TAU)).scaled(Vector3.ONE * random.randf_range(0.65,1.32))
			flowers.set_instance_transform(count, Transform3D(b, Vector3(p.x,height_at(p.x,p.y),p.y)))
			count += 1
	flowers.visible_instance_count = count
	var blooms := MultiMeshInstance3D.new()
	blooms.multimesh = flowers
	blooms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(blooms)

func _mountains() -> void:
	var mesh := _native_grid(true) if native_geometry else null
	if mesh == null:
		mesh = _mountain_mesh()
	var mountain_mat := material("ffffff")
	mountain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mountain_mat.vertex_color_use_as_albedo = true
	add_mesh(mesh, mountain_mat, Vector3.ZERO)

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
