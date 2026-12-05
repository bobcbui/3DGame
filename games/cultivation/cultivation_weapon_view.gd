extends RefCounted
## Cached weapon geometry shares the player rig's right-hand bone and the inventory preview.

const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Motion := preload("res://scripts/character_motion.gd")
const GRIP := Color("5b4945")
const SWORD_GRIP_HEIGHT := 0.028
const SPEAR_GRIP_HEIGHT := 0.28
const PALETTES := {
	"firearm": [Color("395365"), Color("ec9654")],
	"staff": [Color("58786b"), Color("91eee1")],
	"talisman": [Color("d5ded0"), Color("80fce0")],
	"flying": [Color("adc19d"), Color("a6eaa0")],
	"saber": [Color("9e96a3"), Color("ffc48c")],
	"spear": [Color("c4c6c7"), Color("ff9d62")],
	"tide": [Color("abdae6"), Color("7ee5ff")],
}
const RELICS := {
	"ginkgo_leaf": preload("res://games/cultivation/assets/models/relic_ginkgo_sword.glb"),
	"firefly_lantern": preload("res://games/cultivation/assets/models/relic_firefly_staff.glb"),
	"ember_finch": preload("res://games/cultivation/assets/models/relic_ember_finch.glb"),
}
# Mesh-local locations on the luminous paper and the bird's beak respectively.
const FOCUS_POINTS := {"firefly_lantern": Vector3(0, 0.953, 0), "ember_finch": Vector3(0, 0.160, -0.271)}
static var _relic_meshes: Dictionary[String, ArrayMesh] = {}
static var _library: MeshLibrary
static var _cache: Dictionary[Array, ArrayMesh] = {}
static var _finish: StandardMaterial3D
static var _jewel: StandardMaterial3D

static func equip(avatar: MorphAvatar, weapon: Dictionary) -> BoneAttachment3D:
	var design := str(weapon.get("design", ""))
	var holder := _mount_mesh(avatar.skeleton, str(weapon.family), model_for(weapon), avatar.render_layer)
	if holder:
		holder.set_meta("design", design)
	match design:
		"firefly_lantern":
			avatar.motion.set_right_weapon(holder, Vector3.UP, Vector3(0.40, -0.46, -0.47), Vector3(0.21, 0.96, -0.14))
		"ember_finch":
			avatar.motion.set_right_weapon(holder, Vector3.FORWARD, Vector3(0.34, -0.48, -0.54), Vector3(0.26, -0.26, -0.93))
		_:
			avatar.motion.set_right_weapon(holder)
	return holder

static func mount(skeleton: Skeleton3D, family: String, custom_palette: Array = []) -> BoneAttachment3D:
	return _mount_mesh(skeleton, family, model(family, custom_palette), 1)

static func model_for(weapon: Dictionary) -> ArrayMesh:
	var design := str(weapon.get("design", ""))
	if not RELICS.has(design):
		return model(str(weapon.family), weapon.get("palette", []))
	if not _relic_meshes.has(design):
		var scene := (RELICS[design] as PackedScene).instantiate()
		var parts := scene.find_children("*", "MeshInstance3D", true, false)
		_relic_meshes[design] = (parts.front() as MeshInstance3D).mesh
		scene.free()
	return _relic_meshes[design]

static func release_point(holder: BoneAttachment3D, design: String, fallback: Vector3) -> Vector3:
	if not is_instance_valid(holder) or not holder.is_inside_tree() or holder.is_queued_for_deletion():
		return fallback
	if holder.get_meta("design", "") != design or not FOCUS_POINTS.has(design):
		return fallback
	var prop := holder.get_node("WeaponModel") as MeshInstance3D
	return prop.to_global(FOCUS_POINTS[design])

static func _mount_mesh(skeleton: Skeleton3D, family: String, prop: ArrayMesh, layer: int) -> BoneAttachment3D:
	if not is_instance_valid(skeleton) or prop == null or skeleton.find_bone("J_Bip_R_Hand") < 0:
		return null
	var holder := BoneAttachment3D.new()
	holder.bone_name = "J_Bip_R_Hand"
	holder.name = "CultivationWeapon"
	skeleton.add_child(holder)
	var view := MeshInstance3D.new()
	view.name = "WeaponModel"
	view.mesh = prop
	view.layers = layer
	if family == "bow":
		# The grip is at the mesh origin. Turn the string toward the drawing hand.
		view.transform = Motion.RIGHT_WEAPON_GRIP.rotated_local(Vector3.UP, PI)
	else:
		var grip_height := SPEAR_GRIP_HEIGHT if family in ["spear", "staff"] else SWORD_GRIP_HEIGHT
		view.transform = Motion.RIGHT_WEAPON_GRIP.translated_local(Vector3.DOWN * grip_height)
	holder.add_child(view)
	return holder

static func model(family: String, custom_palette: Array = []) -> ArrayMesh:
	if not PALETTES.has(family):
		return null
	if _library == null:
		_library = load("res://games/cultivation/assets/models/weapons.res")
	var key := family
	if custom_palette.size() == 2:
		for value in custom_palette:
			var color := Color(value)
			if not color.is_equal_approx(Color(color.to_html())):
				return source_mesh(family, custom_palette)
		key = palette_key(family, custom_palette)
	var item := _library.find_item_by_name(key)
	return _library.get_item_mesh(item) if item >= 0 else source_mesh(family, custom_palette)

static func palette_key(family: String, colors: Array) -> String:
	return "%s_%s_%s" % [family, Color(colors[0]).to_html(), Color(colors[1]).to_html()]

static func source_mesh(family: String, custom_palette: Array = []) -> ArrayMesh:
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
		_finish.roughness = 0.43
		_finish.metallic = 0.24
		_jewel = _finish.duplicate()
		_jewel.roughness = 0.18
		_jewel.metallic = 0.43
		_jewel.rim_enabled = true
		_jewel.rim = 0.40
	var g := Field.Builder.new()
	var stones := Field.Builder.new()
	var steel: Color = colors[0]
	var trim: Color = colors[1]
	if family == "firearm":
		_firearm(g, stones, steel, trim)
	elif family == "staff":
		_staff(g, stones, steel, trim)
	else:
		_blade_weapon(g, family, steel, trim)
		_blade_jewelry(g, stones, family, trim)
	var result := g.finish(_finish)
	stones.surface.set_material(_jewel)
	stones.surface.commit(result)
	result.resource_name = family.capitalize() + "Weapon"
	_cache[key] = result
	return result

# Facet normals are kept separate so the crown catches light as the weapon turns.
static func _gem(g: Field.Builder, at: Vector3, scale: Vector3, color: Color) -> void:
	var rings := [Vector2(-1.0, 0.014), Vector2(-0.24, 0.78), Vector2(0.38, 1.0), Vector2(0.67, 0.77), Vector2(1.0, 0.016)]
	for j in range(1, rings.size()):
		for i in 8:
			var pair: Array[Vector3] = []
			for row: int in [j-1, j]:
				var ring: Vector2 = rings[row]
				for k: int in [i, i+1]:
					var a := TAU*k/8.0 + (0.19 if row == 2 else 0.0)
					pair.append(at + scale * Vector3(cos(a)*ring.y, ring.x, sin(a)*ring.y))
			var tint := color.darkened(0.23) if j == 1 else color.lightened(0.12 * (i % 3))
			g.face(pair[0], pair[1], pair[3], tint)
			g.face(pair[0], pair[3], pair[2], tint.lightened(0.09))

static func _ribbon(g: Field.Builder, points: Array, widths: Array, silk: Color) -> void:
	for i in range(1, points.size()):
		var a: Vector3 = points[i-1]
		var b: Vector3 = points[i]
		var axis := (b-a).normalized()
		var spread := axis.cross(Vector3.BACK).normalized()
		var left := a - spread * float(widths[i-1])
		var right := b - spread * float(widths[i])
		g.face(left, a + Vector3.BACK * 0.003, b + Vector3.BACK * 0.003, silk.lightened(0.24))
		g.face(left, b + Vector3.BACK * 0.003, right, silk.lightened(0.24))
		g.face(a, a + spread*float(widths[i-1]), b + spread*float(widths[i]), silk)
		g.face(a, b + spread*float(widths[i]), b, silk)

static func _firearm(g: Field.Builder, stones: Field.Builder, steel: Color, brass: Color) -> void:
	var gold := Color("d4a867")
	var enamel := steel.lerp(Color("174e65"), 0.58)
	var center := Vector3(0, SWORD_GRIP_HEIGHT + 0.098, 0)
	Field._tube(g, [Vector3(0,-0.085,0.051), Vector3(0,-0.063,0.036), Vector3(0,0.03,0), center],
		[0.026,0.039,0.034,0.046], 16, Color("65463d"))
	for i in 5:
		var h := i*0.017
		Field._tube(g, [Vector3(0,-0.065+h,0.036-h*0.38),Vector3(0,-0.061+h,0.034-h*0.38)],[0.038,0.038],16,Color("9f7151"))
	var rear := center+Vector3.BACK*.071
	Field._tube(g,[rear+Vector3.BACK*.041,rear+Vector3.BACK*.018,rear,rear+Vector3.FORWARD*.025],
		[.017,.044,.053,.049],12,Color("82705c"))
	for side: float in [-1,1]:
		var inset := center+Vector3.RIGHT*side*.058
		Field._tube(g,[inset+Vector3(0,.020,.048),inset+Vector3(0,.040,.018),inset+Vector3(0,.027,-.021),
			inset+Vector3(0,.008,-.049)],[.003,.005,.004,.002],8,gold)
	var points := [center+Vector3.BACK*0.102, center+Vector3.BACK*0.066, center+Vector3.FORWARD*0.071,
		center+Vector3.FORWARD*0.17, center+Vector3.FORWARD*0.32]
	Field._tube(g, points, [0.026,0.061,0.066,0.044,0.032], 16, enamel)
	for row: Vector3 in [Vector3(-0.062,.064,.010),Vector3(.081,.065,.014),Vector3(.177,.046,.010),Vector3(.302,.043,.021)]:
		var at := center + Vector3.FORWARD*row.x
		Field._tube(g,[at,at+Vector3.FORWARD*row.z],[row.y,row.y*0.97],16,gold)
	var rim := center + Vector3.FORWARD*0.324
	Field._tube(g,[rim+Vector3.BACK*.004,rim,rim+Vector3.BACK*.002],[.040,.038,.024],20,brass.lightened(.20))
	Field._tube(g,[rim+Vector3.BACK*.002,rim+Vector3.BACK*.020],[.024,.019],20,steel.darkened(.55))
	for sign_x: float in [-1,1]:
		var s := Vector3.RIGHT*sign_x
		var plate := center + s*.058
		Field._tube(g,[plate+Vector3(0,-.028,.066),plate+Vector3(0,.018,.043),plate+Vector3(0,.025,-.046),
			center+s*.042+Vector3(0,.015,-.156),center+s*.032+Vector3(0,.002,-.221)],[.005,.008,.009,.006,.002],8,gold)
		_gem(stones,plate+Vector3(0,-.002,-.006), Vector3(.011,.022,.028), Color("59c5ba"))
		Field._tube(g,[center+s*.012+Vector3(0,-.034,-.115),center+s*.012+Vector3(0,-.093,-.066),
			center+s*.012+Vector3(0,-.100,-.01)], [.010,.008,.010],10,gold)
	_ribbon(g,[Vector3(0,-.068,.047),Vector3(.014,-.105,.079),Vector3(.035,-.127,.075),Vector3(.042,-.16,.044)],
		[.006,.009,.008,.001], Color("478a8a"))

static func _staff(g: Field.Builder, stones: Field.Builder, wood: Color, crystal: Color) -> void:
	var gilt := Color("d9b574")
	_haft(g,-.24,.82,.020,wood,10,SPEAR_GRIP_HEIGHT)
	Field._tube(g,[Vector3.UP*.47,Vector3.UP*.66,Vector3(.012,.81,0),Vector3.UP*.89],[.020,.030,.035,.024],16,wood)
	for i in 2:
		var cord := []
		var widths := []
		for j in 31:
			var t := float(j)/30.0
			var a := TAU*t*1.22 + PI*i
			cord.append(Vector3(cos(a)*.027,.54+t*.32,sin(a)*.027))
			widths.append(.004 + .002*sin(PI*t))
		Field._tube(g,cord,widths,7,gilt)
	for i in 4:
		var a := TAU*i/4.0+.39
		var outward := Vector3(cos(a),0,sin(a))
		var along := outward.cross(Vector3.UP)
		var leaf := [Vector3.UP*.78,Vector3.UP*.86+outward*.062,Vector3.UP*.95+outward*.138+along*.014,
			Vector3.UP*1.055+outward*.147+along*.036,Vector3.UP*1.124+outward*.115+along*.048,
			Vector3.UP*1.18+outward*.076+along*.049]
		Field._tube(g,leaf,[.012,.018,.017,.013,.008,.0018],12,gilt)
		var rib := [leaf[1], Vector3.UP*.94+outward*.083+along*.041, leaf[3]]
		Field._tube(g,rib,[.007,.010,.004],10,wood.lightened(.24))
	_gem(stones,Vector3.UP*1.01,Vector3(.061,.139,.060),crystal)
	_gem(stones,Vector3.UP*(-.218),Vector3(.026,.055,.026),crystal.darkened(.10))
	for s: float in [-1,1]:
		_ribbon(g,[Vector3(s*.045,.866,.024),Vector3(s*.101,.806,.045),Vector3(s*.105,.72,.05),
			Vector3(s*.154,.659,.032),Vector3(s*.175,.60,.018)],[.009,.019,.017,.012,.001],wood.lightened(.18))

static func _blade_jewelry(g: Field.Builder, stones: Field.Builder, family: String, trim: Color) -> void:
	var y := .89 if family == "spear" else .125
	var half := .097 if family == "flying" else .128
	var gilt := Color("cca669").lerp(trim,.22)
	for s: float in [-1,1]:
		Field._tube(g,[Vector3(0,y-.018,0),Vector3(s*half*.52,y-.025,0),Vector3(s*half,y+.007,0),
			Vector3(s*half*1.10,y+.049,0),Vector3(s*half*.94,y+.068,0)],[.018,.016,.012,.008,.002],10,gilt)
		for z: float in [-1,1]:
			Field._tube(g,[Vector3(s*.010,y+.042,z*.032),Vector3(s*.029,y+.073,z*.023),
				Vector3(s*.018,y+.101,z*.028),Vector3(0,y+.139,z*.030)],[.005,.005,.004,.001],7,gilt)
	for z: float in [-1,1]:
		_gem(stones, Vector3(0,y+.012,z*.034),Vector3(.022,.038,.012),trim)
	var bottom := -.36 if family == "spear" else -.12
	_gem(stones,Vector3.UP*bottom,Vector3(.026,.038,.028),trim.darkened(.24))
	if family != "spear":
		_ribbon(g,[Vector3(0,bottom-.022,.003),Vector3(.028,bottom-.047,.017),Vector3(.045,bottom-.092,.02),
			Vector3(.039,bottom-.131,.028),Vector3(.065,bottom-.165,.023)],[.003,.011,.012,.009,.001],Color("588487"))

static func _blade_weapon(g: Field.Builder, family: String, steel: Color, trim: Color) -> void:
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
			for edge: float in [-1,1]:
				var root_point := a.lerp(b,.12)
				var mid_point := a.lerp(b,.50)
				var end_point := a.lerp(b,.84)
				var breadth := minf(float(low[2]),float(high[2]))
				var offset := Vector3(edge*breadth*.37,0,-depth*float(low[3])*.27)
				var fillet := Vector3.RIGHT*.0016
				var start := root_point + offset*.33
				var bend := mid_point + offset
				var end := end_point + offset*.33
				_panel(g,start-fillet,bend-fillet,bend+fillet,start+fillet,trim.lightened(.30))
				_panel(g,bend-fillet,end-fillet,end+fillet,bend+fillet,trim.lightened(.30))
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
