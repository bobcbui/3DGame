extends RefCounted

const Outcrop := preload("res://games/princess/estate_outcrop.gd")
const Models := preload("res://engine/geometry/model_pipeline.gd")
const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_coast_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const Ruins := preload("res://games/princess/estate_ruins.gd")
const Tower := preload("res://games/princess/assets/atlas_coast_lighthouse.glb")
const Slab := preload("res://games/princess/assets/atlas_coast_reef_slab.glb")
const Shed := preload("res://games/princess/assets/atlas_country_tall_cottage.glb")
const Lookout := preload("res://games/princess/assets/atlas_highland_lookout.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Fern := preload("res://games/princess/assets/atlas_cave_ferns.glb")
const Surf := preload("res://games/princess/assets/estate_coast_surf.gdshader")
const SITES := [13,16,17,18,20]
static var _pins := _places()
static var _cleared := [Atlas.position_of(13),Atlas.position_of(16),Atlas.position_of(17),Atlas.position_of(18),pixel(1462,309)]
var _foam: ShaderMaterial
var _lantern: Node3D
var _ray: SpotLight3D
var _lens: StandardMaterial3D


static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id: int in SITES: result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func pins() -> Dictionary:
	return _pins

static func name_at(at: Vector2) -> String:
	var nearest := 90.0*90.0
	var name := ""
	for title: String in _pins:
		var distance := at.distance_squared_to(_pins[title])
		if distance>=nearest: continue
		nearest = distance
		name = title
	if name.is_empty() and at.distance_squared_to(pixel(1462,309))<76.0*76.0:
		return "海崖拱门"
	return name

static func tended(at: Vector2) -> bool:
	for i in _cleared.size():
		var reach := 59.0 if i==1 else 42.0 if i==2 else 25.0
		if at.distance_squared_to(_cleared[i])<reach*reach: return true
	return false

static func routes() -> Array[Array]:
	var result: Array[Array] = []
	for spec: Array in Plan.data.routes:
		var trace: Array[Vector2] = []
		for row: Array in spec[2]: trace.append(pixel(row[0],row[1]))
		result.append(trace)
	return result

static func stair_point(center: Vector2,depth: float,angle := .0) -> Vector2:
	var settings: Array = Plan.data.stairs
	var radius := depth+float(settings[2])
	return center+Vector2(float(settings[2])-cos(angle)*radius,sin(angle)*radius/float(settings[6]))

func build(world) -> void:
	var coast := Node3D.new()
	coast.name = "AtlasEastCoast"
	world.outside.add_child(coast)
	_foam = ShaderMaterial.new()
	_foam.shader = Surf
	world.lighting.water_materials.append(_foam)
	var shore_start := pixel(1319,72)
	var shore_end := pixel(1510,758)
	world.stream.ground_material.set_shader_parameter("tidal_shelf",Atlas.position_of(13)+Vector2(34,18))
	world.stream.ground_material.set_shader_parameter("coast_bounds",Vector4(shore_start.x,shore_start.y,shore_end.x,shore_end.y))
	for id: int in SITES:
		var root := Node3D.new()
		root.name = "Coast%d" % id
		coast.add_child(root)
		var at := Atlas.position_of(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 59011+id*317
		match id:
			13: _reef(world,root,at,rng)
			16: _lighthouse(world,root,at)
			17: _waterfall(world,root,at)
			18: _steps(world,root,at)
			20:
				var house: Vector2 = at+world.Geo.Foundations.ARCH_HOUSE
				_sea_cliff(world,root,house)
				at = house+Vector2(10,0)
		var sign := _verge_point(world,at,id)
		var stand: Vector3 = world.ground(sign)
		world.Landmark.waymarker(world,root,stand,-.31,Atlas.source_point(id).name,Color("fce8ba"),52.0)
		world._place_lantern(sign+Vector2(.8,-1.3),false)
		_garden(world,root,at,rng,22.0 if id==13 else 29.0)
	for pixel_point: Vector2 in [Vector2(1371,664),Vector2(1411,527),Vector2(1391,454),Vector2(1424,373),Vector2(1440,224)]:
		var seed := RandomNumberGenerator.new()
		seed.seed = hash(pixel_point)
		_garden(world,coast,Atlas.to_world(pixel_point),seed,25.0)

func step(delta: float,observer: Vector3,strength: float) -> void:
	if not is_instance_valid(_lantern): return
	if not is_equal_approx(_lens.emission_energy_multiplier,strength*2.9):
		_lens.emission_energy_multiplier = strength*2.9
	_ray.visible = strength>.15 and observer.distance_squared_to(_lantern.global_position)<210.0*210.0
	if _ray.visible:
		_ray.light_energy = .77*strength
		_lantern.rotation.y = fposmod(_lantern.rotation.y+delta*.27,TAU)

func _lighthouse(world,root: Node3D,at: Vector2) -> void:
	var tower_site := at+Vector2(-10.3,-4.6)
	var base: Vector3 = world.ground(tower_site)
	var tower: Node3D = world.Landmark.place(root,Tower,base,-.77)
	tower.name = "FjordLighthouse"
	world.lighting.bind_windows(tower)
	var footing := StaticBody3D.new()
	var shell := CylinderShape3D.new()
	shell.radius = 3.54
	shell.height = 17.0
	var collider := CollisionShape3D.new()
	collider.shape = shell
	collider.position.y = 8.25
	footing.add_child(collider)
	tower.add_child(footing)
	_lens = StandardMaterial3D.new()
	_lens.albedo_color = Color("ffc377")
	_lens.emission_enabled = true
	_lens.emission = Color("ffac59")
	_lens.emission_energy_multiplier = .0
	var lens := MeshInstance3D.new()
	var light_form := CylinderMesh.new()
	light_form.height = .47
	light_form.top_radius = .78
	light_form.bottom_radius = .78
	lens.mesh = light_form
	lens.material_override = _lens
	lens.position.y = 17.39
	lens.name = "HarbourBeaconLens"
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tower.add_child(lens)
	_lantern = Node3D.new()
	_lantern.position.y = lens.position.y
	tower.add_child(_lantern)
	_ray = SpotLight3D.new()
	_ray.name = "HarbourBeacon"
	_ray.position = Vector3(.03,.18,-1.78)
	_ray.rotation_degrees.x = -9.0
	_ray.light_color = Color("ffc587")
	_ray.spot_range = 168.0
	_ray.spot_angle = 11.5
	_ray.shadow_enabled = false
	_ray.hide()
	_lantern.add_child(_ray)
	_cottage(world,root,at+Vector2(-17.26,9.3),-.36,.78,"LightkeeperHouse")
	for under: Vector2 in [at+Vector2(-5.4,23.1),at+Vector2(13.35,-10.6)]:
		world.Landmark.place(root,Oak,world.ground(under),.53,1.09)
	var crest := at+Vector2(16.1,-7.0)
	var lip: Vector3 = world.ground(crest)
	world._place_lantern(crest,false,lip.y)
	_rails(world,root,crest+Vector2(3,8),crest+Vector2(3,-3),"LighthouseLookoutRail")

func _steps(world,root: Node3D,at: Vector2) -> void:
	var settings: Array = Plan.data.stairs
	var length: float = settings[3]
	var rise: float = settings[4]
	var fall: float = settings[5]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 15
	for step_index in count:
		var start := length*float(step_index)/float(count)
		var end := length*float(step_index+1)/float(count)
		var level := rise-(start+end)*.5*fall+.21
		for wedge in 13:
			var limit := lerpf(.81,.74,float(step_index)/float(count))
			var a := lerpf(-limit,limit,float(wedge)/13.0)
			var b := lerpf(-limit,limit,float(wedge+1)/13.0)
			var inner := stair_point(at,start+.035,a+.004)
			var front := stair_point(at,end-.032,a+.004)
			var inner_far := stair_point(at,start+.035,b-.004)
			var front_far := stair_point(at,end-.032,b-.004)
			_stair_tile(tool,inner,front,inner_far,front_far,level,end-start)
	tool.generate_normals()
	var apron := MeshInstance3D.new()
	apron.name = "CurvedLakeStairTreads"
	apron.mesh = tool.commit()
	apron.material_override = Ruins._skin(.4,Color("bdb496"),.52)
	root.add_child(apron)
	var overlook := at+Vector2(5.9,-10.7)
	var pavilion: Node3D = world.Landmark.building(world,root,Lookout,world.ground(overlook),-.91,1.0)
	pavilion.name = "LakeStepsOverlook"
	var oak := at+Vector2(10.3,14.7)
	world.Landmark.place(root,Oak,world.ground(oak),-.63,1.04)
	_rails(world,root,at+Vector2(0.1,-8.5),at+Vector2(3.5,-14.9),"LakeStepsParapet")

static func _stair_tile(tool: SurfaceTool,inner: Vector2,front: Vector2,far: Vector2,outer: Vector2,y: float,depth: float) -> void:
	var points := [inner,front,far,outer,front,outer]
	for index: int in [0,1,2,1,3,2,1,4,3,4,5,3]:
		var p: Vector2 = points[index]
		tool.set_uv(p*.47)
		tool.add_vertex(Vector3(p.x,y-(.29+depth*.064 if index>=4 else 0.0),p.y))

func _reef(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var pool := MeshInstance3D.new()
	pool.name = "ReefTidePool"
	pool.position = Vector3(Atlas.tide_inlet.x,Atlas.TIDE_LEVEL,Atlas.tide_inlet.y)
	var water := PlaneMesh.new()
	water.size = Vector2(49,27)
	pool.mesh = water
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://games/princess/assets/estate_tide_pool.gdshader")
	world.lighting.water_materials.append(surface)
	pool.material_override = surface
	root.add_child(pool)
	var rocks: Array[Transform3D] = []
	for i in 144:
		var spot := at+Vector2(rng.randf_range(-13.0,73.0),rng.randf_range(-22.0,41.0))
		if Atlas.road_at(spot)>.14 or is_finite(Atlas.deck_at(spot,2.8)): continue
		var base: Vector3 = world.ground(spot)
		if base.y < -1.75 or base.y>4.8 or Atlas.pool_distance(spot)<.67: continue
		var size := rng.randf_range(.42,1.38)
		var stratum := Vector3(size*1.18,size*.55,size*.96)
		rocks.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-.55,.67)).scaled(stratum),base-Vector3.UP*.18))
		if i%6==0 and absf(base.y-Atlas.water_level(spot))<1.12: _wash(root,spot+Vector2(3.15,.58),Vector2(9.4,3.1),-.48)
	Kit._batch(world,root,Slab,"ExposedTidalReefs",rocks,215.0)
	var tide_cluster: Array[Transform3D] = []
	for i in 9:
		var spot := at+Vector2(15.0+float(i%3)*3.1,12.0+float(i/3)*4.3+sin(float(i)*1.7)*1.1)
		if Atlas.road_at(spot)>.14 or is_finite(Atlas.deck_at(spot,2.8)): continue
		var base: Vector3 = world.ground(spot)
		var size := .84+float(i%4)*.14
		tide_cluster.append(Transform3D(Basis(Vector3.UP,float(i)*.91).scaled(Vector3(size*1.16,size*.66,size)),base-Vector3.UP*.19))
	Kit._batch(world,root,Slab,"NearShoreTidalBoulders",tide_cluster,180.0)
	_cottage(world,root,at+Vector2(-32.0,6.5),1.52,.58,"TidekeeperShelter")
	world.Landmark.place(root,Oak,world.ground(at+Vector2(-29.0,18.0)),.77,1.0)
	var distant_reef_site := at+Vector2(64.0,15.0)
	var distant_reef_base: Vector3 = world.ground(distant_reef_site)
	if Atlas.water_kind(distant_reef_site)!=Atlas.WATER_NONE:
		distant_reef_base.y = maxf(distant_reef_base.y,Atlas.water_level(distant_reef_site)-.82)
	_distant_reef(world.models, root, distant_reef_base)
	_rails(world,root,at+Vector2(-9.1,8.4),at+Vector2(-16.4,10.2),"ReefWalkRailing")


## Keep the distant scan optional, with the same procedural stacks as fallback.
static func _distant_reef(models: Models, root: Node3D, base: Vector3) -> Node3D:
	var recipe := Models.Recipe.new()
	recipe.kind = Models.Recipe.Kind.COMPLEX_LANDSCAPE
	recipe.mesh = Outcrop.mesh(models,Outcrop.Form.STACKS)
	recipe.material = Outcrop.stone(Color("afa892"),.38)
	(recipe.material as ShaderMaterial).set_shader_parameter("outdoors",true)
	var distant_reef := models.spawn(root,"TidalShelfReef",recipe,base)
	distant_reef.rotation.y = 1.08
	distant_reef.scale = Vector3.ONE * 1.16
	return distant_reef


func _waterfall(world,root: Node3D,at: Vector2) -> void:
	# The river drops from the high east bank into the lower southern channel here.
	# Build a broad, animated water curtain on that surveyed break, with a readable lip and plunge pool.
	var first := at+Vector2(19.0,2.0)
	var last := at+Vector2(43.0,2.0)
	var bottom_z := at.y+10.5
	# Emit the water surface as an indexed triangle strip.
	var vertices := PackedVector3Array()
	var texcoords := PackedVector2Array()
	for index in range(25):
		var x := lerpf(first.x,last.x,float(index)/24.0)
		var top := Atlas.water_level(Vector2(x,at.y-1.0))
		var foot := Atlas.water_level(Vector2(x,bottom_z))+.10
		vertices.append_array(PackedVector3Array([Vector3(x,top,at.y+1.0),Vector3(x,foot,bottom_z)]))
		texcoords.append_array(PackedVector2Array([Vector2(float(index)/24.0,0.0),Vector2(float(index)/24.0,1.0)]))
	var indices := PackedInt32Array()
	for index in 24:
		var left := index*2
		indices.append_array(PackedInt32Array([left,left+2,left+1,left+2,left+3,left+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var curtain := MeshInstance3D.new()
	curtain.name = "EastBankWaterfallCurtain"
	curtain.mesh = mesh
	var water := ShaderMaterial.new()
	water.shader = preload("res://games/princess/assets/estate_spring_fall.gdshader")
	curtain.material_override = water
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.visibility_range_end = 280.0
	root.add_child(curtain)
	var foam := PlaneMesh.new()
	foam.size = Vector2(30.0,4.6)
	var wave := MeshInstance3D.new()
	wave.name = "WaterfallPlungeFoam"
	wave.mesh = foam
	wave.position = Vector3((first.x+last.x)*.5,Atlas.water_level(Vector2((first.x+last.x)*.5,bottom_z))+.06,bottom_z)
	wave.material_override = _foam
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.visibility_range_end = 190.0
	root.add_child(wave)
	var haze := CPUParticles3D.new()
	haze.name = "WaterfallMistspray"
	haze.amount = 64
	haze.lifetime = 2.4
	haze.preprocess = 1.1
	haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	haze.emission_box_extents = Vector3(10.0,.25,1.8)
	haze.direction = Vector3(0.0,1.0,0.0)
	haze.gravity = Vector3(0.0,-.32,0.0)
	haze.spread = 44.0
	haze.initial_velocity_min = .25
	haze.initial_velocity_max = 1.1
	haze.scale_amount_min = .13
	haze.scale_amount_max = .48
	haze.position = wave.position+Vector3(0.0,.28,-1.5)
	var mist := QuadMesh.new()
	mist.size = Vector2(.20,.20)
	var mist_skin := StandardMaterial3D.new()
	mist_skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_skin.albedo_color = Color("d8f7f7a0")
	mist_skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_skin.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mist.material = mist_skin
	haze.mesh = mist
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	haze.visibility_range_end = 88.0
	root.add_child(haze)

func _sea_cliff(world,root: Node3D,house: Vector2) -> void:
	var anchor := Atlas.position_of(20)
	Outcrop.place(world,root,"SeaCliffStacks",Vector3(anchor.x,.40,anchor.y),1.39,1.94,
		Color("afa892"),Outcrop.Form.STACKS,.38)
	var verge: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for i in 62:
		var offset := Vector2(-1.5,5.2).rotated(i*2.4)*(1.+float(i%7)*.21)
		var foot: Vector3 = world.ground(Atlas.sea_lookout+offset)
		if foot.y < 1.0: continue
		if i%4==0:
			verge.append(Transform3D(Basis(Vector3.UP,i*1.8).scaled_local(Vector3(.61,.71,.56)),foot-Vector3.UP*.16))
		else:
			flowers.append(Transform3D(Basis(Vector3.UP,i*.51),foot))
	Kit._batch(world,root,Slab,"SeaLookoutLimestone",verge,135.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,2,70.)
	for i in 6:
		_wash(root,anchor+Vector2(-7.3+i*2.6,-33.7+i*12.6),Vector2(21.0,4.2),1.46)
	var overlook := pixel(1462,309)
	var post := overlook+Vector2(-2.5,5.2)
	var view: Vector3 = world.ground(post)
	world._placard(root,"海崖观景点",view+Vector3.UP*2.15,Color("fff0cb"),52.0)
	world._place_lantern(post,false,view.y)
	_rails(world,root,overlook+Vector2(2.82,-3.7),overlook+Vector2(3.55,4.1),"SeaCliffLookoutRail")
	var shade_at := house+Vector2(-10,-13)
	world.Landmark.place(root,Oak,world.ground(shade_at),.34,1.22)
	_cottage(world,root,house,1.52,.62,"SeaCliffCoastHouse")
	world.Landmark.place(root,Oak,world.ground(house+Vector2(-17,0)),.31,.82)

func _wash(root: Node3D,at: Vector2,extent: Vector2,angle: float) -> void:
	if Atlas.water_kind(at)==Atlas.WATER_NONE: return
	var mesh := MeshInstance3D.new()
	var wave := PlaneMesh.new()
	wave.size = extent
	mesh.mesh = wave
	mesh.name = "BreakingSurf"
	mesh.position = Vector3(at.x,Atlas.water_level(at)+.046,at.y)
	mesh.rotation.y = angle
	mesh.material_override = _foam
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 260.0
	root.add_child(mesh,true)

static func _cottage(world,root: Node3D,at: Vector2,yaw: float,size: float,title: String) -> void:
	var cottage: Node3D = world.Landmark.building(world,root,Shed,world.ground(at),yaw,size)
	cottage.name = title
	# Retain the same structure and collisions, with local blue-glazed tiles at the shore.
	for mesh: MeshInstance3D in cottage.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var tile := mesh.get_active_material(i) as StandardMaterial3D
			if tile and tile.resource_name.begins_with("Sun-baked pantile"):
				var glaze := tile.duplicate() as StandardMaterial3D
				glaze.albedo_color = Color("254463").lerp(Color("5997ad"),clampf((tile.albedo_color.r-.59)*3.5,0,1))
				glaze.roughness = .56
				mesh.set_surface_override_material(i, glaze)
	world.lighting.bind_windows(cottage)

static func _verge_point(world,center: Vector2,id: int) -> Vector2:
	var offset := Vector2(-4.55,4.30) if id!=18 else Vector2(5.2,-4.0)
	for i in 10:
		var at := center+offset.rotated(i*.629)
		if Atlas.water_kind(at)==Atlas.WATER_NONE and Atlas.road_at(at)<.34 and world.Geo.floor_normal(at).y>.82:
			return at
	return center+offset

static func _rails(world,root: Node3D,first: Vector2,last: Vector2,name: String) -> void:
	var runs: Array[Transform3D] = []
	Uplands._fence(world,root,runs,first,last,maxi(2,ceili(first.distance_to(last)/2.7)))
	Kit._batch(world,root,Kit.StoneRail,name,runs,180.0)

static func _garden(world,root: Node3D,center: Vector2,rng: RandomNumberGenerator,radius: float) -> void:
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	for i in 285:
		var a := rng.randf_range(0,TAU)
		var p := center+Vector2.from_angle(a)*radius*sqrt(rng.randf())
		if Atlas.road_at(p)>.34 or Atlas.water_kind(p)!=Atlas.WATER_NONE or is_finite(Atlas.deck_at(p,1.3)): continue
		var base: Vector3 = world.ground(p)
		var normal: Vector3 = world.Geo.floor_normal(p)
		if normal.y<.74 or base.y<.52: continue
		var size := rng.randf_range(.69,1.39)
		var blade := Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.UP,a)
		var plant := Transform3D(blade.scaled(Vector3.ONE*size),base-Vector3.UP*.056)
		if i%8==0: ferns.append(plant)
		elif i%5==0: flowers.append(plant)
		else: grass.append(plant)
	world.Field.batch(root,world.Field.Model.GRASS,grass,2,162.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,1,151.0)
	Kit._batch(world,root,Fern,"SaltGrassFerns",ferns,151.0)
