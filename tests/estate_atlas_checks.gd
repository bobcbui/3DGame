extends SceneTree

const World := preload("res://games/princess/princess_world.gd")
const Geo := World.Geo
const Atlas := Geo.Atlas
const Chart := preload("res://games/princess/princess_map.gd")

func _initialize() -> void:
	create_timer(35.0).timeout.connect(func(): quit(1))
	verify.call_deferred()

func verify() -> void:
	var estate := World.new()
	root.add_child(estate)
	World.AtlasCrossings.build(estate)
	await physics_frame
	await physics_frame
	var tested := 0
	for bridge: Atlas.Crossing in Atlas.crossings():
		assert(bridge.grade.size()>2)
		if bridge.title=="月下街桥":
			var crown := bridge.grade[bridge.grade.size()/2]
			var pin := Atlas.position_of(50)
			assert(pin.distance_to(Vector2(crown.x,crown.z))<.03 and absf(Atlas.deck_at(pin)-crown.y)<.03,
				"Moon Street's map pin must stay on the bridge deck")
		_check_landfall(bridge,0,1)
		_check_landfall(bridge,bridge.grade.size()-1,bridge.grade.size()-2)
		for i in range(1,bridge.grade.size()-1):
			var a := bridge.grade[i-1]
			var b := bridge.grade[i]
			var segment := Vector2(b.x-a.x,b.z-a.z)
			var at := a.lerp(b,.5)
			var point := Vector2(at.x,at.z)
			assert(absf(b.y-a.y)<=segment.length()*.301+.003)
			assert(Geo.playable(point))
			var surface := hit(at+Vector3.UP*.55,at-Vector3.UP*.55)
			assert(not surface.is_empty() and absf(surface.position.y-at.y)<.065,
				"%s deck gap at %s" % [bridge.title,at])
			if i%8==0:
				var outward := Vector3(segment.y,0,-segment.x).normalized()
				var shoulder := at+Vector3.UP*.56
				for side: float in [-1,1]:
					var rail := hit(shoulder,shoulder+outward*(bridge.half_width+.31)*side)
					assert(not rail.is_empty(),"%s rail gap at %s" % [bridge.title,at])
			tested+=1
	var names := Atlas.crossings().map(func(row: Atlas.Crossing): return row.title)
	for required in ["激流石桥","月下街桥","雪谷木桥","雾谷石桥","沙洲木栈桥","河口栈道"]:
		assert(required in names)
	var lake := Atlas.to_world(Vector2(896,548))
	assert(not Geo.playable(lake))
	assert(Atlas.position_of(12).is_equal_approx(Geo.CASTLE_ISLAND))
	_check_map()
	print("ESTATE_ATLAS_CROSSINGS_OK %d bridges, %d collision samples" % [names.size(),tested])
	quit()

func _check_landfall(bridge: Atlas.Crossing,end: int,adjacent: int) -> void:
	var edge := bridge.grade[end]
	var next := bridge.grade[adjacent]
	var point := Vector2(edge.x,edge.z)
	var approach := point+Vector2(edge.x-next.x,edge.z-next.z).normalized()*4.0
	assert(absf(edge.y-Geo.floor_at(point))<.12,"%s does not meet its bank" % bridge.title)
	assert(Geo.playable(approach),"%s has no walkable approach" % bridge.title)

func _check_map() -> void:
	var map := Chart.new()
	map.overview = true
	map.size = Vector2(1080,720)
	root.add_child(map)
	var bridge := Atlas.crossings()[0]
	var center := bridge.grade[bridge.grade.size()/2]
	var point := Vector2(center.x,center.z)
	assert(Chart._chart_texture() != null)
	for row: Dictionary in Atlas.DATA.data.regions:
		var anchor := Atlas.to_world(Vector2(row.x, row.y))
		map.focus_region(int(row.id))
		assert(map.project(anchor).distance_to(map._frame().get_center()) < .01)
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP
		wheel.pressed = true
		wheel.position = Vector2(340, 430)
		var before := map._world_point(wheel.position)
		map._gui_input(wheel)
		assert(map.project(before).distance_to(wheel.position) < .01)
	map._zoom = 6.0
	map._map_pan = map._map_coordinate(point) - map._site().get_center()
	assert(map._select_point(map.project(point)+Vector2(4,1)).is_equal_approx(point))
	assert(not Atlas.road_traces()[0].is_empty())

func hit(first: Vector3,last: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(first,last)
	return root.world_3d.direct_space_state.intersect_ray(query)
