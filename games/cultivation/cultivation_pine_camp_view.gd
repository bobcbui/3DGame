extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")

const Profile := preload("res://scripts/character_profile.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const FONT := preload("res://assets/ui_font.ttc")

const CAPTIVE_OFFSET := Data.PINE_CAPTIVE
const CARGO_OFFSET := Data.PINE_WAGON
const ESCAPE_OFFSET := Data.PINE_ESCAPE
const CAPTIVE_ID := "pine_captive"
const CAPTIVE_APPEARANCE := {
	"name": "顾燧", "bangs": 2, "face_width": 60.0, "chin": 36.0,
	"jaw": 54.0, "eye_size": 50.0, "eye_tilt": 64.0, "nose_height": 59.0,
	"hair_color": "#5e4946", "eye_color": "#aa886a", "skin_color": "#efd1b6",
	"outfit_color": "#9f5543", "hair_length": 42.0, "hair_volume": 60.0,
}

const JADE := Color("9ef3c7")
const WHEAT := Color("ffdaa0")
const EMBER := Color("f8a373")

static func build(parent: Node3D, center: Vector3) -> Node3D:
	var root := _anchor(parent, "PineCamp", center)
	_add_collisions(root)
	var oak := _material("564234")
	var beam := _material("87684b")
	var strap := _material("343941")
	var red := _material("973f35")
	var seal_stain := _material("54413e")
	var rescue_light := _material("9ef3c7", true)
	var cargo_light := _material("ffce80", true)
	var needle_colors := [_material("334d43"), _material("3b604b"), _material("466e52")]
	_block(root, Vector3(0, 0.089, -0.34), Vector3(17.45, 0.024, 14.15), _material("414845"))
	for step in 8:
		var z := -6.55 + step * 1.80
		_block(root, Vector3(0, 0.103, z), Vector3(17.32, 0.014, 0.044), strap)
	for run in 4:
		var edge := _block(root, Vector3(0, 0.108 + run * 0.004, -3.55), Vector3(4.9 - run * 0.92, 0.012, 4.9 - run * 0.92), seal_stain if run % 2 == 0 else strap)
		edge.rotation.y = PI / 4.0
	for x in [-7.95, 7.95]:
		for z in [-6.5, -5.65, -4.8, 0.5, 1.4, 2.3, 3.2, 4.1, 5.0]:
			_spindle(root, Vector3(x, 0.78, z), 0.04, 0.15, 1.38, oak, 5)
	for x in [-7.95, 7.95]:
		_block(root, Vector3(x, 0.71, 2.69), Vector3(0.16, 0.13, 5.77), beam)
	for index in 12:
		var x := -8.3 + index * 1.51
		var z := -7.43 - 0.27 * sin(index * 2.1)
		if index % 3 != 1:
			_pine(root, Vector3(x, 0, z), 1.05 + 0.23 * cos(float(index) * 1.30), oak, needle_colors)
		else:
			_spindle(root, Vector3(x, 0.88, z), 0.07, 0.24, 1.68, oak, 6)
	_block(root, Vector3(0, 0.8, -7.35), Vector3(17.45, 0.16, 0.23), beam)
	_build_captive(root, oak, beam, strap, rescue_light)
	_build_cargo(root, oak, beam, strap, cargo_light)
	_build_east_gate(root, oak, beam, red)
	for side in [-1.0, 1.0]:
		var signal_post := Vector3(side * 2.55, 0, -5.87)
		_block(root, signal_post + Vector3.UP * 1.21, Vector3(0.13, 2.4, 0.14), oak)
		_block(root, signal_post + Vector3(0.22, 1.91, 0.0), Vector3(0.62, 0.91, 0.035), red)
		_block(root, signal_post + Vector3(0.22, 2.41, 0.0), Vector3(0.72, 0.062, 0.07), beam)
		var mark := _block(root, signal_post + Vector3(0.22, 1.92, 0.024), Vector3(0.17, 0.17, 0.016), cargo_light)
		mark.rotation.z = PI / 4.0
	return root

static func build_collision_only(parent: Node3D, center: Vector3) -> Node3D:
	var root := _anchor(parent, "PineCampCollision", center)
	_add_collisions(root)
	return root

static func _add_collisions(root: Node3D) -> void:
	var cage := _anchor(root, "Captive", CAPTIVE_OFFSET)
	for x: float in [-1.16, 1.16]:
		_collision(cage, Vector3(x, 1.31, 0), Vector3(0.20, 2.40, 1.93))
	_collision(cage, Vector3(0, 1.31, -0.84), Vector3(2.28, 2.40, 0.16))
	var door := _anchor(cage, "Door", Vector3(-1.04, 0, 0.862))
	_collision(door, Vector3(1.04, 1.28, 0), Vector3(2.22, 2.36, 0.17))
	var cargo := _anchor(root, "Cargo", CARGO_OFFSET)
	_collision(cargo, Vector3(0, 0.54, 0), Vector3(2.67, 1.08, 1.53))

static func resolve_collision(root: Node3D, route: String) -> void:
	if route == "rescue":
		(root.get_node("Captive/Door") as Node3D).rotation.y = -1.45
		(root.get_node("Cargo/Collision/Shape") as CollisionShape3D).set_deferred("disabled", true)

static func resolve_route(root: Node3D, route: String) -> void:
	if route not in ["rescue", "cargo"]:
		return
	var captive := root.get_node("Captive") as Node3D
	var avatar := captive.get_node("Apprentice") as Node3D
	var sign := captive.get_node("Sign") as Label3D
	avatar.hide()
	(captive.get_node("PathMarks") as Node3D).hide()
	if route == "rescue":
		resolve_collision(root, route)
		sign.text = "北牢 · 符师脱困"
		var cargo := root.get_node("Cargo") as Node3D
		cargo.hide()
	else:
		sign.hide()
		set_cargo_state(root, "pursuit")

static func set_cargo_state(root: Node3D, state: String) -> void:
	var sign := root.get_node("Cargo/Sign") as Label3D
	var signal_light := root.get_node("Cargo/Signal") as Node3D
	var gate := root.get_node("EscapeGate/Sign") as Label3D
	match state:
		"pursuit":
			sign.text = "南路劫货 · 等待货钥"
			gate.text = "东门 · 拦下驮钥角鹿"
			gate.modulate = EMBER
		"caught":
			sign.text = "货钥到手 · 返南路开箱"
			signal_light.show()
			gate.text = "东门 · 押运已截"
		"claimed":
			sign.text = "劫货已追回"
			signal_light.hide()
			(root.get_node("Cargo/ChestLid") as Node3D).rotation.x = -0.80
		"escaped":
			sign.text = "货钥已被带走"
			signal_light.hide()
			gate.text = "东门 · 押运已逃"

static func _build_captive(root: Node3D, oak: Material, beam: Material, strap: Material, glint: Material) -> void:
	var cage := root.get_node("Captive") as Node3D
	_block(cage, Vector3(0, 0.17, 0), Vector3(2.64, 0.17, 1.96), oak)
	_block(cage, Vector3(0, 2.52, 0), Vector3(2.69, 0.19, 1.99), beam)
	for x in [-1.16, 1.16]:
		for z in [-0.84, 0.84]:
			_block(cage, Vector3(x, 1.33, z), Vector3(0.19, 2.43, 0.19), oak)
		for z in [-0.57, -0.27, 0.03, 0.33, 0.62]:
			_block(cage, Vector3(x, 1.36, z), Vector3(0.087, 2.33, 0.088), beam)
	for x in [-0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 0.9]:
		_block(cage, Vector3(x, 1.36, -0.83), Vector3(0.083, 2.30, 0.078), beam)
	var door := cage.get_node("Door") as Node3D
	for y in [0.41, 1.23, 2.27]:
		_block(door, Vector3(1.04, y, 0), Vector3(2.16, 0.14, 0.12), oak)
	for x in [0.08, 0.43, 0.78, 1.13, 1.48, 1.83, 2.08]:
		_block(door, Vector3(x, 1.31, 0), Vector3(0.075, 1.91, 0.076), beam)
	_block(door, Vector3(2.02, 1.24, 0.074), Vector3(0.26, 0.28, 0.14), strap)
	_block(door, Vector3(2.02, 1.23, 0.15), Vector3(0.066, 0.099, 0.014), glint)
	var avatar := Avatar.spawn_in_world(cage, Profile.seeded_character(CAPTIVE_ID, CAPTIVE_APPEARANCE), 0.16)
	avatar.enable_outdoor_fabric()
	preload("res://games/cultivation/cultivation_npc_appearance.gd").dress(avatar, CAPTIVE_ID)
	avatar.name = "Apprentice"
	avatar.position = Vector3(0, 0.255, -0.05)
	_label(cage, "北牢 · 营救顾燧", Vector3.UP * 2.91, JADE)
	_signal_lamp(cage, Vector3(1.44, 0.23, 0.61), oak, glint)
	_trace(cage, Vector3(0, 0, 1.37), glint)

static func _build_cargo(root: Node3D, oak: Material, beam: Material, strap: Material, glint: Material) -> void:
	var cargo := root.get_node("Cargo") as Node3D
	_block(cargo, Vector3(0, 0.42, 0), Vector3(2.55, 0.22, 1.18), oak)
	for side in [-1.0, 1.0]:
		_block(cargo, Vector3(0, 0.65, side * 0.60), Vector3(2.65, 0.27, 0.13), beam)
		for x in [-0.81, 0.86]:
			var wheel := _spindle(cargo, Vector3(x, 0.36, side * 0.69), 0.32, 0.32, 0.09, strap, 12)
			wheel.rotation.x = PI / 2.0
			var hub := _spindle(cargo, Vector3(x, 0.36, side * 0.75), 0.20, 0.20, 0.045, beam, 8)
			hub.rotation.x = PI / 2.0
	for x in [-0.81, 0.79]:
		_block(cargo, Vector3(x, 0.79, 0), Vector3(0.54, 0.49, 0.68), beam)
	_block(cargo, Vector3(0, 0.81, 0), Vector3(0.77, 0.55, 0.76), strap)
	var lid := _anchor(cargo, "ChestLid", Vector3(0, 1.07, -0.38))
	_block(lid, Vector3(0, 0.04, 0.39), Vector3(0.84, 0.11, 0.79), oak)
	_block(cargo, Vector3(0, 0.97, 0.391), Vector3(0.17, 0.13, 0.064), glint)
	var signal_light := _anchor(cargo, "Signal", Vector3.UP * 1.34)
	var beacon := _block(signal_light, Vector3.ZERO, Vector3(0.14, 0.14, 0.14), glint)
	beacon.rotation.z = PI / 4.0
	signal_light.hide()
	_label(cargo, "南路 · 拦截劫货", Vector3.UP * 1.94, WHEAT)
	_signal_lamp(cargo, Vector3(1.54, 0.0, 0.66), oak, glint)
	_trace(cargo, Vector3(0, 0, 0.95), glint)

static func _build_east_gate(root: Node3D, oak: Material, beam: Material, red: Material) -> void:
	var gate := _anchor(root, "EscapeGate", ESCAPE_OFFSET)
	for z in [-0.98, 0.98]:
		_block(gate, Vector3(0, 1.24, z), Vector3(0.32, 2.46, 0.26), oak)
		_block(gate, Vector3(0, 2.08, z * 0.89), Vector3(0.26, 0.43, 0.33), beam)
	_block(gate, Vector3(0, 2.41, 0), Vector3(0.37, 0.26, 2.29), beam)
	_block(gate, Vector3(0, 2.73, 0), Vector3(0.56, 0.12, 2.59), oak)
	_block(gate, Vector3(-0.19, 2.16, 0), Vector3(0.049, 0.35, 0.63), red)
	_label(gate, "东门", Vector3.UP * 3.05, WHEAT)

static func _collision(parent: Node3D, point: Vector3, extent: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.position = point
	parent.add_child(body)
	var hitbox := BoxShape3D.new()
	hitbox.size = extent
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = hitbox
	body.add_child(shape)

static func _pine(parent: Node3D, point: Vector3, height_scale: float, bark: Material, needles: Array) -> void:
	_spindle(parent, point + Vector3.UP * height_scale, 0.12, 0.23, 1.89 * height_scale, bark, 6)
	for tier in 3:
		var layer := _spindle(parent, point + Vector3.UP * (1.48 + 0.72 * tier) * height_scale, 0.032, (1.13 - tier * 0.24) * height_scale, 1.34 * height_scale, needles[tier], 6)
		layer.rotation.y = tier * 0.37

static func _trace(parent: Node3D, point: Vector3, glint: Material) -> void:
	var markers := _anchor(parent, "PathMarks", point)
	for spacing in [0.08, 0.28, 0.48]:
		var stamp := _block(markers, Vector3(0, 0.117, spacing), Vector3(0.09, 0.014, 0.09), glint)
		stamp.rotation.y = PI / 4.0

static func _signal_lamp(parent: Node3D, point: Vector3, frame: Material, glint: Material) -> void:
	_block(parent, point + Vector3.UP * 0.43, Vector3(0.13, 0.71, 0.13), frame)
	_spindle(parent, point + Vector3.UP * 0.83, 0.100, 0.134, 0.21, glint, 6)
	_spindle(parent, point + Vector3.UP * 0.95, 0.025, 0.143, 0.12, frame, 6)

static func _label(parent: Node3D, content: String, point: Vector3, tint: Color) -> void:
	var sign := CultivationNearbyCaption.new()
	sign.name = "Sign"
	sign.text = content
	sign.font = FONT
	sign.font_size = 44
	sign.pixel_size = 0.006
	sign.outline_size = 7
	sign.modulate = tint
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = point
	parent.add_child(sign)

static func _anchor(parent: Node3D, id: String, point: Vector3) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = id
	anchor.position = point
	parent.add_child(anchor)
	return anchor

static func _spindle(parent: Node3D, point: Vector3, top: float, base: float, height: float, skin: Material, sides: int) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = base
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 0
	return _mesh(parent, shape, point, skin)

static func _block(parent: Node3D, point: Vector3, size: Vector3, skin: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), point, skin)

static func _mesh(parent: Node3D, shape: Mesh, point: Vector3, skin: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.position = point
	instance.material_override = skin
	parent.add_child(instance)
	return instance

static func _material(color: String, luminous := false) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(color)
	skin.roughness = 0.88
	if luminous:
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return skin
