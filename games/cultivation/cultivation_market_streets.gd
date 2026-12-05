extends RefCounted
## Survey coordinates shared by street construction, routing and the asset browser.
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Way := Atlas.Huawu
const GATE := Vector2(-24,0)
const LOOP := [GATE,Vector2(-7,0),Vector2(5,0),Vector2(15,0),Vector2(15,16),Vector2(-24,16),GATE]
const INN := Vector2(357,-117)
const WINDOWSILL := INN+Vector2(4.4,1.4)
const UNLOAD := Vector2(985,-101)
const SPAN := Vector2(11,8)

static func rooms(id: String) -> Array:
	match id:
		Way.CITY: return [{"use":"ledger","point":Way.LEDGER+Vector2(0,2),"yaw":PI,"title":"星渡木行"}]
		Way.VILLAGE: return [{"use":"dye","point":Way.DYE+Vector2(0,-2),"yaw":0.0,"title":"绯蓼染坊"},
			{"use":"inn","point":INN,"yaw":0.0,"title":"望桥客栈"}]
	return []

static func occupied(id: String, center: Vector2, yard: Rect2) -> bool:
	for room: Dictionary in rooms(id):
		if yard.intersects(Rect2(Vector2(room.point)-SPAN*.5,SPAN).grow(1.6)): return true
	if id==Way.CITY:
		if yard.has_point(UNLOAD): return true
		for i in range(1,LOOP.size()):
			var a: Vector2 = center+LOOP[i-1]
			var b: Vector2 = center+LOOP[i]
			if yard.intersects(Rect2(a,Vector2.ZERO).expand(b).grow(1.7)): return true
	return false

static func tracks(region: Dictionary) -> Array:
	var center: Vector2 = region.point
	if region.id==Way.CITY:
		var ring := PackedVector2Array()
		for p: Vector2 in LOOP: ring.append(center+p)
		return [ring,PackedVector2Array([center+Vector2(5,0),Way.LEDGER]),PackedVector2Array([center+Vector2(15,5),UNLOAD])]
	if region.id==Way.VILLAGE:
		return [PackedVector2Array([Way.DYE+Vector2(0,1),Way.DYE+Vector2(0,4),center+Vector2(-5,3),center,Way.WEST]),
			PackedVector2Array([INN+Vector2(0,4.1),INN+Vector2(0,7),Vector2(INN.x+3,center.y)])]
	return []

static func lay(parent: Node3D,region: Dictionary) -> void:
	var routes := tracks(region)
	if routes.is_empty(): return
	var stone: bool = region.id==Way.CITY
	var unit := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .98
	unit.material = mat
	var cells: Array[Transform3D] = []
	var colors := PackedColorArray()
	for route: PackedVector2Array in routes:
		for seg in range(1,route.size()):
			var a := route[seg-1]
			var b := route[seg]
			var axis := a.direction_to(b)
			var side := axis.orthogonal()
			var width := 3.7 if stone and seg<=3 and route.size()>4 else 2.45
			var count := maxi(1,ceili(a.distance_to(b)/.95))
			var step := a.distance_to(b)/count
			var bands := 4 if stone else 3
			for i in count:
				for j in bands:
					var from := maxf(0,i-(.36 if stone and j%2==1 else 0.0))
					var to := float(count) if i==count-1 else i+1.0-(.36 if stone and j%2==1 else 0.0)
					var p := a+axis*((to+from)*step*.5)+side*((j+.5)/bands-.5)*width
					var floor_y := Atlas.height(p)
					var along := (Atlas.height(p+axis*.25)-Atlas.height(p-axis*.25))*2
					var across := (Atlas.height(p+side*.25)-Atlas.height(p-side*.25))*2
					var right := Vector3(side.x,across,side.y)
					var forward := Vector3(axis.x,along,axis.y)
					var frame := Basis(right,Vector3.UP,forward)
					var local: Vector2 = p-region.point
					cells.append(Transform3D(frame.scaled_local(Vector3(width/bands-(.035 if stone else -.015),.10,(to-from)*step-(.035 if stone else -.018))),Vector3(local.x,floor_y+.021,local.y)))
					var tint := Color("b8af9c").lerp(Color("c7bfac"),fposmod(i*.317+j*.827,.87)) if stone else [Color("b59870"),Color("bea17a"),Color("b29771")][j] as Color
					colors.append(tint.srgb_to_linear())
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = unit
	batch.instance_count = cells.size()
	for i in cells.size():
		batch.set_instance_transform(i,cells[i])
		batch.set_instance_color(i,colors[i])
	var view := MultiMeshInstance3D.new()
	view.name = "MarketStreet" if stone else "CartRuts"
	view.multimesh = batch
	parent.add_child(view)
