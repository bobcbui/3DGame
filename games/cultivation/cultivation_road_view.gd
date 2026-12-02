extends RefCounted

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const Road := preload("res://games/cultivation/cultivation_road_event.gd")
const FONT := preload("res://assets/ui_font.ttc")
const MERCHANT_APPEARANCE := {
	"name": "沈砚荷", "face_width": 49.0, "face_length": 58.0,
	"eye_color": "#8e6047", "hair_color": "#4d3537", "skin_color": "#ebc2a7",
	"outfit_color": "#607568", "bangs": 2, "hair_length": 56.0, "smile": 57.0,
}

static func build(parent: Node3D, ground_at: Callable) -> Node3D:
	var root := _anchor(parent, "JourneyRoad", Vector3.ZERO)
	var timber := _material(Color("63483a"))
	var pine := _material(Color("98785a"))
	var iron := _material(Color("3f484c"))
	var brass := _material(Color("ba8b53"))
	var paper := _material(Color("d89664"))
	var light := _material(Color("f3be79"), true)
	var cart := _anchor(root, "Cart", _point(Journey.ROAD_START, ground_at))
	cart.rotation.y = PI
	_build_cart(cart, timber, pine, iron, brass, light)

	var tracks := _anchor(root, "Tracks", _point(Journey.ROAD_TRACK, ground_at))
	var direction := Journey.ROAD_TRACK.direction_to(Journey.ROAD_SIGIL)
	var distance := Journey.ROAD_TRACK.distance_to(Journey.ROAD_SIGIL)
	for index in range(14):
		var forward := float(index) / 13.0
		var offset := direction * (0.28 + forward * (distance - 0.72))
		for side: float in [-1.0, 1.0]:
			var at := Journey.ROAD_TRACK + offset + direction.orthogonal() * (side * 0.31)
			var mark := _block(tracks, _point(at, ground_at) - tracks.position + Vector3.UP * 0.035,
				Vector3(0.12, 0.026, 0.30 if index % 2 == 0 else 0.22), timber)
			mark.rotation.y = atan2(direction.x, direction.y)
	_caption(tracks, "草间拖痕", 0.74, Color("ffe6bf"))

	var sigil := _anchor(root, "Sigil", _point(Journey.ROAD_SIGIL, ground_at))
	_build_sigil(sigil, timber, iron, paper, light)
	sigil.hide()
	return root

static func sync(root: Node3D, event: Road, height_at: Callable, delta := 0.0) -> void:
	var cart := root.get_node("Cart") as Node3D
	var tracks := root.get_node("Tracks") as Node3D
	var sigil := root.get_node("Sigil") as Node3D
	cart.visible = event.phase != Road.Phase.DONE
	tracks.visible = event.phase in [Road.Phase.WAITING, Road.Phase.TRACK]
	sigil.visible = event.phase == Road.Phase.TRACK
	var caption := cart.get_node("CartCaption") as Label3D
	caption.text = "沈砚荷 · 待援药车"
	if event.phase == Road.Phase.ESCORT:
		caption.text = "沈砚荷 · 药车受阻" if event.time_left > 0.0 else "沈砚荷 · 护送过桥"
	var previous: Vector2 = cart.get_meta("point", Journey.ROAD_START)
	var movement: Vector2 = event.cart - previous
	var distance := movement.length()
	if event.phase == Road.Phase.ESCORT and distance > 0.001:
		cart.rotation.y = atan2(movement.x, movement.y)
		for wheel_name in ["WheelLeft", "WheelRight"]:
			var wheel := cart.get_node(wheel_name) as Node3D
			wheel.rotation.x -= distance / 0.36
	elif event.phase == Road.Phase.WAITING:
		cart.rotation.y = PI
	cart.position = _point(event.cart, height_at)
	cart.set_meta("point", event.cart)
	if delta > 0.0 and cart.visible:
		var merchant := cart.get_node("Merchant") as Avatar
		var speed := distance / delta if event.phase == Road.Phase.ESCORT else 0.0
		merchant.animate(delta, speed)

static func _build_cart(cart: Node3D, timber: Material, pine: Material, iron: Material,
		brass: Material, light: Material) -> void:
	_block(cart, Vector3(0, 0.39, -0.24), Vector3(1.42, 0.19, 1.98), timber)
	for side: float in [-1.0, 1.0]:
		_block(cart, Vector3(side * 0.66, 0.61, -0.24), Vector3(0.13, 0.34, 1.93), pine)
		var grip := _block(cart, Vector3(side * 0.39, 0.47, 1.03), Vector3(0.13, 0.14, 0.91), timber)
		grip.rotation.y = -side * 0.17
		_build_wheel(cart, side, timber, iron, brass)
	_block(cart, Vector3(0, 0.62, -1.16), Vector3(1.43, 0.29, 0.12), pine)
	_block(cart, Vector3(-0.25, 0.72, -0.32), Vector3(0.55, 0.48, 0.66), iron)
	_block(cart, Vector3(-0.25, 0.99, -0.32), Vector3(0.62, 0.09, 0.71), timber)
	_block(cart, Vector3(-0.25, 0.79, -0.69), Vector3(0.16, 0.14, 0.049), brass)
	for position: Vector3 in [Vector3(0.36, 0.63, -0.64), Vector3(0.35, 0.68, 0.02)]:
		_round(cart, position, Vector3(0.47, 0.39, 0.50), pine)
		_block(cart, position + Vector3.UP * 0.21, Vector3(0.14, 0.07, 0.16), brass)
	_rod(cart, Vector3(0.52, 0.66, -0.93), Vector3(0.52, 1.57, -0.93), 0.045, timber)
	_drum(cart, Vector3(0.52, 1.50, -0.93), 0.09, 0.16, 0.15, light, 8)
	_drum(cart, Vector3(0.52, 1.60, -0.93), 0.035, 0.15, 0.05, brass, 8)
	var merchant := Avatar.spawn_in_world(cart, Profile.seeded_character("road_herb_merchant", MERCHANT_APPEARANCE))
	merchant.name = "Merchant"
	merchant.position = Vector3(-1.04, 0, 0.69)
	_caption(cart, "沈砚荷 · 待援药车", 2.48, Color("ffe1ab")).name = "CartCaption"

static func _build_wheel(cart: Node3D, side: float, timber: Material, iron: Material, brass: Material) -> void:
	var wheel := _anchor(cart, "WheelLeft" if side < 0.0 else "WheelRight", Vector3(side * 0.83, 0.36, -0.35))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.29
	rim.outer_radius = 0.37
	rim.rings = 14
	rim.ring_segments = 6
	_mesh(wheel, rim, Vector3.ZERO, iron).rotation.z = PI * 0.5
	_drum(wheel, Vector3.ZERO, 0.099, 0.099, 0.15, brass, 9).rotation.z = PI * 0.5
	for index in 8:
		var angle := TAU * index / 8.0
		_rod(wheel, Vector3.ZERO, Vector3(0, sin(angle), cos(angle)) * 0.32, 0.030, timber)

static func _build_sigil(sigil: Node3D, timber: Material, iron: Material, paper: Material, light: Material) -> void:
	var angle := -0.09
	var panel := _anchor(sigil, "Paper", Vector3(0, 0.87, 0.03))
	panel.rotation.z = angle
	_block(panel, Vector3.ZERO, Vector3(0.47, 0.83, 0.052), paper)
	_block(panel, Vector3.UP * 0.39, Vector3(0.61, 0.075, 0.080), timber)
	_block(panel, Vector3.DOWN * 0.39, Vector3(0.60, 0.065, 0.080), timber)
	_rod(sigil, Vector3(0, -0.02, 0), Vector3(0, 1.37, 0), 0.047, timber)
	for side: float in [-1.0, 1.0]:
		var slash := _block(panel, Vector3(0, 0.05, 0.040), Vector3(0.058, 0.57, 0.032), iron)
		slash.rotation.z = side * 0.51
	var mark := _block(panel, Vector3(0, 0.05, 0.058), Vector3(0.13, 0.13, 0.035), light)
	mark.rotation.z = PI * 0.25
	var ring := TorusMesh.new()
	ring.inner_radius = 0.63
	ring.outer_radius = 0.72
	ring.rings = 16
	ring.ring_segments = 6
	_mesh(sigil, ring, Vector3.UP * 0.052, light)
	_caption(sigil, "引妖符", 1.60, Color("ffdaba"))

static func build_wolf(parent: Node3D) -> Node3D:
	var wolf := _anchor(parent, "RoadWolf", Vector3.ZERO)
	var slate := _material(Color("61707d"))
	var midnight := _material(Color("404c5d"))
	var frost := _material(Color("a1b0b4"))
	var dark := _material(Color("263641"))
	var eye := _material(Color("f7b968"), true)
	_round(wolf, Vector3(0, 0.61, -0.14), Vector3(0.61, 0.60, 1.18), slate)
	_round(wolf, Vector3(0, 0.72, 0.30), Vector3(0.59, 0.71, 0.70), midnight)
	_rod(wolf, Vector3(0, 0.67, 0.29), Vector3(0, 0.92, 0.67), 0.24, slate)
	_round(wolf, Vector3(0, 0.99, 0.67), Vector3(0.48, 0.39, 0.52), slate)
	_round(wolf, Vector3(0, 0.89, 0.88), Vector3(0.33, 0.23, 0.43), frost)
	_round(wolf, Vector3(0, 0.92, 1.07), Vector3(0.19, 0.11, 0.12), dark)
	for side: float in [-1.0, 1.0]:
		var ear := _drum(wolf, Vector3(side * 0.16, 1.23, 0.59), 0.014, 0.115, 0.30, midnight, 4)
		ear.rotation.z = -side * 0.19
		_round(wolf, Vector3(side * 0.189, 1.02, 0.81), Vector3(0.109, 0.045, 0.092), eye)
		for row: float in [-1.0, 1.0]:
			var name := ("L" if side < 0.0 else "R") + ("Front" if row > 0.0 else "Hind")
			var leg := _anchor(wolf, name, Vector3(side * 0.207, 0.56, row * 0.40))
			_rod(leg, Vector3.ZERO, Vector3(0, -0.32, -0.055 * row), 0.084, slate)
			_rod(leg, Vector3(0, -0.30, -0.055 * row), Vector3(0, -0.49, 0.025), 0.045, midnight)
			_round(leg, Vector3(0, -0.50, 0.079), Vector3(0.15, 0.11, 0.24), dark)
	var tail := _anchor(wolf, "Tail", Vector3(0, 0.67, -0.64))
	_rod(tail, Vector3.ZERO, Vector3(0, -0.09, -0.30), 0.085, slate)
	_rod(tail, Vector3(0, -0.09, -0.27), Vector3(0, -0.21, -0.62), 0.059, midnight)
	return wolf

static func pose_wolf(wolf: Node3D, delta: float, speed: float) -> void:
	var gait := float(wolf.get_meta("gait", 0.0)) + delta * (2.4 + 5.4 * speed)
	wolf.set_meta("gait", fposmod(gait, TAU))
	var stride := sin(gait) * minf(0.58, speed * 0.31)
	(wolf.get_node("LFront") as Node3D).rotation.x = stride
	(wolf.get_node("RHind") as Node3D).rotation.x = stride
	(wolf.get_node("RFront") as Node3D).rotation.x = -stride
	(wolf.get_node("LHind") as Node3D).rotation.x = -stride
	(wolf.get_node("Tail") as Node3D).rotation.y = sin(gait * 2.0) * 0.15

static func _point(point: Vector2, height_at: Callable) -> Vector3:
	return Vector3(point.x, float(height_at.call(point.x, point.y)), point.y)

static func _anchor(parent: Node3D, title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = at
	parent.add_child(node)
	return node

static func _caption(parent: Node3D, title: String, height: float, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.font = FONT
	label.text = title
	label.font_size = 42
	label.pixel_size = 0.0057
	label.outline_size = 8
	label.modulate = tint
	label.position.y = height
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label

static func _material(tint: Color, unlit := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.94
	if unlit:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint

static func _block(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, at, paint)

static func _round(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radial_segments = 8
	ball.rings = 4
	var unit := _mesh(parent, ball, at, paint)
	unit.scale = size
	return unit

static func _rod(parent: Node3D, from: Vector3, to: Vector3, radius: float, paint: Material) -> void:
	var axis := to - from
	var rod := _drum(parent, from.lerp(to, 0.5), radius, radius, axis.length(), paint, 7)
	rod.quaternion = Quaternion(Vector3.UP, axis.normalized())

static func _drum(parent: Node3D, at: Vector3, top: float, bottom: float, height: float,
		paint: Material, sides: int) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = sides
	return _mesh(parent, cylinder, at, paint)

static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	parent.add_child(node)
	return node
