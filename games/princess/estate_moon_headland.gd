extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const SourceLedge := preload("res://games/princess/assets/atlas_moon_fall_source_ledge.glb")
const CrownStone := preload("res://games/princess/assets/estate_crescent_limestone.gdshader")
const StoneGrain := preload("res://games/cultivation/assets/yunling_limestone.webp")
const Limestone := preload("res://games/princess/assets/lakeside_limestone.glb")
const Current := preload("res://games/princess/assets/estate_river_current.gdshader")
const Cascade := preload("res://games/princess/assets/estate_moon_cascade.gdshader")
const Mist := preload("res://games/princess/assets/estate_moon_spray.gdshader")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")


static func build(world,root: Node3D,origin: Vector2,layout: Dictionary) -> void:
	var ridge: Array = layout.lookout
	var at := origin+Vector2(ridge[0],ridge[1])
	world.stream.ground_material.set_shader_parameter("moon_bluffs",Vector4(at.x,at.y,ridge[2],ridge[3]))
	var limestone := ShaderMaterial.new()
	limestone.shader = CrownStone
	limestone.set_shader_parameter("limestone",StoneGrain)
	_source_ledge(world,root,origin,layout.fall,limestone)
	_forest(world,root,origin,layout)
	_limestone_fragments(world,root,origin)
	_water(world,root,origin,layout)


static func _source_ledge(world,root: Node3D,origin: Vector2,rows: Array,paint: ShaderMaterial) -> void:
	var upper := _flow_point(rows,1)
	var drop := _flow_point(rows,2)
	var face := drop.direction_to(upper)
	var at := drop.lerp(upper,.79)+Vector3(origin.x,-1.70,origin.y)
	var formation: Node3D = world.Landmark.place(root,SourceLedge,at,atan2(-face.z,face.x))
	formation.name = "LimestoneSillBelowTheSpring"
	var pieces := formation.find_children("*","MeshInstance3D",true,false)
	if formation is MeshInstance3D: pieces.append(formation)
	for part: MeshInstance3D in pieces:
		part.visibility_range_end = 710.0
		var cliff := false
		for i in part.mesh.get_surface_count():
			if part.get_active_material(i).resource_name.begins_with("Weathered crescent slate"):
				part.set_surface_override_material(i,paint)
				cliff = true
		if cliff: part.create_trimesh_collision()


static func _forest(world,root: Node3D,origin: Vector2,layout: Dictionary) -> void:
	var trees := Node3D.new()
	trees.name = "WoodedRidgeTerraces"
	trees.position = Vector3(origin.x,0,origin.y)
	root.add_child(trees)
	var occupied := {}
	var sunward: Array[Transform3D] = []
	var valley: Array[Transform3D] = []
	var ridges: Array[Transform3D] = []
	var undergrowth: Array[Transform3D] = []
	var pines: Array[Transform3D] = []
	var random := RandomNumberGenerator.new()
	random.seed = 47379
	for band: Array in layout.woodland_belts:
		var center := Vector2(band[0],band[1])
		var spread := Vector2(band[2],band[3])
		var samples := int(band[4])
		var stature := float(band[5])
		var phase := random.randf()*TAU
		for i in samples:
			var turn := phase+float(i)*2.39996323+random.randf_range(-.19,.19)
			var radius := sqrt((float(i)+.42)/samples)*(.87+.18*sin(turn*3.0+phase))
			var local := center+Vector2.from_angle(turn)*spread*radius
			var index := Vector2i((local/2.38).floor())
			if occupied.has(index) or _stream_margin(local,layout.fall): continue
			var at := origin+local
			if Plan.in_moon_windows(at): continue
			var y: float = world.Geo.floor_at(at)
			var slope: float = world.Geo.floor_normal(at).y
			if y<5.3 or slope<.69 or Plan.Atlas.water_kind(at)!=Plan.Atlas.WATER_NONE:
				continue
			occupied[index] = true
			var size := random.randf_range(.57,1.29)*stature
			var proportions := Vector3(random.randf_range(.87,1.16),random.randf_range(.91,1.23),random.randf_range(.83,1.12))
			var frame := Basis(Vector3.UP,turn).scaled_local(proportions*size)
			var placement := Transform3D(frame,Vector3(local.x,y-.07,local.y))
			if stature<.48:
				placement.basis = placement.basis.scaled_local(Vector3(1.65,.57,1.49))
				undergrowth.append(placement)
				continue
			if slope<.82 or _gully_margin(local,layout.plunge_gully):
				placement.basis = placement.basis.scaled_local(Vector3(.48,.30,.52))
				undergrowth.append(placement)
				continue
			if stature>=.80 and local.x<47.0 and local.y<3.6:
				sunward.append(placement)
			elif stature>=.80:
				valley.append(placement)
			elif random.randf()<.23:
				pines.append(placement)
			else:
				ridges.append(placement)
			if i%3==0:
				var patch := local+Vector2.from_angle(turn+1.7)*1.62
				var patch_world := origin+patch
				if _stream_margin(patch,layout.fall) or Plan.in_moon_windows(patch_world) or Plan.Atlas.water_kind(patch_world)!=Plan.Atlas.WATER_NONE:
					continue
				var foot: float = world.Geo.floor_at(patch_world)
				var shrub := Basis(Vector3.UP,-turn).scaled_local(Vector3(.38,.29,.39)*size)
				undergrowth.append(Transform3D(shrub,Vector3(patch.x,foot-.10,patch.y)))
	_forest_mesh(world,trees,"SunwardTreesNearTheBridge",world.Field.Model.BROADLEAF,2,sunward,Vector3(.94,1.14,.83),.12,510.0)
	_forest_mesh(world,trees,"ValleyBroadleafGroves",world.Field.Model.BROADLEAF,2,valley,Vector3(.80,1.02,1.02),.09,510.0)
	_forest_mesh(world,trees,"OaksAlongTheRockShelves",world.Field.Model.BROADLEAF,1,ridges,Vector3(.76,.98,1.15),.14,570.0)
	_forest_mesh(world,trees,"CrescentPines",world.Field.Model.PINE,2,pines,Vector3(.84,1.05,1.14),.13,610.0)
	_forest_mesh(world,trees,"RootsAndScrubBetweenTheCliffs",world.Field.Model.BROADLEAF,0,undergrowth,Vector3(.91,1.11,.97),.08,420.0)


static func _forest_mesh(world,root: Node3D,title: String,kind: int,variation: int,
	placements: Array[Transform3D],tint: Vector3,scattered_light: float,reach: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = world.Field.TREE_SHADER
	material.set_shader_parameter("canopy_tint",tint)
	material.set_shader_parameter("canopy_fill",scattered_light)
	world.Field.batch_mesh(root,title,world.Field.mesh(kind,variation),placements,reach,material)

static func _stream_margin(at: Vector2,rows: Array) -> bool:
	for i in range(1,rows.size()):
		var a := Vector2(rows[i-1][0],rows[i-1][1])
		var b := Vector2(rows[i][0],rows[i][1])
		var margin := maxf(float(rows[i-1][3]),float(rows[i][3]))*.5+1.72
		if Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at)<margin*margin:
			return true
	return false


static func _gully_margin(at: Vector2,sections: Array) -> bool:
	for i in range(1,sections.size()):
		var first: Array = sections[i-1]
		var last: Array = sections[i]
		var a := Vector2(first[0],first[1])
		var b := Vector2(last[0],last[1])
		var reach := maxf(first[3],last[3])*.92+1.21
		if Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at)<reach*reach:
			return true
	return false


static func _limestone_fragments(world,root: Node3D,origin: Vector2) -> void:
	var stone: Array[Transform3D] = []
	for site: Vector4 in [Vector4(102.79,16.30,1.05,1.18),Vector4(105.62,21.80,.74,.92),
		Vector4(98.46,16.86,-.15,1.16),Vector4(96.78,24.67,.81,1.20),Vector4(89.40,18.66,.66,.94),
		Vector4(89.71,27.87,1.16,1.04),Vector4(88.57,31.25,.74,.96),Vector4(86.06,19.67,-.11,.91),
		Vector4(77.65,23.94,1.12,.74),Vector4(75.74,27.37,.88,1.18)]:
		var at := origin+Vector2(site.x,site.y)
		var y: float = world.Geo.floor_at(at)
		var frame := Basis(Vector3.UP,site.z).scaled(Vector3(.83,.92,1.14)*site.w)
		stone.append(Transform3D(frame,Vector3(at.x,y-.46,at.y)))
	Kit._batch(world,root,Limestone,"FracturedStoneByTheCascade",stone,535.0)
	var fragments := root.get_node("FracturedStoneByTheCascade") as MultiMeshInstance3D
	fragments.material_override = world.Highlands._weathered_stone(Color("7b8c97"),.49)


static func _water(world,root: Node3D,origin: Vector2,layout: Dictionary) -> void:
	var rows: Array = layout.fall
	var basin: Array = layout.plunge_pool
	var material := ShaderMaterial.new()
	material.shader = Cascade
	world.lighting.register_water_material(material)
	_place_water_mesh(root,origin,_cascade_surface(world,origin,rows,float(basin[4])),material,"WhitewaterBelowTheRidge",710.0)
	var crest: Array = layout.spring_pool
	world.stream.atlas_water.set_shader_parameter("moon_headwaters",
		Vector4(origin.x+basin[0]-14.0,origin.y+crest[1]-10.0,origin.x+crest[0]+11.0,origin.y+basin[1]+13.0))
	var surface_foam := ShaderMaterial.new()
	surface_foam.shader = Current
	Plan.Atlas.bind_water_field(surface_foam)
	world.lighting.register_water_material(surface_foam)
	_foam(root,origin,basin,surface_foam)
	_mist(world,root,origin,rows[5],Vector2(11.4,4.9),.18,.30,1.8)
	_mist(world,root,origin,rows[7],Vector2(15.1,6.4),-.20,.48,6.5)
	_mist(world,root,origin,[basin[0]-4.6,basin[1]-.90,basin[4]-.36],Vector2(19.3,5.82),.27,.33,2.4)
	_mist(world,root,origin,[basin[0]-7.9,basin[1]-.30,basin[4]-.52],Vector2(46.0,8.4),.37,.42,3.2,1.0)
	_mist(world,root,origin,[basin[0]-11.8,basin[1]-.70,basin[4]-2.6],Vector2(35.0,6.3),-.55,.31,5.9,1.0)


static func _cascade_surface(world,origin: Vector2,rows: Array,plunge_level: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := 0.0
	for j in range(1,rows.size()):
		var first: Array = rows[j-1]
		var last: Array = rows[j]
		var a := _flow_point(rows,j-1)
		var b := _flow_point(rows,j)
		var prior := _flow_point(rows,maxi(j-2,0))
		var next := _flow_point(rows,mini(j+1,rows.size()-1))
		var distance := a.distance_to(b)
		var start_side := _flow_side(rows,j-1)
		var end_side := _flow_side(rows,j)
		var pitch_start := absf(prior.direction_to(b).y)
		var pitch_end := absf(a.direction_to(next).y)
		var sections := maxi(3,ceili(distance/.48))
		for i in sections:
			for column in 12:
				for corner: int in [0,1,2,1,3,2]:
					var u := float(column+corner%2)/12.0
					var v := float(i+(corner>>1))/sections
					var p := a.cubic_interpolate(b,prior,next,v)
					var travelled := length+distance*v
					var width := lerpf(first[3],last[3],v)*(.985+.033*sin(travelled*.41))
					var roll := (sin(travelled*.28+u*7.0)*.13+sin(u*13.0+travelled*.39)*.08)*sin(u*PI)
					var outward := start_side.lerp(end_side,v).normalized()*((u-.5)*width+roll)
					var sample := Vector2(p.x,p.z)+outward
					var floor: float = world.Geo.floor_at(origin+sample)
					var height := maxf(clampf(p.y,b.y,a.y),floor+.122)+roll*.42
					tool.set_uv(Vector2(u,travelled/53.0))
					var submerging := 1.0-smoothstep(plunge_level+.20,plunge_level+2.33,p.y)
					tool.set_uv2(Vector2(lerpf(pitch_start,pitch_end,v),submerging))
					tool.add_vertex(Vector3(sample.x,height,sample.y))
		length += distance
	return tool.commit()


static func _flow_point(rows: Array,i: int) -> Vector3:
	var row: Array = rows[i]
	return Vector3(row[0],row[2],row[1])


static func _flow_side(rows: Array,i: int) -> Vector2:
	var a: Array = rows[maxi(i-1,0)]
	var b: Array = rows[mini(i+1,rows.size()-1)]
	return Vector2(b[0]-a[0],b[1]-a[1]).normalized().orthogonal()


static func _foam(root: Node3D,origin: Vector2,pool: Array,paint: ShaderMaterial) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for col in 5:
			for corner: int in [0,1,2,1,3,2]:
				var uv := Vector2(float(col+corner%2),float(row+(corner>>1)))/5.0
				var point := Vector2(pool[0]+1.6,pool[1]-.64)+(uv-Vector2.ONE*.5)*Vector2(pool[2],pool[3]*1.69)
				tool.set_uv(uv)
				tool.set_uv2(Vector2.ZERO)
				tool.add_vertex(Vector3(point.x,pool[4]+.071,point.y))
	_place_water_mesh(root,origin,tool.commit(),paint,"WaterfallPlungePoolFoam",630.0)


static func _mist(world,root: Node3D,origin: Vector2,fall: Array,size: Vector2,yaw: float,density: float,seed: float,
	haze := 0.0) -> void:
	var plane := QuadMesh.new()
	plane.size = size
	var mist := MeshInstance3D.new()
	mist.name = "HazeAcrossThePlungeGully" if haze>0.0 else "DriftingWaterfallSpray"
	mist.position = Vector3(origin.x+fall[0]-.59,fall[2]+size.y*.26,origin.y+fall[1])
	mist.rotation.y = -PI*.5+yaw
	mist.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = Mist
	material.set_shader_parameter("density",density)
	material.set_shader_parameter("plume_phase",seed)
	material.set_shader_parameter("drift_haze",haze)
	mist.material_override = material
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.visibility_range_end = 480.0
	root.add_child(mist,true)
	world.lighting.register_water_material(material)


static func _place_water_mesh(root: Node3D,origin: Vector2,mesh: Mesh,material: Material,
	title: String,reach: float) -> void:
	var view := MeshInstance3D.new()
	view.name = title
	view.mesh = mesh
	view.position = Vector3(origin.x,0,origin.y)
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = reach
	root.add_child(view)
