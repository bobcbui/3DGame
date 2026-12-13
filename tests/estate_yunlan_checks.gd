extends SceneTree
## Check travel destinations without opening a player profile or writing a save.

const Island := preload("res://games/princess/island/sdf_island.gd")
const HUD := preload("res://games/princess/princess_hud.gd")
const Map := HUD.Map
const World := Map.World
const Geo := World.Geo
const Views := Map.Views

func _initialize() -> void:
	create_timer(30.0,true,false,true).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _run() -> void:
	var terrain := Geo.yunlan_terrain()
	assert(is_equal_approx(Geo.yunlan_origin().y+terrain.sea_level,Geo.LAKE_LEVEL))
	var island := Island.new()
	root.add_child(island)
	island.position = Geo.yunlan_origin()
	terrain.build_surface(island)
	await island._build_homestead(false)
	await physics_frame
	await physics_frame
	var space := island.get_world_3d().direct_space_state
	assert(island.gate_doors.size()==2 and island.hall_doors.size()==2)
	for door: Dictionary in island.gate_doors + island.hall_doors:
		var box := door.collision.shape as BoxShape3D
		var leaf := door.pivot.get_node("SDFDoorLeaf") as MeshInstance3D
		assert(box.size.y >= 2.3 and absf(leaf.get_aabb().size.y-box.size.y)<.02)
	for title in ["SDFBedroomDesk","SDFHallTable"]:
		var desk := island.get_node(title+"Body/"+title) as MeshInstance3D
		assert(desk.get_aabb().end.y >= .74 and desk.get_aabb().end.y <= .79)
	assert(absf(island.get_node("SDFQuiltBody/SDFQuilt").get_aabb().end.y-.605)<.015)
	assert(island.nearest_interaction(Vector3(0,0,4)).id=="gate")
	assert(island.nearest_interaction(Vector3(0,0,-3)).id=="hall")
	assert(island.nearest_interaction(Vector3(-2.6,0,-9.45)).id=="bed")
	for z in range(-10,3):
		if absf(z-Island.Terrain.HOUSE.end.y)<.25: continue # wall and closed door
		for x in range(-4,5):
			var p := Geo.YUNLAN_CENTER+Vector2(x,z)
			var floor_y := Geo.floor_at(p)
			var top := Vector3(p.x,floor_y+.25,p.y)
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*.5))
			assert(not ground.is_empty() and absf(ground.position.y-floor_y)<.003, "Slab at %s, hit %s" % [p,ground])
	for step in range(16,85):
		var z := step*.25
		var p := Geo.YUNLAN_CENTER + Vector2(Geo.YunlanTerrain.path_center(z),z)
		assert(Geo.playable(p) and Geo.pedestrian_only(p))
		assert(Geo.wading_depth(p)==0.0)
		var top := Vector3(p.x,Geo.floor_at(p)+1.0,p.y) # under the porch
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top,top-Vector3.UP*16.0))
		assert(not hit.is_empty() and absf(hit.position.y-Geo.floor_at(p))<.002)
	assert(is_equal_approx(Geo.floor_at(Geo.YUNLAN_CENTER),island.position.y+Geo.YunlanTerrain.GATE_SILL))
	assert(not Geo.playable(Geo.YUNLAN_CENTER+Vector2(28,28)))
	var estate := World.new()
	assert(estate.inside.get_parent() == estate and estate.outside.get_parent() == estate)
	assert(not estate.protection_at(Geo.YUNLAN_LANDING,1.0).is_empty())
	estate.free()
	island.free()

	var entries := Views.travel_entries()
	assert(Views.entries().size()==100 and not Views.entries().has(Views.YUNLAN_ID))
	for id: int in [Views.YUNLAN_ID,Views.CASTLE_ID]:
		var view: Dictionary = entries[id]
		var point := Views.view_point(view,false)
		assert(Geo.playable(point) and Geo.wading_depth(point)==0.0)
		assert(is_equal_approx(view.stand.y,Geo.floor_at(point)))
		assert(view.landmark==World.PINS[view.name])
	assert(Views.view_point(entries[Views.YUNLAN_ID],false)==Geo.YUNLAN_LANDING)

	var frame := Control.new()
	root.add_child(frame)
	frame.size = Vector2(1440,960)
	var hud := HUD.new()
	frame.add_child(hud)
	hud.build("旅行者")
	assert(entries[Views.YUNLAN_ID].name=="漂游岛")
	assert(hud._yunlan_trip.find_child("Caption",true,false).text=="传送至漂游岛")
	hud.map_panel.show()
	var destinations: Array[int] = []
	hud.map_teleport_requested.connect(func(id: int, region: int):
		assert(region<0 or region==entries[id].region)
		destinations.append(id))
	hud.update_map(Vector3(World.CASTLE_SITE.x,16.5,World.CASTLE_SITE.y),true,0.0)
	assert(hud._yunlan_trip.visible and not hud._castle_trip.visible)
	await _check_layout(hud,frame,hud._yunlan_trip)
	hud._yunlan_trip.pressed.emit()
	hud.update_map(entries[Views.YUNLAN_ID].stand,false,0.0)
	assert(hud._castle_trip.visible and not hud._yunlan_trip.visible)
	assert(hud.chart.selected_view==Views.YUNLAN_ID)
	hud.focus_map_region(entries[Views.YUNLAN_ID].region)
	assert(hud.chart.selected_view==Views.YUNLAN_ID)
	await _check_layout(hud,frame,hud._castle_trip)
	hud._castle_trip.pressed.emit()
	hud.update_map(entries[Views.CASTLE_ID].stand,false,0.0)
	assert(hud.chart.selected_view==Views.CASTLE_ID)
	hud.focus_map_region(entries[Views.CASTLE_ID].region)
	assert(hud.chart.selected_view==Views.CASTLE_ID)
	hud.chart.size = Vector2(960,480)
	hud._choose_map_region(0)
	assert(hud._map_scene_region.selected==1 and hud._map_scenes.get_item_index(Views.YUNLAN_ID)<0)
	hud._choose_map_region(-1)
	hud._select_scene(Views.YUNLAN_ID,true)
	hud._request_map_teleport()
	hud._choose_map_region(entries[Views.YUNLAN_ID].region)
	for id: int in [Views.YUNLAN_ID,Views.CASTLE_ID]:
		hud._select_scene(id,true)
		assert(hud._map_scenes.get_selected_id()==id)
		var pixel := hud.chart.project(entries[id].landmark)
		assert(hud.chart._pick_scene(pixel)==id)
		hud._request_map_teleport()
	assert(destinations==[Views.YUNLAN_ID,Views.CASTLE_ID,Views.YUNLAN_ID,Views.YUNLAN_ID,Views.CASTLE_ID])
	assert(Map._bake_yunlan().get_width()>0)
	frame.free()
	print("ESTATE_YUNLAN_OK")
	quit()

func _check_layout(hud: HUD, frame: Control, trip: Button) -> void:
	for resolution: Vector2 in [Vector2(1100,740),Vector2(2560,1080),Vector2(1280,1024),Vector2(800,600)]:
		frame.size = resolution
		await process_frame
		await process_frame
		var bounds := trip.get_global_rect()
		assert(frame.get_global_rect().encloses(hud.map_panel.get_global_rect()))
		assert(hud.map_panel.get_global_rect().encloses(bounds) and bounds.has_area())
		assert(not bounds.intersects(hud._map_heading.get_global_rect()))
		assert(not bounds.intersects(hud.chart.get_global_rect()))
		if not hud.chart.inside:
			assert(not bounds.intersects(hud._map_scene_row.get_global_rect()))
			assert(hud.chart._frame().has_point(hud.chart.project(Geo.YUNLAN_LANDING)))
