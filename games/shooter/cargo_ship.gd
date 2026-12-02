extends Node3D
## The cargo deck follows the transport ship layout from fps4cf.

const SPAWN_POSITION := Vector3(2, 0.4, 25.2)
const OCEAN := preload("res://games/shooter/assets/cargo_ocean.gdshader")
const WHITE := "#ded7be"
const STEEL := "#434e4d"
const DARK := "#323d3e"
const ZINC := "#89938e"
const TEAL := "#426663"
const NAVY := "#3f565f"
const RED := "#9c523e"
const CREAM := "#c8c6ac"
const HULL := "#37505a"
const ORANGE := "#c58848"
const HAZARD := "#cd9844"

var _boxes: Dictionary[Vector2i, Array] = {}
var _box_colors: Dictionary[String, Color] = {}
var _label_font := SystemFont.new()
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_label_font.font_names = PackedStringArray(["Bahnschrift SemiCondensed", "Bahnschrift", "Arial"])
	_label_font.font_weight = 650
	_rng.seed = 4471
	_lighting()
	_ocean()
	_ship()
	_build_boxes()

func _ocean() -> void:
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	ocean.mesh = plane
	var water := ShaderMaterial.new()
	water.shader = OCEAN
	ocean.material_override = water
	ocean.position.y = -3.35
	add_child(ocean)
	_distant_ridges()

func _solid(p: Vector3, dims: Vector3, shade: String) -> void:
	_box(self, p, dims, shade)
	_collider(self, p, dims)

func _ship() -> void:
	# An enclosing hull, open side passages, and two mirrored banks of deck cargo.
	_solid(Vector3(0, -0.26, 0), Vector3(32.6, 0.52, 61.0), "#687169")
	_box(self, Vector3(0, -1.76, 0), Vector3(33.0, 2.98, 61), HULL)
	_box(self, Vector3(0, -3.04, 0), Vector3(32.8, 0.47, 61.2), "#a05c44")
	for side in [-1.0, 1.0]:
		var x: float = side * 16.24
		_box(self, Vector3(x, 0.48, 0), Vector3(0.25, 0.96, 61), "#546763")
		_box(self, Vector3(x, 1.07, 0), Vector3(0.12, 0.07, 61), CREAM)
		for z in range(-30, 31, 3):
			_box(self, Vector3(x, 0.78, z), Vector3(0.095, 0.68, 0.095), CREAM)
		# Invisible upper extension prevents vaulting the safety rails into the ocean.
		_collider(self, Vector3(x, 2.25, 0), Vector3(0.2, 4.5, 61))
		_mark(Vector3(side * 13.7, 0, 0), Vector2(0.14, 56), HAZARD)
		for z in range(-27, 28, 4):
			_mark(Vector3(side * 12.9, 0, z), Vector2(0.1, 1.8), WHITE)
		for z in [-23, 23]:
			_box(self, Vector3(side * 15.8, 2.2, z), Vector3(0.18, 4.4, 0.18), ZINC)
			_box(self, Vector3(side * 15.8, 4.4, z), Vector3(0.48, 0.22, 0.53), CREAM)
	for z in [-30.3, 30.3]:
		_box(self, Vector3(0, 0.53, z), Vector3(32.4, 1.06, 0.26), HULL)
		_collider(self, Vector3(0, 2.25, z), Vector3(32.5, 4.5, 0.2))
	_bow()
	_bridge()
	_cargo_crane(Vector3(-15.8, 0, -12), 0.12)
	_cargo_crane(Vector3(15.8, 0, 15), PI + 0.12)
	for end in [-1.0, 1.0]:
		var flip := PI if end == -1 else 0.0
		_container(Vector3(end * -5.3, 0, end * 18.3), flip, TEAL, "ATLANTIC")
		_container(Vector3(end * -5.3, 2.60, end * 18.3), flip, NAVY, "AGSU  704 082")
		_container(Vector3(end * 8.0, 0, end * 11.2), PI / 2 + flip, RED, "SEAFREIGHT")
		_container(Vector3(end * 8.0, 2.6, end * 11.2), PI / 2 + flip, "#686f65", "AGSU  809 518")
		_container(Vector3(end * -6.5, 0, end * 5.3), PI / 2 + flip, "#92764e", "INTERMODAL")
		_crate(Vector3(end * 4.7, 0, end * 18.5), Vector3(2.8, 1.5, 2.2))
		_crate(Vector3(end * 3.4, 0, end * 6.0), Vector3(2.5, 1.7, 2.1))
		_crate(Vector3(end * 12.0, 0, end * 0.8), Vector3(1.9, 1.35, 2.9))
		_mark(Vector3(0, 0, end * 22), Vector2(22, 0.15), WHITE)
		_pavement_word("AFT" if end > 0 else "BOW", Vector3(1, 0.023, end * 22.8), flip, 0.021)
	_crate(Vector3(0, 0, 0), Vector3(3.2, 1.42, 2.5))
	for z in range(-27, 28, 4):
		_mark(Vector3(-1.1, 0, z), Vector2(0.095, 1.7), HAZARD)

func _bow() -> void:
	# Tapered forecastle beyond the playable forward bulkhead.
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [
		Vector3(-16.45, -0.05, -30.4),
		Vector3(-12.4, -0.05, -36.7),
		Vector3(-5.2, 0.5, -42.6),
		Vector3(0, 0.8, -45.2),
		Vector3(5.2, 0.5, -42.6),
		Vector3(12.4, -0.05, -36.7),
		Vector3(16.45, -0.05, -30.4),
	]
	for i in range(corners.size() - 1):
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		var c := Vector3(a.x * 0.87, -3.4, a.z + 0.8)
		var d := Vector3(b.x * 0.87, -3.4, b.z + 0.8)
		for point in [a, b, d, a, d, c, a, Vector3(0, -0.05, -30.3), b]:
			builder.add_vertex(point)
		_beam(self, a + Vector3.UP * 0.34, b + Vector3.UP * 0.34, 0.12, CREAM)
		_beam(self, a, a + Vector3.UP * 0.35, 0.09, STEEL)
	builder.generate_normals()
	var front := MeshInstance3D.new()
	front.mesh = builder.commit()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(HULL)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	front.material_override = paint
	add_child(front)
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 6, 0.27, -35.5), Vector3(1.4, 0.65, 2.8), STEEL)

func _bridge() -> void:
	_box(self, Vector3(0, -1.55, 35.1), Vector3(29.4, 3.1, 10), HULL)
	_box(self, Vector3(0, 2.75, 35.3), Vector3(24.2, 5.5, 9.7), CREAM)
	_box(self, Vector3(0, 5.90, 35.8), Vector3(25.3, 0.56, 11.0), "#b6b9a6")
	_box(self, Vector3(-1.4, 7.03, 35.5), Vector3(19.2, 2.03, 8.7), CREAM)
	_box(self, Vector3(-1.4, 8.15, 35.5), Vector3(20.1, 0.22, 9.3), NAVY)
	for i in range(10):
		_box(self, Vector3(-9.95 + i * 1.9, 7.32, 31.10), Vector3(1.54, 0.78, 0.09), "#304a52")
	for i in range(12):
		_box(self, Vector3(-10.8 + i * 1.93, 4.32, 30.38), Vector3(1.03, 0.66, 0.15), "#465b62")
	_box(self, Vector3(0, 2.83, 30.39), Vector3(24.3, 0.36, 0.18), RED)
	_label(self, "NORTHLINE     /     07", Vector3(0, 1.72, 30.32), PI, 0.017, NAVY)
	_box(self, Vector3(5.7, 8.6, 37.6), Vector3(3.4, 5.3, 3.1), ORANGE)
	_box(self, Vector3(5.7, 11.16, 37.6), Vector3(3.51, 0.83, 3.18), DARK)
	_beam(self, Vector3(-4, 8.25, 35.9), Vector3(-4, 13.6, 35.9), 0.2, CREAM)
	_box(self, Vector3(-4, 12.35, 35.9), Vector3(6.8, 0.13, 0.14), CREAM)
	_box(self, Vector3(-4, 13.65, 35.9), Vector3(2.6, 0.27, 0.30), CREAM)
	for x in [-10.0, 2.0]:
		_beam(self, Vector3(x, 8.25, 35.9), Vector3(-4, 13, 35.9), 0.043, STEEL)

func _cargo_crane(p: Vector3, yaw: float) -> void:
	var g := _part("DeckCrane", p, yaw)
	_box(g, Vector3(0, 3.9, 0), Vector3(0.94, 7.8, 0.99), ORANGE)
	_collider(g, Vector3(0, 3.9, 0), Vector3(0.94, 7.8, 0.99))
	_box(g, Vector3(0.14, 8.48, 0), Vector3(2.0, 1.63, 1.81), ORANGE)
	_box(g, Vector3(0.15, 8.62, -0.93), Vector3(1.46, 0.8, 0.09), NAVY)
	var a := Vector3(0.25, 9, 0)
	var b := Vector3(7.9, 11.6, -2.4)
	for h in [0.0, 0.82]:
		_beam(g, a + Vector3.UP * h, b + Vector3.UP * h, 0.19, ORANGE)
	for i in range(7):
		var t := float(i) / 7.0
		var start_height := 0.82 if i % 2 else 0.0
		var start := a.lerp(b, t) + Vector3.UP * start_height
		var finish := a.lerp(b, t + 1.0 / 7.0) + Vector3.UP * (0.82 - start_height)
		_beam(g, start, finish, 0.13, ORANGE)
	_beam(g, b, b - Vector3.UP * 3.9, 0.052, STEEL)
	_box(g, b - Vector3.UP * 3.92, Vector3(1.1, 0.27, 0.68), HAZARD)

func _crate(p: Vector3, dims: Vector3) -> void:
	_solid(p + Vector3.UP * dims.y * 0.5, dims, "#85735a")
	for side in [-1, 1]:
		for y in [0.11, dims.y - 0.11]:
			_box(self, p + Vector3(0, y, side * (dims.z * 0.5 + 0.018)), Vector3(dims.x, 0.16, 0.09), "#a38f6a")
		for x in [-dims.x * 0.38, dims.x * 0.38]:
			_box(self, p + Vector3(x, dims.y * 0.5, side * (dims.z * 0.5 + 0.025)), Vector3(0.09, dims.y + 0.04, 0.10), DARK)
	for x in [-dims.x * 0.38, dims.x * 0.38]:
		_box(self, p + Vector3(x, dims.y + 0.024, 0), Vector3(0.09, 0.048, dims.z + 0.10), DARK)

func _lighting() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#719bad")
	sky_material.sky_horizon_color = Color("#d3d7cf")
	sky_material.ground_horizon_color = Color("#d3d7cf")
	sky_material.ground_bottom_color = Color("#9d9d8a")
	sky_material.sky_curve = 0.23
	sky_material.sun_angle_max = 3
	sky_material.sun_curve = 0.07
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d5e0e5")
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color("#c4cec9")
	env.fog_density = 0.00155
	env.fog_sky_affect = 0.12
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 112, 0)
	sun.light_color = Color("#ffebcb")
	sun.light_energy = 0.60
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 100
	sun.shadow_bias = 0.035
	add_child(sun)

func _mark(p: Vector3, size: Vector2, shade: String, yaw: float = 0) -> void:
	_box(self, Vector3(p.x, 0.007, p.z), Vector3(size.x, 0.011, size.y), shade, Vector3(0, yaw, 0))

func _pavement_word(word: String, p: Vector3, yaw: float, pixel: float) -> void:
	var label := _label(self, word, p, 0, pixel, WHITE)
	label.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2)

func _container(p: Vector3, yaw: float, shade: String, code: String) -> void:
	var c := _part("IntermodalContainer", p, yaw)
	var edge := "#" + Color(shade).darkened(0.2).to_html(false)
	var rib := "#" + Color(shade).lightened(0.038).to_html(false)
	_box(c, Vector3(0, 1.3, 0), Vector3(12.05, 2.52, 2.38), shade)
	_collider(c, Vector3(0, 1.3, 0), Vector3(12.16, 2.6, 2.46))
	for z in [-1.2, 1.2]:
		for i in range(43):
			_box(c, Vector3(-5.75 + i * 0.274, 1.3, z), Vector3(0.105, 2.28, 0.065), rib)
		for y in [0.12, 2.50]:
			_box(c, Vector3(0, y, z), Vector3(12.12, 0.13, 0.10), edge)
		for x in [-6, 6]:
			_box(c, Vector3(x, 1.3, z), Vector3(0.14, 2.55, 0.12), edge)
			for y in [0.12, 2.5]:
				_box(c, Vector3(x, y, z), Vector3(0.20, 0.18, 0.16), ZINC)
	_label(c, code, Vector3(-2.65, 1.55, -1.244), PI, 0.0066, WHITE)
	_label(c, "22G1", Vector3(5.1, 2.07, -1.25), PI, 0.0034, WHITE)
	_label(c, "FREIGHT", Vector3(1.4, 1.55, 1.244), 0, 0.0084, WHITE)
	for x in [-6.06, 6.06]:
		for z in [-0.57, 0.57]:
			_box(c, Vector3(x, 1.29, z), Vector3(0.055, 2.23, 1.07), edge)
			_box(c, Vector3(x + sign(x) * 0.033, 1.29, z), Vector3(0.06, 2.14, 1.00), shade)
			for dz in [-0.34, 0.34]:
				_box(c, Vector3(x + sign(x) * 0.08, 1.30, z + dz), Vector3(0.055, 2.26, 0.044), ZINC)
			_box(c, Vector3(x + sign(x) * 0.10, 0.86, z), Vector3(0.042, 0.06, 0.40), ZINC)

func _distant_ridges() -> void:
	# The two continuous ridgelines close the horizon behind the industrial yard.
	for layer in range(2):
		var mesh_tool := SurfaceTool.new()
		mesh_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sections := 96
		var tops: Array[Vector3] = []
		for i in range(sections):
			var angle := TAU * i / sections
			var radius := 195.0 + layer * 32 + _rng.randf_range(-5, 5)
			var height := 13.0 + layer * 6.0 + 6.0 * sin(angle * 4.0 + layer) + 4.8 * cos(angle * 7.0) + _rng.randf_range(-2.8, 2.8)
			tops.append(Vector3(cos(angle) * radius, height, sin(angle) * radius))
		for i in range(sections):
			var a := tops[i]
			var b := tops[(i + 1) % sections]
			var low_a := Vector3(a.x * 0.84, -6, a.z * 0.84)
			var low_b := Vector3(b.x * 0.84, -6, b.z * 0.84)
			for vertex in [low_a, a, b, low_a, b, low_b]:
				mesh_tool.add_vertex(vertex)
		mesh_tool.generate_normals()
		var ridge := MeshInstance3D.new()
		ridge.mesh = mesh_tool.commit()
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#7d8e8b" if layer == 0 else "#a4b3b0")
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ridge.material_override = material
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ridge)

func _part(part_name: String, p: Vector3, yaw: float) -> Node3D:
	var group := Node3D.new()
	group.name = part_name
	group.position = p
	group.rotation.y = yaw
	add_child(group)
	return group

func _label(parent: Node3D, message: String, p: Vector3, yaw: float, pixel: float, shade: String) -> Label3D:
	var label := Label3D.new()
	label.font = _label_font
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = pixel
	label.text = message
	label.position = p
	label.rotation.y = yaw
	label.modulate = Color(shade)
	label.double_sided = false
	label.shaded = true
	parent.add_child(label)
	return label

func _beam(parent: Node3D, a: Vector3, b: Vector3, width: float, shade: String) -> void:
	var basis := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_box(parent, (a + b) * 0.5, Vector3(width, a.distance_to(b), width), shade, basis.get_euler())

func _collider(parent: Node3D, center: Vector3, size_m: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var box := BoxShape3D.new()
	box.size = size_m
	var collision := CollisionShape3D.new()
	collision.shape = box
	body.add_child(collision)
	parent.add_child(body)

func _box(parent: Node3D, p: Vector3, size_m: Vector3, shade: String, rot := Vector3.ZERO) -> void:
	var local := Transform3D(Basis.from_euler(rot).scaled_local(size_m), p)
	if parent != self:
		local = parent.transform * local
	# Nearby panels, rails and container ribs share a draw call, while distant
	# groups can still be culled by Godot as the player moves around the map.
	var chunk := Vector2i(floori(local.origin.x / 16.0), floori(local.origin.z / 16.0))
	if not _boxes.has(chunk):
		_boxes[chunk] = []
	if not _box_colors.has(shade):
		_box_colors[shade] = Color(shade)
	_boxes[chunk].append(local)
	_boxes[chunk].append(_box_colors[shade])

func _build_boxes() -> void:
	var cube := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.roughness = 0.88
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	for chunk in _boxes:
		var entries: Array = _boxes[chunk]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_colors = true
		instances.mesh = cube
		@warning_ignore("integer_division")
		instances.instance_count = entries.size() / 2
		for i in range(instances.instance_count):
			instances.set_instance_transform(i, entries[i * 2])
			instances.set_instance_color(i, entries[i * 2 + 1])
		var visual := MultiMeshInstance3D.new()
		visual.multimesh = instances
		visual.material_override = material
		add_child(visual)
	_boxes.clear()
	_box_colors.clear()
