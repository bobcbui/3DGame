extends Node3D
## Full terrain and physics near the player; stitched low-resolution ridges on the horizon.
const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const Field := preload("res://games/cultivation/cultivation_heightfield.gd")
const CELLS := Field.TILE_CELLS
const NEAR := 1
const FAR := 8
const COARSE_STEP := 4
var active: Dictionary[Vector2i,MeshInstance3D] = {}
var detailed: Dictionary[Vector2i,bool] = {}
var pending: Array[Vector2i] = []
var empty := {}
var center := Vector2i(-1000,-1000)
var grid: Vector2i
var heights: PackedFloat32Array
var paint: Material

func setup(material: Material, start: Vector2) -> void:
	paint = material
	grid = Vector2i(Geo.HEIGHTS.get_size())
	heights = Geo.elevation_grid()
	follow(start,true,true)

func follow(point: Vector2, landing := false, warm := false) -> void:
	var at := Vector2i(((point-Geo.ORIGIN)/(Geo.GRID*CELLS)).floor())
	if at != center:
		center = at
		pending.clear()
		for key in active.keys():
			if distance(key)>FAR: _unload(key)
		var last := Vector2i(ceil(Vector2(grid-Vector2i.ONE)/CELLS))-Vector2i.ONE
		# Clip iteration to the survey even after a distant teleport.
		for z in range(maxi(0,at.y-FAR),mini(last.y,at.y+FAR)+1):
			for x in range(maxi(0,at.x-FAR),mini(last.x,at.x+FAR)+1):
				var key := Vector2i(x,z)
				if empty.has(key): continue
				if not active.has(key) or detailed[key] != (distance(key)<=NEAR):
					pending.append(key)
		pending.sort_custom(func(a:Vector2i,b:Vector2i): return distance(a)<distance(b))
	var budget := 2
	while not pending.is_empty():
		if not warm and budget<=0 and not (landing and distance(pending[0])<=NEAR): break
		var key: Vector2i = pending.pop_front()
		_load_tile(key)
		budget -= 1

func distance(key: Vector2i) -> int:
	var delta := (key-center).abs()
	return maxi(delta.x,delta.y)

func _unload(key: Vector2i) -> void:
	var tile := active[key]
	remove_child(tile)
	tile.queue_free()
	active.erase(key)
	detailed.erase(key)

func _load_tile(key: Vector2i) -> void:
	var start := key*CELLS
	var cells := (grid-Vector2i.ONE-start).min(Vector2i(CELLS,CELLS))
	var rect := Rect2i(start,cells)
	var near := distance(key)<=NEAR
	var data := Field.tile_data(heights,grid,rect,Geo.ORIGIN,Geo.GRID,-7.0) if near else _horizon(rect)
	var mesh := Field.mesh_from_tile(data)
	if active.has(key): _unload(key)
	if not mesh:
		# A distant downsample can miss a tiny island. Only retire an empty full-resolution tile.
		if near: empty[key] = true
		return
	var tile := MeshInstance3D.new()
	tile.name = "Terrain_%d_%d"%[key.x,key.y]
	tile.mesh = mesh
	tile.material_override = paint
	if near: tile.create_trimesh_collision()
	add_child(tile)
	active[key] = tile
	detailed[key] = near

func _horizon(rect: Rect2i) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(rect.position.y,rect.end.y,COARSE_STEP):
		for x in range(rect.position.x,rect.end.x,COARSE_STEP):
			var a := Vector2i(x,z)
			var d := (a+Vector2i.ONE*COARSE_STEP).min(rect.end)
			var mid := Vector2(a+d)*.5
			var middle := Geo.ORIGIN+mid*Geo.GRID
			var ring: Array[Vector2i] = []
			for u in range(x,d.x,1 if z==rect.position.y else COARSE_STEP): ring.append(Vector2i(u,z))
			for v in range(z,d.y,1 if d.x==rect.end.x else COARSE_STEP): ring.append(Vector2i(d.x,v))
			for u in range(d.x,x,-1 if d.y==rect.end.y else -COARSE_STEP): ring.append(Vector2i(u,d.y))
			for v in range(d.y,z,-1 if x==rect.position.x else -COARSE_STEP): ring.append(Vector2i(x,v))
			var high := Geo.floor_at(middle)
			for cell in ring: high=maxf(high,heights[cell.y*grid.x+cell.x])
			if high <= -7.0: continue
			var base := points.size()
			points.append(Vector3(middle.x,Geo.floor_at(middle),middle.y))
			normals.append(Geo.floor_normal(middle))
			for i in ring.size():
				var cell := ring[i]
				var p := Geo.ORIGIN+Vector2(cell)*Geo.GRID
				points.append(Vector3(p.x,heights[cell.y*grid.x+cell.x],p.y))
				var left := maxi(0,cell.x-1)
				var right := mini(grid.x-1,cell.x+1)
				var up := maxi(0,cell.y-1)
				var down := mini(grid.y-1,cell.y+1)
				normals.append(Vector3((heights[cell.y*grid.x+left]-heights[cell.y*grid.x+right])/((right-left)*Geo.GRID),1,
					(heights[up*grid.x+cell.x]-heights[down*grid.x+cell.x])/((down-up)*Geo.GRID)).normalized())
				indices.append_array(PackedInt32Array([base,base+1+i,base+1+(i+1)%ring.size()]))
	return [points,normals,indices]
