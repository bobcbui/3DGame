extends RefCounted
## Shared geometry for scene props and inventory previews. Local origins sit at ground level.

const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const BRASS := Color("bb8852")
const PAPER := Color("dcc08c")
const CERAMIC := {
	"pill": [Color("366581"), Color("b9dfdc"), 0.16, 0.65],
	"salve": [Color("699884"), Color("d5edc6"), 0.29, 0.31],
	"jade_draught": [Color("50ab8f"), Color("c9f5c9"), 0.25, 0.92],
	"pine_dew": [Color("5c8378"), Color("dab976"), 0.24, 0.56],
	"ember_elixir": [Color("ae5646"), Color("f2ab66"), 0.18, 0.87],
	"pine_balm": [Color("776c52"), Color("ead2a3"), 0.28, 0.44],
}
const THINGS := ["dew", "herb", "sage", "stone", "star_relic", "manual", "letter", "rubbing", "route_rubbing",
	"lantern", "trial_chest", "reed_hat", "mountain_hat", "forge_hammer"]
static var _library: MeshLibrary
static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _paint: StandardMaterial3D
static var _glaze: StandardMaterial3D
static var _paper_light: StandardMaterial3D

static func has_model(id: String) -> bool:
	return id in THINGS or CERAMIC.has(id)

static func place(parent: Node3D, id: String, point := Vector3.ZERO, size := 1.0, yaw := 0.0,
		variation := 0) -> MeshInstance3D:
	var model := mesh(id, variation)
	if model == null:
		return null
	var view := MeshInstance3D.new()
	view.name = id.to_pascal_case() + "Model"
	view.set_meta("prop_id", id)
	view.mesh = model
	view.position = point
	view.scale = Vector3.ONE * size
	view.rotation.y = yaw
	parent.add_child(view, true)
	return view

static func mesh(id: String, variation := 0) -> ArrayMesh:
	if not has_model(id):
		return null
	if _library == null:
		_library = load("res://games/cultivation/assets/models/props.res")
	var variant := posmod(variation, 3) if id in ["dew", "herb", "sage"] else 0
	return _library.get_item_mesh(_library.find_item_by_name("%s_%d" % [id, variant]))

static func source_mesh(id: String, variation := 0) -> ArrayMesh:
	if not has_model(id):
		return null
	var variant := posmod(variation, 3) if id in ["dew", "herb", "sage"] else 0
	var key := "%s/%d" % [id, variant]
	if _meshes.has(key):
		return _meshes[key]
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = 0.88
		_glaze = _paint.duplicate()
		_glaze.roughness = 0.32
		_paper_light = _paint.duplicate()
		_paper_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var geometry := Field.Builder.new()
	var skin := _paint
	if CERAMIC.has(id):
		_bottle(geometry, CERAMIC[id])
		skin = _glaze
	else:
		match id:
			"dew", "herb", "sage": _plant(geometry, id, variant)
			"stone", "star_relic": _crystals(geometry, id == "star_relic")
			"manual": _book(geometry)
			"letter", "rubbing", "route_rubbing": _paper(geometry, id)
			"lantern": _lantern(geometry)
			"trial_chest": _chest(geometry)
			"reed_hat", "mountain_hat": _hat(geometry, id == "reed_hat")
			"forge_hammer": _hammer(geometry)
	var result := geometry.finish(skin)
	if id == "lantern":
		var paper := Field.Builder.new()
		_lathe(paper, Vector3.ZERO, [Vector2(0.085, 0.060), Vector2(0.143, 0.117),
			Vector2(0.156, 0.204), Vector2(0.143, 0.288), Vector2(0.082, 0.346)], Color("f9be72"), 12)
		paper.surface.set_material(_paper_light)
		paper.surface.commit(result)
	result.resource_name = key
	_meshes[key] = result
	return result

static func _plant(g: Field.Builder, id: String, variant: int) -> void:
	var tall := id == "dew"
	var bamboo := id == "sage"
	var green := Color("418363") if tall else Color("698c51")
	var light := Color("80d4a3") if tall else (Color("adc473") if bamboo else Color("b4da89"))
	var count := 5 if tall else 4
	for i in count:
		var angle := i * TAU / count + variant * 0.71
		var axis := Vector3(cos(angle), 0, sin(angle))
		var base := axis * (0.025 + 0.019 * i)
		var rise := (0.50 if tall else 0.44) + sin(i * 3.1 + variant) * 0.088
		var top := base + axis * (0.18 if tall else 0.24) + Vector3.UP * rise
		var bend := base.lerp(top, 0.53) - axis * 0.04
		Field._tube(g, [base, bend, top], [0.018, 0.013, 0.005], 5, green.darkened(0.14))
		for j in (4 if bamboo else 3):
			var anchor := bend.lerp(top, j * 0.28) - Vector3.UP * 0.044
			var outward := axis.rotated(Vector3.UP, (1.0 if j % 2 == 0 else -1.0) * 0.88)
			var tip := anchor + outward * (0.19 - 0.026 * j) + Vector3.UP * (0.105 + 0.008 * j)
			_leaf(g, anchor, tip, (0.035 if bamboo else 0.055) - j * 0.005, green, light)
		if tall:
			for j in 5:
				var direction := axis.rotated(Vector3.UP, j * TAU / 5.0)
				_leaf(g, top, top + direction * 0.085 + Vector3.UP * 0.062, 0.026, green, Color("b5ebd2"))
			_gem(g, top + Vector3.UP * 0.028, 0.033, 0.098, Color("adf3d9"))
		else:
			_leaf(g, bend.lerp(top, 0.71), top + axis * 0.065 + Vector3.UP * 0.097, 0.028, green, light)

static func _leaf(g: Field.Builder, base: Vector3, tip: Vector3, width: float, body: Color, edge: Color) -> void:
	var side := (tip - base).cross(Vector3.UP).normalized()
	var first := g.vertex_count
	var normal := side.cross(tip-base).normalized()
	for j in 7:
		var t := j/6.0
		var span := pow(sin(PI*t),.85) if j in range(1,6) else .015
		var center := base.lerp(tip,t)+Vector3.UP*(width*.72*span)
		var tone := body.lerp(edge,.20+.40*t)
		g.vertex(center-side*width*span-Vector3.UP*width*.34*span,normal-side*.18,tone.darkened(.11))
		g.vertex(center-side*width*.07*span,normal,tone)
		g.vertex(center+Vector3.UP*.002,normal,edge)
		g.vertex(center+side*width*.07*span,normal,tone)
		g.vertex(center+side*width*span-Vector3.UP*width*.40*span,normal+side*.18,tone.lightened(.09))
		if j>0:
			var row := first+(j-1)*5
			for k in 4:
				g.quad(row+k,row+k+1,row+k+6,row+k+5)

static func _bottle(g: Field.Builder, style: Array) -> void:
	var glaze: Color = style[0]
	var emblem: Color = style[1]
	var r: float = style[2]
	var h: float = style[3]
	_lathe(g, Vector3.ZERO, [
		Vector2(0, 0.012), Vector2(r * 0.70, 0.012), Vector2(r * 0.88, h * 0.09),
		Vector2(r, h * 0.25), Vector2(r * 0.98, h * 0.48), Vector2(r * 0.71, h * 0.65),
		Vector2(r * 0.48, h * 0.74), Vector2(r * 0.47, h * 0.84), Vector2(r * 0.64, h * 0.85),
		Vector2(r * 0.65, h * 0.92), Vector2(r * 0.53, h * 0.93), Vector2(r * 0.41, h * 0.90),
	], glaze, 36)
	_lathe(g, Vector3.ZERO, [Vector2(0.47 * r, h * 0.90), Vector2(0.51 * r, h * 1.01),
		Vector2(0.43 * r, h * 1.05), Vector2(0, h * 1.05)], Color("72533b"), 18)
	for band: float in [0.80, 0.825]:
		_lathe(g, Vector3.ZERO, [Vector2(r * 0.49, h * band), Vector2(r * 0.50, h * (band + 0.013))], BRASS, 18)
	for i in 72:
		var a := TAU*i/72.0
		var b := TAU*(i+1)/72.0
		var left := Vector3(cos(a)*r*.998,h*(.348+.034*cos(8*a)),sin(a)*r*.998)
		var right := Vector3(cos(b)*r*.998,h*(.348+.034*cos(8*b)),sin(b)*r*.998)
		var lip := Vector3.UP*h*.010
		g.face(left,right,right+lip,emblem)
		g.face(left,right+lip,left+lip,emblem)
	var badge := Vector3(0, h * 0.37, r * 0.995)
	var border := Vector3(r * 0.35, minf(h * 0.19, 0.096), 0)
	_diamond(g, badge, border, Color("6f543b"))
	_diamond(g, badge + Vector3.BACK * 0.002, border * 0.80, PAPER)
	_diamond(g, badge + Vector3.BACK * 0.004, border * 0.41, emblem.darkened(0.41))

static func _crystals(g: Field.Builder, relic: bool) -> void:
	var tint := Color("72dbbf") if relic else Color("a0d2c1")
	if relic:
		_lathe(g, Vector3.ZERO, [Vector2(0, 0.015), Vector2(0.23, 0.015), Vector2(0.25, 0.035),
			Vector2(0.208, 0.061), Vector2(0.15, 0.091)], Color("635b57"), 10)
	for i in 6:
		var axis := i * 2.399
		var offset := 0.0 if i == 0 else (0.11 + i * 0.028)
		var foot := Vector3(cos(axis) * offset, 0.0, sin(axis) * offset)
		var height := (0.71 if relic else 0.44) if i == 0 else (0.32 - i * 0.037)
		_gem(g, foot + Vector3.UP * height * 0.52, (0.092 if i == 0 else 0.039 + 0.006 * i), height,
			tint.lerp(Color("537c94"), i * 0.10))

static func _gem(g: Field.Builder, center: Vector3, radius: float, height: float, color: Color) -> void:
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var u := Vector3(cos(a) * radius, height * 0.14, sin(a) * radius)
		var v := Vector3(cos(b) * radius, height * 0.14, sin(b) * radius)
		var tone := color * (0.72 + 0.10 * (i % 4))
		g.face(center + u, center + Vector3.UP * (height * 0.48), center + v, tone.lightened(0.19))
		g.face(center + v, center - Vector3.UP * height * 0.49, center + u, tone)

static func _book(g: Field.Builder) -> void:
	Field._box(g, Vector3(0, 0.24, 0), Vector3(0.345, 0.45, 0.080), Color("ebd8ae"))
	for side: float in [-1, 1]:
		Field._box(g, Vector3(0, 0.24, side * 0.047), Vector3(0.38, 0.48, 0.017), Color("4c746d"))
		for i in 5:
			Field._box(g, Vector3(-0.143, 0.07 + i * 0.083, side * 0.058), Vector3(0.040, 0.008, 0.010), BRASS)
	Field._box(g, Vector3(-0.164, 0.24, 0), Vector3(0.046, 0.48, 0.109), Color("405655"))
	Field._box(g, Vector3(0.092, 0.292, 0.057), Vector3(0.101, 0.235, 0.009), PAPER)
	for i in 5:
		_diamond(g, Vector3(0.091, 0.210 + i * 0.041, 0.063), Vector3(0.022, 0.014, 0), Color("655b4c"))

static func _paper(g: Field.Builder, id: String) -> void:
	var letter := id == "letter"
	var fiber := Color("d8c6a1") if letter else Color("bdac8b")
	if letter:
		Field._box(g, Vector3(0, 0.154, 0), Vector3(0.51, 0.30, 0.038), fiber)
		g.face(Vector3(-0.242, 0.293, 0.023), Vector3(0.24, 0.293, 0.023), Vector3(0, 0.137, 0.028), PAPER)
		_diamond(g, Vector3(0, 0.144, 0.033), Vector3(0.042, 0.042, 0), Color("9d4d46"))
	else:
		Field._box(g, Vector3(0, 0.212, 0), Vector3(0.37, 0.391, 0.018), fiber)
		for rise: float in [0.042, 0.390]:
			Field._tube(g, [Vector3(-0.23, rise, 0), Vector3(0.23, rise, 0)], [0.035, 0.035], 12, Color("836a4c"))
		if id == "route_rubbing":
			var trail := [Vector3(-0.12,0.10,0.015), Vector3(-0.045,0.19,0.015), Vector3(0.027,0.16,0.015), Vector3(0.096,0.28,0.015)]
			for j in range(1,trail.size()):
				Field._tube(g, [trail[j-1],trail[j]], [0.004,0.004], 5, Color("526c63"))
			for p: Vector3 in trail:
				_diamond(g,p+Vector3.BACK*0.004,Vector3(0.015,0.019,0),Color("995c48"))
			for j in 3:
				var x := -0.12 + j*0.047
				g.face(Vector3(x,0.26,0.013),Vector3(x+0.028,0.31+j*0.01,0.013),Vector3(x+0.054,0.26,0.013),Color("80947c"))
		else:
			for column in 3:
				for line in (4 - column):
					var p := Vector3(0.095-column*0.085,0.31-line*0.057,0.014)
					Field._box(g,p,Vector3(0.034,0.006,0.004),Color("666556"))
					Field._box(g,p+Vector3(-0.006,-0.008,0),Vector3(0.005,0.022,0.004),Color("666556"))
			Field._box(g,Vector3(-0.096,0.105,0.014),Vector3(0.042,0.046,0.004),Color("a05243"))

static func _diamond(g: Field.Builder, center: Vector3, radius: Vector3, color: Color) -> void:
	var x := Vector3.RIGHT * radius.x
	var y := Vector3.UP * radius.y
	g.face(center + y, center + x, center - y, color)
	g.face(center + y, center - y, center - x, color)

static func _lantern(g: Field.Builder) -> void:
	var dark := Color("5d5349")
	for y: float in [0.052, 0.351]:
		_lathe(g, Vector3(0, y, 0), [Vector2(0, 0), Vector2(0.123, 0), Vector2(0.141, 0.018),
			Vector2(0.127, 0.041), Vector2(0, 0.041)], BRASS, 12)
	for i in 6:
		var axis := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		Field._tube(g, [axis * 0.117 + Vector3.UP * 0.064, axis * 0.157 + Vector3.UP * 0.204,
			axis * 0.117 + Vector3.UP * 0.365], [0.009, 0.008, 0.009], 5, dark)
	Field._tube(g, [Vector3(-0.046, 0.383, 0), Vector3(-0.040, 0.438, 0), Vector3(0, 0.464, 0),
		Vector3(0.040, 0.438, 0), Vector3(0.046, 0.383, 0)], [0.009, 0.009, 0.009, 0.009, 0.009], 6, dark)
	Field._tube(g, [Vector3.UP * 0.052, Vector3.DOWN * 0.079], [0.012, 0.009], 6, BRASS)
	_gem(g, Vector3.UP * 0.009, 0.024, 0.094, Color("be6b51"))

static func _chest(g: Field.Builder) -> void:
	var wood := Color("345854")
	var frame := Color("2a3e41")
	Field._box(g, Vector3(0, 0.18, 0), Vector3(0.90, 0.30, 0.51), wood)
	Field._box(g, Vector3(0, 0.061, 0), Vector3(0.93, 0.076, 0.54), frame)
	for i in 7:
		var a := PI * i / 7.0
		var b := PI * (i + 1) / 7.0
		var p := Vector3(0, 0.327 + sin(a) * 0.14, cos(a) * 0.275)
		var q := Vector3(0, 0.327 + sin(b) * 0.14, cos(b) * 0.275)
		_ribbon(g, p, q, 0.475, wood.lightened(0.09 + 0.04 * (i % 2)))
		for x: float in [-0.36, 0.36]:
			_ribbon(g, p + Vector3(x, 0.012, cos(a) * 0.003), q + Vector3(x, 0.012, cos(b) * 0.003), 0.032, BRASS)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.474
		for i in 7:
			var a := PI * i / 7.0
			var b := PI * (i + 1) / 7.0
			g.face(Vector3(x, 0.327, 0), Vector3(x, 0.327 + sin(a) * 0.14, cos(a) * 0.275),
				Vector3(x, 0.327 + sin(b) * 0.14, cos(b) * 0.275), frame)
		for front: float in [-1.0, 1.0]:
			Field._box(g, Vector3(side * 0.36, 0.155, front * 0.260), Vector3(0.084, 0.25, 0.034), BRASS)
			Field._box(g, Vector3(side * 0.36, 0.037, front * 0.21), Vector3(0.13, 0.074, 0.138), BRASS.darkened(0.25))
		_diamond(g, Vector3(0, 0.251, side * 0.284), Vector3(0.108, 0.088, 0), BRASS)
		for x_offset: float in [-0.21, 0.21]:
			_diamond(g, Vector3(x_offset, 0.213, side * 0.257), Vector3(0.062, 0.043, 0), Color("718f77"))
		Field._box(g, Vector3(0, 0.320, side * 0.271), Vector3(0.93, 0.020, 0.024), BRASS)

static func _ribbon(g: Field.Builder, a: Vector3, b: Vector3, half_width: float, color: Color) -> void:
	var width := Vector3.RIGHT * half_width
	g.face(a - width, b + width, a + width, color)
	g.face(a - width, b - width, b + width, color)

static func _hat(g: Field.Builder, reed: bool) -> void:
	var dye := Color("997c50") if reed else Color("314c58")
	var span := 0.241 if reed else 0.183
	_lathe(g, Vector3.ZERO, [Vector2(0.134, 0.149), Vector2(span, 0.131), Vector2(span + 0.007, 0.140),
		Vector2(span - 0.006, 0.155), Vector2(0.149, 0.205), Vector2(0.115, 0.251),
		Vector2(0.057, 0.285), Vector2(0, 0.302)], dye, 32)
	for i in 3:
		var r := lerpf(0.149, span - 0.006, (i + 1.0) / 4.0)
		var y := lerpf(0.206, 0.155, (i + 1.0) / 4.0)
		_lathe(g, Vector3.UP * 0.006, [Vector2(r - 0.0025, y + 0.002), Vector2(r + 0.0025, y)], dye.lightened(0.25), 32)
	if not reed:
		_diamond(g, Vector3(0, 0.207, -0.149), Vector3(0.023, 0.019, 0), BRASS)

static func _hammer(g: Field.Builder) -> void:
	Field._tube(g, [Vector3(0, -0.24, 0), Vector3(0, 0.093, 0)], [0.026, 0.029], 9, Color("8d694d"))
	Field._box(g, Vector3(0, 0.069, 0), Vector3(0.19, 0.095, 0.087), Color("686974"))
	for side: float in [-1.0, 1.0]:
		Field._box(g, Vector3(side * 0.071, 0.069, 0), Vector3(0.025, 0.103, 0.096), BRASS)

# Rows use radius and height. Smoothed normals follow the slope of the turned profile.
static func _lathe(g: Field.Builder, origin: Vector3, rows: Array, color: Color, slices: int) -> void:
	var start := g.vertex_count
	for i in rows.size():
		var row: Vector2 = rows[i]
		var slope: Vector2 = (rows[mini(i + 1, rows.size() - 1)] - rows[maxi(i - 1, 0)]).normalized()
		for slice in slices:
			var angle := TAU * slice / slices
			var radial := Vector3(cos(angle), 0, sin(angle))
			var n := (radial * slope.y - Vector3.UP * slope.x).normalized()
			g.vertex(origin + radial * row.x + Vector3.UP * row.y, n, color * (0.89 + 0.11 * cos(angle * 2.0 + row.y)))
		if i > 0:
			Field._join_rings(g, start + (i - 1) * slices, slices)
