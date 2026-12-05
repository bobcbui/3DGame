extends Node3D

const Rules := preload("res://games/defense/defense_rules.gd")
const Landmark := preload("res://scripts/landmark.gd")
const ASTRAL_BASTION := preload("res://games/defense/assets/models/astral_bastion.glb")
const COMPASS_SOCKET := preload("res://games/defense/assets/models/compass_socket.glb")
const ARRIVAL_GATE := preload("res://games/defense/assets/models/arrival_gate.glb")
const SOCKET_TOP := 0.255
const MAPLE := preload("res://games/defense/assets/models/maple.glb")
const WATCHTOWER := preload("res://games/defense/assets/models/glazed_watchtower.glb")
const RELAY_SETTING := preload("res://games/defense/assets/models/relay_setting.glb")
const RELAY_JEWEL := preload("res://games/defense/assets/models/relay_jewel.glb")

const START := Vector3(-0.5, 0.15, 6.1)
const PATH := [
	Vector2(-18, -15), Vector2(-18, -8), Vector2(-10, -8), Vector2(-10, -1),
	Vector2(2, -1), Vector2(2, -11), Vector2(13, -11), Vector2(13, 5),
	Vector2(7, 5), Vector2(7, 12), Vector2(-1, 12), Vector2(-1, 17),
]
const PADS := [
	Vector2(-15.0, -12.0), Vector2(-15.0, -5.0), Vector2(-12.3, -10.7), Vector2(-13, -2.7),
	Vector2(-7.4, -3.7), Vector2(-5.0, 2.25), Vector2(-0.8, -4.8), Vector2(4.8, -7.2),
	Vector2(7.4, -8.2), Vector2(10.8, -13.8), Vector2(15.8, -5.0), Vector2(10.1, 1.2),
	Vector2(10.0, 8.15), Vector2(4, 8.6), Vector2(2.5, 14.7), Vector2(-4, 14.5),
]
const RELAY_LABELS := ["前哨", "中继", "核心"]
const RELAY_STEPS := [7, 9, 11]
const ORCHARD := Color("#657d69")
const WALK := Color("#b69a7d")
const TRIM := Color("#cfa771")
const ROCK := Color("#45545d")
const JADE := Color("#6ee5ca")
const AMBER := Color("#ffb878")
const CAP := Color("#576079")

var lengths := PackedFloat32Array()
var relay_distances := PackedFloat32Array()
static var _units: MeshLibrary
var pads: Array[MeshInstance3D] = []
var relays: Array[MeshInstance3D] = []
var _selection := MeshInstance3D.new()
var _pad_idle: StandardMaterial3D
var _pad_selected: StandardMaterial3D
var _beacon: StandardMaterial3D
var _standby: StandardMaterial3D
var _offline: StandardMaterial3D
var _solid: Dictionary[Color, Array] = {}
var _bubble: SphereMesh
var _ray: CylinderMesh

func prepare() -> void:
	name = "StarlampFort"
	_sky()
	lengths.append(0.0)
	for i in range(1, PATH.size()):
		lengths.append(lengths[-1] + PATH[i - 1].distance_to(PATH[i]))
	for step in RELAY_STEPS:
		relay_distances.append(lengths[step])
	_collider(Vector3(0, -0.19, 0), Vector3(52, 0.38, 48))
	for side: float in [-1.0, 1.0]:
		_collider(Vector3(side * 23.8, 1, 0), Vector3(0.3, 5, 47))
		_collider(Vector3(0, 1, side * 21.0), Vector3(48, 5, 0.3))
	_box(Vector3(0, -0.22, 0), Vector3(54, 0.42, 49), ORCHARD)
	_box(Vector3(0, -1.17, 0), Vector3(53.7, 1.56, 48.75), Color("#536873"))
	_pad_idle = material(Color("#5d9f99"), 0.08)
	_pad_selected = material(Color("#ffcf78"), 0.34)
	_beacon = material(Color("#85f6ca"), 0.79)
	_standby = material(Color("#70a8bd"), 0.30)
	_offline = material(Color("#4e5865"), 0.0)
	_bubble = SphereMesh.new()
	_bubble.radial_segments = 10
	_bubble.rings = 5
	_ray = CylinderMesh.new()
	_ray.rings = 0
	_ray.top_radius = 0.048
	_ray.bottom_radius = 0.072
	_ray.height = 1.0
	_ray.radial_segments = 8

func build_route() -> void:
	for i in range(1, PATH.size()):
		var start: Vector2 = PATH[i - 1]
		var finish: Vector2 = PATH[i]
		var direction := (finish - start).normalized()
		var yaw := atan2(-direction.x, -direction.y)
		var center := at((start + finish) * 0.5)
		var span := start.distance_to(finish)
		_box(center + Vector3.UP * 0.008, Vector3(3.48, 0.025, span + 3.48), Color("#a88777"), yaw)
		_box(center + Vector3.UP * (0.022 + i * 0.0008), Vector3(3.10, 0.023, span + 3.1), WALK, yaw)
		for edge: float in [-1.0, 1.0]:
			var offset := Vector3(edge * 1.45, 0.041, 0).rotated(Vector3.UP, yaw)
			_box(center + offset, Vector3(0.081, 0.012, span), TRIM, yaw)
		for slot in floori(span / 2.35):
			var anchor := at(start + direction * (float(slot) + 0.61) * 2.35, 0.047)
			_box(anchor + Vector3(0, -0.006, 0.93).rotated(Vector3.UP, yaw), Vector3(2.91, 0.007, 0.017), Color("#a58474"), yaw)
			_box(anchor + Vector3(-0.18, 0.0, 0).rotated(Vector3.UP, yaw), Vector3(0.29, 0.012, 0.12), TRIM, yaw + 0.61)
			_box(anchor + Vector3(0.18, 0.0, 0).rotated(Vector3.UP, yaw), Vector3(0.29, 0.012, 0.12), TRIM, yaw - 0.61)
	_gate()
	for i in PADS.size():
		var base := at(PADS[i])
		Landmark.place(self, COMPASS_SOCKET, base)
		var marker := _ring(base + Vector3.UP * SOCKET_TOP, 0.69, 0.755, _pad_idle)
		pads.append(marker)
		for side: float in [-1.0, 1.0]:
			var plate := title_3d("%02d" % (i + 1), base + Vector3(0, 0.278, side * 1.035), Color("#fff1ca"), 40)
			plate.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			plate.pixel_size = 0.0053
			plate.outline_size = 0
			plate.rotation = Vector3(-PI / 2, PI if side < 0 else 0.0, 0)
	_build_selection()
	for i in relay_distances.size():
		var anchor := sample(relay_distances[i])
		var center := anchor + Vector3.UP * 1.27
		var basis := _octagon(1.06, 0.39)
		_part(basis, anchor + Vector3.UP * 0.19, material(ROCK))
		_part(_octagon(0.79, 0.36), anchor + Vector3.UP * 0.39, material(CAP))
		_ring(anchor + Vector3.UP * 0.55, 0.65, 0.82, _standby)
		Landmark.place(self, RELAY_SETTING, anchor + Vector3.UP * 0.49)
		var jewel := Landmark.place(self, RELAY_JEWEL, center, PI * 0.17)
		var core := jewel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		core.material_override = _standby
		relays.append(core)
		title_3d(RELAY_LABELS[i], center + Vector3.UP * 1.35, Color("#fff2c5"), 40)

func decorate() -> void:
	Landmark.place(self, ASTRAL_BASTION, Vector3(-22.2, -0.20, -19.7), 0.57, 1.22)
	for post: Vector2 in [Vector2(-23, -8.5), Vector2(-11, -21), Vector2(0, -21),
			Vector2(22, -20), Vector2(23, -7.2), Vector2(23, 9), Vector2(17, 21), Vector2(-13, 21)]:
		Landmark.place(self, WATCHTOWER, Vector3(post.x, -0.07, post.y), 0.0, 0.88)
	for i in 11:
		var x := -23.6 + i * 4.7
		for z in [-21.2, 20.8]:
			_box(Vector3(x, 0.55, z), Vector3(4.59, 1.18, 0.65), ROCK)
			_box(Vector3(x, 1.15, z), Vector3(4.58, 0.15, 0.88), CAP)
			if i % 2 == 0:
				_lantern(Vector3(x, 0, z))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 23.3, 0.56, 0), Vector3(0.71, 1.2, 42.2), ROCK)
		_box(Vector3(side * 23.3, 1.18, 0), Vector3(0.92, 0.16, 42.1), CAP)
		for index in 5:
			_lantern(Vector3(side * 23.25, 0, -16.0 + index * 8.0))
	for site: Vector2 in [Vector2(-20, 5), Vector2(-12.2, 10), Vector2(-7.1, 16.8),
		Vector2(6.2, 17.2), Vector2(16.2, 11), Vector2(20.1, 2), Vector2(20, -13),
		Vector2(1.4, -16.8), Vector2(-8.5, -15.5), Vector2(-9.6, 6.1), Vector2(19, 16.2)]:
		_tree(at(site))
	for site: Vector2 in [Vector2(-16, 13.9), Vector2(-18, 11.3), Vector2(16.0, -16.1), Vector2(19.9, -16.7)]:
		var center := at(site)
		_box(center + Vector3(0, 0.45, 0), Vector3(1.25, 0.9, 1.25), ROCK, PI * 0.25)
		var diamond := _part(_octagon(0.57, 1.09), center + Vector3(0, 1.22, 0), material(JADE, 0.19))
		diamond.rotation.z = 0.28
	_foothills()
	_flush()

func _build_selection() -> void:
	var arrows := ImmediateMesh.new()
	arrows.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var outward := Vector3(sin(i * PI * 0.5), 0, cos(i * PI * 0.5))
		var tangent := Vector3(outward.z, 0, -outward.x)
		var tip := outward * 1.24
		var tail := outward * 1.46
		arrows.surface_add_vertex(tip)
		arrows.surface_add_vertex(tail + tangent * 0.13)
		arrows.surface_add_vertex(tail - tangent * 0.13)
	arrows.surface_end()
	var glow := material(Color("#ffd483"), 0.34)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_selection.name = "SelectedSocketArrows"
	_selection.mesh = arrows
	_selection.material_override = glow
	_selection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_selection)

func select(index: int) -> void:
	_selection.position = at(PADS[index], 0.021)
	for i in pads.size():
		pads[i].material_override = _pad_selected if i == index else _pad_idle

func show_relays(active: int, health: Array[int]) -> void:
	for i in relays.size():
		relays[i].material_override = _offline if health[i] <= 0 else (_beacon if active == i else _standby)
		relays[i].scale.y = 0.42 if health[i] <= 0 else 1.0

func sample(distance: float) -> Vector3:
	for i in range(1, lengths.size()):
		if distance <= lengths[i]:
			var ratio := clampf(inverse_lerp(lengths[i - 1], lengths[i], distance), 0.0, 1.0)
			return at(PATH[i - 1].lerp(PATH[i], ratio))
	return at(PATH.back())

func at(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x, height, point.y)

func make_trap(kind: String, index: int, tint: Color, tier: int) -> Node3D:
	var key := "%s_%d_%s" % [kind, tier, tint.to_html()]
	var visual := _unit(key)
	if not visual:
		return source_trap(kind, index, tint, tier)
	visual.name = "Trap_%d" % (index + 1)
	visual.position = at(PADS[index], SOCKET_TOP)
	add_child(visual)
	return visual

func source_trap(kind: String, index: int, tint: Color, tier: int) -> Node3D:
	var stand := Node3D.new()
	stand.name = "Trap_%d" % (index + 1)
	stand.position = at(PADS[index], SOCKET_TOP)
	add_child(stand)
	var foot := _octagon(0.58, 0.26)
	_part(foot, Vector3.UP * 0.16, material(ROCK), stand)
	_part(_octagon(0.46, 0.28), Vector3.UP * 0.42, material(CAP), stand)
	_ring(Vector3.UP * 0.35, 0.41, 0.53, material(tint, 0.35), stand)
	var glow := material(tint, 0.18)
	var brass := material(Color("#bf8c53"))
	brass.metallic = 0.38
	brass.roughness = 0.46
	var patina := material(Color("#417d77"))
	_part(_octagon(0.53, 0.13, 0.46), Vector3.UP * 0.54, brass, stand)
	for tooth in 12:
		var angle := TAU * tooth / 12.0
		var rim := Vector3(sin(angle) * 0.48, 0.29, cos(angle) * 0.48)
		_part(_small_box(Vector3(0.12, 0.16, 0.14)), rim, brass, stand).rotation.y = angle
	for side: float in [-1.0, 1.0]:
		var axle := _part(_octagon(0.23, 0.12), Vector3(side * 0.38, 0.71, 0), brass, stand)
		axle.rotation.z = PI * 0.5
		var hub := _part(_octagon(0.12, 0.14), Vector3(side * 0.42, 0.71, 0), patina, stand)
		hub.rotation.z = PI * 0.5
	var top := _part(_octagon(0.25 if kind == "arc" else 0.39, 0.48),
		Vector3.UP * (0.81 if kind in ["bolt", "arc"] else 0.65), glow if kind == "arc" else patina, stand)
	top.rotation.z = 0.29 if kind == "arc" else 0.0
	if kind == "bolt":
		for side: float in [-1.0, 1.0]:
			var stem := _part(_small_box(Vector3(0.19, 0.14, 0.81)),
				Vector3(side * 0.24, 0.87, -0.21), glow, stand)
			stem.rotation.y = -side * 0.15
			for band in 3:
				var collar := _part(_octagon(0.138, 0.055),
					Vector3(side * (0.25 + band * 0.021), 0.87, -0.28-band*0.14), brass, stand)
				collar.rotation.x = PI * 0.5
	elif kind == "frost":
		_ring(Vector3.UP * 0.84, 0.39, 0.57, glow, stand)
		for i in 5:
			var angle := TAU * i / 5.0
			var crystal := _part(_octagon(0.11, 0.37, 0.012),
				Vector3(sin(angle)*0.38, 0.91, cos(angle)*0.38), glow, stand)
			crystal.rotation = Vector3(0.30*cos(angle), 0, -0.30*sin(angle))
	elif kind == "blast":
		_part(_small_box(Vector3(0.57, 0.25, 0.49)), Vector3(0, 0.70, -0.24), patina, stand)
		var lens := _ring(Vector3(0, 0.79, -0.51), 0.17, 0.24, brass, stand)
		lens.rotation.x = PI * 0.5
		_part(_octagon(0.14, 0.26, 0.045), Vector3(0, 0.80, -0.54), glow, stand).rotation.x = -PI*0.5
	else:
		for side: float in [-1.0, 1.0]:
			_part(_small_box(Vector3(0.12, 0.46, 0.12)), Vector3(side * 0.42, 0.72, 0), glow, stand)
	if tier > 1:
		for side: float in [-1, 1]:
			var height := 0.36 + tier*0.14
			_part(_small_box(Vector3(0.048,height,0.060)),Vector3(side*0.32,0.66+height*0.5,0.03),brass,stand)
	for level in range(1, tier):
		_ring(Vector3.UP * (0.98 + level * 0.14), 0.29, 0.36, glow, stand)
	return stand

func make_enemy(tint: Color, amount: float) -> Node3D:
	var visual := _unit(tint.to_html())
	if not visual:
		return source_enemy(tint, amount)
	visual.name = "PathDrone"
	visual.scale = Vector3.ONE * amount
	add_child(visual)
	return visual

func _unit(key: String) -> MeshInstance3D:
	if _units == null:
		_units = load("res://games/defense/assets/models/units.res")
	var id := _units.find_item_by_name(key)
	if id < 0:
		return null
	var visual := MeshInstance3D.new()
	visual.mesh = _units.get_item_mesh(id)
	return visual

func source_enemy(tint: Color, amount: float) -> Node3D:
	var drone := Node3D.new()
	drone.name = "PathDrone"
	drone.scale = Vector3.ONE * amount
	add_child(drone)
	var shell := material(tint)
	var casing := material(Color("#384759"))
	var light := material(tint.lightened(0.20), 0.48)
	_part(_octagon(0.49, 0.47), Vector3.UP * 0.58, casing, drone)
	_part(_octagon(0.44, 0.32), Vector3.UP * 0.87, shell, drone)
	_ring(Vector3.UP * 0.97, 0.26, 0.40, casing, drone)
	var socket := _part(_octagon(0.20, 0.12), Vector3(0, 0.81, -0.42), casing, drone)
	socket.rotation.x = PI * 0.5
	_part(_octagon(0.13, 0.15, 0.078), Vector3(0, 0.81, -0.48), light, drone).rotation.x = -PI * 0.5
	for i in 6:
		var angle := TAU * i / 6
		_part(_octagon(0.036, 0.09), Vector3(sin(angle)*0.36, 1.025, cos(angle)*0.36), casing, drone)
	for side: float in [-1.0, 1.0]:
		_part(_octagon(0.22, 0.19), Vector3(side * 0.51, 0.55, 0.02), shell, drone)
		_part(_small_box(Vector3(0.19, 0.31, 0.57)), Vector3(side * 0.34, 0.27, 0.02), casing, drone)
	for side: float in [-1,1]:
		if tint.is_equal_approx(Rules.ENEMIES.guard.color):
			var shield := _part(_small_box(Vector3(0.15,0.56,0.57)),Vector3(side*0.52,0.69,-0.02),shell,drone)
			shield.rotation.z = -side*0.16
		elif tint.is_equal_approx(Rules.ENEMIES.runner.color):
			var vane := _part(_small_box(Vector3(0.07,0.18,0.56)),Vector3(side*0.43,0.88,0.19),shell,drone)
			vane.rotation.x = -0.45
		elif tint.is_equal_approx(Rules.ENEMIES.boss.color):
			var crest := _part(_octagon(0.15,0.49,0.018),Vector3(side*0.27,1.16,0),light,drone)
			crest.rotation.z = -side*0.35
		else:
			_part(_small_box(Vector3(0.025,0.27,0.025)),Vector3(side*0.25,1.15,0),casing,drone)
			_part(_octagon(0.042,0.064),Vector3(side*0.25,1.30,0),light,drone)
	_ring(Vector3.UP * 0.15, 0.31, 0.44, light, drone)
	return drone

func trace(from: Vector3, to: Vector3, tint: Color) -> void:
	if from.distance_squared_to(to) <= 0.02:
		return
	var beam := _part(_ray, (from + to) * 0.5, material(tint, 0.87))
	beam.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	beam.scale.y = from.distance_to(to)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().create_timer(0.12).timeout.connect(beam.queue_free)
	burst(to, tint, 0.37)

func burst(position_3d: Vector3, tint: Color, radius: float) -> void:
	var spark := _part(_bubble, position_3d, material(tint, 0.72))
	spark.scale = Vector3.ONE * radius
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var animation := create_tween()
	animation.tween_property(spark, "scale", Vector3.ZERO, 0.22)
	animation.tween_callback(spark.queue_free)

func title_3d(caption: String, position_3d: Vector3, tint: Color, points: int, parent: Node3D = null) -> Label3D:
	var label_3d := Label3D.new()
	label_3d.font = preload("res://assets/ui_font.ttc")
	label_3d.text = caption
	label_3d.font_size = points
	label_3d.outline_size = 6
	label_3d.modulate = tint
	label_3d.pixel_size = 0.008
	label_3d.position = position_3d
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var holder := parent if parent else self
	holder.add_child(label_3d)
	return label_3d

func _gate() -> void:
	var entry := at(PATH[0])
	Landmark.place(self, ARRIVAL_GATE, entry)
	var sign := title_3d("机械军团入口", entry + Vector3(0, 3.51, 0.54), Color("#fff1d1"), 41)
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.pixel_size = 0.0068
	sign.outline_size = 0

func _lantern(base: Vector3) -> void:
	_box(base + Vector3.UP * 0.87, Vector3(0.81, 1.75, 0.81), ROCK)
	_box(base + Vector3.UP * 1.77, Vector3(0.68, 0.27, 0.68), JADE)
	_box(base + Vector3.UP * 1.97, Vector3(0.91, 0.14, 0.91), CAP)

func _tree(position_3d: Vector3) -> void:
	var yaw := fposmod(position_3d.x + position_3d.z, TAU)
	Landmark.place(self, MAPLE, position_3d, yaw, 0.48 + 0.025 * sin(yaw))
	_box(position_3d + Vector3.UP * 0.09, Vector3(1.47, 0.18, 1.47), CAP, PI * 0.25)

func _foothills() -> void:
	_box(Vector3(0, -2.35, 0), Vector3(235, 0.35, 220), Color("#58747f"))
	var hill := SphereMesh.new()
	hill.radial_segments = 10
	hill.rings = 5
	for i in 12:
		var angle := float(i) * TAU / 12.0
		var foot := Vector3(cos(angle) * 55.0, -4.4, sin(angle) * 51.0)
		var ridge := _part(hill, foot, material(Color("#61848d").darkened(float(i % 3) * 0.09)))
		ridge.scale = Vector3(31.3, 9.4 + (i % 4) * 2.1, 24.1)
		ridge.rotation.y = angle
		for side: float in [-1.0, 1.0]:
			var tree_point := Vector3(cos(angle + side * 0.10) * 34.0, -2.2, sin(angle + side * 0.10) * 31.0)
			var crown := _part(_octagon(1.45, 4.3 + float(i % 3), 0.15), tree_point + Vector3.UP * 2.8, material(Color("#41696f")))
			crown.rotation.y = angle * 0.6

func _sky() -> void:
	var environment := WorldEnvironment.new()
	var look := Environment.new()
	var sky := Sky.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://assets/illustrated_clouds.gdshader")
	clouds.set_shader_parameter("horizon", Color("#ffc299"))
	clouds.set_shader_parameter("zenith", Color("#676caa"))
	clouds.set_shader_parameter("cloud_shadow", Color("#bb8f9c"))
	clouds.set_shader_parameter("cloud_light", Color("#ffe1b5"))
	sky.sky_material = clouds
	look.sky = sky
	look.background_mode = Environment.BG_SKY
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color("#c0d6ec")
	look.ambient_light_energy = 0.58
	look.fog_enabled = true
	look.fog_light_color = Color("#abafc5")
	look.fog_density = 0.0049
	look.fog_sky_affect = 0.12
	environment.environment = look
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -54, 0)
	sun.light_color = Color("#ffdbb5")
	sun.light_energy = 0.84
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 72
	add_child(sun)

func _collider(center: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var block := BoxShape3D.new()
	block.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = block
	body.add_child(collision)
	add_child(body)

func _box(point: Vector3, dimensions: Vector3, tint: Color, angle := 0.0) -> void:
	if not _solid.has(tint):
		_solid[tint] = []
	var basis := Basis(Vector3.UP, angle).scaled_local(dimensions)
	_solid[tint].append(Transform3D(basis, point))

func _flush() -> void:
	var cube := _small_box(Vector3.ONE)
	for tint: Color in _solid:
		var poses: Array = _solid[tint]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		if tint == WALK:
			var pavers := ShaderMaterial.new()
			pavers.shader = preload("res://games/defense/old_paving.gdshader")
			group.material_override = pavers
		elif tint == ORCHARD:
			var grass := ShaderMaterial.new()
			grass.shader = preload("res://games/defense/fort_grass.gdshader")
			group.material_override = grass
		else:
			group.material_override = material(tint, 0.35 if tint == JADE else 0.0)
		add_child(group)
	_solid.clear()

func _ring(position_3d: Vector3, inside: float, outside: float, surface: Material, parent: Node3D = null) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inside
	ring.outer_radius = outside
	ring.rings = 18
	ring.ring_segments = 6
	return _part(ring, position_3d, surface, parent)

func _part(mesh: Mesh, position_3d: Vector3, surface: Material, parent: Node3D = null) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = position_3d
	piece.material_override = surface
	var holder := parent if parent else self
	holder.add_child(piece)
	return piece

func _octagon(radius: float, height: float, peak := -1.0) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.rings = 0
	mesh.bottom_radius = radius
	mesh.top_radius = radius if peak < 0 else peak
	mesh.height = height
	mesh.radial_segments = 8
	return mesh

func _small_box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func material(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.72
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = tint
		paint.emission_energy_multiplier = glow
	return paint
