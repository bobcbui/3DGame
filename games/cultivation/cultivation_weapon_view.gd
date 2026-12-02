extends RefCounted
## Cached weapon geometry shares the player rig's right-hand bone and the inventory preview.

const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Motion := preload("res://scripts/character_motion.gd")
const GRIP := Color("5b4945")
const SWORD_GRIP_HEIGHT := 0.028
const SPEAR_GRIP_HEIGHT := 0.28
const PALETTES := {
	"talisman": [Color("d5ded0"), Color("80fce0")],
	"flying": [Color("adc19d"), Color("a6eaa0")],
	"saber": [Color("9e96a3"), Color("ffc48c")],
	"spear": [Color("c4c6c7"), Color("ff9d62")],
	"tide": [Color("abdae6"), Color("7ee5ff")],
}
static var _cache: Dictionary[Array, ArrayMesh] = {}
static var _finish: StandardMaterial3D

static func equip(avatar: MorphAvatar, weapon: Dictionary) -> BoneAttachment3D:
	var holder := mount(avatar.skeleton, weapon.family, weapon.get("palette", []))
	avatar.motion.set_right_weapon(holder)
	return holder

static func mount(skeleton: Skeleton3D, family: String, custom_palette: Array = []) -> BoneAttachment3D:
	var prop := model(family, custom_palette)
	if not is_instance_valid(skeleton) or prop == null or skeleton.find_bone("J_Bip_R_Hand") < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.bone_name = "J_Bip_R_Hand"
	holder.name = "CultivationWeapon"
	skeleton.add_child(holder)
	var view := MeshInstance3D.new()
	view.name = "WeaponModel"
	view.mesh = prop
	var grip_height := SPEAR_GRIP_HEIGHT if family == "spear" else SWORD_GRIP_HEIGHT
	view.transform = Motion.RIGHT_WEAPON_GRIP.translated_local(Vector3.DOWN * grip_height)
	holder.add_child(view)
	return holder

static func model(family: String, custom_palette: Array = []) -> ArrayMesh:
	if not PALETTES.has(family):
		return null
	var colors: Array = custom_palette if custom_palette.size() == 2 else PALETTES[family]
	var key := [family, colors[0], colors[1]]
	if _cache.has(key):
		return _cache[key]
	if _finish == null:
		_finish = StandardMaterial3D.new()
		_finish.vertex_color_use_as_albedo = true
		_finish.vertex_color_is_srgb = true
		_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		_finish.roughness = 0.44
	var g := Field.Builder.new()
	var steel: Color = colors[0]
	var trim: Color = colors[1]
	var rows: Array
	match family:
		"talisman":
			rows = [[0.13, 0, 0.045, 0.025], [0.21, 0, 0.057, 0.033],
				[0.59, 0, 0.044, 0.025], [0.80, 0, 0.031, 0.018], [0.94, 0, 0.001, 0.001]]
		"flying":
			rows = [[0.10, 0, 0.027, 0.017], [0.22, -0.007, 0.041, 0.021],
				[0.49, 0.017, 0.063, 0.025], [0.67, 0.031, 0.041, 0.018], [0.86, 0.060, 0.001, 0.001]]
		"saber":
			rows = [[0.12, 0.018, 0.068, 0.031], [0.39, 0.037, 0.075, 0.035],
				[0.60, 0.062, 0.086, 0.033], [0.78, 0.105, 0.085, 0.029],
				[0.91, 0.160, 0.049, 0.017], [0.99, 0.192, 0.001, 0.001]]
		"spear":
			rows = [[0.86, 0, 0.044, 0.027], [0.96, 0, 0.069, 0.031],
				[1.09, 0, 0.043, 0.027], [1.27, 0, 0.001, 0.001]]
		"tide":
			rows = [[0.14, 0, 0.055, 0.024], [0.23, -0.018, 0.092, 0.032],
				[0.43, -0.033, 0.058, 0.025], [0.63, 0.012, 0.067, 0.025],
				[0.79, 0.044, 0.043, 0.019], [0.96, 0.026, 0.001, 0.001]]
	_blade(g, rows, steel, trim)
	if family == "spear":
		_haft(g, -0.36, 0.94, 0.017, trim, 6, SPEAR_GRIP_HEIGHT)
		_guard(g, 0.90, 0.076, -0.038, trim)
	else:
		_haft(g, -0.12, 0.15, 0.017, trim, 5, SWORD_GRIP_HEIGHT)
		var width := 0.122 if family == "saber" else (0.071 if family == "flying" else 0.106)
		_guard(g, 0.115, width, -0.035 if family == "tide" else 0.049, trim)
	var result := g.finish(_finish)
	result.resource_name = family.capitalize() + "Weapon"
	_cache[key] = result
	return result

static func _blade(g: Field.Builder, rows: Array, steel: Color, trim: Color) -> void:
	for i in range(1, rows.size()):
		var low: Array = rows[i - 1]
		var high: Array = rows[i]
		for depth: float in [-1, 1]:
			var a := Vector3(low[1], low[0], depth * low[3])
			var b := Vector3(high[1], high[0], depth * high[3])
			for edge: float in [-1, 1]:
				var base := Vector3(low[1] + edge * low[2], low[0], 0)
				var tip := Vector3(high[1] + edge * high[2], high[0], 0)
				var bevel_low := base.lerp(a, 0.27)
				var bevel_high := tip.lerp(b, 0.27)
				var tone := steel.darkened(0.19) if edge < 0.0 else steel
				_panel(g, a, b, bevel_high, bevel_low, tone)
				_panel(g, bevel_low, bevel_high, tip, base, steel.lightened(0.32))
			var inlay_w := Vector3.RIGHT * minf(0.009, float(high[2]) * 0.21)
			var lift := Vector3.BACK * depth * 0.001
			_panel(g, a + lift - inlay_w, b + lift - inlay_w, b + lift + inlay_w, a + lift + inlay_w, trim)

static func _haft(g: Field.Builder, heel: float, crown: float, radius: float, trim: Color, wraps: int, grip_height: float) -> void:
	var foot := Vector3.UP * heel
	var end := Vector3.UP * crown
	Field._tube(g, [foot, end], [radius, radius * 0.94], 10, GRIP)
	for y: float in [heel + 0.012, crown - 0.030]:
		Field._tube(g, [Vector3.UP * y, Vector3.UP * (y + 0.026)], [radius * 1.37, radius * 1.37], 10, trim.darkened(0.20))
	var first_wrap := maxf(heel + 0.054, grip_height - 0.085)
	var last_wrap := minf(crown - 0.065, grip_height + 0.085)
	for i in wraps:
		var y := lerpf(first_wrap, last_wrap, float(i) / (wraps - 1))
		Field._tube(g, [Vector3.UP * y, Vector3.UP * (y + 0.009)], [radius * 1.05, radius * 1.05], 10, Color("a88465"))

static func _guard(g: Field.Builder, y: float, spread: float, curve: float, trim: Color) -> void:
	var center := Vector3.UP * y
	Field._box(g, center, Vector3(0.088, 0.068, 0.065), trim.darkened(0.24))
	for side: float in [-1, 1]:
		var shoulder := center + Vector3(side * spread * 0.63, curve * 0.26, 0.0)
		var tip := center + Vector3(side * spread, curve, 0.0)
		Field._tube(g, [center, shoulder, tip], [0.026, 0.024, 0.011], 8, trim)

static func _panel(g: Field.Builder, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	# Shading stays consistent on mirrored faces.
	if (c - a).cross(b - a).z * (a.z + b.z + c.z + d.z) < 0.0:
		g.face(a, c, b, tint)
		g.face(a, d, c, tint)
	else:
		g.face(a, b, c, tint)
		g.face(a, c, d, tint)
