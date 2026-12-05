extends Node3D
## The cargo deck follows the transport ship layout from fps4cf.

const Landmark := preload("res://scripts/landmark.gd")
const DECK_CRANE := preload("res://games/shooter/assets/models/deck_lattice_crane.glb")

const BRIDGE := preload("res://games/shooter/assets/models/northline_bridge.glb")
const FREIGHT_CASE := preload("res://games/shooter/assets/models/timber_freight_case.glb")
const PLAY_DECK := Rect2(-16.3, -30.5, 32.6, 61.0)
const SPAWN_POSITION := Vector3(2, 0.4, 25.2)
const OCEAN := preload("res://games/shooter/assets/cargo_ocean.gdshader")
const WHITE := "#ded7be"
const STEEL := "#434e4d"
const ZINC := "#89938e"
const TEAL := "#308987"
const NAVY := "#3f7287"
const RED := "#b5593e"
const CREAM := "#c8c6ac"
const HULL := "#37505a"
const HAZARD := "#cd9844"

var containers: Array[Rect2] = []
var cases: Array[Rect2] = []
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

func _ship() -> void:
	# An enclosing hull, open side passages, and two mirrored banks of deck cargo.
	var deck := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(PLAY_DECK.size.x, 0.52, PLAY_DECK.size.y)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/shooter/assets/painted_deck.gdshader")
	deck.mesh = plate
	deck.material_override = paint
	deck.position.y = -0.26
	add_child(deck)
	_collider(self, deck.position, plate.size)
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
		_container(Vector3(end * 8.0, 2.6, end * 11.2), PI / 2 + flip, "#7d8770", "AGSU  809 518")
		_container(Vector3(end * -6.5, 0, end * 5.3), PI / 2 + flip, "#bb8955", "INTERMODAL")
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
	var house := Landmark.place(self, BRIDGE, Vector3(0, 0, 35.5))
	_label(house, "NORTHLINE  /  07", Vector3(0, 1.46, -4.41), PI, 0.011, WHITE)

func _cargo_crane(p: Vector3, yaw: float) -> void:
	var crane := Landmark.place(self, DECK_CRANE, p, yaw)
	_collider(crane, Vector3(0, 3.9, 0), Vector3(0.94, 7.8, 0.99))

func _crate(p: Vector3, dims: Vector3) -> void:
	var crate := Landmark.place(self, FREIGHT_CASE, p)
	crate.scale = dims / Vector3(2.8, 1.5, 2.2)
	_collider(self, p + Vector3.UP * dims.y * 0.5, dims)
	var footprint := Vector2(dims.x, dims.z)
	cases.append(Rect2(Vector2(p.x, p.z) - footprint * 0.5, footprint))

func _lighting() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://assets/illustrated_clouds.gdshader")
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
	env.fog_light_color = Color("#c0dbe0")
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
	var bounds := Vector3(12.16, 2.6, 2.46)
	_collider(c, Vector3(0, 1.3, 0), bounds)
	if is_zero_approx(p.y):
		var across := Vector2(cos(yaw), sin(yaw)).abs() * bounds.x
		var along := Vector2(sin(yaw), cos(yaw)).abs() * bounds.z
		var footprint := across + along
		containers.append(Rect2(Vector2(p.x, p.z) - footprint * 0.5, footprint))
	for z in [-1.2, 1.2]:
		for i in range(43):
			_box(c, Vector3(-5.75 + i * 0.274, 1.3, z), Vector3(0.105, 2.28, 0.065), rib)
		for y in [0.12, 2.50]:
			_box(c, Vector3(0, y, z), Vector3(12.12, 0.13, 0.10), edge)
		for x in [-6, 6]:
			_box(c, Vector3(x, 1.3, z), Vector3(0.14, 2.55, 0.12), edge)
			for y in [0.12, 2.5]:
				_box(c, Vector3(x, y, z), Vector3(0.20, 0.18, 0.16), ZINC)
	for face: float in [-1.0, 1.0]:
		var lettering_yaw := 0.0 if face > 0.0 else PI
		var title := code.replace("  ", " ")
		var paint_z := face * 1.252
		_label(c, title, Vector3(face * 2.58, 1.51, paint_z), lettering_yaw, 0.0067, "#f5ead3")
		_label(c, "22G1", Vector3(face * 4.93, 2.07, paint_z), lettering_yaw, 0.0038, WHITE)
		for stroke in 3:
			var length_y := 0.22 + 0.13 * stroke
			_box(c, Vector3(face * (0.30 + 0.17 * stroke), 1.27 + length_y * 0.46, paint_z),
				Vector3(0.085, length_y, 0.016), WHITE, Vector3(0, 0, -face * 0.45))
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
