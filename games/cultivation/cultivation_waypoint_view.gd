extends RefCounted
## Ground landmarks for the atlas sites.

const Terrain := preload("res://games/cultivation/fantasy_world.gd")
const FONT := preload("res://assets/ui_font.ttc")

static var _boxes: Dictionary[Vector3, BoxMesh] = {}

static func build(parent: Node3D, site: Dictionary, center: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Landmark_" + str(site.kind)
	root.position = center
	parent.add_child(root)
	var accent: Color = site.tint
	var kit := {
		"wood": _material(Color("6e5544")), "trim": _material(Color("bca06c")),
		"stone": _material(Color("737f75").lerp(accent, 0.14)),
		"roof": _material(Color("394c4c").lerp(accent.darkened(0.50), 0.38)),
		"accent": _material(accent.darkened(0.27)), "light": _material(accent.lightened(0.30), true),
	}
	_sign(root, site.title, accent, kit)
	match site.kind:
		"town": _town(root, kit)
		"village": _village(root, kit)
		"pass": _pass(root, kit)
		"ruin": _ruin(root, kit)
		"temple": _temple(root, kit)
		"grove": _grove(root, kit)
		"ferry": _ferry(root, kit)
	return root

static func _sign(root: Node3D, title: String, accent: Color, kit: Dictionary) -> void:
	var pos := _ground(root, Vector2(-2.65, 0.25))
	var width := clampf(title.length() * 0.33 + 0.30, 1.55, 2.80)
	for side: float in [-1.0, 1.0]:
		_block(root, pos + Vector3(side * (width * 0.5 - 0.12), 0.69, 0), Vector3(0.11, 1.38, 0.13), kit.wood)
	_block(root, pos + Vector3.UP * 1.32, Vector3(width, 0.56, 0.17), kit.roof)
	_block(root, pos + Vector3.UP * 1.62, Vector3(width + 0.12, 0.071, 0.20), kit.trim)
	var label := Label3D.new()
	label.name = "PlaceName"
	label.font = FONT
	label.font_size = 42
	label.pixel_size = 0.007
	label.outline_size = 2
	label.modulate = accent.lightened(0.18)
	label.text = title
	label.position = pos + Vector3(0, 1.33, 0.105)
	root.add_child(label)

static func _town(root: Node3D, kit: Dictionary) -> void:
	var hall := _ground(root, Vector2(0, -4.75))
	_block(root, hall + Vector3.UP * 0.06, Vector3(6.6, 0.24, 3.4), kit.stone, true)
	_block(root, hall + Vector3(0, 1.34, -1.35), Vector3(6.05, 2.35, 0.22), kit.wood, true)
	for x: float in [-2.75, -0.99, 0.99, 2.75]:
		_block(root, hall + Vector3(x, 1.44, 0.95), Vector3(0.24, 2.52, 0.24), kit.wood, true)
	for x: float in [-2.03, 2.03]:
		_block(root, hall + Vector3(x, 1.63, 1.09), Vector3(1.52, 0.68, 0.065), kit.accent)
		_lantern(root, hall + Vector3(x, 2.43, 1.47), kit)
	_roof(root, hall + Vector3.UP * 3.15, 6.84, 1.77, kit)
	_roof(root, hall + Vector3.UP * 3.76, 3.9, 0.96, kit)
	for x: float in [-4.2, 4.2]:
		var pos := _ground(root, Vector2(x, -2.4))
		_block(root, pos + Vector3.UP * 0.33, Vector3(0.58, 0.74, 0.54), kit.stone)
		_block(root, pos + Vector3.UP * 0.73, Vector3(0.76, 0.13, 0.70), kit.trim)

static func _village(root: Node3D, kit: Dictionary) -> void:
	var hut := _ground(root, Vector2(1.35, -4.7))
	_block(root, hut + Vector3.UP * 0.79, Vector3(3.72, 1.9, 2.40), kit.wood, true)
	_block(root, hut + Vector3(0.15, 0.94, 1.22), Vector3(0.87, 1.53, 0.041), kit.roof)
	for x: float in [-1.02, 1.07]:
		_block(root, hut + Vector3(x, 1.11, 1.23), Vector3(0.57, 0.60, 0.062), kit.light)
	_roof(root, hut + Vector3.UP * 2.16, 4.25, 1.59, kit)
	var stall := _ground(root, Vector2(-3.42, -3.30))
	_block(root, stall + Vector3.UP * 0.32, Vector3(1.82, 0.72, 0.85), kit.wood, true)
	for x: float in [-0.79, 0.79]:
		_block(root, stall + Vector3(x, 1.16, -0.31), Vector3(0.085, 2.16, 0.085), kit.trim)
	var canopy := _block(root, stall + Vector3(0, 2.18, 0.18), Vector3(2.04, 0.09, 1.20), kit.accent)
	canopy.rotation.x = 0.22
	for offset: Vector2 in [Vector2(2.8, -1.8), Vector2(3.65, -2.4)]:
		var crate := _ground(root, offset)
		_block(root, crate + Vector3.UP * 0.20, Vector3(0.58, 0.54, 0.48), kit.trim)

static func _pass(root: Node3D, kit: Dictionary) -> void:
	var center := _ground(root, Vector2(0, -4.8))
	for side: float in [-1.0, 1.0]:
		var pier := center + Vector3(side * 1.90, 0, 0)
		for i in 3:
			var block := _block(root, pier + Vector3(0.10 * side * i, i * 0.80 + 0.34, 0), Vector3(1.26 - i * 0.14, 0.85, 1.15), kit.stone, true)
			block.rotation.y = side * (0.10 + i * 0.06)
		var pennant := _block(root, pier + Vector3(0, 2.31, 0.66), Vector3(0.40, 1.34, 0.087), kit.accent)
		pennant.rotation.z = side * 0.11
		var ledge := _ground(root, Vector2(side * 3.75, -3.8))
		_block(root, ledge + Vector3.UP * 0.59, Vector3(1.95, 1.39, 2.12), kit.stone, true).rotation.y = 0.67 * side
	_block(root, center + Vector3.UP * 2.94, Vector3(5.39, 0.51, 0.96), kit.stone, true)
	_block(root, center + Vector3(0, 2.86, 0.52), Vector3(1.96, 0.18, 0.055), kit.trim)

static func _ruin(root: Node3D, kit: Dictionary) -> void:
	var slab := _ground(root, Vector2(0.55, -4.42))
	_block(root, slab + Vector3.UP * 0.14, Vector3(3.7, 0.40, 2.1), kit.stone, true)
	var tablet := _block(root, slab + Vector3.UP * 1.28, Vector3(1.42, 2.07, 0.24), kit.stone, true)
	tablet.rotation.z = -0.10
	for index in 5:
		var score := Vector3(0.15 - (index % 2) * 0.11, 0.75 - index * 0.25, 0.126)
		_block(tablet, score, Vector3(0.68, 0.034, 0.015), kit.trim)
	for side: float in [-1.0, 1.0]:
		var post := _ground(root, Vector2(side * 3.27, -3.16))
		var length := 1.85 if side < 0.0 else 0.9
		var fallen := _block(root, post + Vector3.UP * length * 0.39, Vector3(0.55, length, 0.56), kit.stone, true)
		fallen.rotation.z = side * 0.25
		_block(root, post + Vector3(0.72 * side, 0.14, -1.29), Vector3(1.10, 0.53, 0.65), kit.stone).rotation.y = side * 0.44

static func _temple(root: Node3D, kit: Dictionary) -> void:
	var base := _ground(root, Vector2(0, -4.82))
	_block(root, base + Vector3.UP * 0.12, Vector3(4.86, 0.36, 3.5), kit.stone, true)
	_block(root, base + Vector3(0, 0.04, 2.09), Vector3(2.3, 0.21, 0.70), kit.stone)
	for x: float in [-1.89, 1.89]:
		for z: float in [-1.23, 1.23]:
			_block(root, base + Vector3(x, 1.51, z), Vector3(0.24, 2.53, 0.24), kit.wood, true)
		_lantern(root, base + Vector3(x, 2.45, 1.47), kit)
	_roof(root, base + Vector3.UP * 3.20, 5.45, 1.94, kit)
	_taper(root, base + Vector3.UP * 3.76, 0.025, 0.23, 1.03, kit.trim, 8)
	_block(root, base + Vector3(0, 0.58, -0.30), Vector3(1.32, 0.53, 1.03), kit.stone, true)
	_taper(root, base + Vector3(0, 1.10, -0.30), 0.36, 0.59, 0.65, kit.trim, 8)

static func _grove(root: Node3D, kit: Dictionary) -> void:
	for point: Vector2 in [Vector2(-4.20, -3.30), Vector2(-2.15, -5.62), Vector2(1.10, -5.77), Vector2(3.56, -3.65), Vector2(4.3, -6.03)]:
		var base := _ground(root, point)
		var tall := 2.65 + 0.48 * cos(point.x * 2.3)
		_taper(root, base + Vector3.UP * tall * 0.43, 0.12, 0.32, tall, kit.wood, 7)
		for tier in 3:
			var crown := _taper(root, base + Vector3.UP * (tall * 0.64 + tier * 0.68), 0.08, 1.54 - tier * 0.25, 1.49, kit.roof if tier == 0 else kit.accent, 7)
			crown.rotation.y = point.x + 0.31 * tier
		_hitbox(root, base + Vector3.UP * 0.85, Vector3(0.45, 1.95, 0.45))
	var rest := _ground(root, Vector2(0.5, -3.13))
	_block(root, rest + Vector3.UP * 0.38, Vector3(2.25, 0.16, 0.54), kit.wood)
	for x: float in [-0.80, 0.80]:
		_block(root, rest + Vector3(x, 0.15, 0), Vector3(0.22, 0.36, 0.37), kit.stone)

static func _ferry(root: Node3D, kit: Dictionary) -> void:
	var basin := _ground(root, Vector2(1.73, -4.52))
	var water := _material(Color("557f85"))
	var pool := _taper(root, basin + Vector3.UP * 0.11, 2.85, 2.93, 0.36, kit.stone, 16)
	pool.scale.z = 0.72
	var surface := _taper(root, basin + Vector3.UP * 0.31, 2.67, 2.68, 0.044, water, 16)
	surface.scale.z = 0.73
	_block(root, basin + Vector3(-0.35, 0.37, 0.97), Vector3(1.10, 0.20, 2.60), kit.wood)
	for z: float in [0.7, 1.25, 1.8]:
		_block(root, basin + Vector3(-0.35, 0.48, z), Vector3(1.16, 0.05, 0.065), kit.trim)
	for x: float in [-0.87, 0.20]:
		_block(root, basin + Vector3(x, 0.65, 0.42), Vector3(0.15, 1.0, 0.15), kit.wood)
	_lantern(root, basin + Vector3(-0.87, 1.23, 0.42), kit)
	var hull := _taper(root, basin + Vector3(0.96, 0.44, -0.42), 0.52, 0.34, 0.27, kit.wood, 8)
	hull.scale.z = 2.65
	_block(root, basin + Vector3(0.96, 0.60, -0.39), Vector3(0.83, 0.09, 0.26), kit.trim)
	var post := _ground(root, Vector2(-2.46, -3.0))
	_block(root, post + Vector3.UP * 1.04, Vector3(0.17, 2.14, 0.17), kit.wood, true)
	_block(root, post + Vector3(0.44, 1.61, 0), Vector3(0.67, 0.75, 0.055), kit.accent)

static func _roof(root: Node3D, ridge: Vector3, width: float, depth: float, kit: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		var slope := _block(root, ridge + Vector3(0, -0.30, depth * 0.49 * side), Vector3(width, 0.18, depth * 1.12), kit.roof)
		slope.rotation.x = side * 0.32
		_block(root, ridge + Vector3(0, -0.56, depth * side), Vector3(width + 0.14, 0.11, 0.17), kit.trim)
		for x: float in [-1.0, 1.0]:
			_block(root, ridge + Vector3(x * width * 0.50, -0.45, depth * side), Vector3(0.32, 0.11, 0.17), kit.trim).rotation.z = x * 0.45
	_block(root, ridge + Vector3.UP * 0.007, Vector3(width + 0.19, 0.16, 0.19), kit.trim)

static func _lantern(root: Node3D, pos: Vector3, kit: Dictionary) -> void:
	_taper(root, pos, 0.105, 0.13, 0.30, kit.light, 8)
	_block(root, pos + Vector3.UP * 0.17, Vector3(0.31, 0.07, 0.31), kit.trim)

static func _ground(root: Node3D, offset: Vector2) -> Vector3:
	var height := Terrain.height_at(root.position.x + offset.x, root.position.z + offset.y)
	return Vector3(offset.x, height - root.position.y, offset.y)

static func _material(tint: Color, unlit := false) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.94
	if unlit:
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return surface

static func _block(parent: Node3D, center: Vector3, extent: Vector3, skin: Material, solid := false) -> MeshInstance3D:
	if not _boxes.has(extent):
		var mesh := BoxMesh.new()
		mesh.size = extent
		_boxes[extent] = mesh
	var block := _instance(parent, _boxes[extent], center, skin)
	if solid:
		_hitbox(block, Vector3.ZERO, extent)
	return block

static func _taper(parent: Node3D, center: Vector3, top: float, foot: float, height: float, skin: Material, sides: int) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = foot
	mesh.height = height
	mesh.radial_segments = sides
	return _instance(parent, mesh, center, skin)

static func _instance(parent: Node3D, mesh: Mesh, center: Vector3, skin: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = skin
	node.position = center
	parent.add_child(node)
	return node

static func _hitbox(parent: Node3D, center: Vector3, extent: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var box := BoxShape3D.new()
	box.size = extent
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
