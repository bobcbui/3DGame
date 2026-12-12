extends RefCounted
## Bridge deck, rails and walking surface use one surveyed centerline.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Landmark := preload("res://games/princess/estate_landmark.gd")
const Masonry := preload("res://games/princess/assets/atlas_ashlar_span.glb")
# From the walking surface to the rail cap, excluding buried tenons.
const RAIL_HEIGHT := 1.08
const Parapet := preload("res://games/princess/assets/atlas_highland_parapet.glb")
const StoneRail := preload("res://games/princess/assets/atlas_stone_rail.glb")
const TimberRail := preload("res://games/princess/assets/atlas_timber_rail.glb")
const RopeRail := preload("res://games/princess/assets/atlas_highland_rope_rail.glb")
const Reeds := preload("res://games/princess/assets/atlas_reed_cluster.glb")
const MoonVault := preload("res://games/princess/assets/atlas_moonbridge_single_vault.glb")
const MoonRail := preload("res://games/princess/assets/atlas_moonbridge_open_stone_rail.glb")
const MoonLamp := preload("res://games/princess/assets/atlas_moonbridge_copper_lamp.glb")
const DeckShader := preload("res://games/princess/assets/estate_atlas_deck.gdshader")
const MoonFlagstones := preload("res://games/princess/assets/estate_moon_flagstones.gdshader")
const Limestone := preload("res://games/cultivation/assets/yunling_limestone.webp")
static var _deck_material: Dictionary[bool,ShaderMaterial]

static func build(world) -> void:
	var routes := Node3D.new()
	routes.name = "AtlasCrossings"
	world.outside.add_child(routes)
	for bridge: Atlas.Crossing in Atlas.crossings():
		var root := Node3D.new()
		root.name = "AtlasCrossing%d" % routes.get_child_count()
		root.position = bridge.grade[0]
		routes.add_child(root)
		var skin := MeshInstance3D.new()
		var span := _field_approaches(world,bridge) if bridge.title=="麦田与水渠菜圃" else bridge
		skin.mesh = _deck_mesh(root.position,span,false)
		skin.material_override = _deck_paint(bridge.stone)
		if bridge.title=="月下街桥":
			var stone := moon_flagstones()
			stone.set_shader_parameter("deck_width",bridge.half_width*2.0)
			skin.material_override = stone
		if bridge.title in ["激流石桥","水磨木桥","瀑潭栈桥","蕨谷栈道","麦田与水渠菜圃"]: skin.position.y = .105
		root.add_child(skin)
		var floor := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var surface := _deck_mesh(root.position,span,true).create_trimesh_shape()
		surface.backface_collision = true
		shape.shape = surface
		floor.add_child(shape)
		root.add_child(floor)
		_kit(world,root,bridge)
		_shore_plants(world,root,bridge)
		var head := bridge.grade[0]
		var outward := (bridge.grade[1]-head).normalized().cross(Vector3.UP)
		var sign := head+outward*(bridge.half_width+.75)
		if bridge.title=="月下街桥":
			sign -= (bridge.grade[1]-head).normalized()*11.8
		sign.y = maxf(head.y,world.ground(Vector2(sign.x,sign.z)).y)+2.25
		world._placard(routes,bridge.title,sign,Color("ffecd1"),70.0)

# The grass bank falls below the irrigation bridge lip and the pier entrance.
# Extend only its rendered and collision surfaces into the graded terrain.
# The surveyed route, railings and water crossing stay at their original anchors.
static func _field_approaches(world,bridge: Atlas.Crossing, quay := false) -> Atlas.Crossing:
	var span := Atlas.Crossing.new()
	span.grade = bridge.grade.duplicate()
	span.half_width = bridge.half_width
	for end: int in ([0] if quay else [0,-1]):
		var foot := bridge.grade[end]
		var neighbor := bridge.grade[1 if end==0 else -2]
		var bank := Vector2(foot.x,foot.z)
		var outward := Vector2(foot.x-neighbor.x,foot.z-neighbor.z).normalized()
		if foot.y-world.Geo.floor_at(bank)<.08: continue
		var approach: Vector3 = world.ground(bank+outward*3.2)
		approach.y = minf(foot.y,approach.y-.16)
		if end==0: span.grade.insert(0,approach)
		else: span.grade.append(approach)
	return span

static func _deck_paint(stone: bool) -> ShaderMaterial:
	if not _deck_material.has(stone):
		var paint := ShaderMaterial.new()
		paint.shader = DeckShader
		paint.set_shader_parameter("masonry",stone)
		paint.set_shader_parameter("limestone",Limestone)
		_deck_material[stone] = paint
	return _deck_material[stone]

static func moon_flagstones() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = MoonFlagstones
	paint.set_shader_parameter("aggregate",Limestone)
	return paint

static func _deck_mesh(origin: Vector3,bridge: Atlas.Crossing,collision: bool) -> ArrayMesh:
	var rows := bridge.grade
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := _edge(rows,0,-bridge.half_width)-origin
	var right := _edge(rows,0,bridge.half_width)-origin
	var travelled := 0.0
	for i in range(1,rows.size()):
		var next_left := _edge(rows,i,-bridge.half_width)-origin
		var next_right := _edge(rows,i,bridge.half_width)-origin
		var next_distance := travelled+rows[i-1].distance_to(rows[i])
		var middle := rows[i-1]-origin
		var next_middle := rows[i]-origin
		_quad(tool,left,middle,next_left,next_middle,travelled,next_distance,bridge.half_width)
		_quad(tool,middle,right,next_middle,next_right,travelled,next_distance,bridge.half_width*2.0,bridge.half_width)
		if collision:
			for side: int in [-1,1]:
				var previous := left if side<0 else right
				var following := next_left if side<0 else next_right
				var rail := Vector3.UP*RAIL_HEIGHT
				if side<0: _quad(tool,previous+rail,previous,following+rail,following)
				else: _quad(tool,previous,previous+rail,following,following+rail)
		left = next_left
		right = next_right
		travelled = next_distance
	tool.generate_normals()
	return tool.commit()

static func _edge(rows: PackedVector3Array,index: int,offset: float) -> Vector3:
	var first := rows[maxi(index-1,0)]
	var last := rows[mini(index+1,rows.size()-1)]
	var heading := Vector2(last.x-first.x,last.z-first.z).normalized()
	return rows[index]+Vector3(heading.y,0.0,-heading.x)*offset

static func _quad(tool: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,first := 0.0,last := 1.0,width := 1.0,left := 0.0) -> void:
	var corners := [a,b,c,d]
	for index: int in [0,1,2,1,3,2]:
		tool.set_uv(Vector2(first if index<2 else last,width if index%2 else left))
		tool.add_vertex(corners[index])

static func _kit(world,root: Node3D,bridge: Atlas.Crossing) -> void:
	var rows := bridge.grade
	var railing: Array[Transform3D] = []
	var arches: Array[Transform3D] = []
	for side: float in [-1.0,1.0]:
		var first_edge := _edge(rows,0,side*bridge.half_width)
		for i in range(1,rows.size()):
			var next := _edge(rows,i,side*bridge.half_width)
			var bays := maxi(1,roundi(first_edge.distance_to(next)/2.65)) if bridge.title=="月下街桥" else 1
			for bay in bays:
				var first := first_edge.lerp(next,float(bay)/bays)-root.position
				var last := first_edge.lerp(next,float(bay+1)/bays)-root.position
				railing.append(_module(first,last,3.0))
			first_edge = next
	var rail := RopeRail if bridge.rope else (StoneRail if bridge.stone else TimberRail)
	if bridge.title=="月下街桥":
		_batch(world,root,MoonRail,"OpenLimestoneRailsAlongTheMoonBridge",railing,286.0,true)
		_moon_bridge(world,root,bridge)
		return
	_batch(world,root,rail,"Handrails",railing,510.0)
	if bridge.title=="青渠石桥":
		_canal_span(world,root,bridge)
		return
	var first := 0
	var interval := 12.8 if bridge.stone else 13.8
	var last_lamp := -40.0
	var travelled := 0.0
	for i in range(1,rows.size()):
		travelled += rows[i-1].distance_to(rows[i])
		if world.lighting != null and travelled-last_lamp>=43.0:
			last_lamp = travelled
			var lamp := _edge(rows,i,(bridge.half_width+.31)*(-1.0 if i%2==0 else 1.0))
			world._place_lantern(Vector2(lamp.x,lamp.z),false,lamp.y)
		if rows[first].distance_squared_to(rows[i]) < interval*interval and i < rows.size()-1: continue
		var span := rows[i]-rows[first]
		var cross := span.cross(Vector3.UP).normalized()
		if bridge.stone:
			var origin := root.position+Vector3.UP*.36
			arches.append(_module(rows[first]-origin,rows[i]-origin,12.0))
		if not bridge.rope or i==rows.size()-1:
			_abutment(world,root,rows[i],cross,bridge)
		first = i
	if bridge.stone: _batch(world,root,Masonry,"MasonrySpans",arches,530.0)

static func _moon_bridge(world,root: Node3D,bridge: Atlas.Crossing) -> void:
	root.name = "MoonStreetStoneBridge"
	var rows := bridge.grade
	var center := rows[rows.size()/2]
	var direction := rows[-1]-rows[0]
	var vault: Node3D = world.Landmark.place(root,MoonVault,center-root.position,atan2(-direction.z,direction.x))
	vault.name = "LowSingleSpanOfJointedAshlar"
	vault.scale.x = Vector2(direction.x,direction.z).length()/26.376
	vault.scale.z = bridge.half_width/3.06
	world._finish_stone(vault,true)
	for part: MeshInstance3D in vault.find_children("*","MeshInstance3D",true,false):
		part.create_trimesh_collision()
	var lamps := PackedVector3Array()
	var plinths: Array[Transform3D] = []
	var grass: Array[Transform3D] = []
	var sites := [Vector3(.018,1.0,1.08),Vector3(.132,-1.0,1.20),Vector3(.325,1.0,1.02),
		Vector3(.630,1.0,.99),Vector3(.720,-1.0,1.01),Vector3(.967,-1.0,.97)]
	for i in sites.size():
		var site: Vector3 = sites[i]
		var base := _moon_pier(rows,site.x,site.y*bridge.half_width)-root.position
		var girth := .66*site.z
		plinths.append(Transform3D(Basis.from_scale(Vector3(girth,site.z,girth)),base+Vector3.UP*site.z*.5))
		plinths.append(Transform3D(Basis.from_scale(Vector3(girth+.10,.14,girth+.10)),base+Vector3.UP*(site.z+.02)))
		for spacing: float in [-.014,.011,.022]:
			var inward := (girth*.5+.08)*site.y
			var foot := _moon_pier(rows,site.x+spacing,site.y*bridge.half_width-inward)-root.position
			var scale := .7-.16*absf(spacing)/.022
			grass.append(Transform3D(Basis(Vector3.UP,site.x*9.4+spacing*57.0).scaled(Vector3(scale,.34,scale)),foot))
		var lamp: Node3D = world.Landmark.place(root,MoonLamp,base+Vector3.UP*(site.z+.088),.21,1.02*site.z)
		lamp.name = "BridgePierLantern%d" % (i+1)
		if world.lighting != null:
			world.lighting.register_lantern(lamp,true,true)
			var socket := lamp.get_node("LanternSocket") as Node3D
			socket.position.y = .323
			lamps.append(socket.global_position)
			if i in [0,1,3,5]:
				var deck := _moon_pier(rows,minf(.989,site.x+.015),site.y*.42)
				var energy := 1.28 if i<2 else .87
				world.lighting.add_moonbridge_spot(root,"BridgeLampPool%d" % (i+1),socket.global_position,
					deck,8.9,47.0,energy)
	var stone := ShaderMaterial.new()
	stone.shader = preload("res://games/princess/assets/rosewatch_stone.gdshader")
	stone.set_shader_parameter("aggregate",Limestone)
	stone.set_shader_parameter("pigment",Color("acb0a5"))
	world.Field.batch_mesh(root,"SquaredMoonBridgeLanternPiers",BoxMesh.new(),plinths,286.0,stone)
	world.Field.batch(root,world.Field.Model.GRASS,grass,2,70.0)
	if world.stream != null and lamps.size()==sites.size():
		var water: ShaderMaterial = world.stream.atlas_water
		water.set_shader_parameter("moon_canal",Vector4(center.x-55.0,center.z-46.0,center.x+63.0,center.z+86.0))
		water.set_shader_parameter("moon_bridge_span",Vector4(rows[0].x,rows[0].z,rows[-1].x,rows[-1].z))
		water.set_shader_parameter("moon_lamps",lamps)


static func _moon_pier(rows: PackedVector3Array,station: float,offset: float) -> Vector3:
	var target := rows[0].lerp(rows[-1],station)
	for i in range(1,rows.size()):
		if target.x>rows[i].x: continue
		var percent := inverse_lerp(rows[i-1].x,rows[i].x,target.x)
		return _edge(rows,i-1,offset).lerp(_edge(rows,i,offset),percent)
	return _edge(rows,rows.size()-1,offset)


static func _canal_span(world,root: Node3D,bridge: Atlas.Crossing) -> void:
	var rows := bridge.grade
	var middle := rows[rows.size()/2]
	var site: Vector2 = Vector2(middle.x,middle.z)
	var water := Atlas.water_level(site)
	var half_opening := rows[0].distance_to(rows[-1])*.35
	var spring := water-1.0
	var arch_rise := middle.y-spring-.88
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in rows.size():
		var p := rows[i]
		var position := Vector2(p.x,p.z)
		var distance := site.distance_to(position)/half_opening
		var bottom := spring+sqrt(maxf(0.0,1.0-distance*distance))*arch_rise
		var crown := p.y-.042
		var half_width := bridge.half_width-.095
		var left := _edge(rows,i,-half_width)-root.position
		var right := _edge(rows,i,half_width)-root.position
		var section := PackedVector3Array([Vector3(left.x,crown-root.position.y,left.z),
			Vector3(right.x,crown-root.position.y,right.z),
			Vector3(right.x,bottom-root.position.y,right.z),
			Vector3(left.x,bottom-root.position.y,left.z)])
		if not previous.is_empty():
			for face in 4:
				var next := (face+1)%4
				_quad(tool,previous[face],previous[next],section[face],section[next])
		previous = section
	tool.generate_normals()
	var shell := MeshInstance3D.new()
	shell.name = "CanalSingleSpanMasonry"
	shell.mesh = tool.commit()
	shell.material_override = world.Highlands._weathered_stone(Color("a6a395"),.54)
	shell.visibility_range_end = 425.0
	root.add_child(shell)
	if world.lighting==null: return
	for i in [0,rows.size()-1]:
		var lamp := _edge(rows,i,bridge.half_width+.28)
		world._place_lantern(Vector2(lamp.x,lamp.z),true,lamp.y)

static func _module(first: Vector3,last: Vector3,nominal: float) -> Transform3D:
	var span := last-first
	var along := span.normalized()
	var side := along.cross(Vector3.UP).normalized()
	var frame := Basis(along*(span.length()/nominal),side.cross(along),side)
	return Transform3D(frame,(first+last)*.5)

static func _batch(world,root: Node3D,asset: PackedScene,title: String,placements: Array[Transform3D],reach: float,
	architecture := false) -> void:
	if placements.is_empty(): return
	var source := asset.instantiate() as Node3D
	var part := source as MeshInstance3D if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var offset := part.transform
	var node := part.get_parent() as Node3D
	while node != source and node != null:
		offset = node.transform*offset
		node = node.get_parent() as Node3D
	var adjusted: Array[Transform3D] = []
	# Stretch the upright axis only. Horizontal bays still meet exactly on
	# corners and slopes, and the imported root offset stays in mesh space.
	var cap := 0.0
	match asset:
		StoneRail: cap = .945
		TimberRail: cap = 1.028
		RopeRail: cap = 1.070
		MoonRail: cap = .926
		Parapet: cap = .877
	for placement in placements:
		if cap > 0.0:
			placement.basis.y = placement.basis.y.normalized() * (RAIL_HEIGHT / cap)
		if architecture:
			preload("res://games/princess/estate_threshold.gd").mark(root,asset.resource_path.get_file().get_basename(),placement)
		adjusted.append(placement*offset)
	var geometry: Mesh = part.mesh
	if architecture:
		world._finish_stone(source,true)
		geometry = geometry.duplicate() as Mesh
		for surface in geometry.get_surface_count():
			geometry.surface_set_material(surface,part.get_active_material(surface))
	else:
		geometry = Landmark.dress(root,asset,geometry,adjusted)
	world.Field.batch_mesh(root,title,geometry,adjusted,reach)
	if title!="ReedBeds":
		var node_view := root.get_node(NodePath(title)) as MultiMeshInstance3D
		node_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	source.free()

static func _shore_plants(world,root: Node3D,bridge: Atlas.Crossing) -> void:
	var rows := bridge.grade
	var reeds: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(root.position)
	for i in range(0,rows.size(),4):
		for _j in 10:
			var row := rows[i]
			var point := Vector2(row.x,row.z)+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(3.8,17.0)
			if Atlas.region_at(point)!=7 or is_finite(Atlas.deck_at(point,.75)): continue
			var ground: Vector3 = world.ground(point)
			var water := Atlas.water_kind(point)
			var depth := Atlas.water_level(point)-ground.y if water!=Atlas.WATER_NONE else .0
			if depth>.64 or depth<-.35 or ground.y>3.75: continue
			var frame := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(.74,1.48))
			reeds.append(Transform3D(frame,ground-root.position))
	_batch(world,root,Reeds,"ReedBeds",reeds,250.0)

static func _abutment(world,root: Node3D,head: Vector3,transverse: Vector3,bridge: Atlas.Crossing) -> void:
	for side: float in [-.82,.82]:
		var at := head+transverse*side*bridge.half_width
		var bed: Vector3 = world.ground(Vector2(at.x,at.z))
		var depth := at.y-bed.y
		if depth<1.8: continue
		var foot := CylinderMesh.new()
		foot.top_radius = .48 if bridge.stone else .145
		foot.bottom_radius = foot.top_radius*1.24
		foot.radial_segments = 9 if bridge.stone else 7
		foot.rings = 1
		foot.height = depth
		var concrete := StandardMaterial3D.new()
		concrete.albedo_color = Color("7d827f") if bridge.stone else Color("625045")
		concrete.roughness = .92
		var pier := MeshInstance3D.new()
		pier.mesh = foot
		pier.material_override = concrete
		pier.position = at-root.position-Vector3.UP*(depth*.5+.18)
		pier.visibility_range_end = 510.0
		root.add_child(pier)
