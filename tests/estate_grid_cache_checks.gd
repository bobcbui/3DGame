extends SceneTree
const Geo := preload("res://games/princess/estate_survey.gd")

func reference(p: Vector2) -> float:
	var cell := (p/Geo.CELL).floor()*Geo.CELL
	var f := (p-cell)/Geo.CELL
	var outer := cell if f.x+f.y<=1.0 else cell+Vector2.ONE*Geo.CELL
	return Geo.TerrainField.triangle(f.x,f.y,Geo.elevation(outer),
		Geo.elevation(cell+Vector2.RIGHT*Geo.CELL),Geo.elevation(cell+Vector2.DOWN*Geo.CELL))

func _initialize() -> void:
	var points: Array[Vector2] = []
	for site: Vector2 in [Vector2(85,-711),Vector2(-353,-1410),Vector2(520,-2945),Vector2(-400,-1668)]:
		for i in 64:
			points.append(site+Vector2.from_angle(i*TAU/64)*5.15)
	var start := Time.get_ticks_usec()
	var expected := PackedFloat64Array()
	for p in points:
		expected.append(reference(p))
	var direct := Time.get_ticks_usec()-start
	Geo.clear_terrain_noise_cache()
	start = Time.get_ticks_usec()
	for run in 8:
		for i in points.size():
			var h := Geo.floor_at(points[i])
			assert(h==expected[i])
	var cached := (Time.get_ticks_usec()-start)/8.0
	for x in [-1,0,1,-2,4,0]:
		var p := Vector2(x*Geo.GRID_WINDOW*Geo.CELL,-640)
		assert(Geo.grid_height(p)==Geo.elevation(p))
	Geo.clear_terrain_noise_cache()
	assert(Geo._grid_heights.is_empty() and Geo._grid_points.is_empty())
	print("GRID_CACHE_OK queries=",points.size()," direct_us=",direct," cached_mean_us=",cached)
	quit()
