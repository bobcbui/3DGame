extends RefCounted

const Plan := preload("res://games/princess/estate_cave_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Shell := preload("res://games/princess/assets/atlas_underground.glb")
const Mouth := preload("res://games/princess/assets/atlas_weathered_cave_mouth.glb")
const Spires := preload("res://games/princess/assets/atlas_flowstone_needles.glb")
const Pendants := preload("res://games/princess/assets/atlas_hanging_flowstone.glb")
const Calcite := preload("res://games/princess/assets/atlas_calcite_cluster.glb")
const Mine := preload("res://games/princess/assets/atlas_quarry_support.glb")
const Arcade := preload("res://games/princess/assets/atlas_cave_cistern_arch.glb")
const Lantern := preload("res://games/princess/assets/atlas_cave_lantern.glb")
const Ferns := preload("res://games/princess/assets/atlas_cave_ferns.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const RockShader := preload("res://games/princess/assets/estate_cave_stone.gdshader")
const PoolShader := preload("res://games/princess/assets/estate_cave_pool.gdshader")
const SpringShader := preload("res://games/princess/assets/estate_spring_fall.gdshader")
const ShaftShader := preload("res://games/princess/assets/estate_cave_skylight.gdshader")

var environment := Environment.new()
var arrivals: Array[Vector3] = []
var thresholds: Array[Vector3] = []
var structure: Node3D
var _lanterns: Array[Vector3] = []
var _lights: Array[OmniLight3D] = []
var _elapsed := 0.0
var _flowstone := _stone(Color("a5a28a"),.72)
var _damp_stone := _stone(Color("829da6"),.86)

func build(world) -> void:
	structure = Node3D.new()
	structure.name = "AtlasUnderground"
	structure.position = Plan.origin
	world.outside.add_child(structure)
	_environment(world.lighting.environment.sky)
	_shell(world)
	_entries(world)
	_dress_network(world)
	for i in 5:
		var light := OmniLight3D.new()
		light.omni_range = 15.5
		light.omni_attenuation = 1.18
		light.light_color = Color("ffc681")
		light.light_energy = 1.84
		light.hide()
		structure.add_child(light)
		_lights.append(light)
	structure.hide()

func _environment(sky: Sky) -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("35546c")
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("9ab8d2")
	environment.ambient_light_energy = .43
	environment.ambient_light_sky_contribution = .0
	environment.fog_enabled = true
	environment.fog_light_color = Color("35556d")
	environment.fog_density = .0072
	environment.fog_sky_affect = .08

static func _stone(color: Color, wall: float) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = RockShader
	skin.set_shader_parameter("palette",color)
	skin.set_shader_parameter("wall",wall)
	skin.set_shader_parameter("stone_grain",preload("res://games/cultivation/assets/yunling_limestone.webp"))
	return skin

func _shell(world) -> void:
	var palettes := {"CaveFloor":Color("89928a"),"CaveWall":Color("758c98"),"CaveCeiling":Color("647b8c")}
	var skins := {}
	for key: String in palettes:
		skins[key]=_stone(palettes[key],.1 if key=="CaveFloor" else .92)
	var landscape: Node3D = world.Landmark.place(structure,Shell,Vector3.ZERO)
	for mesh: MeshInstance3D in landscape.find_children("*","MeshInstance3D",true,false):
		var prefix := str(mesh.name).get_slice("_",0)
		mesh.material_override = skins.get(prefix,skins["CaveWall"])
		if prefix=="CaveFloor": mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var surface := mesh.mesh.create_trimesh_shape()
		surface.backface_collision = true
		collider.shape = surface
		body.add_child(collider)
		mesh.add_child(body)

func _entries(world) -> void:
	var weathered := [_stone(Color("78868b"),.89),_stone(Color("92a19f"),.84),_stone(Color("929989"),.80),_stone(Color("667c83"),.91)]
	for source: Dictionary in Plan.Layout.data.portals:
		var surface := Plan.surface_at(source)
		var compass: float = source.heading
		var facing := Vector2(sin(compass),cos(compass))
		var door: Vector3 = world.ground(surface)
		var natural := int(source.place)!=49
		if natural:
			var plants: Array[Transform3D] = []
			var mouth: Node3D = world.Landmark.place(world.outside,Mouth,door-Vector3.UP*.18,compass,.76)
			for part: MeshInstance3D in mouth.find_children("*","MeshInstance3D",true,false):
				for index in part.mesh.get_surface_count():
					part.set_surface_override_material(index,weathered[index%weathered.size()])
			_mouth_screen(mouth)
			for side: float in [-1.,1.]:
				world.solid(mouth,Vector3(side*3.77,1.7,0),Vector3(2.75,4.0,1.8))
				for i in 9:
					var at := surface+facing.orthogonal()*side*(2.5+i*.64)+facing*(1.52+.66*sin(i*1.9))
					var ground: Vector3 = world.ground(at)
					if Plan.Atlas.water_kind(at)!=Plan.Atlas.WATER_NONE and ground.y<Plan.Atlas.water_level(at)+.1: continue
					plants.append(Transform3D(Basis(Vector3.UP,1.6*i).scaled(Vector3.ONE*(.61+.13*float(i%5))),ground))
			Kit._batch(world,world.outside,Ferns,"CaveEntranceFerns%d" % int(source.place),plants,112.0)
			world.solid(mouth,Vector3(0,1.45,-1.22),Vector3(5.15,3.5,.52))
		else:
			var frame: Node3D = world.Landmark.place(world.outside,Mine,door,compass,.63)
			_mouth_screen(frame)
			world.solid(frame,Vector3(0,.88,-.86),Vector3(4.88,2.93,.4))
		var threshold := surface+facing*2.2
		var base: Vector3 = world.ground(threshold)
		thresholds.append(base)
		world._placard(world.outside,"地窖入口" if not natural else Plan.room_name(int(source.room))+"入口",base+Vector3.UP*2.18,Color("e5e2c7"),44.0)
		world._place_lantern(threshold+facing.orthogonal()*2.45,true)
		var local := Plan.arrival_at(source)
		var arrival := Plan.ground(local)
		arrivals.append(arrival)
		_lamp(world,local+Vector2(1.3,-1.6))
		world._placard(structure,"返回"+Plan.Atlas.source_point(int(source.place)).name,arrival-Plan.origin+Vector3.UP*2.35,Color("ffdfb5"),23.0)

func _mouth_screen(parent: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("172730")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 42:
		for vertex: int in [-1,i,i+1]:
			var phase := TAU*maxi(vertex,0)/42.0
			var edge := 0.0 if vertex<0 else 1.0
			surface.add_vertex(Vector3(cos(phase)*2.62*edge,1.60+sin(phase)*2.40*edge,-1.96))
	surface.generate_normals()
	var screen := MeshInstance3D.new()
	screen.mesh = surface.commit()
	screen.material_override = material
	parent.add_child(screen)

func _dress_network(world) -> void:
	for basin: Dictionary in Plan.Layout.data.basins:
		_pool(Plan.point(basin.point),Plan.point(basin.radius),basin.surface,int(basin.room))
	for route: PackedVector2Array in Plan.corridors.values():
		for i in range(1,route.size()):
			var a := route[i-1]
			var b := route[i]
			if a.distance_to(b)<10.0: continue
			var p := (a+b)*.5 + a.direction_to(b).orthogonal()*2.50
			_lamp(world,p)
	for id: int in Plan.rooms:
		var room: Dictionary = Plan.rooms[id]
		var title := Plan.room_name(id)
		var pos := Plan.point(room.point)
		var sign := pos+Vector2(.80,-3.3)
		world._placard(structure,title,Plan.ground(sign)-Plan.origin+Vector3.UP*2.20,Color("ceebe8"),25.0)
		_place_chamber(world,room)
	_spring(world)
	_boardwalk(world)

func _place_chamber(world,room: Dictionary) -> void:
	var center := Plan.point(room.point)
	var radius := Plan.point(room.radius)
	var id := int(room.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 62004+id
	var ice: Array[Transform3D] = []
	var down: Array[Transform3D] = []
	var ground: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var foliage: Array[Transform3D] = []
	for n in 19:
		var arc := TAU*float(n)/19.0+rng.randf_range(-.09,.09)
		var offset := Vector2.from_angle(arc)*radius*rng.randf_range(.68,.85)
		var at := center+offset
		if Plan.clearance(at)<1.6 or _near_passage(at,2.90): continue
		var base := Plan.ground(at)-Plan.origin
		var basis := Basis(Vector3.UP,arc).scaled(Vector3.ONE*rng.randf_range(.55,1.30)*(1.39 if id==65 else 1.0))
		if id in [68,67,69] and n%2==1: ice.append(Transform3D(basis,base))
		else: ground.append(Transform3D(basis,base))
		if n%2==0: down.append(Transform3D(basis,Vector3(at.x,Plan.ceiling(at)+.14,at.y)))
		for _j in range(5 if id in [62,105,70,67] else 2):
			var verge := at-center
			var seedling := center+verge*rng.randf_range(.60,.94)+Vector2(rng.randf_range(-1.2,1.2),rng.randf_range(-1.2,1.2))
			if Plan.clearance(seedling)<.48 or is_finite(Plan.basin_surface(seedling)): continue
			var specimen := Transform3D(Basis(Vector3.UP,arc+rng.randf_range(-1.5,1.5)).scaled(Vector3.ONE*rng.randf_range(.62,1.34)),Plan.ground(seedling)-Plan.origin)
			if id in [62,63,67,70,105] and _j%3!=0: foliage.append(specimen)
			else: flowers.append(specimen)
	if id==65:
		for at: Vector2 in [Vector2(5,-33),Vector2(19,-33),Vector2(20,-15),Vector2(29,-20)]:
			ground.append(Transform3D(Basis(Vector3.UP,at.x*.21).scaled(Vector3(1.25,2.25,1.25)),Plan.ground(at)-Plan.origin))
	_limestone_batch(world,Spires,"Flowstone%d" % id,ground,_flowstone)
	_limestone_batch(world,Pendants,"Curtains%d" % id,down,_damp_stone)
	Kit._batch(world,structure,Calcite,"Crystals%d" % id,ice,110.0)
	Kit._batch(world,structure,Ferns,"CaveFerns%d" % id,foliage,80.0)
	world.Field.batch(structure,world.Field.Model.FLOWERS,flowers,id%3,64)
	match id:
		62:
			_skylight(world,center)
		64:
			for z: float in [-5.8,4.5]:
				world.Landmark.place(structure,Mine,Plan.ground(center+Vector2(7.5,z))-Plan.origin,PI*.5,1.0)
			var crates: Array[Transform3D] = []
			for pos: Vector2 in [Vector2(6.0,-4.9),Vector2(8.0,-5.2),Vector2(8.7,-2.3)]:
				crates.append(Transform3D(Basis(Vector3.UP,pos.y*.51),Plan.ground(center+pos)-Plan.origin))
			world.Field.batch(structure,world.Field.Model.CRATE,crates,1,90)
		65:
			_spot(Vector3(10,10.6,-29),Vector3(16,2.7,-26),Color("ffcda0"),4.1,27.0,true)
		66:
			_cistern(world)
		67:
			_spot(Vector3(151,10.8,43),Vector3(144,.6,51),Color("b9d8f6"),2.55,33.0)
		68:
			_spot(Vector3(55,7.8,-56),Vector3(50,2.8,-63),Color("6dbcd8"),2.05,25.0)
		69:
			for x: float in [-3.2,2.6]:
				var step := Plan.ground(center+Vector2(x,8.0))
				world._timber(step+Vector3.UP*.34,Vector3(2.25,.31,.58),Color("8f6848"))
				world.solid(structure,step-Plan.origin+Vector3.UP*.22,Vector3(2.25,.51,.58))
		70:
			_spot(Vector3(109,9.5,-35),Vector3(106,2.6,-26),Color("96bfda"),2.2,27.0)
	_lamp(world,center+Vector2(-.4,4.3))

func _limestone_batch(world,asset: PackedScene,title: String,placements: Array[Transform3D],skin: Material) -> void:
	if placements.is_empty(): return
	Kit._batch(world,structure,asset,title,placements,105.0)
	(structure.get_node(title) as MultiMeshInstance3D).material_override = skin

func _skylight(world,center: Vector2) -> void:
	var garden := center+Vector2(3.50,-6.50)
	world.Landmark.place(structure,Oak,Plan.ground(garden)-Plan.origin,-.46,.70)
	var patch: Array[Transform3D] = []
	for i in 31:
		var at := garden+Vector2.from_angle(i*2.399)*sqrt(i+1.0)*.74
		patch.append(Transform3D(Basis(Vector3.UP,i*.7).scaled(Vector3.ONE*(.78+float(i%4)*.16)),Plan.ground(at)-Plan.origin))
	Kit._batch(world,structure,Ferns,"SkylightGarden",patch,93.0)
	_spot(Vector3(-102,16.2,-14),Vector3(-96,2.1,-19.0),Color("ebffde"),5.2,34.0,true)
	var cone := CylinderMesh.new()
	cone.radial_segments = 24
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	cone.top_radius = 3.1
	cone.bottom_radius = 5.35
	cone.height = 10.7
	var beam := MeshInstance3D.new()
	beam.mesh = cone
	beam.position = Vector3(-100.15,9.12,-15.4)
	beam.rotation = Vector3(.20,0,.27)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var haze := ShaderMaterial.new()
	haze.shader = ShaftShader
	beam.material_override = haze
	structure.add_child(beam)

func _cistern(world) -> void:
	for x: float in [-111.5,-106.72,-101.94,-97.16,-92.38]:
		var along := Vector2(x,71.8)
		var base := Plan.ground(along)-Plan.origin
		world.Landmark.place(structure,Arcade,base,0.0,1.0)
		_lamp(world,Vector2(x+1.65,56.55))
	_spot(Vector3(-103,8.6,71),Vector3(-100,.0,60),Color("85dfff"),3.65,32.0,true)
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 25:
		var x := -116.0+i*1.41
		var z := 54.35+.72*sin(i*.14)
		for row in 3:
			var from := z+row*.92
			for uv: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var at := Vector2(x+uv.x*1.36,from+uv.y*.87)
				paving.add_vertex(Plan.ground(at)-Plan.origin+Vector3.UP*(.062+.014*(i%3)))
	paving.generate_normals()
	var walkway := MeshInstance3D.new()
	walkway.mesh = paving.commit()
	walkway.material_override = _stone(Color("b5ac92"),.2)
	structure.add_child(walkway)

func _near_passage(p: Vector2,reach: float) -> bool:
	for path: PackedVector2Array in Plan.corridors.values():
		for i in range(1,path.size()):
			if Geometry2D.get_closest_point_to_segment(p,path[i-1],path[i]).distance_squared_to(p)<reach*reach: return true
	return false

func _spot(at: Vector3,destination: Vector3,tint: Color,power: float,reach: float,shadow := false) -> void:
	var light := SpotLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = power
	light.spot_range = reach
	light.spot_attenuation = .77
	light.spot_angle = 40.0
	light.shadow_enabled = shadow
	light.shadow_bias = .27
	light.shadow_normal_bias = 2.6
	structure.add_child(light)
	light.look_at(Plan.origin+destination)

func _lamp(world,at: Vector2) -> void:
	if Plan.clearance(at)<.75 or is_finite(Plan.basin_surface(at)): return
	var position := Plan.ground(at)
	var heading := at.x*.11
	world.Landmark.place(structure,Lantern,position-Plan.origin,heading,1.0)
	_lanterns.append(position+Vector3(.41,1.24,0).rotated(Vector3.UP,heading))

func _pool(at: Vector2,radius: Vector2,height: float,id: int) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = PoolShader
	paint.set_shader_parameter("current",Color("257d96") if id!=67 else Color("3b91a6"))
	paint.set_shader_parameter("field",Plan.Field)
	paint.set_shader_parameter("field_start",Plan.world_xz(Plan.field_origin))
	paint.set_shader_parameter("field_span",Plan.bounds.size)
	paint.set_shader_parameter("surface_height",height)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(at.x,height,at.y)
	for index in 64:
		for corner: int in [-1,index,index+1]:
			var angle := TAU*maxi(corner,0)/64.0
			var ring := Vector2.from_angle(angle) if corner>=0 else Vector2.ZERO
			tool.set_uv(ring*.5+Vector2.ONE*.5)
			tool.add_vertex(center+Vector3(ring.x*radius.x,0,ring.y*radius.y))
	tool.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "CavePool%d" % id
	water.mesh = tool.commit()
	water.material_override = paint
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	structure.add_child(water)

func _spring(world) -> void:
	var source := Vector3(-215.4,2.67,-19.2)
	var panel := SurfaceTool.new()
	panel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
		panel.set_uv(corner)
		panel.add_vertex(Vector3(0.10*sin(corner.y*PI),5.62*(1.0-corner.y),(corner.x-.5)*1.92))
	panel.generate_normals()
	var veil := MeshInstance3D.new()
	veil.mesh = panel.commit()
	veil.position = source
	var waterfall := ShaderMaterial.new()
	waterfall.shader = SpringShader
	veil.material_override = waterfall
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	structure.add_child(veil)
	world.Landmark.place(structure,Spires,source+Vector3(-1.5,.10,.40),.14,1.73)
	_spot(Vector3(-205,9.9,-24),Vector3(-213,2.1,-17),Color("b4efff"),3.0,27.0)

func _boardwalk(world) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var span: Array[Transform3D] = []
	for i in 15:
		var a := -37.0+i*2.96
		var b := a+2.96
		var aa := _deck_at(a)
		var bb := _deck_at(b)
		for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
			tool.set_uv(Vector2((i+corner.x)*2.96,corner.y*2.9))
			tool.add_vertex(aa.lerp(bb,corner.x)+Vector3.BACK*(corner.y*2.9-1.45))
		span.append(Kit._module(aa+Vector3.BACK*1.42,bb+Vector3.BACK*1.42,3.0))
		world.solid(structure,(aa+bb)*.5+Vector3(.0,.42,1.46),Vector3(2.96,.84,.17))
	tool.generate_normals()
	var deck := MeshInstance3D.new()
	deck.mesh = tool.commit()
	deck.material_override = Kit._deck_paint(false)
	structure.add_child(deck)
	deck.create_trimesh_collision()
	Kit._batch(world,structure,Kit.TimberRail,"CaveRail",span,95.0)
	for x: float in [-30.0,-17.0,-4.0]:
		var base := _deck_at(x)
		world.Landmark.place(structure,Lantern,base+Vector3.BACK*1.36,PI*.5,.85)
		_lanterns.append(Plan.origin+base+Vector3(.0,1.07,1.02))

func _deck_at(x: float) -> Vector3:
	var end := _approach_height(x)
	var center := smoothstep(.0,4.8,minf(x+37.0,7.4-x))
	return Vector3(x,lerpf(end,1.82,center),31.75)

func _approach_height(x: float) -> float:
	return Plan.floor_height(Vector2(-37.0 if x< -14.8 else 7.4,31.75))+.038

func nearby(position: Vector3,inside: bool) -> int:
	var choices := arrivals if inside else thresholds
	var closest := 2.70*2.70
	var result := -1
	for i in choices.size():
		var distance := position.distance_squared_to(choices[i])
		if distance<closest:
			result=i
			closest=distance
	return result

func update_lights(observer: Vector3,delta: float) -> void:
	_elapsed -= delta
	if _elapsed>0.0: return
	_elapsed = .17
	var open_roof := Plan.local_xz(observer).distance_squared_to(Vector2(-102,-14))<37.0*37.0
	environment.background_mode = Environment.BG_SKY if open_roof else Environment.BG_COLOR
	var near: Array[Vector3] = []
	for lamp: Vector3 in _lanterns:
		if lamp.distance_squared_to(observer)<37.0*37.0: near.append(lamp)
	near.sort_custom(func(a: Vector3,b: Vector3): return a.distance_squared_to(observer)<b.distance_squared_to(observer))
	for i in _lights.size():
		_lights[i].visible = i<near.size()
		if _lights[i].visible: _lights[i].global_position = near[i]
