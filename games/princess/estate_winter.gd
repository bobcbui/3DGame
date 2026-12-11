extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := Atlas.WINTER
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const Fir := preload("res://games/princess/assets/atlas_winter_snow_fir.glb")
const House := preload("res://games/princess/assets/atlas_winter_cottage.glb")
const Watchhouse := preload("res://games/princess/assets/atlas_winter_watchhouse.glb")
const Ice := preload("res://games/princess/assets/atlas_winter_ice_fringe.glb")
const Fall := preload("res://games/princess/assets/estate_winter_icefall.gdshader")
const ShoreRock := preload("res://games/princess/assets/lakeside_limestone.glb")
const WarmCottage := preload("res://games/princess/assets/atlas_country_farmhouse.glb")
const Skiff := preload("res://games/princess/assets/atlas_country_river_skiff.glb")
const FIRST := 81
const END := 91
static var _pins := _places()
static var _sites := _coordinates()


static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id in range(FIRST,END): result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func _coordinates() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for id in range(FIRST,END): result.append(Atlas.position_of(id))
	return result

static func pins() -> Dictionary:
	return _pins

static func name_at(at: Vector2) -> String:
	var nearest := 69.0*69.0
	var place := ""
	for title: String in _pins:
		var distance := at.distance_squared_to(_pins[title])
		if distance>=nearest: continue
		nearest = distance
		place = title
	return place

static func tended(at: Vector2) -> bool:
	var map := Atlas.to_pixel(at)
	if map.y>204 or map.y<119 or map.x<266 or map.x>1123: return false
	for anchor: Vector2 in _sites:
		if at.distance_squared_to(anchor)<93.0*93.0: return true
	return false

static func routes() -> Array[Array]:
	var result: Array[Array] = []
	for spec: Array in Plan.data.routes:
		var trace: Array[Vector2] = []
		for row: Array in spec[2]: trace.append(pixel(row[0],row[1]))
		result.append(trace)
	return result

static func build(world) -> void:
	var district := Node3D.new()
	district.name = "AtlasNorthernWinter"
	world.outside.add_child(district)
	var corner := pixel(218,80)
	var far := pixel(1179,225)
	var thaw := Atlas.position_of(90)
	world.stream.ground_material.set_shader_parameter("winter_bounds",Vector4(corner.x,corner.y,far.x,far.y))
	world.stream.ground_material.set_shader_parameter("winter_valley",Vector4(thaw.x+12.0,thaw.y-8.0,24.0,14.0))
	world.stream.ground_material.set_shader_parameter("winter_snowline",Vector2(4.0,86.0))
	for id in range(FIRST,END):
		var root := Node3D.new()
		root.name = "Winter%d" % id
		district.add_child(root)
		var at := Atlas.position_of(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = id*1901+89
		match id:
			81:
				_house(world,root,House,at+Vector2(-7.4,-10.3),.58,.74,"FirstSnowCabin")
				Uplands._slope_plants(world,root,at+Vector2(3.9,9.5),"FirstFrostFernBank",24.0)
			82:
				_house(world,root,House,at+Vector2(-10.1,-5.7),.73,.88,"PineShoreCabin")
				_bank_stones(world,root,at+Vector2(12.0,6.0),rng)
			83:
				_house(world,root,Watchhouse,at+Vector2(-6.0,-12.1),.16,1.13,"SnowRidgeWatchhouse")
				_fence(world,root,at+Vector2(8.4,-5.6),at+Vector2(13.3,8.8),"WatchhouseLookoutRail")
			84: _bank_stones(world,root,at+Vector2(-7.5,8.1),rng)
			85:
				_dusk_forest_view(world,root,at,rng)
			86:
				_icefall(world,root)
				_house(world,root,House,at+Vector2(-5.0,-8.1),.84,.77,"IcefallShelter")
				_fence(world,root,at+Vector2(9.2,-7.5),at+Vector2(9.1,5.2),"IcefallRail")
			87:
				_stairs(world,root)
				_house(world,root,House,at+Vector2(9.3,-4.3),-1.65,.72,"SnowlineRestHut")
			88:
				_village(world,root,at)
				_flurries(world,root,at)
			89:
				_pier(world,root)
				_house(world,root,House,at+Vector2(5.4,9.1),2.88,1.08,"WinterLakeInn")
			90:
				_house(world,root,WarmCottage,at+Vector2(13.0,-8.0),.33,.78,"WarmValleyFarmhouse")
				Uplands._slope_plants(world,root,at+Vector2(-4.3,5.6),"ThawingValleyGrass",31.0)
		_fir_grove(world,root,at,rng,id)
		if id==90: _warm_valley_view(world,root,at)
		var sign := _sign_point(world,at,id)
		if id!=85:
			world.Landmark.place(root,Uplands.Mark,world.ground(sign),.44,.74)
			world._placard(root,Atlas.source_point(id).name,world.ground(sign)+Vector3.UP*2.15,Color("ffe9c6"),58.0)
			if Atlas.water_kind(sign)==Atlas.WATER_NONE: world._place_lantern(sign+Vector2(-.9,-1.4),false)
	_rock_ring(world,district,pixel(577,129),.85,1.40)

static func _dusk_forest_view(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var stand := at+Vector2(-10.0,-1.0)
	var forward := Vector2(-10.0,-1.0).direction_to(Vector2(13.0,4.0))
	var side := forward.orthogonal()
	var route: Array[Vector2] = [
		stand+forward*1.0,
		stand+forward*9.0+side*.4,
		stand+forward*20.0+side*1.2,
		stand+forward*34.0+side*4.0,
		stand+forward*50.0+side*3.2,
		stand+forward*69.0+side*5.0,
		stand+forward*91.0+side*2.4,
	]
	_snow_trail(world,root,route)

	var trees: Array[Transform3D] = []
	var tree_rows: Array = [
		[5.0,-12.3,2.15],[5.8,13.1,2.05],[14.0,-17.0,1.83],[16.0,18.1,1.89],
		[27.0,-19.0,1.72],[29.0,21.0,1.79],[42.0,-25.0,1.57],[44.0,27.0,1.62],
		[60.0,-30.0,1.42],[63.0,31.0,1.46],[79.0,-34.0,1.28],[82.0,35.0,1.31],
		[99.0,-39.0,1.15],[101.0,39.0,1.17],[119.0,-44.0,1.02],[121.0,44.0,1.04],
	]
	for index in tree_rows.size():
		var row: Array = tree_rows[index]
		var point: Vector2 = stand+forward*float(row[0])+side*float(row[1])
		if Atlas.water_kind(point)!=Atlas.WATER_NONE or world.Geo.floor_normal(point).y<.70: continue
		var ground: Vector3 = Uplands._terrain_surface(point)
		var scale := float(row[2])*(.94+rng.randf()*.12)
		var yaw := rng.randf_range(0.0,TAU)
		trees.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale),ground-Vector3.UP*.12))
	Kit._batch(world,root,Fir,"DuskForestFramingPines",trees,560.0)

	var cabin_site := stand+forward*28.0+side*11.5
	_house(world,root,House,cabin_site,2.98,.88,"DuskForestShelter")
	_bank_stones(world,root,cabin_site+Vector2(1.5,2.3),rng)
	_fence(world,root,stand+forward*10.0-side*8.2,stand+forward*31.0-side*7.4,"DuskPathFence")
	world._place_lantern(stand+forward*9.0-side*8.7,true)

	var ring_site := stand+forward*83.0+side*4.0
	var ring_yaw := atan2(-forward.x,-forward.y)
	var ring_base: Vector3 = world.ground(ring_site)
	var ring_width := Vector2(cos(ring_yaw),-sin(ring_yaw))*.68*6.1
	ring_base.y = minf(world.ground(ring_site+ring_width).y,world.ground(ring_site-ring_width).y)+.48
	var ring: Node3D = world.Landmark.place(root,Uplands.RockArch,ring_base,ring_yaw,.68)
	ring.name = "DuskForestDistantStoneRing"
	var ring_stone := Uplands._weathered_stone(Color("8798a6"),.79)
	for part: MeshInstance3D in ring.find_children("*","MeshInstance3D",true,false):
		part.material_override = ring_stone


static func _snow_trail(world,root: Node3D,route: Array[Vector2]) -> void:
	var centers: Array[Vector2] = []
	for segment in route.size()-1:
		var p0: Vector2 = route[maxi(0,segment-1)]
		var p1: Vector2 = route[segment]
		var p2: Vector2 = route[segment+1]
		var p3: Vector2 = route[mini(route.size()-1,segment+2)]
		for step in 10:
			var t := float(step)/10.0
			var t2 := t*t
			var t3 := t2*t
			var point := .5*((2.0*p1)+(-p0+p2)*t+(2.0*p0-5.0*p1+4.0*p2-p3)*t2+(-p0+3.0*p1-3.0*p2+p3)*t3)
			centers.append(point)
	centers.append(route.back())
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var traveled := 0.0
	for index in range(1,centers.size()):
		var first := centers[index-1]
		var last := centers[index]
		var direction := first.direction_to(last)
		var lateral := direction.orthogonal()
		var side_3d := Vector3(lateral.x,0.0,lateral.y)
		var left_width := lerpf(10.4,4.7,clampf(traveled/91.0,0.0,1.0))
		var next_traveled := traveled+first.distance_to(last)
		var right_width := lerpf(10.4,4.7,clampf(next_traveled/91.0,0.0,1.0))
		var a := Uplands._terrain_surface(first)
		var b := Uplands._terrain_surface(last)
		var uv_a := traveled
		var uv_b := next_traveled
		for vertex: Array in [
			[a-side_3d*left_width+Vector3.UP*.12,Vector2(uv_a,0.0)],
			[b-side_3d*right_width+Vector3.UP*.12,Vector2(uv_b,0.0)],
			[a+side_3d*left_width+Vector3.UP*.12,Vector2(uv_a,1.0)],
			[a+side_3d*left_width+Vector3.UP*.12,Vector2(uv_a,1.0)],
			[b-side_3d*right_width+Vector3.UP*.12,Vector2(uv_b,0.0)],
			[b+side_3d*right_width+Vector3.UP*.12,Vector2(uv_b,1.0)],
		]:
			mesh.set_uv(vertex[1])
			mesh.add_vertex(vertex[0])
		traveled = next_traveled
	mesh.generate_normals()
	var snow := MeshInstance3D.new()
	snow.name = "DuskForestWindingSnowTrail"
	snow.mesh = mesh.commit()
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
		shader_type spatial;
		render_mode cull_disabled;
		float drift_noise(vec2 p) {
			p = fract(p * vec2(0.1271, 0.3117));
			p += dot(p, p.yx + 19.19);
			return fract(p.x * p.y);
		}
		void fragment() {
			float wind = sin(UV.x * 0.071 + sin(UV.x * 0.018) * 1.7 + UV.y * 5.4);
			float grain = drift_noise(floor(UV * vec2(1.9, 19.0)));
			float cool = clamp(0.50 + wind * 0.08 + (grain - 0.5) * 0.1, 0.0, 1.0);
			vec3 blue_shadow = vec3(0.48, 0.58, 0.68);
			vec3 snow_light = vec3(0.88, 0.84, 0.82);
			ALBEDO = mix(snow_light, blue_shadow, cool * 0.46);
			ROUGHNESS = 0.94;
			SPECULAR = 0.12;
		}
	"""
	material.shader = shader
	snow.material_override = material
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(snow)

static func _house(world,root: Node3D,asset: PackedScene,at: Vector2,yaw: float,size: float,label: String) -> void:
	var base: Vector3 = world.ground(at)
	var house: Node3D = world.Landmark.place(root,asset,base-Vector3.UP*.20,yaw,size)
	house.name = label
	world.lighting.bind_windows(house)
	var width := 7.62 if asset==Watchhouse else 5.52
	var depth := 5.50 if asset==Watchhouse else 4.75
	world.solid(house,Vector3(0,2.04,0),Vector3(width,4.21,depth))

static func _warm_valley_view(world,root: Node3D,at: Vector2) -> void:
	var route: Array[Vector2] = [at+Vector2(-6,-4),at+Vector2(2,-1),at+Vector2(14,2),
		at+Vector2(25,6),at+Vector2(33,10),at+Vector2(40,12)]
	var track := SurfaceTool.new()
	track.begin(Mesh.PRIMITIVE_TRIANGLES)
	var travelled := 0.0
	for segment in range(1,route.size()):
		var first := route[segment-1]
		var last := route[segment]
		var direction := first.direction_to(last)
		var divisions := maxi(1,ceili(first.distance_to(last)/1.8))
		var span := first.distance_to(last)
		for step in divisions:
			var a := first.lerp(last,float(step)/divisions)
			var b := first.lerp(last,float(step+1)/divisions)
			var side := direction.orthogonal()*2.45
			var along_a := travelled+span*float(step)/divisions
			var along_b := travelled+span*float(step+1)/divisions
			for vertex: Array in [[a-side,Vector2(along_a,0.0)],[b-side,Vector2(along_b,0.0)],
					[a+side,Vector2(along_a,4.9)],[a+side,Vector2(along_a,4.9)],
					[b-side,Vector2(along_b,0.0)],[b+side,Vector2(along_b,4.9)]]:
				track.set_uv(vertex[1])
				track.add_vertex(world.ground(vertex[0])-root.position+Vector3.UP*.105)
		travelled += span
	track.generate_normals()
	var road := MeshInstance3D.new()
	road.name = "WarmValleyWindingStoneRoad"
	road.mesh = track.commit()
	var road_paint := ShaderMaterial.new()
	road_paint.shader = Uplands.TrailShader
	road.material_override = road_paint
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(road)
	road.create_trimesh_collision()

	var arch_at := at+Vector2(38,12)
	var arch_yaw := atan2(-.956,-.293)
	var arch_base: Vector3 = world.ground(arch_at)+Vector3.UP*2.5
	var arch: Node3D = world.Landmark.place(root,Uplands.RockArch,arch_base,arch_yaw,1.72)
	arch.name = "WarmValleyDistantStoneArch"
	var arch_stone := Uplands._weathered_stone(Color("a7a7a0"),.42)
	for detail: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		detail.material_override = arch_stone
		detail.create_trimesh_collision()
	_warm_valley_waterfall(world,root,arch_at+Vector2(-4,-2),arch_yaw)

	var ridge_firs: Array[Transform3D] = []
	for index in 12:
		var angle := TAU*float(index)/12.0
		var at_ridge := at+Vector2(31,37)+Vector2(cos(angle)*11.5,sin(angle)*8.0)
		var base: Vector3 = world.ground(at_ridge)
		var scale := 1.02+float(index%4)*.13
		ridge_firs.append(Transform3D(Basis(Vector3.UP,angle*.83).scaled(Vector3.ONE*scale),base-Vector3.UP*.12))
	Kit._batch(world,root,Fir,"WarmValleySnowyRidgeFirs",ridge_firs,525.0)

static func _warm_valley_waterfall(world,root: Node3D,at: Vector2,yaw: float) -> void:
	var base: Vector3 = world.ground(at)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 18
	for row in rows:
		var y0 := float(row)/rows*20.0
		var y1 := float(row+1)/rows*20.0
		var width0 := 3.4+2.7*float(row)/rows
		var width1 := 3.4+2.7*float(row+1)/rows
		var left0 := -width0+sin(y0*.38)*.25
		var right0 := width0+sin(y0*.42+1.1)*.25
		var left1 := -width1+sin(y1*.38)*.25
		var right1 := width1+sin(y1*.42+1.1)*.25
		for vertex: Array in [[Vector3(left0,y0,0),Vector2(0,float(row)/rows)],
				[Vector3(right0,y0,0),Vector2(1,float(row)/rows)],
				[Vector3(left1,y1,0),Vector2(0,float(row+1)/rows)],
				[Vector3(right0,y0,0),Vector2(1,float(row)/rows)],
				[Vector3(right1,y1,0),Vector2(1,float(row+1)/rows)],
				[Vector3(left1,y1,0),Vector2(0,float(row+1)/rows)]]:
			surface.set_uv(vertex[1])
			surface.add_vertex(vertex[0])
	surface.generate_normals()
	var waterfall := MeshInstance3D.new()
	waterfall.name = "WarmValleyCascade"
	waterfall.mesh = surface.commit()
	waterfall.position = base-root.position+Vector3.UP*1.0
	waterfall.rotation.y = yaw
	var paint := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
		shader_type spatial;
		render_mode unshaded, cull_disabled, blend_mix;
		void fragment() {
			float ripple = sin(UV.x * 64.0 + sin(UV.y * 14.0 + TIME * 1.7) * 1.7);
			float foam = smoothstep(0.42, 0.93, sin(UV.y * 38.0 - TIME * 2.3 + UV.x * 19.0) * 0.5 + 0.5);
			float edge = smoothstep(0.0, 0.10, UV.x) * smoothstep(0.0, 0.10, 1.0 - UV.x);
			float falloff = smoothstep(0.0,0.055,UV.y) * (1.0-smoothstep(0.91,1.0,UV.y));
			vec3 water = mix(vec3(0.24, 0.63, 0.72), vec3(0.78, 0.92, 0.91), foam * 0.5 + max(ripple, 0.0) * 0.08);
			ALBEDO = water;
			EMISSION = water * 0.12;
			ALPHA = edge * falloff * (0.31 + foam * 0.31);
		}
	"""
	paint.shader = shader
	waterfall.material_override = paint
	waterfall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(waterfall)

static func _village(world,root: Node3D,at: Vector2) -> void:
	for arrangement: Array in [
		[Vector2(-9.9,-10.58),.28,1.08,"VillageNorthInn"],[Vector2(0.6,12.9),2.84,.99,"VillageWoodwright"],
		[Vector2(13.46,-10.8),-.61,.94,"VillageUpperHouse"],[Vector2(27.72,9.9),2.78,1.12,"VillageChimneyHouse"],
		[Vector2(-23.0,12.8),2.93,.83,"VillageEntryCottage"],
	]:
		var position: Vector2 = at+arrangement[0]
		_house(world,root,House,position,arrangement[1],arrangement[2],arrangement[3])
		var front := Vector2(sin(arrangement[1]),cos(arrangement[1]))
		world._place_lantern(position+front*4.9+front.orthogonal()*2.8,false)
	_fence(world,root,at+Vector2(17.1,9.4),at+Vector2(23.3,6.15),"VillageSnowFence")
	var paving: Array[Transform3D] = []
	for x in 12:
		for z in 6:
			var point := at+Vector2(float(x-4)*1.22,float(z-3)*1.14)
			var ground: Vector3 = world.ground(point)
			var yaw := PI*.5+.031*sin(x*1.7+z*1.19)
			paving.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(1.0,.72,.95)),ground+Vector3.UP*.061))
	Kit._batch(world,root,Uplands.Steps,"SnowVillageFlagstones",paving,207.0)
	(root.get_node("SnowVillageFlagstones") as MultiMeshInstance3D).material_override = Uplands._weathered_stone(Color("8c9292"),.19)

static func _flurries(world,root: Node3D,at: Vector2) -> void:
	var snow := CPUParticles3D.new()
	snow.name = "VillageSnowFlurries"
	snow.amount = 116
	snow.lifetime = 5.0
	snow.preprocess = 4.2
	snow.local_coords = false
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(25.0,3.8,17.0)
	snow.gravity = Vector3(.14,-.61,.08)
	snow.direction = Vector3(.19,-1.0,-.15)
	snow.spread = 27.0
	snow.initial_velocity_min = .71
	snow.initial_velocity_max = 1.92
	snow.scale_amount_min = .42
	snow.scale_amount_max = 1.14
	snow.position = world.ground(at)+Vector3.UP*9.6
	var flake := QuadMesh.new()
	flake.size = Vector2(.109,.109)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("dce9f1a2")
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.material = paint
	snow.mesh = flake
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	snow.visibility_range_end = 108.0
	root.add_child(snow)

static func _fir_grove(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator,id: int) -> void:
	var firs: Array[Transform3D] = []
	var ordinary: Array[Transform3D] = []
	var scatter := Vector2(99,67) if id in [81,82,85] else Vector2(71,46)
	var range_min := 19.0 if id in [83,88,89] else 10.0
	for i in (144 if id in [81,82,85] else 92):
		var spin := rng.randf_range(0.0,TAU)
		var spot := at+Vector2.from_angle(spin)*sqrt(rng.randf())*scatter
		if spot.distance_squared_to(at)<range_min*range_min: continue
		if Atlas.water_kind(spot)!=Atlas.WATER_NONE or Atlas.road_at(spot)>.09 or is_finite(Atlas.deck_at(spot,5.55)): continue
		var normal: Vector3 = world.Geo.floor_normal(spot)
		if normal.y<.75: continue
		var ground: Vector3 = world.ground(spot)
		var size := rng.randf_range(.62,1.25)
		var frame := Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*size)
		if id==90 and i%3!=0:
			ordinary.append(Transform3D(frame.scaled(Vector3.ONE*1.47),ground-Vector3.UP*.092))
		else:
			firs.append(Transform3D(frame,ground-Vector3.UP*.128))
	Kit._batch(world,root,Fir,"SnowLadenFirs",firs,570.0)
	world.Field.batch(root,world.Field.Model.PINE,ordinary,id%3,450.0)
	if id in [81,84,86,87,89,90]:
		_bank_stones(world,root,at+Vector2(8.0,6.0),rng)

static func _bank_stones(world,root: Node3D,at: Vector2,rng: RandomNumberGenerator) -> void:
	var accents: Array[Transform3D] = []
	for i in 48:
		var heading := rng.randf_range(0.0,TAU)
		var spot := at+Vector2.from_angle(heading)*rng.randf_range(3.85,31.0)
		if Atlas.road_at(spot)>.24 or is_finite(Atlas.deck_at(spot,2.4)) or Atlas.water_kind(spot)!=Atlas.WATER_NONE: continue
		var ground: Vector3 = world.ground(spot)
		var size := rng.randf_range(.25,.85)
		var form := Basis(Vector3.UP,heading).scaled(Vector3(size*.98,size*.66,size*.83))
		accents.append(Transform3D(form,ground-Vector3.UP*.143))
	Kit._batch(world,root,ShoreRock,"FrostBankStones",accents,205.0)

static func _fence(world,root: Node3D,first: Vector2,last: Vector2,title: String) -> void:
	var frames: Array[Transform3D] = []
	Uplands._fence(world,root,frames,first,last,maxi(1,ceili(first.distance_to(last)/3.0)),.91)
	Kit._batch(world,root,Kit.TimberRail,title,frames,265.0)

static func _sign_point(world,at: Vector2,id: int) -> Vector2:
	for i in 11:
		var point := at+Vector2(4.1,4.9).rotated(i*.571)
		if Atlas.water_kind(point)==Atlas.WATER_NONE and Atlas.road_at(point)<.31 and world.Geo.floor_normal(point).y>.83:
			return point
	return at+Vector2(0.0,-5.3) if id!=84 else at+Vector2(-19.0,-5.2)

static func _stairs(world,root: Node3D) -> void:
	var knees := [pixel(857,198),pixel(853,193),pixel(847,192),pixel(847,185)]
	var mats: Array[Transform3D] = []
	for i in range(1,knees.size()):
		var a: Vector2 = knees[i-1]
		var b: Vector2 = knees[i]
		var count := maxi(2,ceili(a.distance_to(b)/1.04))
		var forward := a.direction_to(b)
		for j in count:
			var p := a.lerp(b,(float(j)+.5)/count)
			var base: Vector3 = world.ground(p)
			mats.append(Transform3D(Basis(Vector3.UP,atan2(forward.x,forward.y)).scaled(Vector3(1.19,1.0,.91)),base+Vector3.UP*.063))
	var guard := Vector2(-4.11,-.43)
	_fence(world,root,knees[0]+guard,knees[1]+guard,"SnowlineStairRail")
	Kit._batch(world,root,Uplands.Steps,"SnowlineStepTreads",mats,280.0)
	(root.get_node("SnowlineStepTreads") as MultiMeshInstance3D).material_override = Uplands._weathered_stone(Color("a3aaa7"),.24)

static func _pier(world,root: Node3D) -> void:
	var dock := Atlas.Crossing.new()
	dock.title = "冬湖木栈桥"
	dock.grade = Atlas.winter_dock_grade()
	dock.half_width = Atlas.WINTER_DOCK_WIDTH
	var pier := Node3D.new()
	pier.name = "WinterLakePier"
	pier.position = dock.grade[0]
	root.add_child(pier)
	var boards := MeshInstance3D.new()
	boards.mesh = Kit._deck_mesh(pier.position,dock,false)
	boards.material_override = Kit._deck_paint(false)
	boards.position.y = .092
	pier.add_child(boards)
	var deck := StaticBody3D.new()
	deck.name = "WinterPierDeck"
	var collision := CollisionShape3D.new()
	var shape := Kit._deck_mesh(pier.position,dock,true).create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	deck.add_child(collision)
	pier.add_child(deck)
	Kit._kit(world,pier,dock)
	var tip := dock.grade[-1]
	var axis := (tip-dock.grade[-2]).normalized()
	var across := axis.cross(Vector3.UP).normalized()
	var left := tip-across*dock.half_width-pier.position
	var right := tip+across*dock.half_width-pier.position
	var guard: StaticBody3D = world.solid(pier,(left+right)*.5+Vector3.UP*.445,Vector3(dock.half_width*2,.89,.24))
	guard.rotation.y = atan2(left.z-right.z,right.x-left.x)
	var end: Array[Transform3D] = [Kit._module(left,right,3.0)]
	Kit._batch(world,pier,Kit.TimberRail,"WinterPierCapRail",end,250.0)
	var skiff := Vector2(tip.x,tip.z)+Vector2(across.x,across.z)*4.1
	world.Landmark.place(root,Skiff,Vector3(skiff.x,144.0-.15,skiff.y),.69,.83)
	world._place_lantern(Vector2(tip.x,tip.z)+Vector2(across.x,across.z)*1.44,false,tip.y)

static func _icefall(world,root: Node3D) -> void:
	var profile: Array = Plan.data.icefall
	var ice := ShaderMaterial.new()
	ice.shader = Fall
	world.lighting.water_materials.append(ice)
	var falls := MeshInstance3D.new()
	falls.name = "ShelvedIcefall"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var icicles: Array[Transform3D] = []
	for i in range(1,profile.size()):
		var a: Array = profile[i-1]
		var b: Array = profile[i]
		var first := pixel(a[0],a[1])
		var last := pixel(b[0],b[1])
		var across := first.direction_to(last).orthogonal()
		var yaw := atan2(across.x,across.y)+PI*.5
		for j in 11:
			for k in 11:
				for idx: int in [0,1,2,1,3,2]:
					var lateral := float(k+idx%2)/11.0
					var run := float(j+(idx>>1))/11.0
					var spread := lerpf(a[3],b[3],run)*Atlas.METRES_PER_PIXEL
					var offset := (lateral*2.0-1.0)*spread
					var at := first.lerp(last,run)+across*offset
					var floor_point: Vector3 = world.ground(at)
					var lip := smoothstep(.28,.74,run)
					var height := maxf(lerpf(a[2],b[2],lip)+.31,floor_point.y+.17)
					surface.set_uv(Vector2(lateral,(float(i-1)+run)/float(profile.size()-1)))
					surface.add_vertex(Vector3(at.x,height,at.y))
		for ledge in 3:
			var fraction := .37+float(ledge)*.19
			var at := first.lerp(last,fraction)+across*(cos(i*1.67+ledge)*3.1)
			var height := maxf(lerpf(a[2],b[2],smoothstep(.28,.74,fraction))+1.25,world.ground(at).y+.34)
			var scale := 1.57+float(i%2)*.38
			icicles.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(scale,2.14,1.55)),Vector3(at.x,height,at.y)))
	surface.generate_normals()
	falls.mesh = surface.commit()
	falls.material_override = ice
	falls.visibility_range_end = 650.0
	root.add_child(falls)
	Kit._batch(world,root,Ice,"IceCurtainIcicles",icicles,490.0)

static func _rock_ring(world,root: Node3D,at: Vector2,yaw: float,size: float) -> void:
	var base: Vector3 = world.ground(at)
	var offset := Vector2(cos(yaw),-sin(yaw))*size*6.1
	base.y = minf(world.ground(at+offset).y,world.ground(at-offset).y)+size*.70
	var arch: Node3D = world.Landmark.place(root,Uplands.RockArch,base,yaw,size)
	arch.name = "GlacierRingOutcrop"
	for part: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		part.material_override = Uplands._weathered_stone(Color("8d9ca7"),.77)
