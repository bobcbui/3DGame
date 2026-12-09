extends Node3D
## Tiles share the same survey mesh at every distance. Only nearby tiles need physics.
const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const Field := preload("res://games/cultivation/cultivation_heightfield.gd")
const CELLS := Field.TILE_CELLS
const NEAR := 1
const FAR := 8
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
	var near := distance(key) <= NEAR
	if not active.has(key):
		var start := key * CELLS
		var cells := (grid - Vector2i.ONE - start).min(Vector2i(CELLS,CELLS))
		var data := Field.tile_data(heights,grid,Rect2i(start,cells),Geo.ORIGIN,Geo.GRID,-7.0)
		var mesh := Field.mesh_from_tile(data)
		if not mesh:
			empty[key] = true
			return
		var tile := MeshInstance3D.new()
		tile.name = "Terrain_%d_%d" % [key.x,key.y]
		tile.mesh = mesh
		tile.material_override = paint
		add_child(tile)
		active[key] = tile
		detailed[key] = false
	var tile := active[key]
	if near and not detailed[key]:
		tile.create_trimesh_collision()
	elif not near and detailed[key]:
		var collider := tile.get_child(0)
		tile.remove_child(collider)
		collider.queue_free()
	detailed[key] = near
