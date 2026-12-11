extends Node3D
## Stylized avatar rebuilt from SDF primitives; it reads the shared character
## profile but never loads the shared GLB/SCN avatar resources.

const Mesher := preload("res://games/sdf/sdf_mesher.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")

var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _body: Node3D
var _phase := 0.0
var _base_scale := 1.0

func build(appearance: Dictionary) -> void:
	# Rebuilding a preview must replace the old geometry, not stack another rig.
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	appearance = Profile.validate(appearance)
	var gender := str(appearance.get("gender", "female"))
	var skin := _read_color(appearance.get("skin_color", "#f4d2bf"), Color("#f4d2bf"))
	var hair := _read_color(appearance.get("hair_color", "#b58c62"), Color("#b58c62"))
	var eyes := _read_color(appearance.get("eye_color", "#637eab"), Color("#637eab"))
	var outfit := _read_color(appearance.get("outfit_color", "#6a8391"), Color("#6a8391"))
	var wardrobe: Dictionary = appearance.get("wardrobe", {})
	var top_item := Wardrobe.item("top", str(wardrobe.get("top", "")), Profile.fit_style(appearance))
	var pants_item := Wardrobe.item("pants", str(wardrobe.get("pants", "")))
	var shoes_item := Wardrobe.item("shoes", str(wardrobe.get("shoes", "")))
	if not top_item.is_empty(): outfit = top_item[2]
	var pants: Color = pants_item[2] if not pants_item.is_empty() else outfit.darkened(0.48)
	var shoes: Color = shoes_item[2] if not shoes_item.is_empty() else Color("#3a3a44")
	var scale_factor := Profile.height_factor(appearance)
	var build_factor := lerpf(0.88, 1.12, float(appearance.body_build) / 100.0)
	var hip_factor := lerpf(0.92, 1.08, float(appearance.hip_size) / 100.0)
	var chest_factor := lerpf(0.96, 1.09, float(appearance.chest_size) / 100.0) if gender == "female" else 1.0
	_base_scale = scale_factor
	scale = Vector3.ONE * scale_factor

	_body = Node3D.new()
	_body.name = "SdfBody"
	add_child(_body)
	var chest := {"op": "ellipsoid", "offset": Vector3(0.0, 1.12, 0.0),
		"radii": Vector3((0.345 if gender == "male" else 0.32) * build_factor, 0.42, 0.225 * build_factor * chest_factor)}
	var waist := {"op": "rounded_box", "offset": Vector3(0.0, 0.82, 0.0),
		"size": Vector3(0.55 * hip_factor * build_factor, 0.30, 0.35 * hip_factor), "rounding": 0.12}
	_add_part(_body, {"op": "union", "children": [chest, waist]},
		AABB(Vector3(-0.48, 0.61, -0.34), Vector3(0.96, 1.0, 0.68)), 0.055, outfit)
	_add_part(_body, {"op": "cylinder", "offset": Vector3(0, 1.47, 0), "radius": 0.10, "half_height": 0.09},
		AABB(Vector3(-0.14, 1.36, -0.14), Vector3(0.28, 0.23, 0.28)), 0.025, skin)
	var trim := Color(top_item[3]) if not top_item.is_empty() else outfit.lightened(0.20)
	_add_part(_body, {"op": "rounded_box", "offset": Vector3(0, 0.79, -0.18), "size": Vector3(0.50 * hip_factor * build_factor, 0.035, 0.045), "rounding": 0.012},
		AABB(Vector3(-0.34, 0.75, -0.23), Vector3(0.68, 0.08, 0.10)), 0.018, trim)
	if str(wardrobe.get("top", "")) == "mint_jacket":
		_add_part(_body, {"op": "rounded_box", "offset": Vector3(0, 1.00, -0.202), "size": Vector3(0.018, 0.43, 0.018), "rounding": 0.005},
			AABB(Vector3(-0.03, 0.76, -0.24), Vector3(0.06, 0.49, 0.08)), 0.012, trim)

	var head := Node3D.new()
	head.name = "SdfHead"
	head.position.y = 1.52
	head.scale = Vector3(0.82 * lerpf(0.92, 1.08, float(appearance.face_width) / 100.0),
		0.82 * lerpf(0.94, 1.06, float(appearance.face_length) / 100.0), 0.82)
	_body.add_child(head)
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(0, 0.22, 0),
		"radii": Vector3(0.235, 0.305, 0.218)},
		AABB(Vector3(-0.31, -0.15, -0.29), Vector3(0.62, 0.78, 0.58)), 0.032, skin)
	var hair_length := float(appearance.hair_length) / 100.0
	var hair_volume := lerpf(0.91, 1.10, float(appearance.hair_volume) / 100.0)
	var long_hair := hair_length > (0.61 if gender == "male" else 0.48)
	var hair_shapes: Array = [
		{"op": "ellipsoid", "offset": Vector3(0, 0.41, 0.055), "radii": Vector3(0.265, 0.20, 0.245)},
		{"op": "ellipsoid", "offset": Vector3(0, 0.28, 0.205), "radii": Vector3(0.255, 0.20, 0.15)},
		{"op": "ellipsoid", "offset": Vector3(-0.17, 0.14, 0.09), "radii": Vector3(0.105, 0.27, 0.12)},
		{"op": "ellipsoid", "offset": Vector3(0.17, 0.14, 0.09), "radii": Vector3(0.105, 0.27, 0.12)},
	]
	# Separate tapered locks preserve a readable silhouette for every hairstyle.
	var bangs := int(appearance.bangs)
	for i in range(5):
		var x := (float(i) - 2.0) * 0.082
		var sweep := 0.035 if bangs == 1 else (-0.025 if bangs == 2 else 0.0)
		hair_shapes.append({"op": "ellipsoid", "offset": Vector3(x + sweep, 0.36 - absf(x) * 0.20, -0.168),
			"radii": Vector3(0.061 * hair_volume, 0.125 + (0.025 if i == 1 and bangs == 0 else 0.0), 0.09)})
	if long_hair:
		var length := lerpf(0.20, 0.49, hair_length)
		for x in [-0.16, -0.08, 0.0, 0.08, 0.16]:
			hair_shapes.append({"op": "ellipsoid", "offset": Vector3(x, 0.08 - length * 0.50, 0.18 + absf(x) * 0.13),
				"radii": Vector3(0.065 * hair_volume, length, 0.10)})
	_add_part(head, {"op": "smooth_union", "smoothness": 0.025, "children": hair_shapes},
		AABB(Vector3(-0.40, -0.56, -0.30), Vector3(0.80, 1.16, 0.80)), 0.038, hair)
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
	_add_face_details(head, appearance, skin, hair, eyes)
	_add_accessories(head, _body, wardrobe)

	_left_leg = _limb("LeftLeg", Vector3(-0.135, 0.79, 0.0), pants, 0.105, 0.235)
	_right_leg = _limb("RightLeg", Vector3(0.135, 0.79, 0.0), pants, 0.105, 0.235)
	_add_part(_left_leg, {"op": "rounded_box", "offset": Vector3(0, -0.64, -0.035), "size": Vector3(0.235, 0.14, 0.33), "rounding": 0.055},
		AABB(Vector3(-0.15, -0.74, -0.22), Vector3(0.30, 0.20, 0.40)), 0.026, shoes)
	_add_part(_right_leg, {"op": "rounded_box", "offset": Vector3(0, -0.64, -0.035), "size": Vector3(0.235, 0.14, 0.33), "rounding": 0.055},
		AABB(Vector3(-0.15, -0.74, -0.22), Vector3(0.30, 0.20, 0.40)), 0.026, shoes)
	_left_arm = _arm("LeftArm", Vector3(-0.34 * build_factor, 1.39, 0.0), outfit, skin, -1.0)
	_right_arm = _arm("RightArm", Vector3(0.34 * build_factor, 1.39, 0.0), outfit, skin, 1.0)

func _add_face_details(head: Node3D, appearance: Dictionary, skin: Color, hair: Color, eyes: Color) -> void:
	var brows: Array = []
	var pupils: Array = []
	var glints: Array = []
	for side in [-1.0, 1.0]:
		brows.append({"op": "ellipsoid", "offset": Vector3(side * 0.083, 0.307, -0.201),
			"radii": Vector3(0.050, lerpf(0.008, 0.015, float(appearance.brow_density) / 100.0), 0.012)})
		pupils.append({"op": "ellipsoid", "offset": Vector3(side * 0.082, 0.226, -0.236),
			"radii": Vector3(0.013, 0.027, 0.009)})
		glints.append({"op": "ellipsoid", "offset": Vector3(side * 0.082 - 0.010, 0.242, -0.243),
			"radii": Vector3(0.011, 0.012, 0.010)})
	var bounds := AABB(Vector3(-0.16, 0.16, -0.26), Vector3(0.32, 0.19, 0.09))
	_add_part(head, {"op": "union", "children": brows}, bounds, 0.012, hair.darkened(0.35))
	_add_part(head, {"op": "union", "children": pupils}, bounds, 0.012, eyes.darkened(0.78))
	_add_part(head, {"op": "union", "children": glints}, bounds, 0.012, Color("#fffdf4"))
	_add_part(head, {"op": "ellipsoid", "offset": Vector3(0, 0.16, -0.215),
		"radii": Vector3(0.022 * lerpf(0.8, 1.2, float(appearance.nose_width) / 100.0), 0.035, 0.025)},
		AABB(Vector3(-0.045, 0.115, -0.255), Vector3(0.09, 0.09, 0.09)), 0.012, skin)

func _add_accessories(head: Node3D, body: Node3D, wardrobe: Dictionary) -> void:
	var hat := Wardrobe.item("hat", str(wardrobe.get("hat", "")))
	if not hat.is_empty():
		var crown := {"op": "ellipsoid", "offset": Vector3(0, 0.53, 0.04), "radii": Vector3(0.29, 0.14, 0.27)}
		_add_part(head, crown, AABB(Vector3(-0.34, 0.37, -0.27), Vector3(0.68, 0.33, 0.65)), 0.035, hat[2])
		if str(wardrobe.hat) != "berry_beanie":
			var brim := {"op": "cylinder", "offset": Vector3(0, 0.48, 0.02), "radius": 0.34, "half_height": 0.025}
			_add_part(head, brim, AABB(Vector3(-0.38, 0.43, -0.36), Vector3(0.76, 0.10, 0.76)), 0.025, hat[3])
	var glasses := Wardrobe.item("glasses", str(wardrobe.get("glasses", "")))
	if not glasses.is_empty():
		var frames: Array = []
		for side in [-1.0, 1.0]:
			frames.append({"op": "torus", "offset": Vector3(side * 0.082, 0.23, -0.247), "major_radius": 0.061, "minor_radius": 0.008, "rotation_x": PI * 0.5})
		frames.append({"op": "rounded_box", "offset": Vector3(0, 0.23, -0.247), "size": Vector3(0.055, 0.012, 0.012), "rounding": 0.004})
		_add_part(head, {"op": "union", "children": frames}, AABB(Vector3(-0.17, 0.15, -0.27), Vector3(0.34, 0.16, 0.06)), 0.012, glasses[2])
	var pack := Wardrobe.item("backpack", str(wardrobe.get("backpack", "")))
	if not pack.is_empty():
		_add_part(body, {"op": "rounded_box", "offset": Vector3(0, 1.02, 0.25), "size": Vector3(0.40, 0.52, 0.22), "rounding": 0.07},
			AABB(Vector3(-0.25, 0.70, 0.11), Vector3(0.50, 0.64, 0.30)), 0.035, pack[2])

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
