extends RefCounted

const Geography := preload("res://games/cultivation/cultivation_yunling.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const POOL_SHADER := preload("res://games/cultivation/assets/sect_pool.gdshader")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const Landmark := preload("res://scripts/landmark.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Stream := preload("res://games/cultivation/cultivation_yunling_stream.gd")
const Features := preload("res://games/cultivation/cultivation_yunling_features.gd")
const CRAGS := preload("res://games/cultivation/assets/models/yunling_crags.glb")
const PAVILION := preload("res://games/cultivation/assets/models/yunling_pavilion.glb")
const STELE := preload("res://games/cultivation/assets/models/yunling_stele.glb")
const CHAIN_BRIDGE := preload("res://games/cultivation/assets/models/yunling_chain_bridge.glb")
const Garden := preload("res://games/cultivation/cultivation_yunling_garden.gd")
const GINKGO := preload("res://games/cultivation/assets/models/yunling_ancient_ginkgo.glb")
const LOTUS := preload("res://games/cultivation/assets/models/yunling_lotus.glb")
const MEADOW := preload("res://games/cultivation/assets/meadow_ground.tres")
const CASCADE := preload("res://games/cultivation/assets/yunling_cascade.gdshader")

static func build(world: Node3D) -> Stream:
	var north := Node3D.new()
	north.name = "YunlingRange"
	world.add_child(north)
	_build_chain_bridge(north)
	_plant_ginkgo(north)
	_bridge_landmarks(north)
	Garden.build(north)
	var hillside := MEADOW.duplicate() as ShaderMaterial
	hillside.set_shader_parameter("survey", Geography.survey_texture())
	var origin := Geography.ORIGIN - Vector2.ONE * Geography.GRID * 0.5
	var span := Geography.SPAN + Vector2.ONE * Geography.GRID
	hillside.set_shader_parameter("survey_rect", Vector4(origin.x, origin.y, span.x, span.y))
	hillside.set_shader_parameter("alpine_range", true)
	var bounds: Array = Geography.SECT_PATHS.data.bounds
	hillside.set_shader_parameter("sect_path_rect",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
	hillside.set_shader_parameter("sect_footpaths",preload("res://games/cultivation/assets/sect_footpaths.png"))
	hillside.set_shader_parameter("terrain_pigment",preload("res://games/cultivation/assets/yunling_pigment.png"))
	hillside.set_shader_parameter("terrain_masks",preload("res://games/cultivation/assets/yunling_ground_masks.png"))
	var terrain := Stream.new()
	terrain.name = "TerrainStream"
	north.add_child(terrain)
	terrain.setup(hillside,Sect.COURT)
	var stone := MEADOW.duplicate() as ShaderMaterial
	stone.set_shader_parameter("paving", true)
	stone.set_shader_parameter("trail_treads", true)
	Features.trail_stones(north,stone)
	var cap := hillside.duplicate() as ShaderMaterial
	cap.set_shader_parameter("outcrop",true)
	Features.summit_shelf(north,"LookoutCornice",Vector2(-51.6,-148.6),Vector2(2.05,2.9),.37,cap)
	var shale := cap.duplicate() as ShaderMaterial
	shale.set_shader_parameter("bare_slate",true)
	Features.summit_shelf(north,"LookoutShale",Vector2(-60.1,-147.4),Vector2(2.4,3.15),-.35,shale)
	var flow := ShaderMaterial.new()
	flow.shader = CASCADE
	var spring: Dictionary = Journey.SECT_SPRING.data
	var brook: Array = spring.brook
	Features.watercourse(north,"CloudfallRibbon",Features.cloudfall_rows(),flow,false)
	Features.watercourse(north,"SectSpringFalls",[brook.back()]+spring.falls,flow,false)
	_build_falls_lip(north,flow)
	var melt := flow.duplicate() as ShaderMaterial
	melt.set_shader_parameter("brook", true)
	melt.set_shader_parameter("terrain_heights",Geography.survey_texture())
	melt.set_shader_parameter("survey_rect",Vector4(origin.x,origin.y,span.x,span.y))
	Features.watercourse(north,"ShrineSeep",spring.seep,melt.duplicate(),true)
	var obstacles := PackedVector4Array()
	var headings := PackedVector2Array()
	for row: Array in spring.split_stones:
		obstacles.append(Vector4(row[0],row[1],row[2],row[3]))
		for i in range(1,brook.size()):
			var a := Vector2(brook[i-1][0],brook[i-1][1])
			var b := Vector2(brook[i][0],brook[i][1])
			if row[1] >= b.y:
				headings.append(a.direction_to(b))
				break
	melt.set_shader_parameter("stones",obstacles)
	melt.set_shader_parameter("directions",headings)
	melt.set_shader_parameter("split_flow",true)
	Features.watercourse(north,"SnowmeltBrook",brook,melt,true)
	var water := ShaderMaterial.new()
	water.shader = POOL_SHADER
	water.set_shader_parameter("horizon_paint", preload("res://games/cultivation/assets/yunling_horizon.png"))
	water.set_shader_parameter("survey", Geography.survey_texture())
	water.set_shader_parameter("survey_rect", Vector4(origin.x, origin.y, span.x, span.y))
	water.set_shader_parameter("level", Journey.spring_level)
	var center := Journey.spring_center
	_surface(north, "SectSpringPool", Vector3(center.x, Journey.spring_level, center.y), Journey.spring_radii * 2.24, water)
	var foam := flow.duplicate() as ShaderMaterial
	foam.set_shader_parameter("splash", true)
	var last: Array = Journey.SECT_SPRING.data.falls[-1]
	var spring_foot := Vector3(last[0], Journey.spring_level + 0.028, last[1])
	_surface(north, "SpringFoam", spring_foot, Vector2(4.6, 3.8), foam)
	_spray(north, spring_foot, 0.45)
	var plunge := Vector3(8, -2.045, -190.5)
	_surface(north, "PlungeFoam", plunge, Vector2(15, 9), foam)
	_spray(north, plunge)
	for id: String in Geography.SITES:
		var site: Dictionary = Geography.SITES[id]
		var marker: Vector2 = site.point + Vector2(-1.2, 0)
		var frame := Landmark.place(north, STELE, Vector3(marker.x, Geography.floor_at(marker), marker.y))
		for part: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
			part.create_trimesh_collision()
		world._label_at(frame, site.title, Vector3(0, 1.22, 0.23), Color("ffe3a0"), 0.0031, false)
	for id: String in ["yunling_peak", "yunling_shrine", "yunling_star"]:
		var offset := Vector2(-3, -2) if id == "yunling_peak" else Vector2(-1, -3.8)
		var station: Vector2 = Geography.SITES[id].point + offset
		var floor_y := Geography.floor_at(station)
		for side in 8:
			var edge := station + Vector2.from_angle(side * TAU / 8.0) * 2.25
			floor_y = maxf(floor_y, Geography.floor_at(edge))
		var pavilion := Landmark.place(north, PAVILION, Vector3(station.x, floor_y - 0.21, station.y))
		for part: MeshInstance3D in pavilion.find_children("*", "MeshInstance3D", true, false):
			part.create_trimesh_collision()
	var bedrock := hillside.duplicate() as ShaderMaterial
	bedrock.set_shader_parameter("outcrop", true)
	for point: Vector3 in [Vector3(-4, -188, 1.30), Vector3(20, -188, 1.45), Vector3(26, -193, 1.38),
			Vector3(-8, -203, 1.24), Vector3(-32, -144, 1.6), Vector3(-42, -183, 1.2),
			Vector3(65, -168, 1.8), Vector3(-112, -214, 1.3), Vector3(35, -250, 1.4),
			Vector3(-102, -274, 1.4), Vector3(-96, -151.5, 1.12), Vector3(-37, -207, 1.5)]:
		var y := Geography.floor_at(Vector2(point.x, point.y))
		for side in 8:
			var foot := Vector2(point.x, point.y) + Vector2.from_angle(side * TAU / 8.0) * (point.z * 3.2)
			y = minf(y, Geography.floor_at(foot))
		var crag := Landmark.place(north, CRAGS, Vector3(point.x, y - 1.1, point.y), point.x, point.z)
		for part: MeshInstance3D in crag.find_children("*", "MeshInstance3D", true, false):
			part.material_override = bedrock
			part.create_trimesh_collision()
	var pines: Array[Transform3D] = []
	for point: Vector2 in [Vector2(-72,-150), Vector2(-103,-197), Vector2(-105,-228), Vector2(-102,-201), Vector2(-82,-189.5)]:
		var basis := Basis(Vector3.UP, point.x).scaled(Vector3.ONE * 1.45)
		pines.append(Transform3D(basis, Vector3(point.x, Geography.floor_at(point) - 0.06, point.y)))
	Field.batch(north, Field.Model.PINE, pines, 2, 175.0)
	_add_trunks(north, pines)
	_plant_brook_pines(north)
	_plant_snowline(north)
	_plant_spring_bank(north)
	_plant_shingle(north)
	_plant_plunge_pool(north)
	_plant_lotus(north)
	_plant_slopes(north)
	_plant_verges(north)
	_dress_sect_paths(north, bedrock)
	return terrain

static func _build_chain_bridge(parent: Node3D) -> void:
	var start := Geography.bridge_start
	var dir := Geography.bridge_direction
	var base := Geography.deck_height(0.0)
	var bridge := Landmark.place(parent, CHAIN_BRIDGE, Vector3(start.x, base, start.y), atan2(-dir.x, -dir.y))
	bridge.name = "CloudChainBridge"
	# A continuous surface spans the joints between boards. The same cross sections form the two rail guards.
	var faces := PackedVector3Array()
	var half := Geography.bridge_width * 0.5
	for i in 32:
		var a := float(i) / 32
		var b := float(i + 1) / 32
		var left := Vector3(-half, Geography.deck_height(a) - base, -Geography.bridge_span * a)
		var next_left := Vector3(-half, Geography.deck_height(b) - base, -Geography.bridge_span * b)
		var right := left + Vector3.RIGHT * Geography.bridge_width
		var next_right := next_left + Vector3.RIGHT * Geography.bridge_width
		_quad(faces, left, right, next_right, next_left)
		_quad(faces, left, next_left, next_left + Vector3.UP, left + Vector3.UP)
		_quad(faces, right, next_right, next_right + Vector3.UP, right + Vector3.UP)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "DeckAndRails"
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	bridge.add_child(body)

const FAR_BANK_TREE := Vector2(-71.8,-163.0)
const BRIDGE_VIEW := .66
const RETURN_LOOKOUT := Vector2(-73.5,-166.25)
const FALL_FOOT := Vector2(8,-191.4)
const SECT_GATE := Vector2(-63,-223)

static func _bridge_landmarks(parent: Node3D) -> void:
	var tree := Landmark.place(parent,GINKGO,Vector3(FAR_BANK_TREE.x,Geography.floor_at(FAR_BANK_TREE)-.13,FAR_BANK_TREE.y),2.18,.68)
	tree.name = "SouthRidgeGinkgo"
	Garden._solid_post(tree,1.40,5.2)
	var stone := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
	var sight := Geography.bridge_start.lerp(Geography.bridge_end,BRIDGE_VIEW+.085)
	# A small bronze chime on the outer rail catches the eye beside the view, below the horizon.
	var shoulder := Vector2(Geography.bridge_direction.y,-Geography.bridge_direction.x) * (Geography.bridge_width*.5-.04)
	var origin := Vector3(sight.x+shoulder.x,Geography.deck_height(BRIDGE_VIEW),sight.y+shoulder.y)
	var view := preload("res://games/cultivation/cultivation_chapter_view.gd")
	var chime := view._anchor(parent,"BridgeFallsChime",origin)
	var brass := view._paint(Color("b99663"))
	view._drum(chime,Vector3.UP*.69,.041,.055,1.38,brass,10)
	view._box(chime,Vector3(.13,1.34,0),Vector3(.29,.042,.045),brass)
	view._drum(chime,Vector3(.24,1.19,0),.044,.10,.19,brass,14)
	var shore := RETURN_LOOKOUT + Vector2(2.20,.40)
	var frame := Landmark.place(parent,stone,Vector3(shore.x,Geography.floor_at(shore),shore.y),.8,.80)
	frame.name = "ReturnViewLantern"
	var seat_site := RETURN_LOOKOUT+Vector2(-1.30,.85)
	var seat := view._anchor(parent,"ReturnViewSeat",Vector3(seat_site.x,Geography.floor_at(seat_site),seat_site.y))
	seat.rotation.y = atan2(SECT_GATE.x-seat_site.x,SECT_GATE.y-seat_site.y)
	var slate := view._paint(Color("797f78"))
	for x: float in [-.49,.49]:
		view._box(seat,Vector3(x,.17,0),Vector3(.22,.34,.37),slate)
	view._box(seat,Vector3.UP*.36,Vector3(1.42,.12,.45),slate)

static func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array(PackedVector3Array([a,c,b,a,d,c]))

static func _build_falls_lip(parent: Node3D, paint: Material) -> void:
	# Water curls around the west lip of the existing fall into the same plunge pool.
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 17:
		var t := row/16.0
		for col in 9:
			var u := col/8.0
			var sweep := sin(u*PI*.5)
			var site := Vector2(8.15-4.1*sweep-t*(.7+1.72*sweep),-195.46+1.78*sweep+t*(4.18+.74*sweep))
			var fall_y := lerpf(22.55,-2.05,t*t*(3.-2.*t))
			var height := maxf(fall_y,Geography.floor_at(site)+.11)
			sheet.set_normal(Vector3(-sweep,0,1.-sweep).normalized())
			sheet.set_uv(Vector2(u,t*5.2))
			sheet.add_vertex(Vector3(site.x,height,site.y))
	for row in 16:
		for col in 8:
			var a := row*9+col
			for index: int in [a,a+1,a+10,a,a+10,a+9]:
				sheet.add_index(index)
	var lip := MeshInstance3D.new()
	lip.name = "CloudfallWestVeil"
	lip.mesh = sheet.commit()
	lip.material_override = paint
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(lip)

static func _plant_ginkgo(parent: Node3D) -> void:
	var point := Geography.GINKGO_SITE
	var tree := Landmark.place(parent, GINKGO, Vector3(point.x, Geography.floor_at(point) - 0.24, point.y))
	tree.name = "AncientGinkgo"
	var body := StaticBody3D.new()
	tree.add_child(body)
	for section: Vector3 in [Vector3(0, 1.9, 2.1), Vector3(-0.42, 6.5, 1.39)]:
		var trunk := CylinderShape3D.new()
		trunk.height = 5.0
		trunk.radius = section.z
		var collider := CollisionShape3D.new()
		collider.shape = trunk
		collider.position = Vector3(section.x, section.y, 0.05)
		body.add_child(collider)

static func _plant_lotus(parent: Node3D) -> void:
	var patch := Node3D.new()
	patch.name = "SpringLotuses"
	parent.add_child(patch)
	var offsets := [Vector2(-6,-2), Vector2(-5,-4), Vector2(-7,0), Vector2(-1.6,-5),
		Vector2(-6.8,-1), Vector2(-5,3), Vector2(-3.9,4.2), Vector2(-6,2), Vector2(1,-4.8), Vector2(-2.6,-4.1)]
	for i in offsets.size():
		var point: Vector2 = Journey.spring_center + offsets[i]
		Landmark.place(patch, LOTUS, Vector3(point.x, Journey.spring_level, point.y), i * 2.4, 0.87 + 0.11 * (i % 4))

static func _plant_shingle(parent: Node3D) -> void:
	var sites: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 68253
	var brook: Array = Journey.SECT_SPRING.data.brook
	for i in range(1, brook.size()):
		var a: Array = brook[i-1]
		var b: Array = brook[i]
		for k in 8:
			var t := rng.randf()
			var point := Vector2(lerpf(a[0],b[0],t),lerpf(a[1],b[1],t))
			point.x += (1 if k % 2 else -1) * lerpf(a[3],b[3],t)*rng.randf_range(.54,1.48)
			var h := Geography.floor_at(point)
			if absf(h-lerpf(a[2],b[2],t)) < .65:
				sites.append(Field.stone_placement(point,h,Geography.floor_normal(point),rng.randf()*TAU,rng.randf_range(.32,.72)))
	# Pale pebbles mark the shallow entry on the eastern side of the lotus pool.
	for i in 90:
		var point := Journey.spring_center + Vector2(rng.randf_range(6.3,11.0),rng.randf_range(-2.7,2.7))
		var h := Geography.floor_at(point)
		if absf(h-Journey.spring_level) < .72:
			sites.append(Field.stone_placement(point,h,Geography.floor_normal(point),rng.randf()*TAU,rng.randf_range(.32,.85)))
	var mesh := Field.mesh(Field.Model.STONES,2)
	var paint := mesh.surface_get_material(0).duplicate() as ShaderMaterial
	paint.set_shader_parameter("warm_shingle", true)
	Field.batch_mesh(parent,"BrookShingle",mesh,sites,85,paint)

static func _surface(parent: Node3D, label: String, spot: Vector3, size: Vector2, material: Material) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = size
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = mesh
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	surface.position = spot

static func _spray(parent: Node3D, impact: Vector3, spray_scale := 1.0) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	gradient.colors = PackedColorArray([Color(0.8, 0.96, 0.95, 0.58), Color(0.76, 0.92, 0.92, 0.34), Color(0.78, 0.94, 0.96, 0)])
	var veil := GradientTexture2D.new()
	veil.width = 32
	veil.height = 32
	veil.fill = GradientTexture2D.FILL_RADIAL
	veil.fill_from = Vector2(0.5, 0.5)
	veil.fill_to = Vector2(1, 0.5)
	veil.gradient = gradient
	var mist := StandardMaterial3D.new()
	mist.albedo_texture = veil
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var puff := QuadMesh.new()
	puff.size = Vector2(1.9, 1.9)
	puff.material = mist
	var spray := CPUParticles3D.new()
	spray.name = "WaterfallSpray"
	spray.amount = roundi(43 * spray_scale)
	spray.lifetime = 1.7
	spray.preprocess = 1.7
	spray.mesh = puff
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(3.6, 0.15, 0.72)
	spray.direction = Vector3(0, 1, 0.45)
	spray.spread = 42
	spray.initial_velocity_min = 1.2
	spray.initial_velocity_max = 2.8
	spray.gravity = Vector3(0, -1.1, 0)
	parent.add_child(spray)
	spray.scale = Vector3.ONE * spray_scale
	spray.position = impact
	spray.emitting = true

static func _plant_spring_bank(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 81497
	var stones: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for i in 100:
		var angle := rng.randf() * TAU
		var radius := rng.randf_range(0.78, 1.31)
		var spot := Journey.spring_center + Vector2.from_angle(angle) * Journey.spring_radii * radius
		var y := Geography.floor_at(spot)
		if y < Journey.spring_level - 0.45 or y > Journey.spring_level + 2.8:
			continue
		var size := rng.randf_range(0.55, 1.05)
		var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * size)
		var placement := Transform3D(basis, Vector3(spot.x, y - 0.04, spot.y))
		if y < Journey.spring_level + 0.18 or i % 8 == 0:
			stones.append(Field.stone_placement(spot, y, Geography.floor_normal(spot), angle, size))
		elif i % 4 == 0:
			flowers.append(placement)
		else:
			grass.append(placement)
	Field.batch(parent, Field.Model.STONES, stones, 2, 70)
	Field.batch(parent, Field.Model.GRASS, grass, 1, 48)
	Field.batch(parent, Field.Model.FLOWERS, flowers, 0, 48)

static func _plant_brook_pines(parent: Node3D) -> void:
	var trunks: Array[Transform3D] = []
	for row: Vector4 in [Vector4(-91,-145,1.02,-1.4), Vector4(-99,-167,.88,2.42)]:
		var spot := Vector2(row.x,row.y)
		var tree := Landmark.place(parent, preload("res://games/cultivation/assets/models/yunling_cliff_pine.glb"),
			Vector3(spot.x,Geography.floor_at(spot)-.17,spot.y),row.w,row.z)
		trunks.append(tree.transform)
	var young: Array[Transform3D] = []
	for center: Vector2 in [Vector2(-89.7,-142.3),Vector2(-96.2,-157),Vector2(-102,-168)]:
		for offset: Vector3 in [Vector3(.1,.50,-.8),Vector3(1.8,.32,.6),Vector3(-.9,.66,1.2)]:
			var spot := center+Vector2(offset.x,offset.z).rotated(center.y)
			var lean := Basis(Vector3.FORWARD,.12*sin(spot.x))*Basis(Vector3.UP,spot.y)
			var size := Vector3(.77,1.3,.82)*offset.y
			young.append(Transform3D(lean.scaled_local(size),Vector3(spot.x,Geography.floor_at(spot)-.09,spot.y)))
	Field.batch(parent, Field.Model.PINE, young, 1, 120)
	_add_trunks(parent,trunks)

static func _scenic_bank(point: Vector2) -> bool:
	if Rect2(-101,-168,24,40).has_point(point):
		return true
	for pair: PackedVector2Array in [
			PackedVector2Array([Vector2(-58,-209),FAR_BANK_TREE]),
			PackedVector2Array([Geography.bridge_start.lerp(Geography.bridge_end,BRIDGE_VIEW),FALL_FOOT]),
			PackedVector2Array([Geography.bridge_end,SECT_GATE]),
			PackedVector2Array([Vector2(-40,-146.4),Vector2(-38.8,-140.8)]),
			PackedVector2Array([Vector2(-79.9,-198.4),Vector2(-93.8,-199.5)]),
			PackedVector2Array([Vector2(-76.4,-210.7),Geography.GINKGO_SITE])]:
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point,pair[0],pair[1])) < 3.0:
			return true
	var lookout: Array = Journey.SECT_SPRING.data.lookout
	var falls: Array = Journey.SECT_SPRING.data.falls[-1]
	var line := Geometry2D.get_closest_point_to_segment(point, Vector2(lookout[0],lookout[1]),Vector2(falls[0],falls[1]))
	return point.distance_squared_to(line) < 45.0 or Geography.trail_clearance(point) < 4.25

static func _plant_slopes(parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 6071
	for z in range(-296, -86, 36):
		for x in range(-144, 144, 36):
			var tile := Vector2i(roundi((x + 144) / 36.0), roundi((z + 296) / 36.0))
			var variation := posmod(tile.x + 2 * tile.y, Field.VARIANTS)
			var grove: Array[Transform3D] = []
			var broadleaves: Array[Transform3D] = []
			var tufts: Array[Transform3D] = []
			var meadow: Array[Transform3D] = []
			var stones: Array[Transform3D] = []
			for index in 42:
				var spot := Vector2(x + random.randf() * 36, z + random.randf() * 36)
				var h := Geography.floor_at(spot)
				if h < -0.65 or _on_trail(spot) or Journey.water_level(spot) > Journey.WATER_Y:
					continue
				var normal := Geography.floor_normal(spot)
				var size := random.randf_range(0.8, 1.55)
				var angle := random.randf() * TAU
				var transform := Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size),
					Vector3(spot.x, h - 0.09, spot.y))
				if normal.y < 0.50:
					continue
				var woodland := sin(spot.x*.11 + sin(spot.y*.10)) + .74*cos(spot.y*.12-spot.x*.064)
				if h > 76 or normal.y < 0.79 or index % 8 == 0:
					if woodland < -0.36 and index % 3 == 0:
						stones.append(Field.stone_placement(spot, h, normal, angle, size))
				elif woodland > -0.15 and index % 3 != 0 and not _scenic_bank(spot):
					var trees := broadleaves if h < 54 and woodland > 0.63 else grove
					trees.append(transform)
					# A smaller tree beside the parent breaks up the repeated crown silhouette.
					var neighbor := spot + Vector2.from_angle(angle) * (3.1 + size)
					var y := Geography.floor_at(neighbor)
					if not _on_trail(neighbor) and not _scenic_bank(neighbor) and y > Journey.water_level(neighbor)+0.5 and Geography.floor_normal(neighbor).y > 0.79:
						trees.append(Transform3D(Basis(Vector3.UP, angle+2.3).scaled(Vector3.ONE * size*.72), Vector3(neighbor.x,y-.08,neighbor.y)))
				else:
					var exposure := Geography.floor_normal(spot).dot(Vector3(.52,.65,.55).normalized())
					if exposure > .70 and woodland > -.55:
						meadow.append(transform)
					for blade_ring in (7 if exposure > .72 else 2):
						var offset := Vector2.from_angle(angle + blade_ring * 2.4) * (0.38 + 0.31 * blade_ring) * size
						var root := spot + offset
						var ground := Geography.floor_at(root)
						if ground > Journey.water_level(root) + 0.10 and not _on_trail(root) and Geography.floor_normal(root).y > 0.75:
							tufts.append(Transform3D(Basis(Vector3.UP, angle + blade_ring).scaled(Vector3.ONE * size), Vector3(root.x,ground-.04,root.y)))
			Field.batch(parent, Field.Model.GRASS, tufts, variation, 48.0)
			Field.batch(parent, Field.Model.PINE, grove, variation, 175.0)
			Field.batch(parent, Field.Model.BROADLEAF, broadleaves, variation, 160.0)
			_add_trunks(parent, grove)
			_add_trunks(parent, broadleaves)
			Field.batch(parent, Field.Model.FLOWERS, meadow, posmod(tile.y, Field.VARIANTS), 55.0)
			Field.batch(parent, Field.Model.STONES, stones, variation, 90.0)

static func _plant_plunge_pool(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47813
	var grasses: Array[Transform3D] = []
	var blooms: Array[Transform3D] = []
	var shingle: Array[Transform3D] = []
	var mossy: Array[Transform3D] = []
	# Broken bands of shingle and grass on the two banks leave the swimming entry clear.
	for center: Vector2 in [Vector2(-12,-184),Vector2(-11,-174),Vector2(0,-160),Vector2(7,-159),Vector2(13,-159),Vector2(18,-160),Vector2(27,-184),Vector2(24,-190)]:
		for i in 65:
			var spot := center + Vector2.from_angle(rng.randf()*TAU) * sqrt(rng.randf()) * 4.8
			var h := Geography.floor_at(spot)
			var normal := Geography.floor_normal(spot)
			if normal.y < 0.52 or h < Journey.WATER_Y-.72 or h > 7 or Geography.trail_clearance(spot) < 1.8:
				continue
			var angle := rng.randf()*TAU
			var scale := rng.randf_range(.79,1.43)
			if h < Journey.WATER_Y+.52:
				if i % 3 == 0:
					shingle.append(Field.stone_placement(spot,h,normal,angle,scale))
			else:
				var tx := Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE*scale),Vector3(spot.x,h-.05,spot.y))
				if i % 14 == 0 and h < Journey.WATER_Y + 2.1:
					mossy.append(Field.stone_placement(spot,h,normal,angle,scale*1.24))
				elif i % 6 == 0:
					blooms.append(tx)
				else:
					grasses.append(tx)
	Field.batch(parent, Field.Model.STONES, shingle, 2, 78)
	Field.batch(parent, Field.Model.STONES, mossy, 0, 78)
	Field.batch(parent, Field.Model.GRASS, grasses, 1, 60)
	Field.batch(parent, Field.Model.FLOWERS, blooms, 1, 64)

static func _plant_snowline(parent: Node3D) -> void:
	var pine_scene := preload("res://games/cultivation/assets/models/yunling_snow_pine.glb")
	# Keep the exposed crest open. The trees grow in the lee of the switchbacks.
	var sites := [Vector4(-72,-149,.94,1.4),Vector4(-69.6,-152.6,.62,2.1),
			Vector4(-75,-151.7,1.04,-.76),Vector4(-70.4,-134.8,.68,-.21),
			Vector4(-68.2,-153.4,.69,1.12),Vector4(-49,-151.5,.76,.85),
			Vector4(-58.8,-123.6,.65,2.58),Vector4(-55.8,-117.5,.48,2.24),
			Vector4(-40.1,-134,.76,-.9),Vector4(-36.1,-123,.51,-1.5)]
	var trunks: Array[Transform3D] = []
	for row: Vector4 in sites:
		var site := Vector2(row.x,row.y)
		var foot := Geography.floor_at(site)
		for side in 6:
			var edge := site + Vector2.from_angle(side*TAU/6.0)*.65*row.z
			foot = minf(foot,Geography.floor_at(edge))
		var tree := Landmark.place(parent,pine_scene,Vector3(site.x,foot-.10,site.y),row.w,row.z)
		trunks.append(tree.transform)
	_add_trunks(parent,trunks)

static func _add_trunks(parent: Node3D, grove: Array[Transform3D]) -> void:
	if grove.is_empty():
		return
	var stand := StaticBody3D.new()
	parent.add_child(stand)
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.27
	trunk.height = 2.65
	for tree: Transform3D in grove:
		var collider := CollisionShape3D.new()
		collider.shape = trunk
		collider.transform = tree.translated_local(Vector3.UP * trunk.height * 0.5)
		stand.add_child(collider)

static func _dress_sect_paths(parent: Node3D, bedrock: ShaderMaterial) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 10843
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []
	for i in Geography.sect_paths.size():
		var line := Geography.sect_paths[i]
		var width := float(Geography.SECT_PATHS.data.paths[i].width)
		for j in range(1,line.size()):
			var a := line[j-1]
			var b := line[j]
			var across := a.direction_to(b).orthogonal()
			for k in ceili(a.distance_to(b)*1.9):
				var p := a.lerp(b,rng.randf()) + across*(1 if k%2 else -1)*rng.randf_range(width+.45,width+1.06)
				if _inside_sect_path(p): continue
				var normal := Geography.floor_normal(p)
				if normal.y < .84: continue
				var y := Geography.floor_at(p)
				var scale_factor := rng.randf_range(.42,.82)
				var at := Field.stone_placement(p,y,normal,rng.randf()*TAU,scale_factor)
				if k%5==0:
					pebbles.append(at.scaled_local(Vector3(.48,.31,.55)))
				elif sin(p.x*.72+p.y*.46)>.4:
					flowers.append(at)
				else:
					grass.append(at)
	Field.batch(parent,Field.Model.GRASS,grass,2,43)
	Field.batch(parent,Field.Model.FLOWERS,flowers,1,46)
	Field.batch(parent,Field.Model.STONES,pebbles,2,56)
	# Exposed beds follow the cut at the foot of the two banks, below the crossing.
	var shelves: Array[Transform3D] = []
	for p: Vector2 in [Vector2(-102,-244),Vector2(-100,-244.6),Vector2(-98,-244.9),
			Vector2(-95,-245.4),Vector2(-93,-246),Vector2(-96,-251.4),Vector2(-94,-251.5),
			Vector2(-92,-251.7),Vector2(-89,-250.8)]:
		var normal := Geography.floor_normal(p)
		var along := Vector3.UP.cross(normal)
		if along.length_squared() < .02: continue
		along=along.normalized()
		var frame := Basis(along,Vector3.UP,along.cross(Vector3.UP))
		var at := Vector3(p.x,Geography.floor_at(p)-.32,p.y) - Vector3(normal.x,0,normal.z)*.55
		shelves.append(Transform3D(frame.scaled_local(Vector3(rng.randf_range(.88,1.22),1.25,.85)),at))
	var outcrop := preload("res://games/cultivation/assets/models/summit_schist.glb").instantiate()
	var mesh := (outcrop.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	outcrop.free()
	Field.batch_mesh(parent,"NorthBankSchist",mesh,shelves,90,bedrock)

static func _inside_sect_path(p: Vector2) -> bool:
	for i in Geography.sect_paths.size():
		var line := Geography.sect_paths[i]
		var radius := float(Geography.SECT_PATHS.data.paths[i].width)+.20
		for j in range(1,line.size()):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[j-1],line[j]))<radius*radius:
				return true
	return false

static func _plant_verges(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12752
	var fern := preload("res://games/cultivation/assets/models/yunling_bracken.glb").instantiate()
	var fern_mesh := (fern.find_child("*",true,false) as MeshInstance3D).mesh
	fern.free()
	for trail: PackedVector2Array in Geography.trails:
		for i in range(1, trail.size()):
			var a := trail[i-1]
			var b := trail[i]
			var shoulder := a.direction_to(b).orthogonal()
			var bend := 0.0
			if i+1 < trail.size():
				bend = a.direction_to(b).cross(b.direction_to(trail[i+1]))
			var turf: Array[Transform3D] = []
			var blooms: Array[Transform3D] = []
			var fern_beds: Array[Transform3D] = []
			var rubble: Array[Transform3D] = []
			for j in ceili(a.distance_to(b) * 3.5):
				var side := 1.0 if j % 2 == 0 else -1.0
				var spot := a.lerp(b, rng.randf()) + shoulder * side * rng.randf_range(2.0, 4.8)
				var y := Geography.floor_at(spot)
				if y < Journey.water_level(spot) + 1.3 or Sect.GROUNDS.has_point(spot) or Geography.trail_clearance(spot) < 1.6:
					continue
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.83, 1.45))
				var transform := Transform3D(basis, Vector3(spot.x, y - 0.03, spot.y))
				var patch := sin(spot.x*.37+spot.y*.24) + .64*cos(spot.y*.52-spot.x*.19)
				var normal := Geography.floor_normal(spot)
				if normal.y < .62:
					continue
				var outside := bend*side > .13
				if outside and j%3 == 0 and not Sect.GROUNDS.has_point(spot):
					rubble.append(Field.stone_placement(spot,y,normal,rng.randf()*TAU,rng.randf_range(.30,.72)))
					continue
				if y > 79.0:
					if patch > .20 and j % 7 == 0:
						rubble.append(Field.stone_placement(spot,y,normal,rng.randf()*TAU,rng.randf_range(.40,1.1)))
					continue
				if patch > .50 and y < 67 and j % 2 == 0:
					fern_beds.append(transform)
				elif patch < -.34 and j % 9 == 0:
					rubble.append(Field.stone_placement(spot, y, normal, rng.randf()*TAU, rng.randf_range(.40,.82)))
				elif j % 6 == 0:
					blooms.append(transform)
				else:
					turf.append(transform)
			Field.batch_mesh(parent, "TrailBracken", fern_mesh, fern_beds, 47.0)
			Field.batch(parent, Field.Model.STONES, rubble, i, 68.0)
			Field.batch(parent, Field.Model.GRASS, turf, i, 42)
			Field.batch(parent, Field.Model.FLOWERS, blooms, i, 38)

static func _on_trail(point: Vector2) -> bool:
	if Sect.GROUNDS.has_point(point) or (Geography.bridge_bounds.has_point(point) and point.distance_to(
			Geometry2D.get_closest_point_to_segment(point, Geography.bridge_start, Geography.bridge_end)) < 2.8):
		return true
	for site: Dictionary in Geography.SITES.values():
		if point.distance_squared_to(site.point) < 7.5 * 7.5:
			return true
	return Geography.trail_clearance(point) < 4.8

