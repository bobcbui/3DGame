extends Node3D

const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Field := preload("res://games/cultivation/cultivation_field_models.gd")
const Landmark := preload("res://scripts/landmark.gd")
const Houses := preload("res://games/cultivation/cultivation_houses.gd")
const Lanes := preload("res://games/cultivation/cultivation_house_lanes.gd")
const Streets := Houses.Streets
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
const Annex := preload("res://games/cultivation/cultivation_house_annex.gd")
const RidgeView := preload("res://games/cultivation/cultivation_ridge_view.gd")
const WaterView := preload("res://games/cultivation/cultivation_waterworks_view.gd")
var water_nodes: Dictionary
var water_gate:=0
var water_restored:=false
var water_door_open:=false

func sync_water(level: int,restored: bool,door_open: bool) -> void:
	water_door_open=door_open
	water_gate=level
	water_restored=restored
	for id in water_nodes.keys():
		var node=water_nodes[id]
		if is_instance_valid(node) and node.is_inside_tree(): node.sync(level,restored,door_open)
		else: water_nodes.erase(id)
	var dye=market_rooms.get("dye")
	if is_instance_valid(dye) and is_instance_valid(dye.drying_rack): dye.drying_rack.visible=not restored

var ridge_nodes := {}
var ridge_flags := {}
var market_rooms := {}

func sync_ridge(flags: Dictionary) -> void:
	ridge_flags=flags
	for id in ridge_nodes.keys():
		var node = ridge_nodes[id]
		if is_instance_valid(node) and node.is_inside_tree(): node.refresh(flags)
		else: ridge_nodes.erase(id)
	_sync_balcony()

func _sync_balcony() -> void:
	var inn = market_rooms.get("inn")
	if is_instance_valid(inn) and is_instance_valid(inn.balcony_gate):
		var closed:=not ridge_flags.has("terrace")
		inn.balcony_gate.visible=closed
		inn.balcony_gate_shape.set_deferred("disabled",not closed)

const Freight := preload("res://games/cultivation/cultivation_timber_freight.gd")
var freight: Freight
var timber_delivered := false

func freight_tick(age: float, player_at: Vector2, delta: float) -> void:
	if not bridge_open: return
	var state := Freight.pose(age)
	timber_delivered = state.delivered
	var office = market_rooms.get("ledger")
	if is_instance_valid(office):
		var fraction := clampf((age-Freight.outbound_time())/Freight.STOP,0,1)
		office.stock.visible = fraction>0
		for i in office.stock.get_child_count():
			office.stock.get_child(i).visible = i < ceili(fraction*office.stock.get_child_count())
	var pos: Vector3 = state.point
	var near_cart := player_at.distance_squared_to(Vector2(pos.x,pos.z))<100.0*100.0
	if near_cart and not is_instance_valid(freight):
		freight=Freight.new()
		add_child(freight)
	if is_instance_valid(freight):
		freight.visible=near_cart
		if near_cart: freight.update_pose(state,delta)
const GATE := preload("res://games/cultivation/assets/models/qinglan_gate.glb")
const STELE := preload("res://games/cultivation/assets/models/yunling_stele.glb")
const LAMP := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
const SILK := preload("res://games/cultivation/assets/models/sect_silk_rack.glb")
var chunks := {}
var pending: Array[Vector2i] = []
var last := Vector2i(-100, -100)
const Landmarks := preload("res://games/cultivation/cultivation_frontier_landmarks.gd")
var bridge_open := false
var bridge_node: Node3D
var rain_bank: Node3D
var night_boats := {}
var gatherables := {}
var harvest_times := {}
var last_stock_second := -1

func sync_bridge(open: bool) -> void:
	if bridge_open != open:
		bridge_open = open
		if is_instance_valid(bridge_node) and bridge_node.is_inside_tree():
			bridge_node.rebuild_bridge(open)

func register_gatherable(id: String,node: Node3D) -> void:
	gatherables[id]=node
	node.visible = int(harvest_times.get(id,0)) <= int(Time.get_unix_time_from_system())

func sync_stock(times: Dictionary) -> void:
	harvest_times=times
	last_stock_second=-1
	_refresh_stock()

func _refresh_stock() -> void:
	var now := int(Time.get_unix_time_from_system())
	if now==last_stock_second:
		return
	last_stock_second=now
	for id: String in gatherables.keys():
		var item = gatherables[id]
		if is_instance_valid(item):
			item.visible=int(harvest_times.get(id,0))<=now
		else:
			gatherables.erase(id)

const GroundPaint := preload("res://games/cultivation/assets/meadow_ground.tres")
const Elm := preload("res://games/cultivation/assets/models/meadow_elm.glb")
var ridge_material := GroundPaint.duplicate() as ShaderMaterial
var ground_material := GroundPaint.duplicate() as ShaderMaterial
var _finishes := {}
var sea_material := ShaderMaterial.new()
var horizon_paint := GroundPaint.duplicate() as ShaderMaterial
var horizons := {}
var horizon_queue: Array[Vector2i] = []
var horizon_cell := Vector2i(-1,-1)

func _ready() -> void:
	ridge_material.set_shader_parameter("frontier_trails",true)
	ridge_material.set_shader_parameter("frontier_crags",true)
	ground_material.set_shader_parameter("frontier_trails", true)
	horizon_paint.set_shader_parameter("frontier_horizon", true)
	sea_material.shader = preload("res://games/cultivation/assets/frontier_water.gdshader")

func follow(p: Vector2, landing := false) -> void:
	_refresh_stock()
	var at := Vector2i(((p - Atlas.BOUNDS.position) / Atlas.CHUNK).floor())
	_stream_horizon(p)
	if at != last:
		last = at
		var near_start := Atlas.BOUNDS.position + Vector2(at - Vector2i(2,2)) * Atlas.CHUNK
		horizon_paint.set_shader_parameter("near_frontier", Vector4(near_start.x,near_start.y,Atlas.CHUNK.x*5,Atlas.CHUNK.y*5))
		var needed := {}
		pending.clear()
		for radius in 3:
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if maxi(absi(x), absi(y)) != radius:
						continue
					var key := at + Vector2i(x,y)
					if key.x < 0 or key.y < 0 or key.x >= 40 or key.y >= 40 or (key.x < 4 and key.y < 4):
						continue
					needed[key] = true
					if not chunks.has(key):
						pending.append(key)
		for key: Vector2i in chunks.keys():
			if not needed.has(key):
				var old: Node3D = chunks[key]
				remove_child(old)
				old.queue_free()
				chunks.erase(key)
	for index in (9 if landing else 1):
		if pending.is_empty():
			break
		var key: Vector2i = pending.pop_front()
		chunks[key] = _chunk(key)

func _stream_horizon(p: Vector2) -> void:
	var at := Atlas.cell_at(p)
	if at != horizon_cell:
		horizon_cell = at
		horizon_queue.clear()
		var needed := {}
		if at != Vector2i.ZERO:
			for y in range(maxi(0,at.y-1),mini(9,at.y+1)+1):
				for x in range(maxi(0,at.x-1),mini(9,at.x+1)+1):
					var key := Vector2i(x,y)
					if key == Vector2i.ZERO:
						continue
					needed[key] = true
					if not horizons.has(key):
						horizon_queue.append(key)
		for key: Vector2i in horizons.keys():
			if not needed.has(key):
				var old: MeshInstance3D = horizons[key]
				remove_child(old)
				old.queue_free()
				horizons.erase(key)
	if not horizon_queue.is_empty():
		var key: Vector2i = horizon_queue.pop_front()
		horizons[key] = _distant_land(key)

func _distant_land(key: Vector2i) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var region := Atlas.site(key)
	var start := Atlas.BOUNDS.position + Vector2(key)*Atlas.CELL
	for z in 17:
		for x in 17:
			var p := start + Vector2(x,z)*Atlas.CELL/16.0
			var ground := Atlas.raw_height(p)
			mesh.set_color(region.color)
			mesh.set_normal(Vector3.UP)
			mesh.set_uv(Vector2.ZERO)
			# Keep the distant silhouette beneath nearby collision and water surfaces.
			mesh.add_vertex(Vector3(p.x,ground-14.0,p.y))
	for z in 16:
		for x in 16:
			var a := z*17+x
			for i in [a,a+1,a+17,a+18,a+17,a+1]:
				mesh.add_index(i)
	var node := MeshInstance3D.new()
	node.mesh = mesh.commit()
	node.material_override = horizon_paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _chunk(key: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.name = "Frontier_%d_%d" % [key.x, key.y]
	add_child(root)
	var start := Atlas.BOUNDS.position + Vector2(key) * Atlas.CHUNK
	root.position = Vector3(start.x, 0, start.y)
	var region := Atlas.site(Atlas.cell_at(start + Atlas.CHUNK * 0.5))
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := Atlas.STEPS + 1
	var wet := false
	for z in stride:
		for x in stride:
			var local := Vector2(x,z) * Atlas.GRID
			var p := start + local
			var h := Atlas.raw_height(p)
			wet = wet or h < -2.1
			var slope := Vector3(Atlas.raw_height(p - Vector2.RIGHT) - Atlas.raw_height(p + Vector2.RIGHT), 2, Atlas.raw_height(p - Vector2.DOWN) - Atlas.raw_height(p + Vector2.DOWN)).normalized()
			var tint: Color = region.color.lerp(Color("709a78"),.34*Atlas.Landform.moisture(p))
			tint = tint.lerp(Color("778474"), smoothstep(10, 32, h) * 0.72)
			var road_distance:=Atlas.road_distance(p,region)
			tint = tint.lerp(Color("d6be8e"), 1.0 - smoothstep(1.3, 5.5,road_distance))
			tint = tint.darkened(0.035 * (1 + sin(p.x * 0.17 + cos(p.y * 0.15))))
			var street := 1.0 - smoothstep(1.4, 5.2,road_distance)
			brush.set_uv(Vector2(street, float(region.kind)/3.0))
			brush.set_color(tint)
			brush.set_normal(slope)
			brush.add_vertex(Vector3(local.x, h, local.y))
	for z in Atlas.STEPS:
		for x in Atlas.STEPS:
			var a := z * stride + x
			for i in [a, a+1, a+stride, a+1+stride, a+stride, a+1]:
				brush.add_index(i)
	var ground := MeshInstance3D.new()
	ground.mesh = brush.commit()
	ground.material_override = ridge_material if Rect2(start,Atlas.CHUNK).intersects(Atlas.Ridge.LOCAL) else ground_material
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)
	ground.create_trimesh_collision()
	if wet:
		var water := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Atlas.CHUNK
		water.mesh = plane
		water.material_override = sea_material
		water.position = Vector3(Atlas.CHUNK.x * 0.5, -2.1, Atlas.CHUNK.y * 0.5)
		root.add_child(water)
	_plant(root, start, region, key)
	var center: Vector2 = region.point
	if start.is_equal_approx(center):
		_build_site(root, start, region)
	Landmarks.place(self,root,start,region)
	RidgeView.place(self,root,start)
	WaterView.place(self,root,start)
	if market_rooms.has("dye") and is_instance_valid(market_rooms.dye) and is_instance_valid(market_rooms.dye.drying_rack): market_rooms.dye.drying_rack.visible=not water_restored
	_sync_balcony()
	return root

func _plant(root: Node3D, start: Vector2, region: Dictionary, key: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((key.x + 83) * 19391 + key.y * 8243) ^ Atlas.Landform.world_seed
	var woods: int = [Field.Model.BROADLEAF, Field.Model.WILLOW, Field.Model.PINE, Field.Model.PINE][region.kind]
	var humidity := Atlas.Landform.moisture(start+Atlas.CHUNK*.5)
	if region.kind == 0 and humidity>.72: woods = Field.Model.WILLOW
	var lots := Houses.plots(region) if Rect2(start, Atlas.CHUNK).grow(52).has_point(region.point) else []
	for model: int in [woods, Field.Model.STONES, Field.Model.GRASS, Field.Model.FLOWERS]:
		var placements: Array[Transform3D] = []
		var count := 190 if model == Field.Model.GRASS else (42 if model == Field.Model.FLOWERS else 18)
		if model==woods: count = roundi(count*lerpf(.55,1.48,humidity))
		for i in count:
			var local := Vector2(rng.randf(), rng.randf()) * Atlas.CHUNK
			var p := start + local
			if model==woods and (p.distance_squared_to(Atlas.Ridge.FALL)<14*14 or p.distance_squared_to(RidgeView.RIVER_FALL)<10*10 or p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Streets.INN+Vector2(1.35,7),RidgeView.RIVER_FALL))<20): continue
			if region.id==Streets.Way.VILLAGE and model==woods and p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,Streets.WINDOWSILL,Streets.Way.CROSSING))<42.25:
				continue
			if region.id==Atlas.Huawu.VILLAGE and (absf(p.x-Atlas.Huawu.CROSSING.x)<36 and absf(p.y-Atlas.Huawu.CROSSING.y)<6 or p.distance_squared_to(Atlas.Huawu.CART)<16):
				continue
			if p.distance_squared_to(region.point) < 25 * 25 or p.distance_squared_to(region.camp) < 12 * 12 or Atlas.road_distance(p, region) < 3:
				continue
			if _inside_yard(p,lots):
				continue
			var h := Atlas.height(p)
			if h < -1.45:
				continue
			var size_factor := rng.randf_range(0.78, 1.65)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size_factor)
			placements.append(Transform3D(basis, Vector3(local.x, h, local.y)))
		Field.batch(root, model, placements, posmod(key.x + key.y, 3), 200 if model == woods else 85)

func _inside_yard(point: Vector2, lots: Array) -> bool:
	var region := Atlas.site(Atlas.cell_at(point))
	if point.distance_squared_to(region.point)<50*50 and Streets.occupied(region.id,region.point,Rect2(point-Vector2.ONE,Vector2(2,2))):
		return true
	for plot: Dictionary in lots:
		if plot.yard.grow(1.2).has_point(point):
			return true
	return false

func _build_site(root: Node3D, center: Vector2, region: Dictionary, seed_override: Variant = null, preview := false) -> void:
	var plaza := Node3D.new()
	root.add_child(plaza)
	plaza.position.y = Atlas.height(center)
	var kind: int = region.kind
	var facing := float(posmod(Atlas.cell_at(center).x + Atlas.cell_at(center).y, 4)) * PI * 0.5
	plaza.rotation.y = 0.0 if region.id==Streets.Way.CITY else facing
	if kind <= 1:
		var town := kind == 1
		var lots := Houses.plots(region,seed_override)
		for plot: Dictionary in lots:
			var offset: Vector2 = plot.point-center
			var house := Houses.place(root,plot.style,plot.variant,Vector3(offset.x,plot.level,offset.y),plot.yaw)
			Annex.dress(house,plot)
		Lanes.build(root,region,lots)
		Streets.lay(root,region)
		for spec: Dictionary in Streets.rooms(region.id):
			var room = Room.build(root,spec,center,preview)
			market_rooms[spec.use] = room
			if spec.use=="ledger": room.stock.visible = timber_delivered
		if region.id==Streets.Way.CITY:
			var gate: Vector2 = center+Streets.GATE
			Landmark.place(root,GATE,Vector3(Streets.GATE.x,Atlas.height(gate),Streets.GATE.y),PI*.5)
		if town and region.id!=Streets.Way.CITY:
			Landmark.place(plaza, SILK, Vector3(6,0,6), .4)
		if region.id!=Streets.Way.CITY:
			Landmark.place(plaza, GATE if town else STELE, Vector3(0,0,9), 0.0, 0.85)
		Landmark.place(plaza, Elm, Vector3(-5.8,0,-8), 0.3, 1.15)
		if region.id==Streets.Way.CITY:
			_stall(plaza,Vector3(-8.9,0,6.7),Color("667e76"))
			for z: float in [-2.9,2.9]:
				Landmark.place(plaza,LAMP,Vector3(Streets.GATE.x,0,z))
		elif town:
			_stall(plaza, Vector3(5.6,0,-5.4), Color("657e7a"))
			_stall(plaza, Vector3(-5.6,0,7), Color("ad7767"))
		else:
			for i in 3:
				_part(plaza,Vector3(6.2,0.12,6+i*0.85),Vector3(4.6,0.24,0.57), Color("715c3f"))
				for plant in 8:
					_part(plaza,Vector3(4.4+0.5*plant,0.30,6+i*0.85),Vector3(0.22,0.32,0.24),Color("81a05a"))
	else:
		Landmark.place(plaza, GATE, Vector3(0,0,-2), 0, 1.2)
		for i in (7 if kind == 3 else 4):
			var around := Vector2.from_angle(TAU * i / (7 if kind == 3 else 4)) * 8.0
			Landmark.place(plaza, STELE, Vector3(around.x,0,around.y), -around.angle(), 1.1 if kind == 3 else 0.8)
		var arch := TorusMesh.new()
		arch.inner_radius = 1.43
		arch.outer_radius = 1.56
		var portal := MeshInstance3D.new()
		portal.mesh = arch
		var glow := StandardMaterial3D.new()
		glow.emission_enabled = true
		glow.emission = Color("bc62b3") if kind == 3 else Color("7acacb")
		portal.material_override = glow
		portal.position = Vector3(0,1.9,-1.5)
		portal.rotation.x = PI * 0.5
		plaza.add_child(portal)
	for side: float in [-1.0, 1.0]:
		Landmark.place(plaza, LAMP, Vector3(side * 3,0,2))
	var title := Label3D.new()
	title.font = preload("res://assets/ui_font.ttc")
	title.text = "%s · %s" % [region.province, region.title]
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.position = Vector3(0,3.8,0)
	title.pixel_size = 0.008
	title.visibility_range_end = 42
	plaza.add_child(title)

func _part(parent: Node3D, point: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	if not _finishes.has(color):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = color
		finish.roughness = 0.88
		_finishes[color] = finish
	var box := BoxMesh.new()
	box.size = dimensions
	var node := MeshInstance3D.new()
	node.mesh = box
	node.material_override = _finishes[color]
	node.position = point
	parent.add_child(node)
	return node

func _stall(parent: Node3D, point: Vector3, canvas: Color) -> void:
	var stand := Node3D.new()
	stand.position = point
	parent.add_child(stand)
	var wood := Color("695042")
	for side: float in [-1,1]:
		_part(stand,Vector3(side*1.18,1.1,0),Vector3(0.11,2.2,0.12),wood)
	_part(stand,Vector3(0,0.7,0.1),Vector3(2.6,0.83,1.05),wood)
	for stripe in 7:
		var awning := _part(stand,Vector3((stripe-3)*0.4,2.16,0.12),Vector3(0.405,0.09,1.6),canvas if stripe%2==0 else Color("decb9e"))
		awning.rotation.x = 0.16
	for i in 4:
		_part(stand,Vector3((i-1.5)*0.55,1.17,0.15),Vector3(0.48,0.17,0.57),Color("9b815b"))
		_part(stand,Vector3((i-1.5)*0.55,1.33,0.15),Vector3(0.35,0.19,0.41),Color("bd8856") if i%2==0 else Color("869354"))
