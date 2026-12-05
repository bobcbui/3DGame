extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")
## Walkable stone formation, route sign, and the travel effect shared by the cities.

const FONT := preload("res://assets/ui_font.ttc")
const PLATFORM_RADIUS := 1.82
const PLATFORM_TOP := 0.08
const APRON_RADIUS := 2.19
const APRON_EDGE := -0.12

static func build(parent: Node3D, city: Dictionary, center: Vector3) -> Node3D:
	var gateway := Node3D.new()
	gateway.name = "CityGate"
	gateway.position = center
	parent.add_child(gateway)
	var tint: Color = city.get("tint", Color("8acbbb"))
	gateway.set_meta("light_tint", tint)
	var slate := _paint(Color("405050").lerp(tint, 0.11))
	var stone := _paint(Color("79877c").lerp(tint, 0.20))
	var bronze := _paint(Color("b79b69"))
	var light := _paint(tint.lightened(0.28), true)

	var platform := Node3D.new()
	platform.name = "Platform"
	platform.basis = slope_basis(parent, center)
	gateway.add_child(platform)
	var face := CylinderMesh.new()
	face.rings = 0
	face.top_radius = PLATFORM_RADIUS - 0.10
	face.bottom_radius = face.top_radius
	face.height = 0.025
	face.radial_segments = 32
	_mesh(platform, face, Vector3.UP * (PLATFORM_TOP + 0.003), stone)
	var body := StaticBody3D.new()
	body.name = "PlatformGround"
	platform.add_child(body)
	var deck := _deck_mesh()
	_mesh(platform, deck, Vector3.ZERO, slate)
	var surface := ConcavePolygonShape3D.new()
	surface.set_faces(deck.get_faces())
	surface.backface_collision = true
	var shape := CollisionShape3D.new()
	shape.shape = surface
	body.add_child(shape)

	_ring(platform, 1.57, 1.61, PLATFORM_TOP + 0.020, light)
	_ring(platform, 0.48, 0.51, PLATFORM_TOP + 0.021, bronze)
	for index in range(12):
		var angle := TAU * index / 12.0
		var radial := Vector3(sin(angle), 0.0, cos(angle))
		var mark := _box(platform, radial * 1.33 + Vector3.UP * (PLATFORM_TOP + 0.022),
			Vector3(0.052, 0.012, 0.24 if index % 3 == 0 else 0.11), light)
		mark.rotation.y = angle
	_box(platform, Vector3.UP * (PLATFORM_TOP + 0.024), Vector3(0.50, 0.013, 0.50), light).rotation.y = PI * 0.25
	_box(platform, Vector3.UP * (PLATFORM_TOP + 0.034), Vector3(0.36, 0.012, 0.36), slate).rotation.y = PI * 0.25

	for side: float in [-1.0, 1.0]:
		var foot := _foot(parent, center, Vector2(side * 1.93, -1.34))
		_box(gateway, foot + Vector3.UP * 0.15, Vector3(0.60, 0.43, 0.61), slate)
		_box(gateway, foot + Vector3.UP * 0.73, Vector3(0.30, 1.11, 0.31), stone)
		_box(gateway, foot + Vector3.UP * 1.26, Vector3(0.48, 0.11, 0.48), bronze)
		_box(gateway, foot + Vector3.UP * 1.47, Vector3(0.25, 0.33, 0.25), light)
		_box(gateway, foot + Vector3.UP * 1.68, Vector3(0.43, 0.10, 0.44), slate)
	_sign(gateway, _foot(parent, center, Vector2(2.50, 0.57)), str(city.title), tint, slate, bronze)
	return gateway

static func flash(gateway: Node3D) -> void:
	if not is_instance_valid(gateway) or not gateway.is_inside_tree():
		return
	var tint: Color = gateway.get_meta("light_tint")
	var light := _paint(tint.lightened(0.38), true)
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.albedo_color.a = 0.85
	var pulse := _ring(gateway, 0.72, 0.82, 0.12, light)
	var fade := pulse.create_tween().set_parallel(true)
	fade.tween_property(pulse, "scale", Vector3(2.25, 1.0, 2.25), 0.51).set_trans(Tween.TRANS_CUBIC)
	fade.tween_property(pulse, "position:y", 0.88, 0.51)
	fade.tween_property(light, "albedo_color:a", 0.0, 0.51)
	fade.chain().tween_callback(pulse.queue_free)

static func _deck_mesh() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step in range(32):
		var first := Vector3(sin(TAU * step / 32.0), 0.0, cos(TAU * step / 32.0))
		var second := Vector3(sin(TAU * (step + 1) / 32.0), 0.0, cos(TAU * (step + 1) / 32.0))
		var inner_a := first * PLATFORM_RADIUS + Vector3.UP * PLATFORM_TOP
		var inner_b := second * PLATFORM_RADIUS + Vector3.UP * PLATFORM_TOP
		var outer_a := first * APRON_RADIUS + Vector3.UP * APRON_EDGE
		var outer_b := second * APRON_RADIUS + Vector3.UP * APRON_EDGE
		for vertex: Vector3 in [Vector3.UP * PLATFORM_TOP, inner_b, inner_a,
				inner_a, inner_b, outer_a, inner_b, outer_b, outer_a]:
			builder.add_vertex(vertex)
	builder.generate_normals()
	return builder.commit()

static func slope_basis(parent: Node3D, center: Vector3) -> Basis:
	if not parent.has_method("ground_height"):
		return Basis.IDENTITY
	var x_gradient := float(parent.call("ground_height", center.x + 1.0, center.z)) - float(parent.call("ground_height", center.x - 1.0, center.z))
	var z_gradient := float(parent.call("ground_height", center.x, center.z + 1.0)) - float(parent.call("ground_height", center.x, center.z - 1.0))
	var up := Vector3(-x_gradient * 0.5, 1.0, -z_gradient * 0.5).normalized()
	var back := Vector3.RIGHT.cross(up).normalized()
	return Basis(up.cross(back), up, back)

static func _foot(parent: Node3D, center: Vector3, offset: Vector2) -> Vector3:
	var height := 0.0
	if parent.has_method("ground_height"):
		height = float(parent.call("ground_height", center.x + offset.x, center.z + offset.y)) - center.y
	return Vector3(offset.x, height, offset.y)

static func _sign(root: Node3D, foot: Vector3, title: String, tint: Color,
		panel: Material, trim: Material) -> void:
	var width := maxf(1.68, title.length() * 0.35 + 0.29)
	for side: float in [-1.0, 1.0]:
		_box(root, foot + Vector3(side * (width * 0.5 - 0.12), 0.55, 0.0),
			Vector3(0.10, 1.19, 0.13), panel)
	_box(root, foot + Vector3.UP * 1.18, Vector3(width, 0.68, 0.13), panel)
	_box(root, foot + Vector3.UP * 1.54, Vector3(width + 0.13, 0.067, 0.20), trim)
	var label := Label3D.new()
	label.name = "CityDestinationSign"
	label.font = FONT
	label.font_size = 32
	label.pixel_size = 0.0068
	label.line_spacing = 0.0
	label.outline_size = 3
	label.modulate = tint.lightened(0.38)
	label.text = title + "\n城际传送"
	label.position = foot + Vector3(0.0, 1.17, 0.079)
	root.add_child(label)

static func _paint(color: Color, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.91
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

static func _ring(parent: Node3D, inner: float, outer: float, y: float, material: Material) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 32
	ring.ring_segments = 8
	var mesh := _mesh(parent, ring, Vector3.UP * y, material)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

static func _box(parent: Node3D, center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), center, material)

static func _mesh(parent: Node3D, geometry: Mesh, center: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = material
	mesh.position = center
	parent.add_child(mesh)
	return mesh
