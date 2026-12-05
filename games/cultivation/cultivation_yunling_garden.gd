extends RefCounted

const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const Landmark := preload("res://scripts/landmark.gd")
const WALK := preload("res://games/cultivation/assets/models/yunling_garden_walks.glb")
const SPRING_ROCK := preload("res://games/cultivation/assets/models/yunling_spring_rocks.glb")
const SHRINE := preload("res://games/cultivation/assets/models/yunling_summit_shrine.glb")
const CHERRY := preload("res://games/cultivation/assets/models/yunling_cherry.glb")
const LAMP := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
const HYDRANGEA := preload("res://games/cultivation/assets/models/yunling_hydrangea.glb")
const MIST := preload("res://games/cultivation/assets/yunling_spray_light.gdshader")

static func build(parent: Node3D) -> void:
	var gate := Landmark.place(parent, preload("res://games/cultivation/assets/models/yunling_festival_gate.glb"),
			_on_ground(Vector2(-72, -218.8)), -0.26)
	gate.name = "LanternWalkGate"
	for part: MeshInstance3D in gate.find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()
	var walks := Landmark.place(parent, WALK, Vector3.ZERO)
	walks.name = "GardenFlagstones"
	var paving := preload("res://games/cultivation/assets/meadow_ground.tres").duplicate() as ShaderMaterial
	paving.set_shader_parameter("paving", true)
	for stone: MeshInstance3D in walks.find_children("*", "MeshInstance3D", true, false):
		stone.material_override = paving
	var ledge := Landmark.place(parent, SPRING_ROCK, Vector3.ZERO)
	ledge.name = "SpringLedges"
	var slate := Field.mesh(Field.Model.STONES, 1).surface_get_material(0)
	for piece: MeshInstance3D in ledge.find_children("*", "MeshInstance3D", true, false):
		var wet := slate.duplicate() as ShaderMaterial
		wet.set_shader_parameter("spring_ledge",true)
		piece.material_override = wet
		piece.create_trimesh_collision()
	var shrine_point := Vector2(Geo.SUMMIT.data.shrine[0],Geo.SUMMIT.data.shrine[1])
	var shrine := Landmark.place(parent, SHRINE, _on_ground(shrine_point) - Vector3.UP * 0.09)
	shrine.name = "SummitShrine"
	for part: MeshInstance3D in shrine.find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()
	for point: Vector2 in [Vector2(-83.8, -216.1), Vector2(-100, -205), Vector2(-43, -196), Vector2(-78, -186),
			Vector2(-48, -213), Vector2(-84, -267), Vector2(-73.7,-200.4)]:
		var tree := Landmark.place(parent, CHERRY, _on_ground(point) - Vector3.UP * 0.13, point.x, 0.78 if point.x > -50.0 else 0.97)
		_solid_post(tree, 0.40, 4.1)
	# Frame the hall and the waterfall with trees rooted in the walkable banks.
	var elm := Landmark.place(parent, preload("res://games/cultivation/assets/models/meadow_elm.glb"),
			_on_ground(Vector2(-50.4,-198.7)) - Vector3.UP*.18, 1.73, .96)
	_solid_post(elm, .28, 2.6)
	for row: Vector4 in [Vector4(-8.2,-184.7,.98,2.72),Vector4(29.6,-186.1,.85,-.33),
			Vector4(-1.8,-200.8,.83,1.04),Vector4(20.7,-201.6,.98,-1.7)]:
		var point := Vector2(row.x,row.y)
		var foot := _on_ground(point)
		for side in 6:
			var root_edge := point + Vector2.from_angle(side * TAU / 6.0) * .70 * row.z
			foot.y = minf(foot.y, Geo.floor_at(root_edge))
		var pine := Landmark.place(parent, preload("res://games/cultivation/assets/models/yunling_cliff_pine.glb"),
				foot - Vector3.UP*.12, row.w, row.z)
		_solid_post(pine, .30, 2.65)
	for point: Vector2 in [Vector2(-64.2, -220), Vector2(-72, -217), Vector2(-82.6, -215.7), Vector2(-86.8, -214.5),
			Vector2(-43.65, -203), Vector2(-48.9, -196.2), Vector2(-67.8, -169), Vector2(-64, -156.4)]:
		var lamp := Landmark.place(parent, LAMP, _on_ground(point) - Vector3.UP * 0.09, point.x * 0.65, 0.80)
		_solid_post(lamp, 0.24, 1.45)
	# Cairns stand on the outer shoulders of the turns, clear of the walkable line.
	for row: Vector4 in [Vector4(-67.4,-137.5,1.20,1.9),Vector4(-58.8,-126.6,.96,-.7),
			Vector4(-43.2,-133.3,1.07,.47),Vector4(-58.6,-145.3,.80,-2.2)]:
		var site := Vector2(row.x,row.y)
		var foot := _on_ground(site)
		for side in 5:
			foot.y = minf(foot.y,Geo.floor_at(site + Vector2.from_angle(side * TAU / 5.0) * .32 * row.z))
		var cairn := Landmark.place(parent, preload("res://games/cultivation/assets/models/yunling_snow_cairn.glb"),
				foot, row.w, row.z)
		for slab: MeshInstance3D in cairn.find_children("*", "MeshInstance3D", true, false):
			slab.material_override = slate
		_solid_post(cairn, .43, 1.0)
	_flower_borders(parent)
	_veil(parent, "SpringMist", Vector3(-92,54.5,-201.7),Vector2(4.3,1.9),false)
	_veil(parent, "SprayRainbow", Vector3(-92.3, 55.6, -202.3), Vector2(8.6, 3.4), true)
	_veil(parent, "CloudfallMist", Vector3(6.4, -.4, -190.0), Vector2(7.6, 3.2), false)
	_veil(parent, "CloudfallMistEast", Vector3(10.3, -.7, -190.4), Vector2(5.8, 2.7), false)
	_veil(parent, "CloudfallRainbow", Vector3(8, 1.8, -189), Vector2(16.5, 6.7), true)
	for row: Vector3 in [Vector3(-55, 47, -181), Vector3(-64, 46.5, -185), Vector3(-68, 46, -178), Vector3(-40, 40, -189)]:
		_veil(parent, "RavineMist", row, Vector2(21, 4.8), false)

static func _on_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, Geo.floor_at(point), point.y)

static func _solid_post(parent: Node3D, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = height * 0.5
	body.add_child(collider)
	parent.add_child(body)

static func _veil(parent: Node3D, title: String, point: Vector3, size: Vector2, rainbow: bool) -> void:
	var material := ShaderMaterial.new()
	material.shader = MIST
	material.set_shader_parameter("rainbow", rainbow)
	material.set_shader_parameter("phase", point.x)
	var mesh := QuadMesh.new()
	mesh.size = size
	var veil := MeshInstance3D.new()
	veil.name = title
	veil.mesh = mesh
	veil.material_override = material
	veil.extra_cull_margin = size.x * 0.5
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.position = point
	parent.add_child(veil, true)

static func _flower_borders(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 713562
	var shrubs: Array[Transform3D] = []
	var blooms: Array[Transform3D] = []
	var turf: Array[Transform3D] = []
	for center: Vector2 in [Vector2(-75, -219), Vector2(-80, -211.6), Vector2(-84, -215), Vector2(-88.8, -214.8),
			Vector2(-97, -213), Vector2(-100, -207), Vector2(-97, -201), Vector2(-87, -200), Vector2(-72, -214),
			Vector2(-66, -219), Vector2(-43, -201), Vector2(-49, -194.5), Vector2(-64, -166), Vector2(-70, -166),
			Vector2(-58, -147), Vector2(-70, -225), Vector2(-57, -213)]:
		for i in 54:
			var offset := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 2.2
			var site := center + offset
			var pos := _on_ground(site)
			if site.distance_squared_to(Sect.PHARMACIST+Vector2(-.78,-.35)) < 2.9:
				continue
			if pos.y > 79.0 or Sect.BUILDING_GROUND.has_point(site) or pos.y < Journey.water_level(site) + 0.10 or Geo.trail_clearance(site) < 1.1:
				continue
			if absf(Geo.floor_at(site + Vector2.RIGHT) - pos.y) > 0.8 or absf(Geo.floor_at(site + Vector2.DOWN) - pos.y) > 0.8:
				continue
			var size := rng.randf_range(0.82, 1.42)
			var tx := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), pos - Vector3.UP * 0.035)
			if i < 4:
				shrubs.append(tx)
			elif i % 3 == 0:
				blooms.append(tx)
			else:
				turf.append(tx)
	Field.batch(parent, Field.Model.GRASS, turf, 1, 52)
	Field.batch(parent, Field.Model.FLOWERS, blooms, 0, 65)
	var template := HYDRANGEA.instantiate()
	var flower := template.find_child("*", true, false) as MeshInstance3D
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = flower.mesh
	batch.instance_count = shrubs.size()
	for i in shrubs.size():
		batch.set_instance_transform(i, shrubs[i])
	var hedge := MultiMeshInstance3D.new()
	hedge.name = "HydrangeaBorders"
	hedge.multimesh = batch
	hedge.visibility_range_end = 76.0
	parent.add_child(hedge)
	template.free()

