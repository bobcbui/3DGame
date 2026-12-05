extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const AWNING_CORAL := preload("res://games/courier/assets/models/awning_coral.glb")
const AWNING_MINT := preload("res://games/courier/assets/models/awning_mint.glb")
const CITRUS := preload("res://games/courier/assets/models/market_citrus.glb")
const MARKET_CRATES := preload("res://games/courier/assets/models/market_crates.glb")

const Kernels = preload("res://games/courier/native/kernels.gd")
const RideCamera := preload("res://games/courier/world/ride_camera.gd")
const StreetGrid = preload("res://games/courier/world/street_grid.gd")
const LoadingScreen := preload("res://scripts/game_loading_screen.gd")

var street_grid := StreetGrid.new()
var stops: Array[Dictionary] = []

var _forms: Dictionary = {}
class StreetBatch:
	var transforms: Array[Transform3D] = []
	var colors := PackedColorArray()
	var bounds: AABB

const CELL_WIDTH := 23.0
const CELL_DEPTH := 36.0
const UNIT_BOUNDS := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
var _batches: Dictionary = {}
var _paint := StandardMaterial3D.new()
var _type := SystemFont.new()
var _rng := RandomNumberGenerator.new()
var _beacon := Node3D.new()
var _floating := Node3D.new()
var _ring := MeshInstance3D.new()
var _crest := MeshInstance3D.new()
var _beacon_paint := StandardMaterial3D.new()
var _beacon_text := Label3D.new()
var _pulse := 0.0

const INK := Color("#304a4b")
const TEAL := Color("#3e706d")
const GLASS := Color("#719898")
const STONE := Color("#f1d9ac")
const PAPER := Color("#fff1cc")
const RUST := Color("#c25d40")
const IRON := Color("#505c59")
const SIDEWALK := Color("#b9a990")
const BARK := Color("#795c49")
const ASPHALT := Color("#58686c")
const ROAD_PAINT := Color("#e9ddbd")

func build(cover: LoadingScreen) -> void:
	_rng.seed = 32735
	_type.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "PingFang SC", "SimHei"])
	_type.font_weight = 700
	_setup_geometry()
	_daylight()
	_street()
	_northern_block()
	_southern_courts()
	if cover:
		await cover.stage(49, "正在布置商铺、住宅与配送道路")
	_extension_blocks()
	_neighborhood_backdrop()
	if cover:
		await cover.stage(61, "正在生成街区模型与导航标记")
	_bake_geometry()
	_build_beacon()

func _setup_geometry() -> void:
	_paint.vertex_color_use_as_albedo = true
	_paint.vertex_color_is_srgb = true
	_paint.roughness = 0.94
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_forms["box"] = box
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 12
	tube.rings = 0
	_forms["tube"] = tube
	var leaf := SphereMesh.new()
	leaf.radius = 0.5
	leaf.height = 1.0
	leaf.radial_segments = 7
	leaf.rings = 3
	leaf.is_hemisphere = false
	_forms["leaf"] = leaf
	for key in _forms:
		_forms[key].material = _paint
		_batches[key] = {}

func _place(form: String, at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(turn).scaled_local(size)
	_collect(form, Transform3D(basis, at), color)

func _collect(form: String, pose: Transform3D, color: Color) -> void:
	var bounds := pose * UNIT_BOUNDS
	var cell := Vector2i(floori(pose.origin.x / CELL_WIDTH), floori(pose.origin.z / CELL_DEPTH))
	# Long road and pavement strips have their own batch, so their bounds cannot
	# pull every shop and tree in the middle of the street into the frustum.
	if bounds.size.x > CELL_WIDTH * 2.0:
		cell = Vector2i.MAX
	var cells: Dictionary = _batches[form]
	var batch: StreetBatch = cells.get(cell)
	if batch == null:
		batch = StreetBatch.new()
		batch.bounds = bounds
		cells[cell] = batch
	else:
		batch.bounds = batch.bounds.merge(bounds)
	batch.transforms.append(pose)
	batch.colors.append(color)

func _box(at: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	_place("box", at, size, color, rot)

func _tube(at: Vector3, size: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	_place("tube", at, size, color, rot)

func _branch(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var delta := b - a
	var basis := Basis(Quaternion(Vector3.UP, delta.normalized())).scaled_local(Vector3(width, delta.length(), width))
	_collect("tube", Transform3D(basis, (a + b) * 0.5), color)

func _bake_geometry() -> void:
	var native_packing := Kernels.available()
	for form in _forms:
		for batch: StreetBatch in _batches[form].values():
			var part := MultiMesh.new()
			part.transform_format = MultiMesh.TRANSFORM_3D
			part.use_colors = true
			part.mesh = _forms[form]
			part.custom_aabb = batch.bounds
			part.instance_count = batch.transforms.size()
			_upload_instances(part, batch, native_packing)
			var instance := MultiMeshInstance3D.new()
			instance.multimesh = part
			add_child(instance)
	_batches.clear()

func _upload_instances(part: MultiMesh, batch: StreetBatch, native_packing: bool) -> void:
	if native_packing:
		var buffer: PackedFloat32Array = ClassDB.class_call_static(
			&"StreetKernels", &"pack_instances", batch.transforms, batch.colors)
		if buffer.size() == part.instance_count * 16:
			part.buffer = buffer
			return
	for i in part.instance_count:
		part.set_instance_transform(i, batch.transforms[i])
		part.set_instance_color(i, batch.colors[i])

func _sign(words: String, at: Vector3, height: float, color: Color, facing := 0.0) -> void:
	var label := Label3D.new()
	label.font = _type
	label.text = words
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = color
	label.double_sided = false
	label.no_depth_test = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.position = at
	label.rotation.y = facing
	add_child(label)

func _collider(at: Vector3, size: Vector3, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	if layer == RideCamera.CANOPY_LAYER:
		body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.position = at
	body.add_child(collision)
	add_child(body)

func _daylight() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var gradient := ShaderMaterial.new()
	gradient.shader = preload("res://assets/illustrated_clouds.gdshader")
	sky.sky_material = gradient
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e5edf4")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	sun.light_color = Color("#fff2d6")
	sun.light_energy = 0.59
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 75.0
	add_child(sun)

func _street() -> void:
	var bounds := StreetGrid.BOUNDS
	var middle := bounds.get_center()
	_box(Vector3(0,-0.26,19), Vector3(160,0.42,116), SIDEWALK.darkened(0.12))
	_collider(Vector3(middle.x,-0.25,middle.y), Vector3(bounds.size.x,0.5,bounds.size.y))
	for segment in street_grid.segments:
		_road_segment(segment[0], segment[1])
	for z: float in StreetGrid.STREETS:
		for x: float in StreetGrid.AVENUES:
			_road_box(Vector2(x,z), 0.0, Vector3(StreetGrid.HALF_WIDTH * 2.0,0.05, StreetGrid.HALF_WIDTH * 2.0), ASPHALT, -0.025)
	for x in [bounds.position.x, bounds.end.x]:
		_collider(Vector3(x,1.5,middle.y),Vector3(0.4,3.02,bounds.size.y))
		_box(Vector3(x,0.47,middle.y),Vector3(0.55,0.95,bounds.size.y),TEAL.darkened(0.20))
		for z in range(-7,65,7):
			_box(Vector3(x,0.63,z),Vector3(0.80,1.26,0.62),STONE)
	for z in [bounds.position.y, bounds.end.y]:
		_collider(Vector3(middle.x,1.7,z),Vector3(bounds.size.x,3.45,0.32))
	_box(Vector3(middle.x,0.52,bounds.end.y),Vector3(bounds.size.x,1.04,0.65),TEAL.darkened(0.22))
	for x in range(-57,60,7):
		_box(Vector3(x,0.65,bounds.end.y),Vector3(0.7,1.3,0.88),STONE)
	for row in range(StreetGrid.STREETS.size()):
		for x in [-45.1, 6.0, 47.0]:
			_street_sign(x, StreetGrid.STREETS[row] + 5.5, StreetGrid.STREET_NAMES[row])

func _road_segment(a: Vector2, b: Vector2) -> void:
	var forward := a.direction_to(b)
	var side := Vector2(-forward.y, forward.x)
	var middle := a.lerp(b, 0.5)
	var width := StreetGrid.HALF_WIDTH
	var length := a.distance_to(b) - width * 2.0
	var yaw := atan2(-forward.y, forward.x)
	_road_box(middle,yaw,Vector3(length,0.05,width*2.0),ASPHALT,-0.025)
	for edge: float in [-1.0, 1.0]:
		_road_box(middle + side * edge * (width + 1.10), yaw, Vector3(length,0.10,2.20), SIDEWALK, 0.017)
		_road_box(middle + side * edge * (width - 0.30), yaw, Vector3(length - 4.4,0.012,0.06),ROAD_PAINT, 0.007)
		_road_box(middle + side * edge * width, yaw, Vector3(length,0.08,0.15), STONE, 0.019)
		var entry := middle + forward * edge * (length * 0.5 - 1.15)
		for stripe in range(-4,5):
			_road_box(entry + side * stripe * 0.75, yaw, Vector3(1.35,0.013,0.32), ROAD_PAINT, 0.007)
	for metres in range(4, floori(length - 3.0), 5):
		_road_box(a + forward * (width + metres), yaw, Vector3(2.10,0.014,0.105), Color("#f0c478"), 0.008)

func _road_box(at: Vector2, yaw: float, dimensions: Vector3, color: Color, y: float) -> void:
	_box(Vector3(at.x,y,at.y), dimensions, color, Vector3(0,yaw,0))

func _street_sign(x: float, z: float, title: String) -> void:
	_tube(Vector3(x,1.08,z),Vector3(0.10,2.16,0.10),INK)
	_box(Vector3(x,1.98,z),Vector3(1.82,0.42,0.08),TEAL.darkened(0.22))
	for face in [-1.0, 1.0]:
		_sign(title,Vector3(x,1.98,z+face*0.05),0.25,PAPER,0.0 if face > 0.0 else PI)

func _stop(title: String, x: float, row: int, side: float, kind: String) -> void:
	var z: float = StreetGrid.STREETS[row]
	stops.append({
		"name": title, "pos": Vector3(x,0,z+side*5.0), "kind": kind,
		"road": Vector2(x,z), "street": row,
	})

func _northern_block() -> void:
	# Name, x, width, storeys, plaster, shopfront, shop category.
	var blocks := [
		["春禾饭铺", -39.2, 10.8, 2, Color("#d8ab80"), Color("#a84336"), "食堂"],
		["南风照相馆", -28.0, 10.8, 3, Color("#c4be9c"), Color("#3f7180"), "照相"],
		["山茶冰室", -16.0, 11.9, 2, Color("#e2c99c"), Color("#3d7d73"), "茶饮"],
		["巷口面馆", -4.8, 10.1, 2, Color("#e6bd92"), Color("#bc523b"), "面食"],
		["海棠里", 8.0, 12.0, 3, Color("#e1c6a0"), Color("#587974"), "住宅"],
		["阿婆生煎", 23.4, 12.6, 2, Color("#cf9e81"), Color("#a14d41"), "生煎"],
		["榕树公寓", 41.0, 13.8, 3, Color("#d3bc94"), Color("#507676"), "住宅"]
	]
	for block in blocks:
		_building(float(block[1]),float(block[2]),int(block[3]),block[4],block[5],block[0],block[6])
		if block[6] != "照相":
			_stop(block[0], block[1], 0, -1.0, "home" if block[6] == "住宅" else "shop")
	for x in [-46.6,-21.9,2.0,14.9,32.0,48.7]:
		_tree(Vector3(x,0.07,-6.35),_rng.randf_range(0.89,1.08))
	for x in [-33.25,-9.8,17.1,33.9]:
		_streetlamp(x,-6.95)
	for x in [-44.3,-10.25,30.3]:
		_fire_hydrant(x,-5.95)
	for x in [-49.0,-34.3,15.6,32.8]:
		_bench(x,-7.02)
	_bread_crates(-7.7,-7.60)
	_bread_crates(20.7,-7.61)
	_bus_stop(-48.5)

func _building(x: float,w: float, floors: int, wall: Color, accent: Color, title: String, category: String, facade := -8.15) -> void:
	var roofline := 3.22 + floors * 2.55
	_box(Vector3(x,roofline*0.5,facade-2.6),Vector3(w,roofline,5.2),wall)
	_collider(Vector3(x,roofline*0.5,facade-2.6),Vector3(w,roofline,5.2))
	# Narrow cast-stone belt courses and parapet cap give each block a clear silhouette.
	for level in floors+1:
		var y := 3.20 + level*2.55
		_box(Vector3(x,y,facade+0.035),Vector3(w+0.12,0.135,0.32),wall.lightened(0.19))
	_box(Vector3(x,roofline+0.17,facade-2.6),Vector3(w+0.4,0.21,5.60),wall.lightened(0.22))
	_box(Vector3(x,roofline+0.35,facade-0.10),Vector3(w+0.25,0.23,0.22),wall.darkened(0.12))
	_box(Vector3(x-w*0.27,roofline+0.58,facade-2.8),Vector3(w*0.27,0.78,2.1),wall.darkened(0.12))
	_box(Vector3(x-w*0.27,roofline+1.0,facade-2.8),Vector3(w*0.29,0.12,2.32),STONE)
	_roof_details(x+w*0.24,roofline+0.32,facade-3.2)
	var bays := 4 if w < 12.1 else 5
	var spacing := (w-0.65)/bays
	for col in bays:
		var wx := x - (bays-1)*spacing*0.5 + col*spacing
		for level in floors:
			var wy := 4.46 + level * 2.55
			_upstairs_window(wx,wy,facade,spacing*0.66,col+level)
			if category == "住宅" and level == 0 and col % 2 == 0:
				_balcony(wx,wy-0.32,facade,spacing*0.79)
			elif (col+level*2)%4 == 2:
				_conditioner(wx+spacing*0.31,wy-0.75,facade+0.20)
	for k in [-1,1]:
		var ex: float = x+k*(w*0.5-0.17)
		_box(Vector3(ex,roofline*0.5,facade+0.06),Vector3(0.20,roofline,0.22),wall.lightened(0.12))
	if category == "住宅":
		_lobby(x,facade,w,wall,accent,title)
	else:
		_shop(x,facade,w,wall,accent,title,category)

func _upstairs_window(x: float,y: float,z: float,w: float,style: int, facing := 1.0) -> void:
	_box(Vector3(x,y,z+facing*0.06),Vector3(w+0.18,1.60,0.14),STONE)
	_box(Vector3(x,y,z+facing*0.15),Vector3(w,1.45,0.065),INK)
	_box(Vector3(x,y,z+facing*0.19),Vector3(w-0.12,1.32,0.035),GLASS if style%3 != 1 else Color("#789695"))
	for k in [-1,1]:
		_box(Vector3(x+k*w*0.39,y+0.13,z+facing*0.217),Vector3(w*0.13,1.04,0.018),Color("#c7c2a5") if style%3 == 0 else TEAL)
	_box(Vector3(x,y,z+facing*0.23),Vector3(0.06,1.43,0.038),INK)
	_box(Vector3(x,y+0.40,z+facing*0.23),Vector3(w,0.055,0.038),INK)
	_box(Vector3(x,y-0.78,z+facing*0.13),Vector3(w+0.32,0.11,0.37),STONE)

func _balcony(x: float,y: float,z: float,w: float, facing := 1.0) -> void:
	_box(Vector3(x,y-0.47,z+facing*0.38),Vector3(w+0.12,0.14,0.82),STONE)
	_box(Vector3(x,y+0.20,z+facing*0.74),Vector3(w+0.12,0.07,0.065),TEAL)
	for i in 7:
		_box(Vector3(x-w*0.5+w*i/6.0,y-0.14,z+facing*0.74),Vector3(0.047,0.65,0.044),TEAL)
	for k in [-1,1]:
		_box(Vector3(x+k*w*0.51,y+0.20,z+facing*0.42),Vector3(0.06,0.065,0.62),TEAL)
	_tube(Vector3(x+w*0.29,y-0.23,z+facing*0.47),Vector3(0.35,0.25,0.35),RUST)
	_place("leaf",Vector3(x+w*0.29,y-0.01,z+facing*0.47),Vector3(0.43,0.41,0.39),Color("#6c8753"))

func _conditioner(x: float,y: float,z: float) -> void:
	_box(Vector3(x,y,z),Vector3(0.69,0.42,0.36),Color("#e4dac3"))
	_tube(Vector3(x-0.10,y,z+0.20),Vector3(0.28,0.04,0.28),IRON,Vector3(PI/2,0,0))
	for j in [-1,0,1]:
		_box(Vector3(x-0.1,y+0.074*j,z+0.226),Vector3(0.28,0.021,0.018),STONE)

func _roof_details(x: float,y: float,z: float) -> void:
	_box(Vector3(x,y+0.55,z),Vector3(0.18,1.24,0.18),IRON)
	_tube(Vector3(x,y+1.13,z),Vector3(1.15,0.93,1.15),Color("#94a59d"))
	for h in [0.73,1.55]:
		_tube(Vector3(x,y+h,z),Vector3(1.20,0.07,1.20),TEAL)
	_branch(Vector3(x+0.54,y+1.30,z),Vector3(x+0.83,y+1.30,z),0.065,IRON)
	_branch(Vector3(x+0.83,y+1.32,z),Vector3(x+0.83,y-0.15,z),0.065,IRON)

func _shop(x: float,z: float,w: float,wall: Color,accent: Color,title: String,category: String) -> void:
	_box(Vector3(x,1.3,z+0.09),Vector3(w-0.4,2.45,0.22),accent.darkened(0.25))
	# Glazed sliding frontage, a recessed entry and a tiled kickplate.
	for j in 4:
		var pane_x := x + (j-1.5)*(w-1.1)/4
		var pane_w := (w-1.6)/4
		var hue := GLASS if j != 1 else INK
		_box(Vector3(pane_x,1.19,z+0.23),Vector3(pane_w,1.96,0.10),hue)
		_box(Vector3(pane_x,1.83,z+0.30),Vector3(pane_w,0.08,0.045),TEAL.darkened(0.18))
		if j != 1:
			_box(Vector3(pane_x,0.45,z+0.30),Vector3(pane_w,0.38,0.09),accent.lightened(0.18))
			_box(Vector3(pane_x+pane_w*0.19,1.20,z+0.30),Vector3(0.30,0.43,0.035),PAPER)
			_box(Vector3(pane_x+pane_w*0.19,1.26,z+0.325),Vector3(0.19,0.10,0.018),RUST)
		else:
			_box(Vector3(pane_x+pane_w*0.34,1.13,z+0.32),Vector3(0.04,0.39,0.06),STONE)
	_box(Vector3(x,2.92,z+0.20),Vector3(w-0.46,0.81,0.35),accent)
	_box(Vector3(x,3.34,z+0.23),Vector3(w-0.34,0.08,0.42),wall.lightened(0.25))
	_box(Vector3(x,2.51,z+0.20),Vector3(w-0.34,0.08,0.38),accent.darkened(0.28))
	_sign(title,Vector3(x,2.94,z+0.395),0.58,PAPER)
	for k in [-1,1]:
		for h in [-0.1,0.0,0.1]:
			_box(Vector3(x+k*w*0.35,2.94+h,z+0.39),Vector3(w*0.085,0.025,0.025),STONE)
	var canopy := AWNING_CORAL if accent.r > accent.g else AWNING_MINT
	var awning := Landmark.place(self, canopy, Vector3(x, 0, z + 0.12))
	awning.scale.x = (w - 0.78) / 6.0
	# Cover the sloped fabric and scalloped lip without blocking the scooter below.
	_collider(Vector3(x, 2.275, z + 0.73), Vector3(w - 0.78, 0.56, 1.11), RideCamera.CANOPY_LAYER)
	if category in ["食堂", "茶饮", "面食"]:
		Landmark.place(self, MARKET_CRATES, Vector3(x - w * 0.31, 0.06, z + 1.03), -0.045)
	if category == "面食" or category == "生煎":
		for k in [-1,1]:
			_lantern(Vector3(x+k*w*0.35,1.90,z+1.04))
	_window_counter(x,z,w,category,accent)
	var stand_x := x + w*0.37
	_box(Vector3(stand_x,0.50,z+1.36),Vector3(0.71,0.94,0.085),BARK,Vector3(-0.13,0,0))
	_box(Vector3(stand_x,0.52,z+1.42),Vector3(0.58,0.72,0.055),TEAL.darkened(0.26),Vector3(-0.13,0,0))
	_box(Vector3(stand_x,0.49,z+1.10),Vector3(0.66,0.94,0.065),BARK,Vector3(0.16,0,0))
	_sign(category,Vector3(stand_x,0.64,z+1.46),0.20,PAPER)
	for h in [0.41,0.32]:
		_box(Vector3(stand_x,h,z+1.48),Vector3(0.32,0.025,0.02),PAPER)

func _window_counter(x: float,z: float,w: float,category: String,accent: Color) -> void:
	# One hatch is open at each shop, framing an actual counter and its daily offering.
	var width := (w-1.6)/4
	var cx := x + 0.5*(w-1.1)/4
	_box(Vector3(cx,1.19,z+0.275),Vector3(width-0.12,1.21,0.060),INK.darkened(0.14))
	_box(Vector3(cx,0.84,z+0.39),Vector3(width+0.18,0.105,0.43),BARK.lightened(0.17))
	_box(Vector3(cx,1.72,z+0.36),Vector3(width+0.05,0.12,0.26),accent.darkened(0.14))
	for i in 3:
		var px := cx+(i-1)*width*0.29
		if category == "茶饮":
			_tube(Vector3(px,1.05,z+0.43),Vector3(0.22,0.32,0.22),PAPER)
			_tube(Vector3(px,1.20,z+0.43),Vector3(0.25,0.05,0.25),accent)
			_branch(Vector3(px,1.2,z+0.43),Vector3(px+0.05,1.4,z+0.43),0.022,INK)
		elif category == "生煎":
			for level in 2+i%2:
				_tube(Vector3(px,0.94+level*0.12,z+0.43),Vector3(0.44,0.115,0.44),Color("#c79861"))
				_tube(Vector3(px,0.985+level*0.12,z+0.43),Vector3(0.46,0.028,0.46),Color("#866f4c"))
		else:
			_tube(Vector3(px,0.94,z+0.43),Vector3(0.30,0.10,0.30),PAPER)
			_tube(Vector3(px,1.00,z+0.43),Vector3(0.39,0.07,0.39),PAPER)
			_tube(Vector3(px,1.04,z+0.43),Vector3(0.32,0.025,0.32),Color("#cc9454"))
			_branch(Vector3(px+0.07,1.03,z+0.43),Vector3(px+0.17,1.29,z+0.43),0.019,BARK)
	# On the adjacent pane, an inked paper menu is readable at street level.
	var poster_x := x+1.51*(w-1.1)/4-0.23
	_box(Vector3(poster_x,1.29,z+0.33),Vector3(0.53,0.84,0.034),PAPER)
	_box(Vector3(poster_x,1.59,z+0.353),Vector3(0.50,0.15,0.012),accent)
	var menu := "招牌" if category != "茶饮" else "新茶"
	_sign(menu,Vector3(poster_x,1.34,z+0.358),0.15,INK)
	for i in 3:
		_box(Vector3(poster_x,1.17-0.072*i,z+0.355),Vector3(0.33-0.035*i,0.021,0.016),TEAL)

func _lantern(p: Vector3) -> void:
	_tube(p+Vector3(0,0.21,0),Vector3(0.025,0.23,0.025),INK)
	_place("leaf",p,Vector3(0.36,0.44,0.36),Color("#e76e43"))
	for h in [-0.18,0.18]:
		_tube(p+Vector3(0,h,0),Vector3(0.22,0.055,0.22),RUST.darkened(0.27))
	_tube(p+Vector3(0,-0.28,0),Vector3(0.047,0.16,0.047),Color("#efbc5e"))

func _lobby(x: float,z: float,w: float,wall: Color,accent: Color,title: String) -> void:
	_box(Vector3(x,1.39,z+0.05),Vector3(w-0.5,2.73,0.12),wall.darkened(0.09))
	_box(Vector3(x,1.19,z+0.14),Vector3(2.40,2.38,0.18),INK)
	for side in [-1,1]:
		_box(Vector3(x+side*0.54,1.1,z+0.26),Vector3(0.94,2.11,0.12),TEAL)
		_box(Vector3(x+side*0.54,1.37,z+0.34),Vector3(0.70,1.16,0.03),GLASS)
		_box(Vector3(x+side*0.16,1.04,z+0.37),Vector3(0.046,0.34,0.04),STONE)
		_upstairs_window(x+side*w*0.30,1.42,z,1.45,1)
	_box(Vector3(x,2.62,z+0.19),Vector3(3.69,0.49,0.30),accent)
	_sign(title,Vector3(x,2.64,z+0.36),0.34,PAPER)
	_box(Vector3(x,2.95,z+0.43),Vector3(4.17,0.18,0.90),STONE)
	_box(Vector3(x+1.85,1.35,z+0.19),Vector3(0.38,0.53,0.18),IRON)
	for j in 3:
		_box(Vector3(x+1.85,1.25+j*0.08,z+0.292),Vector3(0.23,0.025,0.02),STONE)

func _bread_crates(x: float,z: float) -> void:
	for j in 2:
		var px := x+j*0.60
		var py := 0.23+j*0.12
		_box(Vector3(px,py,z),Vector3(0.67,py*2,0.56),Color("#c48252"))
		for h in [0.08,0.30]:
			_box(Vector3(px,h+j*0.2,z+0.29),Vector3(0.65,0.055,0.026),BARK)
		for i in 6:
			_place("leaf",Vector3(px-0.2+(i%3)*0.19,py*2+0.07,z-0.12+floori(i/3.0)*0.21),
					Vector3(0.21,0.18,0.21),Color("#e1a450") if j == 0 else Color("#8d9b53"))

func _tree(p: Vector3,s: float) -> void:
	_box(p+Vector3(0,0.095,0),Vector3(1.42,0.15,1.22),STONE)
	_box(p+Vector3(0,0.181,0),Vector3(1.21,0.05,1.02),Color("#97846c"))
	Landmark.place(self, CITRUS, p, fposmod(p.x, TAU), 0.82*s)

func _streetlamp(x: float,z: float) -> void:
	_tube(Vector3(x,0.24,z),Vector3(0.31,0.48,0.31),INK)
	_tube(Vector3(x,2.53,z),Vector3(0.105,4.78,0.105),TEAL.darkened(0.12))
	_branch(Vector3(x,4.62,z),Vector3(x,4.96,z+0.62),0.075,TEAL)
	_branch(Vector3(x,4.96,z+0.59),Vector3(x,4.96,z+1.01),0.075,TEAL)
	_box(Vector3(x,4.88,z+1.12),Vector3(0.28,0.17,0.62),INK)
	_box(Vector3(x,4.78,z+1.12),Vector3(0.23,0.045,0.51),PAPER)

func _fire_hydrant(x: float,z: float) -> void:
	_tube(Vector3(x,0.39,z),Vector3(0.21,0.66,0.21),RUST)
	_tube(Vector3(x,0.61,z),Vector3(0.29,0.12,0.29),RUST)
	_tube(Vector3(x,0.41,z),Vector3(0.14,0.40,0.14),RUST,Vector3(0,0,PI/2))
	for side in [-1,1]:
		_tube(Vector3(x+side*0.20,0.41,z),Vector3(0.17,0.06,0.17),STONE,Vector3(0,0,PI/2))

func _bench(x: float,z: float) -> void:
	for k in [-1,1]:
		_box(Vector3(x+k*0.64,0.25,z),Vector3(0.14,0.48,0.42),INK)
		_box(Vector3(x+k*0.64,0.54,z-0.18),Vector3(0.09,0.74,0.09),INK)
	for j in 3:
		_box(Vector3(x,0.50,z-0.14+j*0.15),Vector3(1.60,0.09,0.105),BARK.lightened(0.12))
		_box(Vector3(x,0.68+j*0.12,z-0.23),Vector3(1.60,0.089,0.065),BARK.lightened(0.12))

func _bus_stop(x: float) -> void:
	var z := -7.8
	_box(Vector3(x,1.42,z),Vector3(3.60,2.55,0.15),TEAL)
	_box(Vector3(x,1.50,z+0.09),Vector3(3.16,2.05,0.06),STONE)
	_box(Vector3(x,2.80,z+0.37),Vector3(3.97,0.15,0.94),TEAL)
	_sign("桂花街站",Vector3(x,2.16,z+0.14),0.38,INK)
	for j in 4:
		_box(Vector3(x,1.61-j*0.18,z+0.14),Vector3(1.98-j*0.22,0.045,0.02),TEAL)
	_bench(x,z+0.50)

func _southern_courts() -> void:
	for info in [[-30.0,"青石苑"],[32.0,"邮电新村"]]:
		var x := float(info[0])
		var z := 7.51
		_stop(info[1], x, 0, 1.0, "home")
		for side in [-1,1]:
			var px: float = x+side*2.10
			_box(Vector3(px,0.77,z),Vector3(0.60,1.50,0.60),Color("#cbad85"))
			_box(Vector3(px,1.54,z),Vector3(0.78,0.16,0.78),STONE)
			_box(Vector3(x+side*4.53,0.31,z),Vector3(4.31,0.56,0.44),Color("#c8b28e"))
			for k in 11:
				_box(Vector3(px+side*(0.47+k*0.38),0.90,z),Vector3(0.052,0.78,0.06),TEAL)
			_box(Vector3(x+side*4.52,1.17,z),Vector3(4.26,0.065,0.07),TEAL)
		_box(Vector3(x-3.85,0.91,z),Vector3(2.63,0.65,0.30),TEAL)
		for facing in [-1,1]:
			_sign(info[1],Vector3(x-3.85,0.94,z+facing*0.17),0.35,PAPER,0.0 if facing == 1 else PI)
		_box(Vector3(x,0.03,12.5),Vector3(3.25,0.08,10.5),STONE)
		for offset: float in [-7.2,7.2]:
			var h := 7.2
			var block := Vector3(x+offset,h/2,15.75)
			_box(block,Vector3(10.1,h,6.7),Color("#d6bc96"))
			_collider(block,Vector3(10.1,h,6.7))
			_box(Vector3(x+offset,h,15.75),Vector3(10.4,0.18,7.0),STONE)
			for j in 4:
				for level in 2:
					var wx := x + offset + (j-1.5)*2.27
					var wy := 2.02 + level*2.9
					_upstairs_window(wx, wy, 12.39, 1.16, j, -1.0)
					if level == 1 and j % 2 == 0:
						_balcony(wx, wy, 12.39, 1.42, -1.0)
			_tree(Vector3(x+offset, 0.07, 9.30), 1.03)
	for x in [-45,-37,-19,-13,16,23,40,47]:
		_planter(Vector3(x,0.09,7.81))
	for x in [-42,-22,19,43]:
		_bench(x,9.1)

func _extension_blocks() -> void:
	var blocks := [
		["槐安食堂", -34.0, 12.0, 1, Color("#daba96"), Color("#ad5b3e"), "食堂", 1],
		["银杏公寓", -15.0, 12.0, 3, Color("#d8c4a3"), Color("#536f79"), "住宅", 1],
		["溪桥糕点", 17.0, 11.0, 2, Color("#cbb69e"), Color("#967858"), "糕点", 1],
		["槐安书院", 36.0, 13.5, 2, Color("#d8bd92"), Color("#506a58"), "住宅", 1],
		["南门家园", -31.0, 14.0, 2, Color("#cfb49a"), Color("#657882"), "住宅", 2],
		["青枫茶室", -13.0, 11.0, 1, Color("#c5c7a6"), Color("#4a816c"), "茶饮", 2],
		["南门粥铺", 33.0, 13.0, 2, Color("#d6ab8f"), Color("#9d5346"), "食堂", 2]
	]
	for block in blocks:
		var row: int = block[7]
		var facade: float = StreetGrid.STREETS[row] - 7.0
		_building(block[1], block[2], block[3], block[4], block[5], block[0], block[6], facade)
		_stop(block[0], block[1], row, -1.0, "home" if block[6] == "住宅" else "shop")
	for row in [32.0, 57.0]:
		for x in [-44.0, -23.0, 8.0, 22.0, 44.0]:
			_tree(Vector3(x,0.07,row-6.1), _rng.randf_range(0.82,1.15))
		for x in [-43.0, -8.0, 15.0, 42.0]:
			_streetlamp(x,row-6.75)
	_pocket_park(14.0, 43.5)
	_pocket_park(-37.0, 40.5)

func _pocket_park(x: float, z: float) -> void:
	_box(Vector3(x,0.03,z),Vector3(15.0,0.07,9.5),Color("#8c9d74"))
	_box(Vector3(x,0.07,z),Vector3(15.3,0.08,1.9),STONE)
	for offset in [-5.0, 0.0, 5.0]:
		_tree(Vector3(x+offset,0.09,z+2.75),1.07)
		_bench(x+offset,z-1.45)

func _planter(p: Vector3) -> void:
	_box(p+Vector3(0,0.22,0),Vector3(2.85,0.44,0.89),Color("#bda383"))
	_box(p+Vector3(0,0.45,0),Vector3(2.98,0.095,1.03),STONE)
	for j in 4:
		_place("leaf",p+Vector3((j-1.5)*0.64,0.65+0.045*(j%2),0),
				Vector3(0.85,0.63,0.74),Color("#728d5f") if j%2==0 else Color("#84996e"))

func _neighborhood_backdrop() -> void:
	# Staggered urban rooflines behind the walkable block.
	var pastels := [Color("#a4b7ad"),Color("#bcb6a0"),Color("#b7c3b9"),Color("#c6b69e"),Color("#b6b6a6")]
	for i in 18:
		var x := -81.0+i*9.6
		var z := -26.0-_rng.randf_range(0.0,6.5)
		var h := _rng.randf_range(10.5,18.0)
		var w := _rng.randf_range(6.0,8.8)
		var hue: Color = pastels[i%pastels.size()]
		_box(Vector3(x,h*0.5,z),Vector3(w,h,6.4),hue)
		_box(Vector3(x,h,z),Vector3(w+0.25,0.23,6.65),hue.lightened(0.13))
		_box(Vector3(x-w*0.17,h+0.61,z),Vector3(w*0.39,1.1,2.40),hue)
		var count := floori(h/2.15)
		for level in count:
			for j in 4:
				var wx: float = x+(j-1.5)*w/4.6
				_box(Vector3(wx,1.14+level*2.12,z+3.24),Vector3(w*0.14,0.9,0.12),hue.darkened(0.16))
	for x in [-57.5,56.7]:
		_box(Vector3(x,3.85,-12.4),Vector3(13.5,7.7,8.5),Color("#c4af91"))
		_box(Vector3(x,7.65,-12.4),Vector3(13.85,0.24,8.7),STONE)
		for j in 5:
			_upstairs_window(x+(j-2)*2.44,5.36,-8.14,1.46,j)
	# Laundry lines cross the small gaps above the alleys rather than the riding lane.
	for x in [15.75,32.6]:
		_branch(Vector3(x-2.16,5.9,-9.3),Vector3(x+2.16,6.08,-9.30),0.034,IRON)
		for j in 4:
			var wx: float = x+(j-1.5)*0.67
			var hue: Color = [PAPER,Color("#70959c"),Color("#d79e77"),Color("#90aaa0")][j]
			_box(Vector3(wx,5.71+0.03*j,-9.3),Vector3(0.50,0.57,0.045),hue,Vector3(0,0,0.025*j))

func _build_beacon() -> void:
	_beacon.name = "DeliveryMarker"
	add_child(_beacon)
	_beacon.add_child(_floating)
	_beacon_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.94
	ring_mesh.outer_radius = 1.10
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 8
	ring_mesh.material = _beacon_paint
	_ring.mesh = ring_mesh
	_ring.position.y = 0.16
	_ring.scale.y = 0.25
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(_ring)
	var arrow := PrismMesh.new()
	arrow.size = Vector3(0.53,0.42,0.13)
	arrow.material = _beacon_paint
	_crest.mesh = arrow
	_crest.rotation.z = PI
	_crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floating.add_child(_crest)
	_beacon_text.font = _type
	_beacon_text.font_size = 72
	_beacon_text.pixel_size = 0.0069
	_beacon_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_text.outline_size = 13
	_beacon_text.outline_modulate = Color("#263c3d")
	_beacon_text.position.y = 0.49
	_floating.add_child(_beacon_text)
	_beacon.hide()

func set_target(index: int,pickup: bool) -> void:
	if not is_instance_valid(_beacon) or not _beacon.is_inside_tree():
		return
	if index < 0 or index >= stops.size():
		_beacon.hide()
		return
	_beacon.position = stops[index]["pos"]
	_beacon_paint.albedo_color = Color("#ffc754") if pickup else Color("#58ead5")
	_beacon_text.text = "取餐" if pickup else "送达"
	_beacon_text.modulate = _beacon_paint.albedo_color
	_floating.position.y = 1.48
	_beacon.show()

func update_beacon_view(camera_position: Vector3, interactable: bool) -> void:
	_floating.visible = not interactable
	# Keep the street marker legible as the camera closes in along the pavement.
	var factor := clampf(camera_position.distance_to(_floating.global_position) / 7.0, 0.18, 1.0)
	_floating.scale = Vector3.ONE * factor

func _process(delta: float) -> void:
	if not _beacon.visible:
		return
	_pulse = fmod(_pulse + delta*3.1,TAU)
	_floating.position.y = 1.48 + 0.11*sin(_pulse)
	var radius := 1.0 + 0.055*sin(_pulse)
	_ring.scale = Vector3(radius,0.25,radius)
