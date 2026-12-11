extends RefCounted

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_ruins_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Patina := preload("res://games/princess/assets/estate_ruin_stone.gdshader")
const Limestone := preload("res://games/cultivation/assets/yunling_limestone.webp")
const Aqueduct := preload("res://games/princess/assets/atlas_ruin_three_arches.glb")
const Cloister := preload("res://games/princess/assets/atlas_ruin_cloister.glb")
const Tower := preload("res://games/princess/assets/atlas_ruin_round_tower.glb")
const Gate := preload("res://games/princess/assets/atlas_ruin_gate.glb")
const Stump := preload("res://games/princess/assets/atlas_ruin_stump.glb")
const Monolith := preload("res://games/princess/assets/atlas_ruin_monolith.glb")
const BrokenBridge := preload("res://games/princess/assets/atlas_ruin_cracked_span.glb")
const Ring := preload("res://games/princess/assets/atlas_ruin_broken_ring.glb")
const Ivy := preload("res://games/princess/assets/atlas_ruin_ivy.glb")
const Foot := preload("res://games/princess/assets/atlas_ruin_aqueduct_foot.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Fern := preload("res://games/princess/assets/atlas_cave_ferns.glb")
const Waymarker := preload("res://games/princess/assets/atlas_highland_waymarker.glb")
const StoneStep := preload("res://games/princess/assets/atlas_highland_stair_tread.glb")
const Shade := preload("res://games/princess/assets/atlas_highland_lookout.glb")
const WetStone := Color("a5aaa0")
const WarmStone := Color("c3ad8a")

static var _pins := _places()

static func _places() -> Dictionary:
	var result := {}
	for id in range(51,61): result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func pins() -> Dictionary:
	return _pins.duplicate()

static func name_at(p: Vector2) -> String:
	var best := 33.0*33.0
	var result := ""
	for title: String in _pins:
		var length := p.distance_squared_to(_pins[title])
		if length>=best: continue
		best = length
		result = title
	return result

static func build(world) -> void:
	var ruin := Node3D.new()
	ruin.name = "AtlasEasternRuins"
	world.outside.add_child(ruin)
	for id in range(51,61):
		var at := Atlas.position_of(id)
		var root := Node3D.new()
		root.name = "Ruins%d" % id
		root.position = world.ground(at)
		ruin.add_child(root)
		match id:
			51: _court(world,root,at)
			52: _aqueduct(world,root,at)
			53: _column_field(world,root,at)
			54: _gateway(world,root,at)
			55: _sand_plaza(world,root,at)
			56: _brook_wall(world,root,at)
			57: _tower(world,root,at)
			58: _broken_bridge(world,root,at)
			59: _observatory(world,root,at)
			60: _circle(world,root,at)
		var sign := _dry_sign(world,at,id)
		world.Landmark.place(root,Waymarker,sign-root.position,.24,.8)
		world._placard(root,Atlas.source_point(id).name,sign+Vector3.UP*2.35-root.position,Color("fff1ce"),34.0)
		world._place_lantern(Vector2(sign.x,sign.z)+Vector2(1.04,-1.65),true)
		_garden(world,root,at,id)

static func _dry_sign(world,center: Vector2,id: int) -> Vector3:
	var bias := Vector2(-24,7.0) if id==58 else Vector2(-4.1,6.5)
	for i in 12:
		var at := center+bias.rotated(i*.52)
		if Atlas.water_kind(at)==Atlas.WATER_NONE and Atlas.road_at(at)<.72:
			return world.ground(at)
	return world.ground(center+bias)

static func _skin(level: float,color: Color,growth: float) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Patina
	paint.set_shader_parameter("limestone",Limestone)
	paint.set_shader_parameter("pigment",color)
	paint.set_shader_parameter("moss",growth)
	paint.set_shader_parameter("base_height",level)
	return paint

static func _place(world,root: Node3D,asset: PackedScene,at: Vector2,angle: float,size: float,
		growth := .66,color := WetStone,lift := 0.0) -> Node3D:
	var ground: Vector3 = world.ground(at)+Vector3.UP*lift
	var structure: Node3D = world.Landmark.place(root,asset,ground-root.position,angle,size)
	var paint := _skin(ground.y,color,growth)
	for detail: MeshInstance3D in structure.find_children("*","MeshInstance3D",true,false):
		detail.material_override = paint
	return structure

static func _court(world,root: Node3D,at: Vector2) -> void:
	var lawn := at+Vector2(-11.8,14.5)
	_surface(world,root,lawn,Vector2(17.0,2.8),"CloisterCourt",.11)
	for row in [[Vector2(-11,5),PI*.5],[Vector2(-10.0,15.8),PI*.5],[Vector2(-10.0,27.0),PI*.5]]:
		var section := _place(world,root,Cloister,lawn+row[0]*.57,row[1],1.0,.91)
		_frame_feet(world,section,2.86,1.03,3.35)
		_vines(world,section,[Vector3(-2.64,4.89,.61),Vector3(2.72,3.91,-.59)])
	var rose_window_at := lawn+Vector2(-8.0,17.0)
	var rose_window := _place(world,root,Ring,rose_window_at,.10,1.10,.86)
	rose_window.name = "MossCourtRoseWindow"
	_frame_feet(world,rose_window,3.51,.9,3.18)
	_vines(world,rose_window,[Vector3(-2.1,5.78,.50),Vector3(2.28,5.98,.56)])
	var steps: Array[Transform3D] = []
	for i in 12:
		var step := lawn+Vector2(-1.0,6.0+(float(i)+.5)*1.20)
		var basis := Basis(Vector3.UP,.10)*Basis.from_scale(Vector3(1.22,1.0,.97))
		steps.append(Transform3D(basis,world.ground(step)-root.position+Vector3.UP*.055))
	Kit._batch(world,root,StoneStep,"RoseWindowGardenSteps",steps,395.0)
	(root.get_node("RoseWindowGardenSteps") as MultiMeshInstance3D).material_override = _skin(root.position.y,WetStone,.49)
	world.Landmark.place(root,Oak,world.ground(lawn+Vector2(-15.5,13.1))-root.position,.48,.91)
	_court_flora(world,root,lawn)
	for p: Vector2 in [lawn+Vector2(-2.5,16),lawn+Vector2(4.5,10.7),lawn+Vector2(-6.8,4.0)]:
		_place(world,root,Stump,p,p.x*.03,.76,.82)

static func _court_flora(world,root: Node3D,lawn: Vector2) -> void:
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for i in 156:
		var angle := float(i)*2.399
		var radius := sqrt((float(i)+.5)/156.0)
		var p := lawn+Vector2(cos(angle)*16.0*radius,sin(angle)*16.5*radius)
		if absf(p.x-lawn.x)<4.6 or Atlas.road_at(p)>.24 or world.Geo.floor_normal(p).y<.78: continue
		var size := .72+.10*float(i%5)
		var pose := Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*size),world.ground(p)-root.position)
		if i%3==0: flowers.append(pose)
		else: grass.append(pose)
	world.Field.batch(root,world.Field.Model.GRASS,grass,2,150.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,2,150.0)

static func _aqueduct(world,root: Node3D,at: Vector2) -> void:
	var row := _place(world,root,Aqueduct,at,-2.48,1.38,.64,Color("adae9e"),-.30)
	row.name = "ThreeArchAqueduct"
	for x: float in [-16.35,-5.45,5.45,16.35]:
		world.solid(row,Vector3(x,2.55,0),Vector3(2.06,5.16,2.55))
		var leg := row.to_global(Vector3(x,0,0))
		var point := Vector2(leg.x,leg.z)
		var bottom: float = world.ground(point).y
		for corner: Vector2 in [Vector2(-1.52,-1.53),Vector2(1.52,-1.53),Vector2(1.52,1.53),Vector2(-1.52,1.53)]:
			var pad := row.to_global(Vector3(x+corner.x,0,corner.y))
			bottom = minf(bottom,world.ground(Vector2(pad.x,pad.z)).y)
		bottom -= .25
		if leg.y-bottom>.15:
			var sink: float = bottom-world.ground(point).y
			var support := _place(world,root,Foot,point,-2.48,1.38,.71,WetStone,sink)
			support.scale.y *= (leg.y-bottom+.19)/1.38
	world.solid(row,Vector3(0,10.70,0),Vector3(34.68,.92,2.57))
	_vines(world,row,[Vector3(-14.0,10.45,-1.24),Vector3(-5.58,8.94,-1.22),Vector3(.83,10.48,-1.28),
		Vector3(9.45,10.47,-1.23),Vector3(15.64,9.55,-1.26),Vector3(-9.4,10.48,1.23),Vector3(7.3,10.56,1.27)])
	_surface(world,root,at,Vector2(4.7,17.0),"AqueductTrack",.10,false,-2.48)
	for p: Vector2 in [at+Vector2(24,-3),at+Vector2(-30,8)]:
		world.Landmark.place(root,Oak,world.ground(p)-root.position,p.x*.22,.76)
	_place(world,root,BrokenBridge,at+Vector2(-27.3,-11.8),-.11,.81,.82)

static func _column_field(world,root: Node3D,at: Vector2) -> void:
	var pieces: Array[Transform3D] = []
	for i in 31:
		var vector := Vector2.from_angle(float(i)*2.399)
		var radius := 7.8+2.45*sqrt(i+1.0)
		var location := at+vector*radius
		if Atlas.road_at(location)>.26: continue
		var basis := Basis(Vector3.UP,i*.51)*Basis.from_scale(Vector3(.62+.075*(i%5),1.12+.24*(i%6),.60+.068*(i%5)))
		pieces.append(Transform3D(basis,world.ground(location)-root.position))
	if not pieces.is_empty():
		Kit._batch(world,root,Stump,"BrokenColumnDrums",pieces,380.0)
		var drums := root.get_node_or_null("BrokenColumnDrums") as MultiMeshInstance3D
		if drums!=null: drums.material_override = _skin(root.position.y,WetStone,.83)
	_surface(world,root,at+Vector2(0,4),Vector2(2.9,14),"ColumnPaving",.083)

static func _gateway(world,root: Node3D,at: Vector2) -> void:
	var arch := _place(world,root,Gate,at,1.69,1.46,.53,Color("abb19d"),-.23)
	arch.name = "OldGateway"
	for side: float in [-1.0,1.0]: world.solid(arch,Vector3(side*4.47,2.71,0),Vector3(2.18,5.81,3.75))
	for nearby: Vector2 in [Vector2(-9,16),Vector2(8,-12),Vector2(17,16)]:
		_place(world,root,Monolith,at+nearby,nearby.x*.17,.51,.72)

static func _sand_plaza(world,root: Node3D,at: Vector2) -> void:
	# Keep the sightline from the southern approach open: the original pavilion sat
	# directly in front of the ruin and filled most of the camera view.
	_surface(world,root,at+Vector2(1.0,22.0),Vector2(13.5,31.0),"SandstonePlaza",.095,true)
	# A narrow arcade recedes along the left edge of the square, matching the
	# foreground colonnade in the reference without blocking the central route.
	for i in 5:
		var z := 11.0+float(i)*7.4
		var p := Vector2(18.0-(z-11.0)*.80,z)
		var section := _place(world,root,Cloister,at+p,atan2(-.80,1.0),1.05,.18,WarmStone,-.16)
		_frame_feet(world,section,2.86,.94,3.31)
		if i%2==0: _vines(world,section,[Vector3(-2.64,4.89,.61),Vector3(2.72,3.91,-.59)])
	var arcade_roof := at+Vector2(21.0,15.0)
	var shelter: Node3D = world.Landmark.place(root,Shade,world.ground(arcade_roof)-root.position,
		atan2(-.80,1.0),.66)
	shelter.name = "WesternArcadeShelter"
	# Open flagstone axis leads from the viewer to a freestanding, distant arch.
	var arch_at := at+Vector2(-10.0,31.0)
	var arch := _place(world,root,Gate,arch_at,.04,1.52,.34,WarmStone,5.2)
	arch.name = "SandstoneHorizonArch"
	_frame_feet(world,arch,4.47,.92,3.18)
	_sandstone_crown(world,root,arch_at,.04,5.2)
	_sand_steps(world,root,at)
	_sand_cascade(world,root,at+Vector2(-10.0,35.0))
	for p: Vector2 in [Vector2(-19.0,9.0),Vector2(-18.0,20.0),Vector2(-16.0,31.0)]:
		_place(world,root,Stump,at+p,.12*p.x,.91,.35,WarmStone,-.24)
	for p: Vector2 in [Vector2(22.0,-3.6),Vector2(24.0,2.1),Vector2(20.0,-10.3)]:
		_place(world,root,Stump,at+p,.16*p.x,.86,.22,WarmStone,-.28)

static func _sand_steps(world,root: Node3D,at: Vector2) -> void:
	var first := at+Vector2(-7.0,12.0)
	var heading := Vector2(-.43,.90).normalized()
	var yaw := atan2(heading.x,heading.y)
	for i in 24:
		var point := first+heading*(float(i)*1.03)
		var ground: Vector3 = world.ground(point)
		var base: Vector3 = ground-root.position
		var size := Vector3(5.6,.30,1.32)
		var body: StaticBody3D = world.solid(root,base+Vector3.UP*size.y*.5,size)
		body.rotation.y = yaw
		body.name = "SandstoneRise%02d" % i
		var tread := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		tread.mesh = box
		tread.material_override = _skin(ground.y,WarmStone,.12)
		body.add_child(tread)
	# Low retaining stones keep the stair edge readable while leaving its approach open.
	for side: float in [-1.0,1.0]:
		for i in range(0,24,3):
			var point := first+heading*(float(i)*1.03)+heading.orthogonal()*side*3.2
			_place(world,root,Stump,point,yaw,.48,.62,WarmStone,-.12)
	var wall_start := first-heading.orthogonal()*8.4
	for i in 9:
		var point := wall_start+heading*(float(i)*3.2)
		var ground: Vector3 = world.ground(point)
		var wall_size := Vector3(1.5,4.2,3.5)
		var wall_body: StaticBody3D = world.solid(root,ground-root.position+Vector3.UP*wall_size.y*.5,wall_size)
		wall_body.rotation.y = yaw
		wall_body.name = "SandstoneRetainingWall%02d" % i
		var masonry := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = wall_size
		masonry.mesh = block
		masonry.material_override = _skin(ground.y+wall_size.y*.5,WarmStone,.20)
		wall_body.add_child(masonry)

static func _sandstone_crown(world,root: Node3D,at: Vector2,yaw: float,lift: float) -> void:
	var ground: Vector3 = world.ground(at)
	var origin := ground-root.position+Vector3.UP*lift
	var count := 11
	var radius := 4.55
	var rise := 4.35
	var size := Vector3(1.46,1.02,1.48)
	for i in count:
		var angle := PI*(float(i)+.5)/count
		var local := Vector3(cos(angle)*radius,rise+sin(angle)*radius,0.0)
		var body: StaticBody3D = world.solid(root,origin+Basis(Vector3.UP,yaw)*local,size)
		body.rotation.y = yaw
		body.rotation.z = angle+PI*.5
		body.name = "SandstoneVoussoir%02d" % i
		var block := MeshInstance3D.new()
		var stone := BoxMesh.new()
		stone.size = size
		block.mesh = stone
		block.material_override = _skin(ground.y+lift+rise+radius*.72,WarmStone,.36)
		body.add_child(block)

static func _sand_cascade(world,root: Node3D,at: Vector2) -> void:
	var base: Vector3 = world.ground(at)
	var curtain := MeshInstance3D.new()
	curtain.name = "DistantWaterfall"
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 18
	for row in rows:
		var y0 := float(row)/rows*22.0
		var y1 := float(row+1)/rows*22.0
		var left0 := -3.5-3.3*float(row)/rows+sin(y0*.39)*.32
		var right0 := 3.5+3.3*float(row)/rows+sin(y0*.43+1.1)*.32
		var left1 := -3.5-3.3*float(row+1)/rows+sin(y1*.39)*.32
		var right1 := 3.5+3.3*float(row+1)/rows+sin(y1*.43+1.1)*.32
		for vertex: Array in [[Vector3(left0,y0,0),Vector2(0,float(row)/rows)],
				[Vector3(right0,y0,0),Vector2(1,float(row)/rows)],
				[Vector3(left1,y1,0),Vector2(0,float(row+1)/rows)],
				[Vector3(right0,y0,0),Vector2(1,float(row)/rows)],
				[Vector3(right1,y1,0),Vector2(1,float(row+1)/rows)],
				[Vector3(left1,y1,0),Vector2(0,float(row+1)/rows)]]:
			surface.set_uv(vertex[1])
			surface.add_vertex(vertex[0])
	surface.generate_normals()
	curtain.mesh = surface.commit()
	curtain.position = base-root.position+Vector3.UP*2.0
	var water := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
		shader_type spatial;
		render_mode unshaded, cull_disabled, blend_mix;
		void fragment() {
		float streak = sin(UV.x * 72.0 + sin(UV.y * 13.0 + TIME * 1.8) * 2.0);
		float foam = smoothstep(0.36, 0.94, sin(UV.y * 42.0 - TIME * 2.6 + UV.x * 21.0) * 0.5 + 0.5);
		float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(0.0, 0.12, 1.0 - UV.x);
		vec3 water = mix(vec3(0.23, 0.68, 0.78), vec3(0.72, 0.94, 0.94), foam * 0.56 + max(streak, 0.0) * 0.10);
			ALBEDO = water;
		EMISSION = water * 0.16;
		ALPHA = edge * (0.35 + foam * 0.34);
		}
	"""
	water.shader = shader
	curtain.material_override = water
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curtain)

static func _brook_wall(world,root: Node3D,at: Vector2) -> void:
	var wall := at+Vector2(4,18)
	for offset: float in [-7.0,0.0,7.0]:
		var arch := _place(world,root,Cloister,wall+Vector2(offset,offset*.17),.20,1.04,.86,WetStone,-.10)
		_frame_feet(world,arch,2.86,1.05,3.33)
	world.Landmark.place(root,Oak,world.ground(at+Vector2(5,-20))-root.position,1.24,.74)
	_place(world,root,Stump,at+Vector2(10.8,7.85),.94,.88,.72)

static func _tower(world,root: Node3D,at: Vector2) -> void:
	var tower := _place(world,root,Tower,at,.54,1.63,.95,Color("aeb5a1"),-.18)
	tower.name = "TreeCrownTower"
	_vines(world,tower,[Vector3(-2.91,4.89,-3.91),Vector3(-1.45,5.27,-4.67),Vector3(2.48,5.63,-4.00),
		Vector3(3.79,4.27,-2.69),Vector3(-2.85,4.98,3.97),Vector3(2.60,5.01,3.99)])
	for segment in 14:
		var angle := TAU*segment/14.
		if segment in [3,4,10,11]: continue
		var center := Vector3(cos(angle)*4.30,1.20,sin(angle)*4.30)
		var wall: StaticBody3D = world.solid(tower,center,Vector3(.83,2.4,1.93))
		wall.rotation.y = -angle
	for pos: Vector2 in [at+Vector2(-18.1,3.2),at+Vector2(10.8,-10.2),at+Vector2(10.3,13.3)]:
		world.Landmark.place(root,Oak,world.ground(pos)-root.position,.02*pos.x,1.06)
	_surface(world,root,at,Vector2(2.64,7.82),"TowerThroughway",.097,false,.54)

static func _broken_bridge(world,root: Node3D,at: Vector2) -> void:
	var span := _place(world,root,BrokenBridge,at+Vector2(28.0,26.5),.44,1.52,.81,Color("a8ac9b"),-1.22)
	span.name = "CollapsedBridgeRemnant"
	var bank := at+Vector2(-14.9,17.0)
	for i in 3: _place(world,root,Stump,bank+Vector2(i*2.4,i*2.8),i*.4,.56,.77,WetStone,-.22)
	world._place_lantern(at+Vector2(-12,10.0),true)
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title!="断桥旁石堤" or not bridge.bounds.grow(60.0).has_point(at): continue
		for i in [0,bridge.grade.size()-1]:
			var p := bridge.grade[i]
			world._place_lantern(Vector2(p.x,p.z)+Vector2(1.4,-1.4),true,p.y)
	_shore_steps(world,root)

static func _shore_steps(world,root: Node3D) -> void:
	var shore := Atlas.position_of(18)
	var landing := Node3D.new()
	landing.name = "ShoreLanding"
	landing.position = world.ground(shore)-root.position
	root.add_child(landing)
	_surface(world,landing,shore,Vector2(7.3,8.7),"ShorePlaza",.087)
	var slabs: Array[Transform3D] = []
	var axis := Vector2(-.985,.175)
	var basis := Basis(Vector3.UP,atan2(axis.x,axis.y))*Basis.from_scale(Vector3(1.65,1.0,1.16))
	for i in 13:
		var p := shore+axis*(7.4+1.22*i)
		var base: Vector3 = world.ground(p)
		if base.y<Atlas.water_level(p)-.29: break
		slabs.append(Transform3D(basis,base-landing.global_position+Vector3.UP*.046))
	Kit._batch(world,landing,StoneStep,"StoneWaterSteps",slabs,325.0)
	var steps := landing.get_node_or_null("StoneWaterSteps") as MultiMeshInstance3D
	if steps: steps.material_override = _skin(landing.global_position.y,WetStone,.49)
	for side: float in [-1.0,1.0]: world._place_lantern(shore+Vector2(-6.84,side*4.24),true)

static func _observatory(world,root: Node3D,at: Vector2) -> void:
	var center := at+Vector2(-6.0,4.8)
	_surface(world,root,center,Vector2(10.4,9.7),"ObservatoryFloor",.135)
	var arch := _place(world,root,Ring,center+Vector2(-4.4,-5.94),.08,1.49,.86)
	arch.name = "OpenObservatoryRing"
	_frame_feet(world,arch,3.51,.9,3.18)
	_vines(world,arch,[Vector3(-2.1,5.78,.50),Vector3(-3.77,4.1,.51),Vector3(2.28,5.98,.56)])
	var stones: Array[Transform3D] = []
	for i in 12:
		var step := center+Vector2(2.1,10.0+(float(i)+.5)*1.09)
		stones.append(Transform3D(Basis.from_scale(Vector3(1.22,1.0,.97)),world.ground(step)-root.position+Vector3.UP*.051))
	Kit._batch(world,root,StoneStep,"ObservatorySteps",stones,395.0)
	(root.get_node("ObservatorySteps") as MultiMeshInstance3D).material_override = _skin(root.position.y,WarmStone,.42)
	for side: float in [-1.0,1.0]: world._place_lantern(center+Vector2(7.0*side,4.26),true)

static func _circle(world,root: Node3D,at: Vector2) -> void:
	var beyond := at+Vector2(6.8,18.1)
	for i in 14:
		var angle := float(i)*TAU/14.0
		var point := beyond+Vector2.from_angle(angle)*Vector2(16.2+(i%3)*.72,13.1+(i%5)*.29)
		if Atlas.road_at(point)>.45: continue
		var rock := _place(world,root,Monolith,point,angle+.63,.74+float(i%5)*.16,.71,Color("afb2a5"),-.14)
		world.solid(rock,Vector3(0,2.33,0),Vector3(1.03,4.66,1.31))

static func _frame_feet(world,frame: Node3D,across: float,width: float,height: float) -> void:
	for side: float in [-1.0,1.0]: world.solid(frame,Vector3(side*across,height*.5,0),Vector3(width,height,.94))

static func _vines(world,host: Node3D,anchors: Array) -> void:
	var poses: Array[Transform3D] = []
	for i in anchors.size():
		var at: Vector3 = anchors[i]
		var turn := PI if at.z<0.0 else 0.0
		var frame := Basis(Vector3.UP,turn).scaled(Vector3.ONE*(.60+float(i%4)*.09))
		poses.append(Transform3D(frame,at))
	Kit._batch(world,host,Ivy,"HangingIvy",poses,228.0)

static func _surface(world,root: Node3D,at: Vector2,radius: Vector2,title: String,offset: float,sand := false,yaw := 0.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := Vector2i(ceili(radius.x*2.0/2.2),ceili(radius.y*2.0/2.2))
	var extent := 2.0*radius/Vector2(grid)
	for row in grid.y:
		for col in grid.x:
			var first := at-radius+Vector2(col,row)*extent
			if ((first+extent*.5-at)/radius).length_squared()>1.05: continue
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
				var local := first+corner*extent-at
				var p := at+local.rotated(-yaw)
				tool.set_uv(local)
				tool.add_vertex(world.ground(p)-root.position+Vector3.UP*offset)
	tool.generate_normals()
	var stones := MeshInstance3D.new()
	stones.name = title
	stones.mesh = tool.commit()
	stones.material_override = Kit._deck_paint(true)
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(stones)

static func _garden(world,root: Node3D,at: Vector2,id: int) -> void:
	var herbs: Array[Transform3D] = []
	var blossoms: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	for i in 143:
		var angle := float(i)*2.399+id*.77
		var radius := 33.0*sqrt(float(i+1)/143.0)
		var position := at+Vector2.from_angle(angle)*radius
		if Atlas.road_at(position)>.19 or Atlas.water_kind(position)!=Atlas.WATER_NONE or world.Geo.floor_normal(position).y<.78: continue
		var place: Vector3 = world.ground(position)-root.position
		var placement := Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*(.69+.17*float(i%7))),place)
		if id!=55 and i%5==0: ferns.append(placement)
		elif i%4==0: blossoms.append(placement)
		else: herbs.append(placement)
	Kit._batch(world,root,Fern,"StoneVergeFerns",ferns,176.0)
	world.Field.batch(root,world.Field.Model.GRASS,herbs,id%3,143.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,blossoms,id%3,153.0)
