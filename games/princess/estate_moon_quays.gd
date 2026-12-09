extends RefCounted

const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Walkway := preload("res://games/princess/estate_market_scenery.gd")
const Coping := preload("res://games/princess/assets/atlas_moonbridge_quay_coping.glb")
const Mooring := preload("res://games/princess/assets/atlas_moonbridge_mooring_post.glb")
const DrivenBollard := preload("res://games/princess/assets/atlas_moonbridge_driven_bollard.glb")
const PathBoulder := preload("res://games/princess/assets/atlas_moonbridge_path_boulder.glb")
const Daisies := preload("res://games/princess/assets/atlas_moonbridge_quay_daisies.glb")
const ShoreStone := preload("res://games/princess/assets/lakeside_limestone.glb")
const Stone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Timber := preload("res://games/princess/assets/estate_facade_timber.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")
const PAVING_LIFT := .044


static func build(world,root: Node3D,origin: Vector2,layout: Dictionary) -> void:
	var quay := Node3D.new()
	quay.name = "MoonRiverQuays"
	quay.position = Vector3(origin.x,0,origin.y)
	root.add_child(quay)
	var ashlar := ShaderMaterial.new()
	ashlar.shader = Stone
	ashlar.set_shader_parameter("aggregate",Grain)
	ashlar.set_shader_parameter("pigment",Color("a3abb0"))
	var west := _bank(layout.west_quay)
	var east := _bank(layout.east_quay)
	var stair := _bank(layout.east_steps)
	var bridge := _bank(layout.bridge)
	var bridge_width := float(layout.bridge_half_width)
	var inner := PackedVector2Array()
	var garden := PackedVector2Array()
	for row: Array in layout.west_rock_garden:
		garden.append(origin+Vector2(row[0],row[1]))
	for row: Array in layout.west_court_inner:
		inner.append(Vector2(row[0],row[1]))
	var west_seam := PackedVector3Array([bridge[0],bridge[1]])
	_merge_approach(world,quay,origin,layout.west,west,inner,_quay_paving(origin,west),"WestBridgeCourt",garden,
		PackedVector3Array(),west_seam,bridge_width)
	inner.clear()
	for i in range(east.size()-1,-1,-1):
		inner.append(Vector2(east[i].x+float(layout.east_quay[i][3]),east[i].z))
	var east_seam := PackedVector3Array([bridge[-1],bridge[-2]])
	_merge_approach(world,quay,origin,layout.east,east,inner,_quay_paving(origin,east),"EastLandingCourt",
		PackedVector2Array(),stair,east_seam,bridge_width)
	var water := float(layout.water)
	_bank_material(world,origin,west,east,stair,water)
	_wall(world,quay,origin,west,water,ashlar,-1.0)
	_wall(world,quay,origin,east,water,ashlar,1.0,(stair[0].z+stair[-1].z)*.5)
	_east_stair(world,quay,origin,stair,water,ashlar)
	_west_foreground(world,quay,origin,west,layout.west_bollards)
	var rocks: Array[Transform3D] = []
	for site: Vector3 in [Vector3(-17.36,3.36,1.24),Vector3(-18.92,4.56,1.16),Vector3(-20.31,5.72,.87)]:
		var spot := Vector2(site.x,site.y)
		var ground: float = world.Geo.floor_at(origin+spot)
		rocks.append(Transform3D(Basis(Vector3.UP,site.x).scaled(Vector3.ONE*site.z),
			Vector3(spot.x,ground-.18,spot.y)))
	world.Field.batch(quay,world.Field.Model.STONES,rocks,1,146.0)
	_riprap(world,quay,origin,west,east,stair,water)


static func _bank(rows: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for row: Array in rows:
		result.append(Vector3(row[0],row[2],row[1]))
	return result


static func _quay_paving(origin: Vector2,edge: PackedVector3Array) -> ShaderMaterial:
	var paint := Kit.moon_flagstones()
	var vertices := PackedVector2Array()
	var bounds := Rect2(origin+Vector2(edge[0].x,edge[0].z),Vector2.ZERO)
	for point in edge:
		var site := origin+Vector2(point.x,point.z)
		vertices.append(site)
		bounds = bounds.expand(site)
	paint.set_shader_parameter("quay_edge_count",vertices.size())
	vertices.resize(11)
	paint.set_shader_parameter("quay_edge",vertices)
	bounds = bounds.grow(2.6)
	paint.set_shader_parameter("quay_bounds",Vector4(bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y))
	return paint


static func _west_foreground(world,root: Node3D,origin: Vector2,edge: PackedVector3Array,bollards: Array) -> void:
	var timber: Array[Transform3D] = []
	for i in bollards.size():
		var row: Array = bollards[i]
		var station := float(row[0])
		var point := _bank_station(edge,station)
		var tangent := _bank_station(edge,station+.06)-_bank_station(edge,station-.06)
		var outward := Vector3(tangent.z,0,-tangent.x).normalized()
		var at := point+outward*float(row[2])
		at.y = _wall_top(world,origin,point,-1.0)-.025
		var yaw := atan2(tangent.x,tangent.z)
		var height := float(row[1])
		timber.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(1.12,height,1.12)),at))
		var riverbed: float = world.Geo.floor_at(origin+Vector2(at.x,at.z))
		var top := at.y+.84*height
		var body: StaticBody3D = world.solid(root,Vector3(at.x,(riverbed+top)*.5,at.z),Vector3(.33,top-riverbed,.33))
		body.name = "WestTowpathBollard%d" % (i+1)
	Kit._batch(world,root,DrivenBollard,"WestTowpathHempBollards",timber,190.0)
	_finish_bollards(root.get_node("WestTowpathHempBollards"))

	var rock_finish: ShaderMaterial = world.Highlands._weathered_stone(Color("979b9b"),.19)
	var stones := [Vector4(-22.95,-1.97,.57,.82),Vector4(-22.53,-3.42,-.31,.92),Vector4(-21.29,-3.65,.76,.63)]
	for i in stones.size():
		var site: Vector4 = stones[i]
		var floor: float = world.Geo.floor_at(origin+Vector2(site.x,site.y))
		var rock: Node3D = world.Landmark.place(root,PathBoulder,Vector3(site.x,floor+.005,site.y),site.z,site.w)
		rock.name = "TowpathGardenBoulder%d" % (i+1)
		var parts := rock.find_children("*","MeshInstance3D",true,false)
		if rock is MeshInstance3D: parts.append(rock)
		for part: MeshInstance3D in parts:
			part.material_override = rock_finish
			part.create_convex_collision()

	var flowers: Array[Transform3D] = []
	for site: Vector3 in [Vector3(-24.1,-2.06,1.28),Vector3(-23.56,-2.83,1.20),Vector3(-22.43,-2.62,1.22),
		Vector3(-22.10,-2.33,.93),Vector3(-21.79,-3.47,.88),Vector3(-21.42,-2.91,1.04),
		Vector3(-22.19,-3.87,1.16),Vector3(-23.41,-4.00,1.20),Vector3(-23.42,-1.65,1.22)]:
		var floor: float = world.Geo.floor_at(origin+Vector2(site.x,site.y))
		flowers.append(Transform3D(Basis(Vector3.UP,site.x*1.54).scaled(Vector3.ONE*site.z),Vector3(site.x,floor,site.y)))
	for z: float in [1.68,1.96,2.44,2.75,3.14,3.58,3.94,4.53,4.78,5.12,5.49]:
		var p := _bank_station(edge,z)+Vector3(-.62,0,-.24)
		var flat := Vector2(p.x,p.z)
		p.y = _quay_surface(flat,world.Geo.floor_at(origin+flat),edge)+PAVING_LIFT-.016
		var scale := .67+.42*absf(sin(z*3.23))
		flowers.append(Transform3D(Basis(Vector3.UP,z*.98).scaled(Vector3.ONE*scale),p))
	Kit._batch(world,root,Daisies,"WhiteDaisiesAtTheWestQuay",flowers,125.0)


static func _finish_bollards(bollards: MultiMeshInstance3D) -> void:
	var surfaces := bollards.multimesh.mesh.duplicate() as Mesh
	for i in surfaces.get_surface_count():
		var original := surfaces.surface_get_material(i) as StandardMaterial3D
		if original == null or original.resource_name != "Weathered towpath oak": continue
		var paint := ShaderMaterial.new()
		paint.shader = Timber
		paint.set_shader_parameter("pigment",original.albedo_color)
		paint.set_shader_parameter("grain_map",Grain)
		surfaces.surface_set_material(i,paint)
	bollards.multimesh.mesh = surfaces


static func _bank_station(edge: PackedVector3Array,z: float) -> Vector3:
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		if z<=b.z:
			return a.lerp(b,clampf((z-a.z)/(b.z-a.z),0.0,1.0))
	return edge[-1]


static func _bank_material(world,origin: Vector2,west: PackedVector3Array,east: PackedVector3Array,
	stair: PackedVector3Array,water: float) -> void:
	var west_edge := PackedVector2Array()
	var east_edge := PackedVector2Array([origin+Vector2(12.43,3.25)])
	var low := stair[stair.size()-1]
	for point in west: west_edge.append(origin+Vector2(point.x,point.z))
	for point in east:
		var landing := 1.0-smoothstep(0.0,3.15,absf(point.z-low.z))
		east_edge.append(origin+Vector2(lerpf(point.x,low.x,landing*.65),point.z))
	var terrain: ShaderMaterial = world.stream.ground_material
	terrain.set_shader_parameter("moon_quay_bounds",Vector4(origin.x-42.0,origin.y-8.0,origin.x+39.0,origin.y+47.0))
	terrain.set_shader_parameter("moon_quay_water",water)
	terrain.set_shader_parameter("moon_west_edge",west_edge)
	terrain.set_shader_parameter("moon_east_edge",east_edge)


static func _riprap(world,root: Node3D,origin: Vector2,west: PackedVector3Array,east: PackedVector3Array,
	stair: PackedVector3Array,water: float) -> void:
	var rocks: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 61713
	var low := stair[stair.size()-1]
	var high := stair[0]
	for edge: PackedVector3Array in [west,east]:
		var bank_side := 1.0 if edge[0].x<0.0 else -1.0
		for i in range(1,edge.size()):
			var a := Vector2(edge[i-1].x,edge[i-1].z)
			var b := Vector2(edge[i].x,edge[i].z)
			var axis := a.direction_to(b)
			var outward := Vector2(axis.y,-axis.x)*bank_side
			for sample in ceili(a.distance_to(b)/.60):
				var point := a.lerp(b,clampf((float(sample)+random.randf_range(.09,.54))*.60/a.distance_to(b),0.0,1.0))
				point += outward*random.randf_range(.60,2.85)
				var approach := Geometry2D.get_closest_point_to_segment(point,Vector2(low.x,low.z),Vector2(high.x,high.z))
				if point.distance_to(approach)<Plan.MOON_STAIR_HALF_WIDTH+.64: continue
				var site := origin+point
				var y: float = world.Geo.floor_at(site)
				if y<water-.5 or y>water+2.02: continue
				var size := random.randf_range(.21,.52)
				var frame := Basis(Vector3.UP,random.randf_range(0.0,TAU)).scaled(Vector3(size,size*.86,size*.87))
				rocks.append(Transform3D(frame,Vector3(point.x,y-.14,point.y)))
	Kit._batch(world,root,ShoreStone,"WeatheredStonesAtTheWaterline",rocks,185.0)
	var streambed := root.get_node_or_null("WeatheredStonesAtTheWaterline") as MultiMeshInstance3D
	if streambed != null:
		streambed.material_override = world.Highlands._weathered_stone(Color("8798a1"),.36)


static func _merge_approach(world,root: Node3D,origin: Vector2,rows: Array,edge: PackedVector3Array,
	inner: PackedVector2Array,paint: ShaderMaterial,title: String,garden: PackedVector2Array,stair: PackedVector3Array,
	bridge_seam: PackedVector3Array,bridge_width: float) -> void:
	var apron := PackedVector2Array()
	for point in edge:
		apron.append(Vector2(point.x,point.z))
	apron.append_array(inner)
	var route := PackedVector2Array()
	for row: Array in rows:
		route.append(Vector2(row[0],row[1]))
	var seam := bridge_seam[0]
	var reach := seam-bridge_seam[1]
	var exit_axis := Vector2(reach.x,reach.z).normalized()
	var foot := Vector2(seam.x,seam.z)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in route.size():
		var axis := route[maxi(i-1,0)].direction_to(route[mini(i+1,route.size()-1)])
		var side := axis.orthogonal()*2.85
		if route[i].is_equal_approx(foot):
			var normal := exit_axis.orthogonal()*bridge_width
			side = normal if axis.dot(exit_axis)>0.0 else -normal
		left.append(route[i]+side)
		right.append(route[i]-side)
	right.reverse()
	left.append_array(right)
	var joined := Geometry2D.merge_polygons(left,apron)
	var landing := Vector3.INF
	if stair.size()>1:
		joined = _stair_opening(joined,stair)
		landing = stair[0]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cell := float(world.Geo.CELL)
	var empty := PackedVector2Array()
	var garden_area := Rect2()
	if not garden.is_empty():
		garden_area.position = garden[0]
		for point: Vector2 in garden:
			garden_area = garden_area.expand(point)
	for polygon in joined:
		# Clip along the same cell diagonals as the walking collision heightfield.
		var area := Rect2(polygon[0]+origin,Vector2.ZERO)
		var outline := PackedVector2Array()
		for point in polygon:
			outline.append(point+origin)
			area = area.expand(point+origin)
		for z in range(floori(area.position.y/cell),ceili(area.end.y/cell)):
			for x in range(floori(area.position.x/cell),ceili(area.end.x/cell)):
				var a := Vector2(x,z)*cell
				var b := a+Vector2(cell,0)
				var c := a+Vector2(0,cell)
				var d := a+Vector2.ONE*cell
				var opening := garden if garden_area.intersects(Rect2(a,Vector2.ONE*cell)) else empty
				var triangles := [PackedVector2Array([a,b,c]),PackedVector2Array([b,d,c])]
				for triangle: PackedVector2Array in triangles:
					for piece: PackedVector2Array in Geometry2D.intersect_polygons(outline,triangle):
						var visible := [piece] if opening.is_empty() else Geometry2D.clip_polygons(piece,opening)
						for surface: PackedVector2Array in visible:
							_add_paving(world,tool,origin,surface,edge,landing,seam,exit_axis,bridge_width)
	tool.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.name = title
	mesh.mesh = tool.commit()
	mesh.material_override = paint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)
	var body := StaticBody3D.new()
	body.name = title+"Collision"
	var collision := CollisionShape3D.new()
	collision.shape = mesh.mesh.create_trimesh_shape()
	body.add_child(collision)
	root.add_child(body)


static func _stair_opening(polygons: Array[PackedVector2Array],stair: PackedVector3Array) -> Array[PackedVector2Array]:
	var a := Vector2(stair[0].x,stair[0].z)
	var b := Vector2(stair[-1].x,stair[-1].z)
	var side := a.direction_to(b).orthogonal()*(Plan.MOON_STAIR_HALF_WIDTH-.01)
	var opening := PackedVector2Array([a+side,b+side,b-side,a-side])
	var joined: Array[PackedVector2Array] = []
	for polygon in polygons:
		joined.append_array(Geometry2D.clip_polygons(polygon,opening))
	return joined


static func _add_paving(world,tool: SurfaceTool,origin: Vector2,piece: PackedVector2Array,
	edge: PackedVector3Array,landing: Vector3,bridge_end: Vector3,exit_axis: Vector2,bridge_width: float) -> void:
	var indices := Geometry2D.triangulate_polygon(piece)
	for i in range(0,indices.size(),3):
		var a: Vector2 = piece[indices[i]]
		var b: Vector2 = piece[indices[i+1]]
		var c: Vector2 = piece[indices[i+2]]
		var clockwise := (b-a).cross(c-a)<0.0
		for p: Vector2 in [a,c,b] if clockwise else [a,b,c]:
			var local := p-origin
			var height: float = _quay_surface(local,world.Geo.floor_at(p),edge)
			if landing.is_finite():
				var distance := local.distance_to(Vector2(landing.x,landing.z))
				height = maxf(height,lerpf(landing.y,height,smoothstep(.75,3.86,distance)))
			var offset := local-Vector2(bridge_end.x,bridge_end.z)
			var outbound := offset.dot(exit_axis)
			var width := absf(offset.cross(exit_axis))
			var join := (1.0-smoothstep(bridge_width+.02,bridge_width+1.72,width))
			join *= smoothstep(-2.30,-.26,outbound)*(1.0-smoothstep(.36,4.4,outbound))
			var approach_height := bridge_end.y-PAVING_LIFT-clampf(outbound,0.0,2.05)*.085
			height = lerpf(height,approach_height,join)
			tool.add_vertex(Vector3(local.x,height+PAVING_LIFT,local.y))


static func _quay_surface(at: Vector2,ground: float,edge: PackedVector3Array) -> float:
	if at.y < edge[0].z-2.1 or at.y > edge[-1].z+1.25: return ground
	var closest := INF
	var rise := ground
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		var point := Geometry2D.get_closest_point_to_segment(at,Vector2(a.x,a.z),Vector2(b.x,b.z))
		var distance := at.distance_squared_to(point)
		if distance>=closest: continue
		closest = distance
		rise = lerpf(a.y,b.y,(point.y-a.z)/(b.z-a.z))
	return maxf(ground,lerpf(rise,ground,smoothstep(1.4,6.20,sqrt(closest))))


static func _wall(world,root: Node3D,origin: Vector2,edge: PackedVector3Array,water: float,
	paint: ShaderMaterial,inland: float,steps_at := INF) -> void:
	var courses: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var backing := SurfaceTool.new()
	backing.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for i in range(1,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		var flat := Vector2(b.x-a.x,b.z-a.z)
		var segments := ceili(flat.length()/1.06)
		var spacing := flat.length()/segments
		var yaw := atan2(-flat.y,flat.x)
		var outward := Vector3(flat.normalized().y,0,-flat.normalized().x)*-inland
		for j in segments:
			var first := a.lerp(b,float(j)/segments)
			var last := a.lerp(b,float(j+1)/segments)
			var p := first.lerp(last,.5)
			if absf(p.z-steps_at)<1.10: continue
			var at := origin+Vector2(p.x,p.z)
			var top := _wall_top(world,origin,p,inland)
			var lower := water-.36
			var height := top-lower
			var rows := maxi(2,ceili(height/.446))
			var rise := height/rows
			var axis := Basis(Vector3.UP,yaw)
			for row in rows:
				var width := .61+.038*cos(float(row+i)*2.10)
				var center := Vector3(p.x,lower+(row+.50)*rise,p.z)
				courses.append(Transform3D(axis.scaled(Vector3(spacing+.028,rise-.009,width)),center))
			var cap := Vector3(p.x,top+.045,p.z)
			caps.append(Transform3D(axis.scaled(Vector3(spacing+.022,1,1)),cap))
			_wall_backing(backing,first,last,_wall_top(world,origin,first,inland),
				_wall_top(world,origin,last,inland),lower,outward)
			var body: StaticBody3D = world.solid(root,Vector3(p.x,lower+height*.5+.12,p.z),
				Vector3(spacing+.07,height+.24,.67))
			body.rotation.y = yaw
			if count%7==3 and p.z>(6.0 if inland<0.0 else 3.5):
				posts.append(Transform3D(Basis(Vector3.UP,yaw+.33),cap+Vector3.UP*.06))
			var bed := at+Vector2(inland*.57,0)
			var scale := .47+.24*absf(sin(float(count)*2.15))
			var local := bed-origin
			var turf := Vector3(local.x,_quay_surface(local,world.Geo.floor_at(bed),edge)-.009,local.y)
			flowers.append(Transform3D(Basis(Vector3.UP,count*1.53).scaled(Vector3.ONE*scale),turf))
			count += 1
	var side := "West" if inland<0.0 else "East"
	backing.generate_normals()
	var core := MeshInstance3D.new()
	core.name = side+"ContinuousQuayMasonry"
	core.mesh = backing.commit()
	core.material_override = paint
	root.add_child(core)
	world.Field.batch_mesh(root,side+"QuayRetainingAshlar",BoxMesh.new(),courses,235.0,paint)
	Kit._batch(world,root,Coping,side+"RoundedQuayCoping",caps,230.0,true)
	Kit._batch(world,root,Mooring,side+"HempMooringPosts",posts,182.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,1,122.0)


static func _wall_top(world,origin: Vector2,point: Vector3,inland: float) -> float:
	var foot: float = world.Geo.floor_at(origin+Vector2(point.x+inland*.31,point.z))
	return maxf(foot,point.y)+.17


static func _wall_backing(tool: SurfaceTool,first: Vector3,last: Vector3,first_y: float,last_y: float,
	lower: float,outward: Vector3,half_width := .237) -> void:
	var a := Vector3(first.x,first_y-.06,first.z)
	var b := Vector3(last.x,last_y-.06,last.z)
	var c := Vector3(first.x,lower,first.z)
	var d := Vector3(last.x,lower,last.z)
	var outside := outward*half_width
	var inside := -outside
	var direction := last-first
	if outward.dot(Vector3(direction.z,0,-direction.x))>=0.0:
		Kit._quad(tool,a+outside,c+outside,b+outside,d+outside)
		Kit._quad(tool,c+inside,a+inside,d+inside,b+inside)
		Kit._quad(tool,a+inside,a+outside,b+inside,b+outside)
	else:
		Kit._quad(tool,c+outside,a+outside,d+outside,b+outside)
		Kit._quad(tool,a+inside,c+inside,b+inside,d+inside)
		Kit._quad(tool,a+outside,a+inside,b+outside,b+inside)


static func _east_stair(world,root: Node3D,origin: Vector2,grade: PackedVector3Array,water: float,
	paint: ShaderMaterial) -> void:
	var high := grade[0]
	var low := grade[-1]
	# Carry the walking surface over the thin edge of the elevated landing.
	high.y = maxf(high.y,world.Geo.floor_at(origin+Vector2(high.x,high.z)))+PAVING_LIFT+.013
	var across := Vector3(-.06,0,-1).normalized()
	var width := Plan.MOON_STAIR_HALF_WIDTH*2.0
	var count := 12
	var treads: Array[Transform3D] = []
	var yaw := atan2(high.z-low.z,low.x-high.x)
	var foundation := minf(water-.17,world.Geo.floor_at(origin+Vector2(low.x,low.z))-.55)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plinth := SurfaceTool.new()
	plinth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var a := high.lerp(low,float(i)/count)
		var b := high.lerp(low,float(i+1)/count)
		var foot := (a+b)*.5
		var height: float = maxf(a.y,world.Geo.floor_at(origin+Vector2(foot.x,foot.z))+.052)
		var top := Vector3(foot.x,height-.14,foot.z)
		var step_depth := Vector2(b.x-a.x,b.z-a.z).length()
		treads.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(step_depth+.018,.28,width)),top))
		var left := across*width*.5
		Kit._quad(tool,a+left,a-left,b+left,b-left)
		_wall_backing(plinth,a,b,a.y,b.y,foundation,across,width*.489)
	plinth.generate_normals()
	var foundation_mesh := MeshInstance3D.new()
	foundation_mesh.name = "SolidStoneUnderTheEastStairs"
	foundation_mesh.mesh = plinth.commit()
	foundation_mesh.material_override = paint
	root.add_child(foundation_mesh)
	var projection := Vector3(low.x-high.x,0,low.z-high.z).normalized()*Plan.MOON_LANDING_EXTENSION
	var land := low+projection
	var side := across*width*.5
	Kit._quad(tool,low+side,low-side,land+side,land-side)
	var landing_depth := low.y-foundation+.18
	var landing := Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(2.0,landing_depth,width)),
		low+projection*.49-Vector3.UP*(landing_depth*.50+.013))
	var landing_deck: Array[Transform3D] = [landing]
	world.Field.batch_mesh(root,"StoneLandingAtTheWaterline",BoxMesh.new(),landing_deck,165.0,paint)
	world.Field.batch_mesh(root,"EastCanalStoneSteps",BoxMesh.new(),treads,165.0,paint)
	Walkway._walkable(root,tool,"EastStairWalkingSurface")
