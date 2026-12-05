extends Node3D
## Original first-person carbine for the cargo ship training deck.

const SUPPORT_GRIP := Vector3(-0.028, -0.018, -0.29)
const MUZZLE := Vector3(0.0, 0.045, -0.58)
const SIGHT_HEIGHT := 0.118
const MAGAZINE_WELL := Vector3(0.0, -0.010, -0.147)

var _flash: Node3D
var _cycle: Node3D
var _magazine: Node3D
var _magazine_grip: Marker3D

func build() -> void:
	var body := Node3D.new()
	body.name = "Carbine"
	add_child(body)
	var graphite := _paint(Color("283338"), 0.82)
	var navy := _paint(Color("344f60"), 0.69)
	var teal := _paint(Color("527c7a"), 0.67)
	var shell := _paint(Color("d8d6bc"), 0.70)
	var steel := _paint(Color("53656a"), 0.51, 0.28)
	var rubber := _paint(Color("20282b"), 0.91)
	var orange := _paint(Color("d79043"), 0.64)
	var ready_light := _glow(Color("86f1d2"), 0.42)

	# The open stock keeps the controls and the shooting hand visible from behind.
	_housing(body, "StockSpine", [
		Vector4(0.168, 0.022, 0.033, 0.057),
		Vector4(0.109, 0.022, 0.037, 0.065),
		Vector4(0.023, 0.035, 0.025, 0.070),
	], 0.005, graphite)
	_beam(body, "StockBrace", Vector3(0.0, 0.012, 0.161), Vector3(0.0, 0.051, 0.059), 0.012, navy)
	_housing(body, "StockPad", [
		Vector4(0.177, 0.015, 0.015, 0.049),
		Vector4(0.169, 0.021, 0.009, 0.054),
		Vector4(0.159, 0.020, 0.012, 0.053),
	], 0.005, rubber)
	_box(body, "StockPadInset", Vector3(0, 0.033, 0.177), Vector3(0.018, 0.008, 0.002), teal)
	_box(body, "StockCheek", Vector3(0, 0.065, 0.091), Vector3(0.042, 0.008, 0.081), teal)
	_housing(body, "Receiver", [
		Vector4(0.047, 0.039, -0.004, 0.081),
		Vector4(0.011, 0.052, -0.017, 0.090),
		Vector4(-0.186, 0.052, -0.021, 0.090),
		Vector4(-0.235, 0.041, -0.013, 0.075),
	], 0.011, navy)
	_housing(body, "ForwardHousing", [
		Vector4(-0.171, 0.051, -0.011, 0.084),
		Vector4(-0.221, 0.062, -0.022, 0.087),
		Vector4(-0.411, 0.053, -0.021, 0.075),
		Vector4(-0.473, 0.032, 0.002, 0.063),
	], 0.012, teal)
	_housing(body, "HousingCap", [
		Vector4(-0.421, 0.048, -0.016, 0.074),
		Vector4(-0.448, 0.046, -0.015, 0.075),
		Vector4(-0.479, 0.036, 0.001, 0.069),
	], 0.008, graphite)
	_housing(body, "PaleUpperShell", [
		Vector4(0.023, 0.026, 0.076, 0.090),
		Vector4(-0.008, 0.043, 0.075, 0.099),
		Vector4(-0.180, 0.043, 0.075, 0.099),
		Vector4(-0.222, 0.034, 0.074, 0.085),
	], 0.006, shell)
	_box(body, "UpperInset", Vector3(0, 0.100, -0.112), Vector3(0.024, 0.006, 0.136), graphite)
	_box(body, "UpperAccent", Vector3(0, 0.105, -0.154), Vector3(0.018, 0.004, 0.044), orange)
	_cycle = Node3D.new()
	_cycle.name = "ActionShutter"
	body.add_child(_cycle)

	# Contrast plates, inset vents, and the same visual rhythm on both sides.
	for side: float in [-1.0, 1.0]:
		var plate := _box(body, "ReceiverPlate", Vector3(0.053 * side, 0.048, -0.092), Vector3(0.011, 0.039, 0.127), shell)
		plate.rotation.x = -0.07
		_box(body, "IndicatorBay", Vector3(0.060 * side, 0.056, -0.055), Vector3(0.006, 0.016, 0.048), graphite)
		_box(body, "ReadyLight", Vector3(0.064 * side, 0.056, -0.052), Vector3(0.003, 0.006, 0.028), ready_light)
		_box(body, "ShutterRecess", Vector3(0.061 * side, 0.035, -0.092), Vector3(0.006, 0.010, 0.041), graphite)
		_box(_cycle, "ActionTab", Vector3(0.065 * side, 0.035, -0.103), Vector3(0.006, 0.006, 0.013), steel)
		var slash := _box(body, "SafetyStripe", Vector3(0.060 * side, 0.044, -0.139), Vector3(0.005, 0.031, 0.013), orange)
		slash.rotation.x = -0.46
		var vent := _box(body, "VentPanel", Vector3(0.059 * side, 0.043, -0.318), Vector3(0.010, 0.027, 0.143), navy)
		vent.rotation.y = -0.032 * side
		for i in range(5):
			var notch := _box(body, "CoolingInset", Vector3((0.065 - i * 0.0003) * side, 0.042, -0.267 - i * 0.025),
				Vector3(0.004, 0.006, 0.014), graphite)
			notch.rotation.x = -0.35
		_box(body, "NozzleBrace", Vector3(0.037 * side, 0.052, -0.466), Vector3(0.013, 0.022, 0.042), steel)
		_box(body, "SupportCheek", Vector3(0.046 * side, -0.020, -0.308), Vector3(0.011, 0.009, 0.115), rubber)
		_box(body, "SupportIndex", Vector3(0.051 * side, -0.021, -0.350), Vector3(0.004, 0.006, 0.018), teal)
		_box(body, "SightWing", Vector3(0.015 * side, 0.105, -0.187), Vector3(0.008, 0.022, 0.029), graphite)
		# Enamel escutcheon and etched chevrons on the broad plate facing the camera.
		for i in 3:
			var enamel := _box(body,"PearlInlay",Vector3(side*.060,.040,-.112+i*.010),Vector3(.002,.017,.0035),orange)
			enamel.rotation.x = -.49
		for at: Vector2 in [Vector2(.063,-.145),Vector2(.032,-.041),Vector2(.046,-.363)]:
			var head := CylinderMesh.new()
			head.top_radius = .0046
			head.bottom_radius = .0055
			head.height = .0025
			head.radial_segments = 12
			head.rings = 0
			var stud := _mesh(body,"PanelStud",head,steel)
			stud.position = Vector3(side*(.061 if at.y>-.2 else .058),at.x,at.y)
			stud.rotation.z = side*PI*.5
		for i in 7:
			var inset := _box(body,"GripEmboss",Vector3(side*.022,-.042-i*.0038,.007),Vector3(.003,.0018,.025),graphite)
			inset.rotation.x = .21
	var sight := Vector3(0, SIGHT_HEIGHT, -0.198)
	_box(body, "SightPip", sight, Vector3(0.007, 0.008, 0.006), ready_light)

	# The two clear grip volumes let the hand meshes close around the prop.
	_housing(body, "TriggerGripBody", [
		Vector4(0.036, 0.017, -0.066, -0.006),
		Vector4(0.022, 0.023, -0.084, 0.008),
		Vector4(-0.014, 0.023, -0.079, 0.007),
		Vector4(-0.025, 0.018, -0.060, -0.004),
	], 0.005, rubber)
	_box(body, "GripHeel", Vector3(0, -0.081, 0.009), Vector3(0.036, 0.009, 0.037), navy)
	_beam(body, "GuardFront", Vector3(0, -0.018, -0.084), Vector3(0, -0.052, -0.065), 0.010, graphite)
	_beam(body, "GuardBridge", Vector3(0, -0.052, -0.065), Vector3(0, -0.057, -0.017), 0.010, graphite)
	var paddle := _box(body, "TriggerInset", Vector3(0.001, -0.031, -0.064), Vector3(0.014, 0.021, 0.010), orange)
	paddle.rotation.x = -0.29
	_box(body, "SupportSaddle", Vector3(0, -0.017, -0.307), Vector3(0.085, 0.012, 0.125), rubber)
	for i in range(4):
		_box(body, "SaddleRib", Vector3(0, -0.026, -0.268 - 0.025 * i), Vector3(0.078, 0.007, 0.010), graphite)
	_build_magazine(body, graphite, steel, rubber, orange)

	# The dark aperture, contrasting collar, and a centered attachment for the flare.
	_ring(body, "EmitterTube", Vector3(0, 0.045, -0.478), 0.015, 0.023, 0.074, steel)
	_ring(body, "SafetyCollar", Vector3(0, 0.045, -0.535), 0.015, 0.026, 0.021, orange)
	_ring(body, "MuzzleCrown", Vector3(0, 0.045, -0.555), 0.015, 0.028, 0.025, graphite)
	_marker("TriggerGrip", Vector3.ZERO)
	_marker("SupportGrip", SUPPORT_GRIP)
	_marker("Sight", sight)
	_build_flash(_marker("Muzzle", MUZZLE))

func _build_magazine(body: Node3D, graphite: Material, steel: Material, rubber: Material, orange: Material) -> void:
	_box(body, "MagazineWell", MAGAZINE_WELL + Vector3.DOWN * 0.002, Vector3(0.082, 0.024, 0.101), graphite)
	_magazine = Node3D.new()
	_magazine.name = "Magazine"
	_magazine.position = MAGAZINE_WELL
	body.add_child(_magazine)
	_housing(_magazine, "CellBody", [
		Vector4(0.040, 0.025, -0.091, 0.006),
		Vector4(0.025, 0.033, -0.110, 0.011),
		Vector4(-0.032, 0.032, -0.120, 0.009),
		Vector4(-0.051, 0.025, -0.103, 0.006),
	], 0.007, steel)
	_box(_magazine, "CellFoot", Vector3(0, -0.116, -0.006), Vector3(0.072, 0.012, 0.084), rubber)
	_box(_magazine, "CellHead", Vector3(0, 0.007, -0.005), Vector3(0.044, 0.009, 0.061), orange)
	for side: float in [-1.0, 1.0]:
		_box(_magazine, "CellPanel", Vector3(side * 0.034, -0.052, -0.003), Vector3(0.004, 0.075, 0.046), graphite)
		_box(_magazine, "CellIndex", Vector3(side * 0.037, -0.070, 0.007), Vector3(0.003, 0.034, 0.010), orange)
	_magazine_grip = Marker3D.new()
	_magazine_grip.name = "MagazineGrip"
	_magazine_grip.position = Vector3(-0.025, -0.076, 0.001)
	_magazine.add_child(_magazine_grip)

func _marker(label: String, point: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = point
	add_child(marker)
	return marker

func _build_flash(muzzle: Marker3D) -> void:
	_flash = Node3D.new()
	_flash.name = "MuzzleFlash"
	muzzle.add_child(_flash)
	var amber := _glow(Color("ff994a"), 1.8)
	var ivory := _glow(Color("fff0be"), 3.1)
	var star := SphereMesh.new()
	star.radius = 0.018
	star.height = 0.036
	star.radial_segments = 8
	star.rings = 4
	var core := _mesh(_flash, "FlashCore", star, ivory)
	core.position.z = -0.031
	core.scale = Vector3(0.95, 0.95, 2.6)
	_flash_rays(amber, ivory)
	_flash.hide()

func _flash_rays(outer: Material, inner: Material) -> void:
	for style: int in range(2):
		var saw := SurfaceTool.new()
		saw.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radius := 0.069 if style == 0 else 0.038
		var tips := 6 if style == 0 else 4
		var n := 0.088 if style == 0 else 0.066
		for index in tips:
			var angle := TAU * float(index) / float(tips) + 0.16 * style
			var radial := Vector3(cos(angle), sin(angle), 0.0)
			var tangential := Vector3(-radial.y, radial.x, 0.0)
			var center := Vector3(0, 0, -0.010)
			var lift := 1.75 if radial.y > 0.65 else 1.0
			var fin := center + radial * radius * lift + Vector3.FORWARD * n * (0.68 + 0.28 * float(index % 3))
			_triangle(saw, center - tangential * 0.009, fin, center + tangential * 0.009)
		if style == 1:
			_triangle(saw, Vector3(-0.020, 0.018, -0.028), Vector3(0.004, 0.101, -0.092), Vector3(0.014, 0.018, -0.044))
		_mesh(_flash, "FlashRays", saw.commit(), outer if style == 0 else inner)

static func _paint(tint: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = roughness
	material.metallic = metallic
	return material

static func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var material := _paint(tint, 0.72)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

static func _mesh(parent: Node3D, label: String, geometry: Mesh, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = geometry
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part, true)
	return part

static func _box(parent: Node3D, label: String, center: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var geometry := BoxMesh.new()
	geometry.size = dimensions
	var part := _mesh(parent, label, geometry, material)
	part.position = center
	return part

static func _beam(parent: Node3D, label: String, start: Vector3, end: Vector3, width: float, material: Material) -> void:
	var part := _box(parent, label, start.lerp(end, 0.5), Vector3(width * 2.1, start.distance_to(end) + 0.002, width), material)
	part.basis = Basis(Quaternion(Vector3.UP, start.direction_to(end)))

static func _housing(parent: Node3D, label: String, slices: Array[Vector4], bevel: float, material: Material) -> void:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	geometry.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for row in slices:
		var z := row.x
		var half := row.y
		var low := row.z
		var high := row.w
		rings.append(PackedVector3Array([
			Vector3(-half + bevel, low, z), Vector3(half - bevel, low, z),
			Vector3(half, low + bevel, z), Vector3(half, high - bevel, z),
			Vector3(half - bevel, high, z), Vector3(-half + bevel, high, z),
			Vector3(-half, high - bevel, z), Vector3(-half, low + bevel, z),
		]))
	for i in range(1, rings.size()):
		var back := rings[i - 1]
		var front := rings[i]
		for j in back.size():
			var next := (j + 1) % back.size()
			_triangle(geometry, back[j], back[next], front[j])
			_triangle(geometry, back[next], front[next], front[j])
	var rear := rings[0]
	var tip := rings[-1]
	for i in range(1, rear.size() - 1):
		_triangle(geometry, rear[0], rear[i + 1], rear[i])
		_triangle(geometry, tip[0], tip[i], tip[i + 1])
	geometry.generate_normals()
	_mesh(parent, label, geometry.commit(), material)

static func _ring(parent: Node3D, label: String, rear: Vector3, inner: float, outer: float, depth: float, material: Material) -> void:
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	geometry.set_smooth_group(-1)
	for i in range(24):
		var from := TAU * float(i) / 24.0
		var to := TAU * float(i + 1) / 24.0
		var a := Vector3(cos(from), sin(from), 0)
		var b := Vector3(cos(to), sin(to), 0)
		var front := rear + Vector3.FORWARD * depth
		_triangle(geometry, rear + a * outer, rear + b * outer, front + a * outer)
		_triangle(geometry, rear + b * outer, front + b * outer, front + a * outer)
		_triangle(geometry, front + a * outer, front + b * outer, front + a * inner)
		_triangle(geometry, front + b * outer, front + b * inner, front + a * inner)
		_triangle(geometry, rear + a * inner, front + a * inner, rear + b * inner)
		_triangle(geometry, rear + b * inner, front + a * inner, front + b * inner)
	geometry.generate_normals()
	_mesh(parent, label, geometry.commit(), material)

static func _triangle(geometry: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	geometry.add_vertex(a)
	geometry.add_vertex(b)
	geometry.add_vertex(c)
