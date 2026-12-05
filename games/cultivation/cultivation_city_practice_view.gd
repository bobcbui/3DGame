extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")
## A dry practice mat, wooden targets, and a signed entrance facing the town.

const FONT := preload("res://assets/ui_font.ttc")
const GRASS_CLEARANCE := 2.40

static func build(parent: Node3D, center: Vector3, approach: Vector2, tint: Color, terrain: Callable, with_targets := true) -> Node3D:
	var root := Node3D.new()
	root.position = center
	root.rotation.y = atan2(approach.x, approach.y)
	parent.add_child(root)

	var timber := _paint(Color("624b3c"))
	var wood := _paint(Color("987151"))
	var stone := _paint(Color("6d7563").lerp(tint, 0.14))
	var bronze := _paint(Color("d6b679"))
	var dye := _paint(Color("565a4e").lerp(tint, 0.47))
	_mat(root, terrain, _paint(Color("574d40").lerp(tint, 0.12)))
	for distance: float in [1.60, 2.10]:
		var place := _foot(root, terrain, Vector2(0.0, distance))
		_box(root, place + Vector3.UP * 0.025, Vector3(0.74, 0.10, 0.30), stone)

	_sign(root, terrain, timber, stone, bronze)
	if not with_targets:
		return root
	for side: float in [-1.0, 1.0]:
		var foot := _foot(root, terrain, Vector2(side * 1.03, -0.87))
		_target(root, foot, timber, wood, bronze, dye)
	return root

static func _mat(root: Node3D, terrain: Callable, cover: Material) -> void:
	# The packed floor follows the terrain so the visual threshold meets the path.
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CELLS := 4
	var extent := Vector2(3.51, 2.90) / CELLS
	var origin := Vector2(-1.755, -1.68)
	for row in CELLS:
		for col in CELLS:
			var corner := origin + Vector2(col, row) * extent
			for step: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				mesh.add_vertex(_foot(root, terrain, corner + step * extent) + Vector3.UP * 0.044)
	mesh.generate_normals()
	_mesh(root, mesh.commit(), Vector3.ZERO, cover).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _sign(root: Node3D, terrain: Callable, timber: Material, stone: Material, bronze: Material) -> void:
	var anchor := _foot(root, terrain, Vector2(0.0, -1.44))
	for side: float in [-1.0, 1.0]:
		var foot := _foot(root, terrain, Vector2(side * 1.40, -1.44))
		_box(root, foot + Vector3.UP * 0.11, Vector3(0.36, 0.25, 0.38), stone)
		_box(root, foot + Vector3.UP * 1.30, Vector3(0.15, 2.52, 0.16), timber)
		_box(root, anchor + Vector3(side * 1.40, 2.55, 0), Vector3(0.21, 0.13, 0.21), bronze)
	_box(root, anchor + Vector3.UP * 2.62, Vector3(3.14, 0.11, 0.22), bronze)
	_box(root, anchor + Vector3.UP * 2.29, Vector3(2.32, 0.59, 0.16), timber)
	for side: float in [-1.0, 1.0]:
		var pin := _box(root, anchor + Vector3(side * 0.98, 2.29, 0.092), Vector3(0.087, 0.087, 0.034), bronze)
		pin.rotation.z = PI * 0.25
	var title := Label3D.new()
	title.name = "PracticeEntranceSign"
	title.font = FONT
	title.font_size = 42
	title.pixel_size = 0.0094
	title.outline_size = 3
	title.text = "练功场"
	title.modulate = Color("f4daa0")
	title.position = anchor + Vector3(0, 2.30, 0.094)
	root.add_child(title)

static func _target(root: Node3D, foot: Vector3, timber: Material, wood: Material, bronze: Material, dye: Material) -> void:
	_box(root, foot + Vector3.UP * 0.52, Vector3(0.105, 1.04, 0.12), timber)
	_box(root, foot + Vector3.UP * 0.08, Vector3(0.50, 0.17, 0.37), timber)
	var panel := CylinderMesh.new()
	panel.rings = 0
	panel.height = 0.14
	panel.top_radius = 0.46
	panel.bottom_radius = 0.46
	panel.radial_segments = 24
	var center := foot + Vector3.UP * 1.04
	_mesh(root, panel, center, wood).rotation.x = PI * 0.5
	for radii: Vector2 in [Vector2(0.33, 0.37), Vector2(0.14, 0.19)]:
		var ring := TorusMesh.new()
		ring.rings = 24
		ring.ring_segments = 6
		ring.inner_radius = radii.x
		ring.outer_radius = radii.y
		var rim := _mesh(root, ring, center + Vector3(0, 0, 0.083), bronze if radii.x > 0.2 else dye)
		rim.rotation.x = PI * 0.5
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _foot(root: Node3D, terrain: Callable, offset: Vector2) -> Vector3:
	var point := root.to_global(Vector3(offset.x, 0.0, offset.y))
	var y := float(terrain.call(point.x, point.z)) - root.global_position.y
	return Vector3(offset.x, y, offset.y)

static func _paint(tint: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.91
	return surface

static func _box(parent: Node3D, center: Vector3, dimensions: Vector3, surface: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(dimensions), center, surface)

static func _mesh(parent: Node3D, geometry: Mesh, center: Vector3, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.material_override = surface
	instance.position = center
	parent.add_child(instance)
	return instance
