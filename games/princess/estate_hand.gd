extends RefCounted
## A separate hand attachment leaves the character's stowed gear on its chest bone.

const Bow := preload("res://games/princess/estate_bow.gd")
const Craft := preload("res://games/princess/estate_crafting.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Geometry := preload("res://engine/geometry/prop_geometry.gd")
const KNIFE := preload("res://games/princess/assets/estate_knife.glb")
const GRIP := Color("284862")
const JADE := Color("4cbcb1")
const GOLD := Color("edbc68")
const BARK := Color("986044")
const STEEL := Color("65809d")
const ACTIONS := {
	"": "punch", "pickaxe": "heavy", "axe": "heavy", "shovel": "cast", "spade": "cast",
	"torch": "lantern", "knife": "slash", "bow": "bow_release",
}
static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _paint: StandardMaterial3D

var item := ""
var grip: BoneAttachment3D

func equip(game, id: String) -> void:
	var avatar: MorphAvatar = game.character
	if not Craft.NAMES.has(id) or not game.holstered or not is_instance_valid(avatar):
		id = ""
	if is_instance_valid(grip):
		if item == id and grip.get_parent() == avatar.skeleton:
			return
		# An ordinary equipment swap may already own the pose again.
		if is_instance_valid(avatar) and avatar.motion._right_weapon == grip:
			avatar.motion.set_right_weapon(null)
		grip.free()
	grip = null
	item = ""
	if id.is_empty() or not is_instance_valid(avatar.skeleton) or avatar.skeleton.find_bone("J_Bip_R_Hand") < 0:
		return
	item = id
	grip = BoneAttachment3D.new()
	grip.name = "GatheringGrip"
	grip.bone_name = "J_Bip_R_Hand"
	grip.set_meta("item_id", id)
	avatar.skeleton.add_child(grip)
	var model := fitted_bow(avatar) if id == "bow" else model_for(id)
	model.transform = Motion.RIGHT_WEAPON_GRIP
	if id in ["pickaxe", "axe", "shovel", "spade"]:
		model.rotate_object_local(Vector3.UP, 1.15)
	grip.add_child(model)
	if model is MeshInstance3D:
		model.layers = avatar.render_layer
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.layers = avatar.render_layer
	if id == "bow":
		avatar.motion.set_right_weapon(grip, Vector3.UP, Vector3.ZERO, Vector3.ZERO, id)
		return
	var upright := id in ["torch", "sapling", "fruit", "glass"]
	avatar.motion.set_right_weapon(grip, Vector3.UP, Vector3(.40, -.58, -.47),
		Vector3(.19, .97, -.16) if upright else Vector3(.39, .50, -.78))

func swing(game) -> void:
	if game.holstered and is_instance_valid(game.character):
		game.character.play_combat_pose(ACTIONS.get(item, "finch"))

# In both base rigs the eyes sit at about 89.7% of standing height.
# The skeleton already inherits the player's height slider. Keep the fit on
# a child so changing between hand and chest never resets its scale or pivot.
static func fit_prop(prop: Node3D, avatar: MorphAvatar, ratio: float, span: float, grip_y := 0.) -> Node3D:
	var height := avatar.eye_y / .897 if avatar else 1.70
	var pivot := Node3D.new()
	pivot.add_child(prop)
	prop.scale *= height * ratio / span
	prop.position.y -= grip_y * prop.scale.y
	return pivot

static func fitted_bow(avatar: MorphAvatar) -> Node3D:
	if not _meshes.has("bow_frame"):
		_meshes["bow_frame"] = _build("bow_frame")
	var bow := Bow.new()
	bow.name = "Bow"
	bow.mesh = _meshes["bow_frame"]
	bow.bind(avatar, model_for("arrow"))
	return fit_prop(bow, avatar, .58, bow.get_aabb().size.y)

static func model_for(id: String) -> Node3D:
	if id == "knife":
		return KNIFE.instantiate()
	if id.is_empty() or not Craft.NAMES.has(id):
		return null
	if not _meshes.has(id):
		var mesh := _build(id)
		mesh.resource_name = "Gathering_" + id
		_meshes[id] = mesh
	var model := MeshInstance3D.new()
	model.name = id.to_pascal_case()
	model.mesh = _meshes[id]
	if id == "torch":
		var flame := OmniLight3D.new()
		flame.position.y = .49
		flame.light_color = Color("ffba63")
		flame.light_energy = .98
		flame.omni_range = 3.8
		model.add_child(flame)
	return model

static func _build(id: String) -> ArrayMesh:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_paint.roughness = .68
	var g := Geometry.Builder.new()
	match id:
		"pickaxe", "axe", "shovel", "spade": _tool(g, id)
		"bow", "bow_frame", "arrow": _starlight(g, id)
		"torch":
			_handle(g, .34)
			Geometry._lathe(g, Vector3.ZERO, [Vector2(.027, .30), Vector2(.058, .34), Vector2(.072, .41),
				Vector2(.064, .42), Vector2(.044, .39)], GRIP, 12)
			_band(g, .394, .073, GOLD)
		"fruit", "sapling": _plant(g, id)
		"soil", "stone", "coal", "iron_ore", "glass": _sample(g, id)
		"wood", "plank", "brick": _bundle(g, id)
		"grain","seed","flour","hen":
			var linen := Color("dbb279") if id!="flour" else Color("eee2bb")
			Geometry._lathe(g, Vector3.ZERO, [Vector2(0,-.05),Vector2(.087,-.038),Vector2(.106,.06),
				Vector2(.094,.136),Vector2(.108,.16),Vector2(.094,.15),Vector2(0,.145)],linen,14)
			_band(g,.127,.101,GRIP)
			if id=="hen":
				var bird := preload("res://games/princess/estate_modules.gd").mesh("hen").surface_get_arrays(0)
				var points: PackedVector3Array = bird[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = bird[Mesh.ARRAY_NORMAL]
				var colors: PackedColorArray = bird[Mesh.ARRAY_COLOR]
				var indices: PackedInt32Array = bird[Mesh.ARRAY_INDEX]
				var first := g.vertex_count
				for i in points.size():
					g.vertex(points[i]*.38+Vector3.UP*.063,normals[i],colors[i])
				for i in range(0,indices.size(),3):
					g.triangle(first+indices[i],first+indices[i+1],first+indices[i+2])
			elif id=="grain":
				for i in [-1.,0.,1.]:
					var p := Vector3(.047*i,.27-.02*i,.01)
					Geometry._tube(g,[Vector3.UP*.15,p],[.01,.005],5,Color("a5b54f"))
					Geometry._tube(g,[p,p+Vector3(.01*i,.05,0),p+Vector3(.025*i,.10,0)],[.012,.023,.002],6,GOLD)
			else:
				Geometry._lathe(g,Vector3.ZERO,[Vector2(.089,.151),Vector2(.05,.18),Vector2(0,.19)],
					Color("fff4cc") if id=="flour" else Color("c08d38"),12)
		"coin","egg","bread","pie":
			var tint: Color = {"coin":GOLD,"egg":Color("fff5dc"),"bread":Color("e89943"),"pie":Color("b93d49")}[id]
			var h := .15 if id=="egg" else .08
			Geometry._lathe(g,Vector3.ZERO,[Vector2(0,0),Vector2(.07,.024),Vector2(.068,h*.68),Vector2(.042,h),Vector2(0,h+.012)],tint,12)
	var result := g.finish(_paint)
	if id == "torch":
		var fire := Geometry.Builder.new()
		for i in 3:
			var x := (i - 1) * .032
			Geometry._tube(fire, [Vector3(x, .397, 0), Vector3(x, .46, 0), Vector3(x - .016, .51, 0),
				Vector3(x + .013, .62 if i == 1 else .55, 0)], [.024, .039, .025, .001], 8,
				Color("fff195") if i == 1 else Color("ff9634"))
		var light := _paint.duplicate() as StandardMaterial3D
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fire.surface.set_material(light)
		fire.surface.commit(result)
	return result

static func _band(g: Geometry.Builder, at: float, r: float, color: Color) -> void:
	Geometry._lathe(g, Vector3.UP * at, [Vector2(r * .79, -.011), Vector2(r, -.007),
		Vector2(r, .007), Vector2(r * .79, .011)], color, 12)

static func _handle(g: Geometry.Builder, height: float) -> void:
	Geometry._lathe(g, Vector3.ZERO, [Vector2(0, -.154), Vector2(.022, -.154), Vector2(.028, -.141),
		Vector2(.019, -.083), Vector2(.018, .085), Vector2(.022, height), Vector2(0, height)], BARK, 12)
	for i in 8:
		_band(g, -.075 + i * .021, .021, GRIP if i % 2 == 0 else Color("3d6573"))
	for y: float in [-.129, .103, height - .066]:
		_band(g, y, .026, GOLD)

# A graphic silhouette with a contrasting bevel on both faces, visible from behind.
static func _plate(g: Geometry.Builder, outline: PackedVector2Array, y: float, depth: float, body: Color, edge: Color) -> void:
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var center := Vector2.ZERO
	for p in outline:
		center += p / outline.size()
	var triangles := Geometry2D.triangulate_polygon(outline)
	var rim := PackedVector3Array()
	for p in outline:
		rim.append(Vector3(p.x, y + p.y, 0))
	for side: float in [-1., 1.]:
		var face := PackedVector3Array()
		for p in outline:
			var inset := p.lerp(center, .15)
			face.append(Vector3(inset.x, y + inset.y, side * depth))
		for i in range(0, triangles.size(), 3):
			var a := face[triangles[i]]
			var b := face[triangles[i + 1]]
			var c := face[triangles[i + 2]]
			if side > 0:
				g.face(a, c, b, body)
			else:
				g.face(a, b, c, body)
		for i in outline.size():
			var a := i if side > 0 else (i + 1) % outline.size()
			var b := (i + 1) % outline.size() if side > 0 else i
			g.face(rim[a], face[a], rim[b], edge)
			g.face(rim[b], face[a], face[b], edge)

static func _tool(g: Geometry.Builder, id: String) -> void:
	var height: float = {"pickaxe": .59, "axe": .46, "shovel": .55, "spade": .22}[id]
	_handle(g, height)
	match id:
		"pickaxe":
			_plate(g, [Vector2(-.31,-.134), Vector2(-.20,-.015), Vector2(-.08,.043), Vector2(.08,.043),
				Vector2(.25,-.025), Vector2(.31,-.135), Vector2(.16,-.061), Vector2(.065,-.05),
				Vector2(-.07,-.05), Vector2(-.18,-.078)], height, .033, Color("906047"), GOLD)
		"axe":
			_plate(g, [Vector2(-.080,.043), Vector2(.102,.052), Vector2(.18,.116), Vector2(.225,.035),
				Vector2(.212,-.075), Vector2(.141,-.171), Vector2(.07,-.067), Vector2(-.080,-.054)],
				height, .028, STEEL, Color("c8eeee"))
		"shovel", "spade":
			var tip: float = .24 if id == "shovel" else .145
			var width := tip * .5
			_plate(g, [Vector2(-width,0), Vector2(-width,.64*tip), Vector2(-.66*width,.83*tip),
				Vector2(0,tip), Vector2(.66*width,.83*tip), Vector2(width,.64*tip), Vector2(width,0)],
				height, .019, STEEL if id == "shovel" else JADE, Color("cef5eb"))
			Geometry._lathe(g, Vector3.UP * height, [Vector2(.028,.0), Vector2(.026,.046), Vector2(.006, tip*.77)], GRIP, 8)
	Geometry._lathe(g, Vector3.UP * height, [Vector2(.025,-.06), Vector2(.043,-.047), Vector2(.043,.034),
		Vector2(.027,.052), Vector2(0,.052)], GRIP, 10)
	_band(g, height - .041, .046, GOLD)
	_band(g, height + .024, .045, GOLD)
	for side: float in [-1., 1.]:
		Geometry._gem(g, Vector3(0,height-.008,.043*side), .018, .05, JADE)

static func _starlight(g: Geometry.Builder, id: String) -> void:
	if id == "arrow":
		Geometry._tube(g, [Vector3.DOWN*.22,Vector3.UP*.34], [.008,.007], 8, JADE)
		Geometry._gem(g, Vector3.UP*.35, .035, .118, Color("8fe8ee"))
		for i in 3:
			var end := Vector3(.043, -.222, 0).rotated(Vector3.UP, i*TAU/3)
			Geometry._leaf(g, Vector3.DOWN*.125, end, .012, GRIP, JADE)
		return
	_handle(g, .14)
	for side: float in [-1., 1.]:
		var points := [Vector3.UP*.128*side,Vector3(0,.21*side,-.04),Vector3(0,.37*side,-.015),
			Vector3(0,.53*side,.11),Vector3(0,.61*side,.16),Vector3(0,.65*side,.12)]
		Geometry._tube(g, points, [.022,.043,.031,.018,.021,.002], 10, GRIP)
		for i in points.size():
			points[i].z -= .026
		Geometry._tube(g, points, [.004,.023,.013,.008,.009,.002], 8, GOLD)
		Geometry._gem(g, Vector3(0,.214*side,-.082), .028, .128, JADE)
	if id == "bow":
		Geometry._tube(g, [Vector3(0,-.61,.159),Vector3(0,.61,.159)], [.002,.002], 6, Color("fff5cf"))

static func _plant(g: Geometry.Builder, id: String) -> void:
	if id == "fruit":
		Geometry._lathe(g, Vector3.ZERO, [Vector2(.0,.043), Vector2(.032,.029), Vector2(.062,.081),
			Vector2(.058,.121), Vector2(.033,.139), Vector2(0,.122)], Color("f25548"), 16)
		Geometry._tube(g, [Vector3(.0,.12,0), Vector3(.021,.17,0)], [.005,.002], 6, BARK)
		Geometry._leaf(g, Vector3(.012,.149,0), Vector3(.093,.161,0), .025, Color("4e9357"), Color("b0dc68"))
		return
	Geometry._tube(g, [Vector3.DOWN*.083,Vector3.UP*.306], [.014,.006], 8, BARK)
	for i in 8:
		var base := Vector3.UP * (.075 + i * .027)
		var tip := base + Vector3(.135 - i*.009, .073, 0).rotated(Vector3.UP, i * 2.399)
		Geometry._leaf(g, base, tip, .04, Color("389863"), Color("b2da51"))

static func _sample(g: Geometry.Builder, id: String) -> void:
	var colors := {"coal": Color("3b4351"), "stone": Color("a5b2bc"), "iron_ore": Color("d99263"),
		"soil": Color("ad7349"), "glass": Color("8ee5ee")}
	var tint: Color = colors[id]
	Geometry._lathe(g, Vector3.ZERO, [Vector2(0,-.051), Vector2(.023,-.034), Vector2(.026,.039),
		Vector2(.068,.072), Vector2(.071,.103), Vector2(.061,.112)], GRIP, 10)
	_band(g, .093, .076, GOLD)
	if id == "soil":
		Geometry._lathe(g, Vector3.ZERO, [Vector2(.061,.1),Vector2(.052,.127),Vector2(.02,.14),Vector2(0,.14)],tint,9)
		for side: float in [-1.,1.]:
			Geometry._leaf(g,Vector3.UP*.135,Vector3(.065*side,.18,.021*side),.026,Color("77b649"),Color("c6e26d"))
	elif id in ["iron_ore", "stone"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		Geometry._stone(g, Vector3.UP*.123, Vector3(.062,.062,.066), rng, 1)
		if id == "iron_ore":
			for i in 4:
				var origin := Vector3(.038, .16, 0).rotated(Vector3.UP, i * TAU / 4)
				Geometry._gem(g, origin, .023, .104, tint)
	else:
		for i in 5:
			var origin := Vector3(.042, .119, 0).rotated(Vector3.UP, i * TAU / 5)
			Geometry._gem(g, origin, .036, .126 if id == "glass" else .063, tint)
		Geometry._gem(g, Vector3.UP*.143, .055, .213 if id == "glass" else .084, tint.lightened(.13))

static func _bundle(g: Geometry.Builder, id: String) -> void:
	if id == "wood":
		Geometry._lathe(g, Vector3.ZERO, [Vector2(0,-.09),Vector2(.042,-.09),Vector2(.039,.18),Vector2(.034,.20)], BARK, 11)
		Geometry._lathe(g, Vector3.ZERO, [Vector2(.034,.20),Vector2(0,.20)], GOLD, 11)
		Geometry._tube(g, [Vector3.UP*.135,Vector3(.061,.162,0),Vector3(.062,.165,0)], [.016,.011,.0], 8, BARK)
		for i in 8:
			var offset := Vector3(.04,0,0).rotated(Vector3.UP, i*TAU/8)
			Geometry._tube(g,[offset+Vector3.DOWN*.08, offset+Vector3.UP*.09, offset*.94+Vector3.UP*.18],
				[.003,.003,.001],5,BARK.darkened(.26))
		_band(g, .091, .045, GRIP)
	else:
		var brick := id == "brick"
		for i in 3:
			var tint := Color("c9785a") if brick else Color("dca069")
			Geometry._box(g, Vector3(0, .077 + i*.034, .003*i), Vector3(.136 if brick else .23, .032, .083), tint.darkened(i*.085))
		for side: float in [-1., 1.]:
			Geometry._box(g, Vector3(.046*side,.11,0), Vector3(.015,.104,.098), GRIP)
		Geometry._lathe(g, Vector3.ZERO, [Vector2(.013,-.04),Vector2(.024,.074)], GRIP, 10)
