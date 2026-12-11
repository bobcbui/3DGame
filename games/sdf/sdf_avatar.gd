extends Node3D
## Stylized avatar rebuilt from SDF primitives; it reads the shared character
## profile but never loads the shared GLB/SCN avatar resources.

const Mesher := preload("res://games/sdf/sdf_mesher.gd")

var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _body: Node3D
var _phase := 0.0
var _base_scale := 1.0

func build(appearance: Dictionary) -> void:
	var gender := str(appearance.get("gender", "female"))
	var skin := _read_color(appearance.get("skin_color", "#f4d2bf"), Color("#f4d2bf"))
	var hair := _read_color(appearance.get("hair_color", "#b58c62"), Color("#b58c62"))
	var eyes := _read_color(appearance.get("eye_color", "#637eab"), Color("#637eab"))
	var outfit := _read_color(appearance.get("outfit_color", "#6a8391"), Color("#6a8391"))
	var pants := outfit.darkened(0.48)
	var scale_factor := clampf(1.0 + (float(appearance.get("body_height", 50.0)) - 50.0) * 0.0025, 0.88, 1.12)
	_base_scale = scale_factor
	scale = Vector3.ONE * scale_factor

	_body = Node3D.new()
	_body.name = "SdfBody"
	add_child(_body)
	var chest := {"op": "ellipsoid", "offset": Vector3(0.0, 1.12, 0.0),
		"radii": Vector3(0.345 if gender == "male" else 0.32, 0.42, 0.225)}
	var waist := {"op": "rounded_box", "offset": Vector3(0.0, 0.82, 0.0),
		"size": Vector3(0.55, 0.30, 0.35), "rounding": 0.12}
	_add_part(_body, {"op": "union", "children": [chest, waist]},
		AABB(Vector3(-0.48, 0.61, -0.34), Vector3(0.96, 1.0, 0.68)), 0.055, outfit)

	var head := Node3D.new()
	head.name = "SdfHead"
	head.position.y = 1.44
	_body.add_child(head)
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(0, 0.22, 0),
		"radii": Vector3(0.235, 0.305, 0.218)},
		AABB(Vector3(-0.31, -0.15, -0.29), Vector3(0.62, 0.78, 0.58)), 0.032, skin)
	var long_hair := gender != "male" and float(appearance.get("hair_length", 57.0)) > 48.0
	var hair_shapes: Array = [
		{"op": "ellipsoid", "offset": Vector3(0, 0.41, 0.055), "radii": Vector3(0.265, 0.20, 0.245)},
		{"op": "ellipsoid", "offset": Vector3(0, 0.28, 0.205), "radii": Vector3(0.255, 0.20, 0.15)},
		{"op": "ellipsoid", "offset": Vector3(-0.17, 0.14, 0.09), "radii": Vector3(0.105, 0.27, 0.12)},
		{"op": "ellipsoid", "offset": Vector3(0.17, 0.14, 0.09), "radii": Vector3(0.105, 0.27, 0.12)},
	]
	if long_hair:
		hair_shapes.append({"op": "capsule", "offset": Vector3(0, -0.10, 0.16), "radius": 0.115, "half_segment": 0.28})
	_add_part(head, {"op": "union", "children": hair_shapes},
		AABB(Vector3(-0.36, -0.38, -0.28), Vector3(0.72, 0.94, 0.75)), 0.038, hair)
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(-0.082, 0.23, -0.193), "radii": Vector3(0.051, 0.061, 0.028)},
		AABB(Vector3(-0.15, 0.14, -0.24), Vector3(0.14, 0.18, 0.09)), 0.014, Color("#fff5e9"))
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(0.082, 0.23, -0.193), "radii": Vector3(0.051, 0.061, 0.028)},
		AABB(Vector3(0.01, 0.14, -0.24), Vector3(0.14, 0.18, 0.09)), 0.014, Color("#fff5e9"))
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(-0.082, 0.226, -0.218), "radii": Vector3(0.028, 0.04, 0.018)},
		AABB(Vector3(-0.13, 0.16, -0.245), Vector3(0.10, 0.13, 0.05)), 0.012, eyes)
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(0.082, 0.226, -0.218), "radii": Vector3(0.028, 0.04, 0.018)},
		AABB(Vector3(0.03, 0.16, -0.245), Vector3(0.10, 0.13, 0.05)), 0.012, eyes)
	_add_part(head, {"op": "rounded_box", "offset": Vector3(0, 0.095, -0.211), "size": Vector3(0.07, 0.014, 0.016), "rounding": 0.006},
		AABB(Vector3(-0.07, 0.07, -0.23), Vector3(0.14, 0.05, 0.04)), 0.01, Color("#b96f73"))

	_left_leg = _limb("LeftLeg", Vector3(-0.135, 0.79, 0.0), pants, 0.105, 0.235)
	_right_leg = _limb("RightLeg", Vector3(0.135, 0.79, 0.0), pants, 0.105, 0.235)
	_add_part(_left_leg, {"op": "rounded_box", "offset": Vector3(0, -0.64, -0.035), "size": Vector3(0.235, 0.14, 0.33), "rounding": 0.055},
		AABB(Vector3(-0.15, -0.74, -0.22), Vector3(0.30, 0.20, 0.40)), 0.026, Color("#3a3a44"))
	_add_part(_right_leg, {"op": "rounded_box", "offset": Vector3(0, -0.64, -0.035), "size": Vector3(0.235, 0.14, 0.33), "rounding": 0.055},
		AABB(Vector3(-0.15, -0.74, -0.22), Vector3(0.30, 0.20, 0.40)), 0.026, Color("#3a3a44"))
	_left_arm = _arm("LeftArm", Vector3(-0.34, 1.39, 0.0), outfit, skin, -1.0)
	_right_arm = _arm("RightArm", Vector3(0.34, 1.39, 0.0), outfit, skin, 1.0)

func animate(delta: float, speed: float, grounded: bool, vertical_speed: float) -> void:
	var walking := speed > 0.1 and grounded
	if walking:
		_phase += delta * clampf(speed * 2.4, 2.0, 13.0)
	var amount := 0.54 if walking else 0.0
	_left_leg.rotation.x = sin(_phase) * amount
	_right_leg.rotation.x = -sin(_phase) * amount
	_left_arm.rotation.x = -sin(_phase) * amount * 0.48
	_right_arm.rotation.x = sin(_phase) * amount * 0.48
	_body.position.y = (0.035 * sin(_phase * 2.0) if walking else 0.0) + clampf(vertical_speed * 0.0015, -0.02, 0.04)

func _limb(part_name: String, origin: Vector3, color: Color, radius: float, half_segment: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = part_name
	pivot.position = origin
	add_child(pivot)
	_add_part(pivot, {"op": "capsule", "offset": Vector3(0, -0.34, 0), "radius": radius, "half_segment": half_segment},
		AABB(Vector3(-0.18, -0.82, -0.18), Vector3(0.36, 0.98, 0.36)), 0.038, color)
	return pivot

func _arm(part_name: String, origin: Vector3, cloth: Color, skin: Color, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = part_name
	pivot.position = origin
	add_child(pivot)
	_add_part(pivot, {"op": "capsule", "offset": Vector3(0, -0.28, 0), "radius": 0.105, "half_segment": 0.20},
		AABB(Vector3(-0.17, -0.61, -0.17), Vector3(0.34, 0.76, 0.34)), 0.038, cloth)
	_add_part(pivot, {"op": "ellipsoid", "offset": Vector3(0, -0.53, 0), "radii": Vector3(0.082, 0.10, 0.082)},
		AABB(Vector3(-0.12, -0.65, -0.12), Vector3(0.24, 0.24, 0.24)), 0.026, skin)
	pivot.rotation.z = -side * 0.10
	return pivot

func _add_part(parent: Node3D, field: Dictionary, bounds: AABB, step: float, color: Color) -> MeshInstance3D:
	field["color"] = color
	var mesh := Mesher.build_mesh(field, bounds, step)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.72
	material.metallic = 0.0
	instance.material_override = material
	parent.add_child(instance)
	return instance

static func _read_color(value: Variant, fallback: Color) -> Color:
	return Color.from_string(str(value), fallback)
