extends SceneTree
const Geo := preload("res://games/cultivation/cultivation_yunling.gd")
const Chart := preload("res://games/cultivation/cultivation_chart_survey.gd")
const Tiles := preload("res://games/cultivation/cultivation_heightfield.gd")
const Stream := preload("res://games/cultivation/cultivation_yunling_stream.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Catalog := preload("res://scripts/model_catalog.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var original_seed := Geo.Frontier.Landform.world_seed
	var original := Geo.elevation_grid()
	var anchors := {Geo.bridge_start: Geo.floor_at(Geo.bridge_start), Geo.bridge_end: Geo.floor_at(Geo.bridge_end)}
	for site: Dictionary in Geo.SITES.values():
		anchors[site.point] = Geo.floor_at(site.point)
	var original_chart := Chart.texture()
	var alternate := original_seed ^ 1337
	Geo.configure_seed(alternate)
	var second := Geo.elevation_grid()
	var changed := 0
	var relief := 0.0
	for i in original.size():
		var gap := absf(original[i]-second[i])
		if gap>.1: changed += 1
		relief=maxf(relief,gap)
	assert(changed>1000 and relief>5.0)
	for anchor: Vector2 in anchors: assert(Geo.floor_at(anchor) == anchors[anchor])
	var new_chart := Chart.texture()
	assert(new_chart != original_chart and new_chart == Chart.texture())
	assert(Geo.Frontier.Landform.creation_seed(PackedStringArray(["--terrain-seed=-129"])) == -129)
	Geo.configure_seed(original_seed)
	assert(original==Geo.elevation_grid() and Chart.texture() == original_chart)
	var grid := Vector2i(Geo.HEIGHTS.get_size())
	var rect := Rect2i(48,48,24,24)
	var native := Tiles.tile_data(original,grid,rect,Geo.ORIGIN,Geo.GRID,-7)
	var portable := Tiles.tile_data(original,grid,rect,Geo.ORIGIN,Geo.GRID,-7,false)
	assert(native[0]==portable[0] and native[2]==portable[2])
	for i in native[1].size(): assert(native[1][i].distance_to(portable[1][i])<.00001)
	var adjacent := Tiles.tile_data(original,grid,Rect2i(72,48,24,24),Geo.ORIGIN,Geo.GRID,-7)
	for row in 25:
		assert(native[0][row*25+24]==adjacent[0][row*25] and native[1][row*25+24]==adjacent[1][row*25])
	var stream := Stream.new()
	root.add_child(stream)
	var start := Geo.ORIGIN+Vector2(55,55)*Geo.GRID
	stream.setup(StandardMaterial3D.new(),start)
	var key := Vector2i(2,2)
	var initial := stream.active[key].mesh.surface_get_arrays(0) as Array
	assert(stream.detailed[key] and stream.active[key].get_child_count()==1)
	# Passing from near terrain to the skyline changes only collision, never the visible mesh.
	var mesh := stream.active[key].mesh
	stream.follow(start + Vector2(Tiles.TILE_CELLS * Geo.GRID * 2,0),true,true)
	assert(not stream.detailed[key] and stream.active[key].get_child_count() == 0)
	assert(stream.active[key].mesh == mesh)
	stream.follow(start,true,true)
	assert(stream.detailed[key] and stream.active[key].get_child_count() == 1)
	assert(stream.active[key].mesh == mesh)
	stream.follow(start+Vector2(4800,0),true)
	assert(stream.active.is_empty())
	stream.follow(start,true)
	assert(stream.detailed[key] and stream.active[key].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==initial[Mesh.ARRAY_VERTEX])
	var path := "user://heightfield-check-%d.json"%OS.get_process_id()
	var progress := Progress.new(path)
	assert(progress.world_seed == Geo.Frontier.Landform.creation_seed(OS.get_cmdline_user_args()))
	progress.world_seed = alternate
	assert(progress.save()==OK and Progress.new(path).world_seed==alternate)
	DirAccess.remove_absolute(path)
	var catalog := Catalog.new()
	assert(not catalog.entries.has("res://games/cultivation/assets/models/yunling_range.glb"))
	print("HEIGHTFIELD_OK changed_samples=",changed," max_seed_difference_m=",relief," adjoining_edge=25 revisits=identical")
	quit()
