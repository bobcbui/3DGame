extends RefCounted

const RoadView := preload("res://games/cultivation/cultivation_road_view.gd")
const TAIL_RADII := [0.205, 0.176, 0.144, 0.106, 0.062]
const TAIL_STEP := 0.25

static var _templates: Dictionary = {}
static var _colors: Dictionary = {}
static var _ball: SphereMesh
static var _tube: CylinderMesh
static var _cone: CylinderMesh

static func build(parent: Node3D, species: String, seed_text: String) -> Node3D:
	if species == "road_wolf":
		species = "wolf"
	if species not in ["wolf", "crane", "stag", "serpent"]:
		return null
	if not _templates.has(species):
		_templates[species] = _pack(species)
	var scene: PackedScene = _templates[species]
	var animal := scene.instantiate() as Node3D
	var sample := float(posmod(seed_text.hash(), 997)) / 996.0
	animal.scale = Vector3.ONE * lerpf(0.92, 1.035, sample)
	animal.set_meta("species", species)
	animal.set_meta("stride_phase", sample * TAU)
	animal.set_meta("idle_phase", sample * TAU)
	animal.set_meta("gait", sample * TAU)
	parent.add_child(animal)
	pose(animal, 0.0, 0.0)
	return animal

static func pose(model: Node3D, delta: float, speed: float) -> void:
	if not is_instance_valid(model):
		return
	var species: String = model.get_meta("species")
	if species == "wolf":
		RoadView.pose_wolf(model, delta, speed)
		return
	var motion := clampf(speed, 0.0, 3.0)
	var stride_phase := fposmod(float(model.get_meta("stride_phase")) + delta * (3.4 + motion * 4.4), TAU)
	var idle_phase := fposmod(float(model.get_meta("idle_phase")) + delta * 2.05, TAU)
	model.set_meta("stride_phase", stride_phase)
	model.set_meta("idle_phase", idle_phase)
	var step := sin(stride_phase)
	var sway := sin(idle_phase)
	match species:
		"crane":
			var stride := step * minf(motion * 0.28, 0.61)
			_pivot(model, "LeftLeg").rotation.x = stride
			_pivot(model, "RightLeg").rotation.x = -stride
			_pivot(model, "Neck").rotation.x = sway * 0.063 + cos(stride_phase * 2.0) * motion * 0.018
			var flex := 0.035 + sway * 0.027 + absf(step) * motion * 0.052
			_pivot(model, "LeftWing").rotation.z = -flex
			_pivot(model, "RightWing").rotation.z = flex
		"stag":
			var stride := step * minf(motion * 0.27, 0.55)
			_pivot(model, "LeftFront").rotation.x = stride
			_pivot(model, "RightHind").rotation.x = stride
			_pivot(model, "RightFront").rotation.x = -stride
			_pivot(model, "LeftHind").rotation.x = -stride
			var head := _pivot(model, "Head")
			head.rotation.x = sin(idle_phase + 0.34) * 0.039 + cos(stride_phase * 2.0) * motion * 0.018
			head.rotation.y = sway * 0.08
			_pivot(model, "Tail").rotation.y = sin(idle_phase * 2.0) * 0.15
		"serpent":
			var neck := _pivot(model, "Neck")
			neck.rotation.y = sway * 0.15 + step * motion * 0.052
			neck.rotation.x = sin(idle_phase + 0.5) * 0.052
			var segment := _pivot(model, "Tail")
			for index in TAIL_RADII.size():
				segment.rotation.y = sin(idle_phase - float(index) * 0.84) * 0.17 + \
					sin(stride_phase - float(index) * 0.82) * motion * 0.087
				segment = segment.get_node_or_null("Next") as Node3D

static func _pack(species: String) -> PackedScene:
	_prepare_primitives()
	var model := Node3D.new()
	model.name = species.capitalize()
	match species:
		"wolf":
			var wolf := RoadView.build_wolf(model)
			model.remove_child(wolf)
			model.free()
			model = wolf
		"crane":
			_build_crane(model)
		"stag":
			_build_stag(model)
		"serpent":
			_build_serpent(model)
	_set_owners(model, model)
	var scene := PackedScene.new()
	scene.pack(model)
	model.free()
	return scene

static func _build_crane(model: Node3D) -> void:
	var ivory := _paint("eee8d8")
	var ink := _paint("435062")
	var feet := _paint("795950")
	var red := _paint("c4615e")
	var beak := _paint("d7a564")
	var plume: Dictionary = {}
	_oval(plume, ivory, Vector3(0, 0.89, -0.09), Vector3(0.50, 0.39, 0.81))
	_oval(plume, ivory, Vector3(0, 0.92, 0.22), Vector3(0.34, 0.37, 0.37))
	for side: float in [-1.0, 1.0]:
		_spike(plume, ink, Vector3(side * 0.10, 0.93, -0.34), Vector3(side * 0.19, 0.99, -0.76), 0.093)
		var wing := _anchor(model, "LeftWing" if side < 0.0 else "RightWing", Vector3(side * 0.189, 0.95, 0.04))
		var folded: Dictionary = {}
		_oval(folded, ink, Vector3(side * 0.067, -0.074, -0.15), Vector3(0.19, 0.23, 0.63))
		_oval(folded, ivory, Vector3(side * 0.093, -0.009, -0.105), Vector3(0.17, 0.16, 0.52))
		_spike(folded, ink, Vector3(side * 0.075, -0.064, -0.32), Vector3(side * 0.11, -0.064, -0.61), 0.092)
		_finish(wing, folded)
		var leg := _anchor(model, "LeftLeg" if side < 0.0 else "RightLeg", Vector3(side * 0.128, 0.79, -0.055))
		var toes: Dictionary = {}
		_rod(toes, feet, Vector3.ZERO, Vector3(0, -0.39, -0.09), 0.040)
		_rod(toes, feet, Vector3(0, -0.39, -0.09), Vector3(0, -0.74, 0.08), 0.029)
		for toe: float in [-1.0, 0.0, 1.0]:
			_spike(toes, feet, Vector3(0, -0.74, 0.08), Vector3(toe * 0.062, -0.758, 0.24), 0.022)
		_finish(leg, toes)
	_finish(model, plume)
	var neck := _anchor(model, "Neck", Vector3(0, 0.98, 0.18))
	var head: Dictionary = {}
	_rod(head, ivory, Vector3.ZERO, Vector3(0, 0.23, 0.22), 0.112)
	_oval(head, ivory, Vector3(0, 0.22, 0.218), Vector3(0.22, 0.22, 0.21))
	_rod(head, ivory, Vector3(0, 0.24, 0.232), Vector3(0, 0.53, 0.11), 0.084)
	_oval(head, ivory, Vector3(0, 0.58, 0.18), Vector3(0.235, 0.231, 0.32))
	_oval(head, red, Vector3(0, 0.674, 0.18), Vector3(0.185, 0.079, 0.233))
	_spike(head, beak, Vector3(0, 0.56, 0.315), Vector3(0, 0.51, 0.69), 0.071)
	for side: float in [-1.0, 1.0]:
		_oval(head, ink, Vector3(side * 0.103, 0.594, 0.253), Vector3(0.062, 0.046, 0.060))
	_finish(neck, head)

static func _build_stag(model: Node3D) -> void:
	var russet := _paint("a2684d")
	var chestnut := _paint("774e42")
	var cream := _paint("e1c79b")
	var hoof := _paint("473f40")
	var ivory := _paint("cbaf7f")
	var trunk: Dictionary = {}
	_oval(trunk, russet, Vector3(0, 0.83, -0.11), Vector3(0.54, 0.55, 1.20))
	_oval(trunk, chestnut, Vector3(0, 0.81, -0.51), Vector3(0.47, 0.55, 0.58))
	_oval(trunk, russet, Vector3(0, 0.91, 0.36), Vector3(0.51, 0.59, 0.54))
	_oval(trunk, cream, Vector3(0, 0.68, 0.019), Vector3(0.43, 0.24, 0.77))
	var tail := _anchor(model, "Tail", Vector3(0, 0.94, -0.72))
	var tuft: Dictionary = {}
	_spike(tuft, cream, Vector3.ZERO, Vector3(0, -0.107, -0.26), 0.081)
	_finish(tail, tuft)
	for side: float in [-1.0, 1.0]:
		for index in 3:
			var spot := Vector3(side * (0.233 + 0.009 * index), 0.973 - index * 0.028, -0.48 + index * 0.14)
			_oval(trunk, cream, spot, Vector3(0.075, 0.050, 0.092))
		var flank := "Left" if side < 0.0 else "Right"
		for row: float in [-1.0, 1.0]:
			var end := "Front" if row > 0.0 else "Hind"
			var foot := _anchor(model, flank + end, Vector3(side * 0.182, 0.74, row * 0.39))
			var leg: Dictionary = {}
			var knee := Vector3(0, -0.34, -0.086 if row < 0.0 else 0.026)
			_rod(leg, russet, Vector3.ZERO, knee, 0.077)
			_rod(leg, chestnut, knee, Vector3(0, -0.67, 0.053), 0.046)
			_oval(leg, hoof, Vector3(0, -0.689, 0.081), Vector3(0.133, 0.105, 0.197))
			_finish(foot, leg)
	_finish(model, trunk)
	var head := _anchor(model, "Head", Vector3(0, 0.96, 0.29))
	var profile: Dictionary = {}
	_rod(profile, russet, Vector3.ZERO, Vector3(0, 0.32, 0.27), 0.162)
	_oval(profile, cream, Vector3(0, 0.17, 0.278), Vector3(0.21, 0.26, 0.17))
	_oval(profile, russet, Vector3(0, 0.38, 0.32), Vector3(0.36, 0.29, 0.44))
	_oval(profile, cream, Vector3(0, 0.32, 0.52), Vector3(0.245, 0.17, 0.25))
	_oval(profile, hoof, Vector3(0, 0.345, 0.625), Vector3(0.156, 0.10, 0.091))
	for side: float in [-1.0, 1.0]:
		_oval(profile, hoof, Vector3(side * 0.155, 0.405, 0.416), Vector3(0.073, 0.056, 0.072))
		_spike(profile, russet, Vector3(side * 0.127, 0.444, 0.24), Vector3(side * 0.326, 0.537, 0.126), 0.092)
		var base := Vector3(side * 0.111, 0.48, 0.26)
		var split := Vector3(side * 0.205, 0.63, 0.19)
		var crown := Vector3(side * 0.276, 0.77, 0.094)
		_rod(profile, ivory, base, split, 0.041)
		_rod(profile, ivory, split, crown, 0.034)
		_spike(profile, ivory, crown, Vector3(side * 0.35, 0.886, 0.061), 0.035)
		_spike(profile, ivory, split, Vector3(side * 0.22, 0.804, 0.275), 0.044)
		_spike(profile, ivory, crown, Vector3(side * 0.291, 0.85, -0.054), 0.036)
	_finish(head, profile)

static func _build_serpent(model: Node3D) -> void:
	var jade := _paint("519680")
	var deep := _paint("305763")
	var mint := _paint("9fc4a0")
	var eye := _paint("e9b665")
	var pupil := _paint("263b45")
	var tongue := _paint("bb6b68")
	var neck := _anchor(model, "Neck", Vector3(0, 0.13, 0.12))
	var head: Dictionary = {}
	_oval(head, jade, Vector3(0, 0.08, -0.017), Vector3(0.43, 0.39, 0.39))
	_rod(head, jade, Vector3(0, 0.051, 0.09), Vector3(0, 0.36, 0.22), 0.154)
	_oval(head, jade, Vector3(0, 0.317, 0.21), Vector3(0.309, 0.36, 0.32))
	_rod(head, mint, Vector3(0, 0.102, 0.188), Vector3(0, 0.49, 0.308), 0.111)
	_oval(head, jade, Vector3(0, 0.54, 0.31), Vector3(0.43, 0.24, 0.49))
	_oval(head, deep, Vector3(0, 0.58, 0.29), Vector3(0.453, 0.22, 0.47))
	_oval(head, mint, Vector3(0, 0.484, 0.46), Vector3(0.292, 0.113, 0.38))
	_oval(head, jade, Vector3(0, 0.54, 0.511), Vector3(0.32, 0.122, 0.29))
	_rod(head, tongue, Vector3(0, 0.49, 0.61), Vector3(0, 0.48, 0.731), 0.014)
	for side: float in [-1.0, 1.0]:
		_oval(head, eye, Vector3(side * 0.179, 0.58, 0.451), Vector3(0.10, 0.079, 0.10))
		_oval(head, pupil, Vector3(side * 0.219, 0.581, 0.467), Vector3(0.03, 0.060, 0.023))
		_spike(head, tongue, Vector3(0, 0.48, 0.725), Vector3(side * 0.036, 0.459, 0.798), 0.013)
	_finish(neck, head)
	var link := _anchor(model, "Tail", Vector3(0, 0, 0.12))
	for index in TAIL_RADII.size():
		var radius: float = TAIL_RADII[index]
		var segment: Dictionary = {}
		if index == TAIL_RADII.size() - 1:
			_spike(segment, deep, Vector3(0, radius + 0.035, 0.05), Vector3(0, 0.034, -0.34), radius)
		else:
			_oval(segment, jade, Vector3(0, radius * 0.76 + 0.037, -0.115),
				Vector3(radius * 2.14, radius * 1.65, 0.49))
			_oval(segment, deep, Vector3(0, radius * 1.42 + 0.032, -0.092),
				Vector3(radius * 1.53, radius * 0.44, 0.31))
			_oval(segment, mint, Vector3(0, radius * 0.41 + 0.034, -0.14),
				Vector3(radius * 1.68, radius * 0.72, 0.39))
		_finish(link, segment)
		if index < TAIL_RADII.size() - 1:
			link = _anchor(link, "Next", Vector3(0, 0, -TAIL_STEP))

static func _prepare_primitives() -> void:
	if _ball != null:
		return
	_ball = SphereMesh.new()
	_ball.radial_segments = 10
	_ball.rings = 5
	_tube = CylinderMesh.new()
	_tube.radial_segments = 7
	_tube.height = 1.0
	_tube.top_radius = 1.0
	_tube.bottom_radius = 1.0
	_cone = CylinderMesh.new()
	_cone.radial_segments = 6
	_cone.height = 1.0
	_cone.top_radius = 0.0
	_cone.bottom_radius = 1.0

static func _oval(group: Dictionary, paint: Material, at: Vector3, dimensions: Vector3) -> void:
	_append(group, paint, _ball, Transform3D(Basis.from_scale(dimensions), at))

static func _rod(group: Dictionary, paint: Material, start: Vector3, end: Vector3, radius: float) -> void:
	_append(group, paint, _tube, _axis_transform(start, end, radius))

static func _spike(group: Dictionary, paint: Material, start: Vector3, tip: Vector3, radius: float) -> void:
	_append(group, paint, _cone, _axis_transform(start, tip, radius))

static func _axis_transform(start: Vector3, end: Vector3, radius: float) -> Transform3D:
	var axis := end - start
	var direction := Basis(Quaternion(Vector3.UP, axis.normalized()))
	return Transform3D(direction.scaled_local(Vector3(radius, axis.length(), radius)), start.lerp(end, 0.5))

static func _append(group: Dictionary, paint: Material, mesh: Mesh, placement: Transform3D) -> void:
	var surface := group.get(paint) as SurfaceTool
	if surface == null:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(paint)
		group[paint] = surface
	surface.append_from(mesh, 0, placement)

static func _finish(parent: Node3D, group: Dictionary) -> void:
	var geometry := ArrayMesh.new()
	for surface: SurfaceTool in group.values():
		surface.commit(geometry)
	var part := MeshInstance3D.new()
	part.mesh = geometry
	parent.add_child(part)

static func _paint(hex: String) -> StandardMaterial3D:
	if not _colors.has(hex):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(hex)
		material.roughness = 0.90
		_colors[hex] = material
	return _colors[hex]

static func _anchor(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = node_name
	anchor.position = at
	parent.add_child(anchor)
	return anchor

static func _pivot(model: Node3D, path: NodePath) -> Node3D:
	return model.get_node(path) as Node3D

static func _set_owners(parent: Node, owner: Node) -> void:
	for child in parent.get_children():
		child.owner = owner
		_set_owners(child, owner)
