extends RefCounted

const Shapes := preload("res://games/cultivation/cultivation_wish_costume_view.gd")
const BRASS := Color("c99a64")
const SILVER := Color("cfdae2")
const JADE := Color("81bdaa")
const DARK_JADE := Color("44776f")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const SLOTS := {
	Sect.SASH: "waist",
	"huawu_robe": "robe", "jade_pin": "head", "cloud_cap": "head", "cloud_robe": "robe", "night_robe": "robe",
	"herbal_gourd": "back", "bamboo_scroll": "back", "willow_veil": "face", "red_blindfold": "face",
	"jade_charm": "waist", "ink_pouch": "waist", "silver_flow": "hair", "ink_ponytail": "hair", "auburn_braid": "hair",
}
const HAIR_PROFILES := {
	"silver_flow": {"hair_color": "#bdcbd8", "hair_length": 40.0},
	"ink_ponytail": {"hair_color": "#46516f", "hair_length": 12.0},
	"auburn_braid": {"hair_color": "#9a594a", "hair_length": 18.0},
}

static var _models: Dictionary = {}

static func mount(skeleton: Skeleton3D, id: String) -> BoneAttachment3D:
	if not is_instance_valid(skeleton) or not SLOTS.has(id):
		return null
	var bone: String = Shapes.BONE_BY_SLOT[SLOTS[id]]
	if skeleton.find_bone(bone) < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.name = "Wardrobe%s" % id.to_pascal_case()
	holder.bone_name = bone
	holder.set_meta("cosmetic_id", id)
	skeleton.add_child(holder)
	var part := MeshInstance3D.new()
	part.name = "Costume"
	part.mesh = model(id)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(part)
	return holder

static func model(id: String) -> ArrayMesh:
	if not SLOTS.has(id):
		return null
	if not _models.has(id):
		var baked := preload("res://games/cultivation/cultivation_ornaments.gd").mesh(id)
		_models[id] = baked if baked else _make_model(id)
	return _models[id]

static func _make_model(id: String) -> ArrayMesh:
	var pieces := Node3D.new()
	match id:
		"jade_pin": _pin(pieces)
		"cloud_cap": _cap(pieces)
		"cloud_robe", "night_robe", "huawu_robe": _robe(pieces, id)
		"herbal_gourd": _gourd(pieces)
		"bamboo_scroll": _scroll(pieces)
		"willow_veil": _veil(pieces)
		"red_blindfold": _blindfold(pieces)
		Sect.SASH: _blossom(pieces)
		"jade_charm": _charm(pieces)
		"ink_pouch": _pouch(pieces)
		"silver_flow": _silver_flow(pieces)
		"ink_ponytail": _ponytail(pieces)
		"auburn_braid": _braid(pieces)
	var surfaces: Dictionary = {}
	for piece: MeshInstance3D in pieces.get_children():
		var paint := piece.material_override
		if not surfaces.has(paint):
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[paint] = surface
		var surface: SurfaceTool = surfaces[paint]
		surface.append_from(piece.mesh, 0, piece.transform)
	var model := ArrayMesh.new()
	for paint: Material in surfaces:
		var surface: SurfaceTool = surfaces[paint]
		surface.set_material(paint)
		surface.commit(model)
	pieces.free()
	return model

# Headpieces and hair extensions use the same coordinates across both imported rigs.
static func _pin(root: Node3D) -> void:
	var clasp := Vector3(0.107, 0.168, -0.083)
	Shapes._rod(root, Vector3(0.004, 0.211, -0.132), clasp + Vector3(0.032, 0.002, 0.025), 0.009, BRASS)
	Shapes._rod(root, clasp + Vector3(-0.005, 0.006, 0.003), Vector3(0.149, 0.150, -0.031), 0.007, DARK_JADE)
	for tip: Vector3 in [Vector3(0.101, 0.228, -0.094), Vector3(0.149, 0.210, -0.086), Vector3(0.171, 0.179, -0.061)]:
		Shapes._leaf(root, clasp, tip, 0.013, JADE, DARK_JADE, -1.0)
	Shapes._bead(root, clasp + Vector3(0.002, 0.009, -0.012), Vector3(0.026, 0.024, 0.019), Color("c1e3c5"))
	var pendant := Vector3(0.159, 0.120, -0.060)
	Shapes._rod(root, clasp, pendant, 0.004, BRASS)
	Shapes._gem(root, pendant, Vector3(0.015, 0.025, 0.013), JADE)

static func _cap(root: Node3D) -> void:
	var rows := [Vector3(0.150, 0.182, 0.169), Vector3(0.163, 0.205, 0.158),
		Vector3(0.136, 0.272, 0.126), Vector3(0.082, 0.307, 0.074), Vector3(0.002, 0.317, 0.002)]
	for segment in 16:
		var angle := float(segment) * TAU / 16.0
		var next := float(segment + 1) * TAU / 16.0
		var fabric := Color("365963") if segment % 4 < 2 else Color("416c72")
		for row in range(1, rows.size()):
			Shapes._panel(root, [_cap_point(rows[row - 1], angle), _cap_point(rows[row - 1], next),
				_cap_point(rows[row], next), _cap_point(rows[row], angle)], fabric.lightened(float(row) * 0.025))
		Shapes._rod(root, _cap_point(rows[0], angle), _cap_point(rows[0], next), 0.009, SILVER)
	var fore := Vector3(0.018, 0.185, -0.160)
	Shapes._gem(root, fore, Vector3(0.068, 0.046, 0.024), BRASS)
	Shapes._gem(root, fore + Vector3.FORWARD * 0.014, Vector3(0.040, 0.031, 0.017), JADE)

static func _cap_point(row: Vector3, angle: float) -> Vector3:
	return Vector3(sin(angle) * row.x, row.y + sin(angle * 2.0) * 0.009, 0.006 - cos(angle) * row.z)

static func _robe(root: Node3D, id: String) -> void:
	var night := id == "night_robe"
	var top := Color("5d7096") if night else Color("b587a2")
	var base := Color("30415e") if night else Color("684760")
	var trim := BRASS if night else Color("dbc8d6")
	if id == "huawu_robe":
		top = Color("eea09d")
		base = Color("a44c66")
		trim = Color("f1d391")
	var direction := -1.0 if night else 1.0
	for face: float in [-1.0, 1.0]:
		var back := face > 0.0
		var upper := 0.079 if back else 0.123
		var y_end := -0.539 if night else -0.459
		var hem_depth := 0.306 if back else 0.288
		var rows := [Vector3(-direction * 0.031, 0.096, face * upper), Vector3(-direction * 0.023, -0.035, face * 0.182),
			Vector3(direction * 0.014, -0.232, face * 0.216), Vector3(direction * 0.028, y_end, face * hem_depth)]
		var widths := [0.111, 0.167, 0.146, 0.158 if night else 0.207]
		Shapes._drape(root, rows, widths, top, base, face * 0.016)
		Shapes._edge(root, rows, widths, 0.009, trim, face)
	for side: float in [-1.0, 1.0]:
		var shoulder := [Vector3(side * 0.085, 0.1, 0.085), Vector3(side * 0.161, 0.064, -0.025),
			Vector3(side * (0.188 if night else 0.205), -0.031, -0.166)]
		Shapes._drape(root, shoulder, [0.050, 0.064, 0.045], top.lightened(0.19), base, -0.010)
		Shapes._edge(root, shoulder, [0.050, 0.064, 0.045], 0.008, trim, -1.0)
	if night:
		var constellation := [Vector3(0.064, -0.053, -0.201), Vector3(0.082, -0.112, -0.211),
			Vector3(0.041, -0.163, -0.228), Vector3(-0.025, -0.200, -0.233), Vector3(0.005, -0.272, -0.257)]
		for index in constellation.size():
			var star: Vector3 = constellation[index]
			Shapes._gem(root, star, Vector3(0.018, 0.021, 0.009), Color("efd19c"))
			if index > 0:
				Shapes._rod(root, constellation[index - 1], star, 0.004, trim)
	else:
		for side: float in [-1.0, 1.0]:
			Shapes._leaf(root, Vector3(side * 0.026, -0.390, -0.297), Vector3(side * 0.133, -0.269, -0.260),
				0.027, trim, top.lightened(0.21), -1.0)

static func _gourd(root: Node3D) -> void:
	var clay := Color("a86449")
	var honey := Color("cc9661")
	var cord := Color("763f51")
	var knot := Vector3(0.148, 0.106, 0.170)
	var neck := Vector3(0.119, -0.053, 0.255)
	Shapes._rod(root, knot, neck, 0.020, cord)
	Shapes._rod(root, Vector3(-0.042, 0.062, 0.112), knot, 0.015, cord)
	var large := Shapes._bead(root, Vector3(0.184, -0.235, 0.316), Vector3(0.243, 0.272, 0.221), honey)
	large.rotation.z = 0.28
	var small := Shapes._bead(root, Vector3(0.138, -0.097, 0.280), Vector3(0.164, 0.176, 0.151), clay)
	small.rotation.z = 0.26
	Shapes._drum(root, neck + Vector3.UP * 0.028, 0.034, 0.040, 0.072, Color("6f5545"), 7).rotation.z = 0.24
	var belt := Shapes._ring(root, Vector3(0.153, -0.152, 0.294), 0.075, 0.009, cord)
	belt.rotation.z = 0.25
	Shapes._gem(root, Vector3(0.197, -0.199, 0.424), Vector3(0.057, 0.059, 0.015), BRASS)
	Shapes._rod(root, Vector3(0.211, -0.214, 0.421), Vector3(0.251, -0.309, 0.409), 0.009, cord)

static func _scroll(root: Node3D) -> void:
	var wood := Color("8f9c70")
	var endgrain := Color("ddbd90")
	var grip := Color("7e554d")
	var angle := -0.65
	var axis := Vector3(-sin(angle), cos(angle), 0)
	var center := Vector3(-0.020, -0.113, 0.318)
	for index in 6:
		var arc := float(index) * TAU / 6.0
		var point := center + Vector3(cos(arc) * 0.057, 0.027 * cos(arc), sin(arc) * 0.050)
		var length := 0.412 + 0.030 * (index % 2)
		Shapes._drum(root, point, 0.032, 0.035, length, wood.lightened((index % 3) * 0.09), 7).rotation.z = angle
		for sign: float in [-1.0, 1.0]:
			Shapes._drum(root, point + axis * (sign * length * 0.50), 0.034, 0.035, 0.022, endgrain, 7).rotation.z = angle
	for distance: float in [-0.127, 0.126]:
		Shapes._ring(root, center + axis * distance, 0.083, 0.011, grip).rotation.z = angle
	Shapes._rod(root, Vector3(0.115, 0.081, 0.085), center + axis * 0.132, 0.018, grip)
	Shapes._gem(root, center + Vector3.BACK * 0.084, Vector3(0.045, 0.081, 0.021), BRASS)

static func _veil(root: Node3D) -> void:
	var leaves := Color("5e958f")
	var dye := Color(0.17, 0.39, 0.42, 0.79)
	var fabric := [Vector3(0, 0.019, -0.147), Vector3(0, -0.019, -0.150),
		Vector3(0.011, -0.095, -0.137), Vector3(0.025, -0.176, -0.112)]
	var widths := [0.095, 0.091, 0.068, 0.046]
	Shapes._drape(root, fabric, widths, leaves, dye, -0.013)
	Shapes._edge(root, fabric, widths, 0.006, JADE, -1.0)
	for side: float in [-1.0, 1.0]:
		var clip := Vector3(side * 0.101, 0.035, -0.117)
		Shapes._rod(root, Vector3(side * 0.089, 0.030, -0.150), clip, 0.007, DARK_JADE)
		Shapes._rod(root, clip, Vector3(side * 0.111, 0.072, -0.018), 0.006, BRASS)
		Shapes._bead(root, clip + Vector3.FORWARD * 0.008, Vector3(0.021, 0.024, 0.018), JADE)
	Shapes._gem(root, Vector3(0.001, -0.061, -0.167), Vector3(0.023, 0.030, 0.010), Color("abc6b0"))

static func _blindfold(root: Node3D) -> void:
	var red := Color("a64e56")
	var band := [Vector3(-0.118, 0.069, -0.047), Vector3(-0.090, 0.065, -0.106),
		Vector3(-0.036, 0.065, -0.148), Vector3(0.040, 0.058, -0.150),
		Vector3(0.107, 0.047, -0.102), Vector3(0.123, 0.046, -0.034)]
	for i in range(1, band.size()):
		var start: Vector3 = band[i - 1]
		var end: Vector3 = band[i]
		Shapes._panel(root, [start - Vector3.UP * 0.025, end - Vector3.UP * 0.026,
			end + Vector3.UP * 0.020, start + Vector3.UP * 0.021], red.lightened(float(i % 2) * 0.14))
	Shapes._rod(root, band[0], Vector3(-0.127, 0.057, 0.037), 0.013, red.darkened(0.21))
	Shapes._rod(root, band[5], Vector3(0.127, 0.049, 0.025), 0.012, red.darkened(0.21))
	var knot := Vector3(0.126, 0.041, 0.014)
	Shapes._gem(root, knot, Vector3(0.045, 0.045, 0.036), Color("d27b69"))
	Shapes._leaf(root, knot, Vector3(0.175, -0.137, 0.089), 0.026, red, Color("703545"))
	Shapes._leaf(root, knot, Vector3(0.167, -0.079, 0.128), 0.020, Color("b96068"), Color("853e51"))

static func _blossom(root: Node3D) -> void:
	var flower := Vector3(-0.17, -0.10, -0.26)
	Shapes._rod(root, flower + Vector3(0.025, 0.14, 0.04), flower, 0.009, BRASS)
	for i in 5:
		var axis := Vector2.from_angle(i * TAU / 5.0)
		var tip := flower + Vector3(axis.x, axis.y, 0) * 0.052
		Shapes._leaf(root, flower, tip, 0.018, Color("cb7298"), Color("ffafc0"), -1.0)
	Shapes._gem(root, flower - Vector3(0, 0, 0.012), Vector3(0.024, 0.024, 0.014), BRASS)
	for side: float in [-1, 1]:
		var tip := flower + Vector3(side * 0.026, -0.13 + side * 0.015, 0)
		Shapes._rod(root, flower, tip, 0.006, Color("9e4968"))
		Shapes._bead(root, tip, Vector3(0.015, 0.032, 0.015), Color("ed9baf"))

static func _charm(root: Node3D) -> void:
	var tie := Vector3(-0.132, 0.033, -0.220)
	var jade := Vector3(-0.176, -0.094, -0.258)
	Shapes._rod(root, tie, jade, 0.011, BRASS)
	Shapes._gem(root, tie, Vector3(0.040, 0.037, 0.024), DARK_JADE)
	var loop := Shapes._ring(root, jade, 0.047, 0.009, JADE)
	loop.rotation.x = PI * 0.5
	for side: float in [-1.0, 1.0]:
		Shapes._leaf(root, jade + Vector3(side * 0.012, 0.031 * side, -0.012),
			jade + Vector3(side * 0.019, -0.029 * side, -0.012), 0.012, DARK_JADE, Color("b8dbbc"), -1.0)
		Shapes._bead(root, jade + Vector3(side * 0.014, -0.015 * side, -0.020), Vector3(0.006, 0.006, 0.005), DARK_JADE)
	for side: float in [-1.0, 1.0]:
		var tip := jade + Vector3(side * 0.026, -0.116 - side * 0.012, 0.0)
		Shapes._rod(root, jade - Vector3.UP * 0.037, tip, 0.007, BRASS)
		Shapes._bead(root, tip, Vector3(0.018, 0.031, 0.017), JADE)

static func _pouch(root: Node3D) -> void:
	var stitches := Color("c2978b")
	var base := Vector3(0.184, -0.065, -0.241)
	Shapes._rod(root, base + Vector3(0.008, 0.090, 0.017), base - Vector3.UP * 0.036, 0.018, BRASS)
	var velvet := Shapes._bead(root, base - Vector3.UP * 0.030, Vector3(0.142, 0.170, 0.095), Color("704d6c"))
	velvet.rotation.z = 0.18
	Shapes._drum(root, base + Vector3(0.008, 0.039, 0), 0.050, 0.061, 0.037, Color("a47881"), 7).rotation.z = 0.18
	Shapes._ring(root, base + Vector3(0.007, 0.044, 0), 0.049, 0.007, BRASS).rotation.z = 0.18
	for direction: float in [-1.0, 1.0]:
		Shapes._rod(root, base + Vector3(direction * 0.036, -0.051, -0.049),
			base + Vector3(-direction * 0.031, -0.017, -0.053), 0.007, stitches)
	Shapes._gem(root, base + Vector3(-0.008, -0.040, -0.060), Vector3(0.022, 0.023, 0.012), BRASS)

static func _silver_flow(root: Node3D) -> void:
	var silver := Color(HAIR_PROFILES.silver_flow.hair_color)
	for side: float in [-1.0, 1.0]:
		var end := -0.446 if side < 0.0 else -0.372
		var rows := [Vector3(side * 0.081, 0.135, 0.084), Vector3(side * 0.13, -0.006, 0.117),
			Vector3(side * 0.171, -0.131, 0.178), Vector3(side * 0.190, -0.263, 0.234), Vector3(side * 0.216, end, 0.268)]
		Shapes._drape(root, rows, [0.033, 0.047, 0.059, 0.050, 0.004], silver.darkened(0.13), SILVER, 0.023)
		var fiber := [Vector3(side * 0.102, 0.102, 0.104), Vector3(side * 0.177, -0.069, 0.131),
			Vector3(side * 0.207, -0.193, 0.174), Vector3(side * 0.231, end + 0.070, 0.236)]
		Shapes._drape(root, fiber, [0.020, 0.027, 0.020, 0.003], silver, SILVER.lightened(0.24), 0.013)

static func _ponytail(root: Node3D) -> void:
	var hair := Color(HAIR_PROFILES.ink_ponytail.hair_color)
	var tie := Vector3(0.003, 0.162, 0.135)
	Shapes._bead(root, tie, Vector3(0.123, 0.123, 0.135), hair)
	var cuff := Shapes._ring(root, tie + Vector3(0.001, -0.010, 0.045), 0.049, 0.010, BRASS)
	cuff.rotation.x = 0.74
	var rows := [Vector3(0.005, 0.160, 0.148), Vector3(-0.016, 0.173, 0.224),
		Vector3(-0.063, 0.057, 0.286), Vector3(-0.128, -0.141, 0.361), Vector3(-0.174, -0.310, 0.383)]
	Shapes._drape(root, rows, [0.039, 0.077, 0.089, 0.060, 0.003], hair.lightened(0.08), hair.darkened(0.24), 0.047)
	var fold := [Vector3(0.014, 0.149, 0.164), Vector3(0.001, 0.151, 0.237),
		Vector3(-0.038, 0.034, 0.294), Vector3(-0.079, -0.134, 0.361), Vector3(-0.103, -0.232, 0.395)]
	Shapes._drape(root, fold, [0.018, 0.039, 0.031, 0.021, 0.002], hair.lightened(0.26), hair, 0.057)

static func _braid(root: Node3D) -> void:
	var hair := Color(HAIR_PROFILES.auburn_braid.hair_color)
	var start := Vector3(-0.085, 0.089, 0.091)
	var end := Vector3(-0.204, -0.476, 0.288)
	for i in 16:
		var phase := float(i) / 15.0
		var turn := -1.0 if i % 2 == 0 else 1.0
		var width := lerpf(0.094, 0.037, phase)
		var offset := -sin(phase * PI) * 0.080 + turn * width * 0.16
		var center := start.lerp(end, phase) + Vector3(offset, 0, 0.051 * sin(phase * PI * 0.8))
		var plait := Shapes._bead(root, center, Vector3(width, width * 1.09 + 0.021, width * 0.67),
			hair.lightened(0.19) if turn > 0.0 else hair.darkened(0.13))
		plait.rotation.z = turn * 0.40
	var tie := end + Vector3(-0.002, -0.017, 0.027)
	Shapes._ring(root, tie, 0.021, 0.006, Color("a64d54")).rotation.z = -0.25
	Shapes._leaf(root, tie, tie + Vector3(-0.034, -0.081, 0.013), 0.017, hair, hair.darkened(0.22))
