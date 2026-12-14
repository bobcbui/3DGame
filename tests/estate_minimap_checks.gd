extends SceneTree
## The live map samples the game surface, not a magnified world illustration.
const Chart := preload("res://games/princess/princess_map.gd")
const Beast := preload("res://games/princess/princess_wildling.gd")
const Geo := Chart.Geo

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var map := Chart.new()
	map.size = Vector2(220,129)
	root.add_child(map)
	var start := Vector2(24,-657)
	map.locate(Vector3(start.x,0,start.y),false,0.)
	map._update_local_chart(map._frame())
	var bounds := map._local_bounds
	var samples := map._local_samples
	var terrain := map._local_chart
	var grass := Chart._sample_surface(start.snapped(Vector2.ONE*Geo.CELL))
	assert(grass.y>grass.z and grass.y>grass.x)
	for site: Vector2 in [Geo.BRIDGE,Geo.DRINK,Vector2(0,144)]:
		var water := Chart._sample_surface(site.snapped(Vector2.ONE*Geo.CELL))
		assert(water.z>water.x and water.y>water.x)
	for i in 60:
		map.locate(Vector3(start.x+i*.08,0,start.y),false,i*.07)
		map._update_local_chart(map._frame())
	assert(is_same(map._local_samples,samples) and map._local_bounds==bounds)
	map.locate(Vector3(start.x+16.,0,start.y),false,0.)
	map._update_local_chart(map._frame())
	assert(map._local_chart==terrain and map._local_bounds!=bounds)
	assert(map._local_samples.size()==samples.size())
	var shared := 0
	for cell: Vector2i in samples:
		if map._local_samples.has(cell):
			assert(samples[cell]==map._local_samples[cell])
			shared+=1
	assert(shared>samples.size()*.6)
	var center := map.project(map.at)
	var used := PackedVector2Array()
	for i in 4:
		var point := Chart._nearby_marker(center,center+Vector2(1.,-2.),used)
		assert(point.distance_to(center)>16.)
		for previous in used: assert(previous.distance_to(point)>=10.)
		used.append(point)
	assert(Chart._nearby_marker(center,center+Vector2(40.,0.),used)==center+Vector2(40.,0.))
	# Stable map symbols follow moving actors and vanish on death, streaming
	# out or entering a private scene. They never leak into the world chart.
	var actors := {}
	for kind in [Beast.Fauna.DEW_SLIME,Beast.Fauna.EMBER_SLIME,Beast.Fauna.DRAGON]:
		var beast := Beast.new()
		beast.setup(Vector3(map.at.x-12.+actors.size()*12.,0.,map.at.y+8.),kind,5)
		actors[kind] = beast
	map.set_wildlife(actors)
	assert(map._wildlife.size()==3)
	for i in 3: assert(map._wildlife[i].z==i)
	actors[Beast.Fauna.EMBER_SLIME].warmup=.25
	map.set_wildlife(actors)
	assert(map._winding==PackedByteArray([0,1,0]))
	actors[Beast.Fauna.DEW_SLIME].position.z+=130.
	actors[Beast.Fauna.EMBER_SLIME].health=0
	map.set_wildlife(actors)
	assert(map._wildlife.size()==1 and map._wildlife[0].z==Beast.Fauna.Tier.BOSS)
	assert(map._winding==PackedByteArray([0]))
	map.show_interior("room",Vector3.ZERO,PackedVector2Array())
	map.set_wildlife(actors)
	assert(map._wildlife.is_empty())
	map.show_interior("",Vector3.ZERO,PackedVector2Array())
	map.overview=true
	map.set_wildlife(actors)
	assert(map._wildlife.is_empty())
	map.overview=false
	actors[Beast.Fauna.DRAGON].free()
	map.set_wildlife(actors)
	assert(map._wildlife.is_empty())
	for beast in actors.values():
		if is_instance_valid(beast): beast.free()
	map.free()
	print("ESTATE_MINIMAP_OK overlap=%d/%d" % [shared,samples.size()])
	quit()
