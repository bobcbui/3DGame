extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Atlas := preload("res://games/cultivation/cultivation_map.gd")
const Geo := Data.Yunling

var game: Session

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.defaults()
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 3:
		await physics_frame
	var mountain := game.landscape.get_node("YunlingRange")
	assert(mountain.find_children("*", "StaticBody3D", true, false).size() > 20)
	assert(mountain.find_child("CloudfallRibbon", true, false) is MeshInstance3D)
	assert(Geo.floor_at(Vector2(8, -196)) > 22.0 and Geo.floor_at(Vector2(8, -194)) < Data.Journey.WATER_Y)
	assert(Geo.floor_at(Geo.SITES.yunling_star.point) >= 77.9)
	assert(Geo.floor_at(Geo.SITES.yunling_pines.point) >= 80.9)
	assert(Geo.floor_at(Geo.SITES.yunling_snow.point) >= 97.9)
	# Walk from the south meadow through a wading shelf into the plunge pool.
	var shoreline := PackedVector2Array([Vector2(8,-158),Vector2(8,-162),Vector2(8,-166)])
	var depths := PackedFloat32Array()
	for spot in shoreline:
		depths.append(Data.Journey.water_level(spot) - Geo.floor_at(spot))
	assert(depths[0] < 0 and depths[1] > 0.1 and depths[1] < 0.9 and depths[2] > 2.5)
	_check_survey_and_stones(mountain)
	for flight in mountain.find_children("TrailTreads_*", "MeshInstance3D", true, false):
		var vertices: PackedVector3Array = flight.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for local in vertices:
			var point: Vector3 = flight.global_transform * local
			var clearance := point.y - Geo.floor_at(Vector2(point.x,point.z))
			assert(clearance >= -.21 and clearance < .12, "Trail stone outside its bed at %s" % point)
	assert(not mountain.find_children("TrailTreads_*", "MeshInstance3D", true, false).is_empty())
	# Exercise the entrance steps and the steeper eastern approach with movement input.
	assert(await _walk_trail(Geo.trails[0].slice(4,6)))
	assert(await _walk_trail(Geo.trails[1].slice(1,3)))
	await _check_chain_bridge_and_garden(mountain)
	await _check_summit_overlook(mountain)
	var space := game.landscape.get_world_3d().direct_space_state
	# Check both the join with the old shore mesh and the grade of every marked hiking trail.
	var meters := 0.0
	for trail: PackedVector2Array in Geo.trails:
		for i in range(1, trail.size()):
			var length := trail[i].distance_to(trail[i-1])
			meters += length
			for k in ceili(length) + 1:
				var at := trail[i-1].lerp(trail[i], float(k) / ceili(length))
				var y := game.landscape.road_height_at(at.x, at.y)
				assert(y > Data.Journey.water_level(at), "Submerged trail at %s" % at)
				# Physics follows the player. Request the same landing tiles before probing a remote trail.
				game.landscape.yunling_terrain.follow(at,true)
				var floor_ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, y+0.55, at.y), Vector3(at.x, y-0.55, at.y), 1)
				var hit := space.intersect_ray(floor_ray)
				assert(not hit.is_empty() and absf(hit.position.y-y) < 0.30, "Terrain mismatch at %s" % at)
				assert(hit.normal.y >= cos(game.player.floor_max_angle), "Steep trail at %s" % at)
	for trail: PackedVector2Array in Geo.trails:
		if trail[0] == Geo.SITES.yunling_shrine.point or trail[-1] in [Geo.SITES.yunling_pines.point, Geo.SITES.yunling_star.point, Geo.SITES.yunling_snow.point]:
			assert(await _walk_trail(trail))
	await _check_spring_circuit(mountain)
	var chart := Atlas.new()
	chart.size = Vector2(820, 540)
	root.add_child(chart)
	var save_path := "user://yunling-check-%d.json" % Time.get_ticks_usec()
	for id: String in Geo.SITES:
		var point: Vector2 = Geo.SITES[id].point
		assert(chart._unproject(chart._project(point)).distance_to(point) < 0.001)
		assert(Data.world_region_at(point) == "云岭")
		game._travel(id)
		for i in 32:
			await physics_frame
		assert(game._area() == Geo.SITES[id].title and game.player.is_on_floor())
		assert(game.party._valid_pose(game.player.position, 0.0))
		assert(game._spell_surface(game._location()).distance_to(game.player.position) < 0.18)
		var saved := Progress.new(save_path)
		saved.journey_checkpoint = game._capture_journey()
		assert(saved.save() == OK)
		var restored := Progress.new(save_path)
		assert(restored.journey_checkpoint.point.distance_to(point) < 2.3)
		game.progress.journey_checkpoint = restored.journey_checkpoint
		game._ground_teleport(Data.GUIDE, 0)
		game._restore_journey()
		assert(game._location().distance_to(point) < 2.3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	game._teleport(Vector3(8, Data.Journey.WATER_Y - Data.Journey.SWIM_DRAFT, -177), 0.0)
	for i in 16:
		await physics_frame
	assert(game._swimming and game._area() == "听瀑潭" and game._water_depth > 3.0)
	game._ground_teleport(Vector2(2, -103), 0.0)
	var forward := InputEventKey.new()
	forward.physical_keycode = KEY_W
	forward.pressed = true
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	for i in 190:
		await physics_frame
	forward.pressed = false
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	assert(game.player.position.z < -110 and game.player.is_on_floor(), "Old sea boundary blocked the pass")
	var original_area := 0
	var playable_area := 0
	for z in range(int(Geo.ORIGIN.y), 110, 2):
		for x in range(-154, 156, 2):
			var island := game.landscape._terrain_sample_height(x, z)
			if island > Data.Journey.WATER_Y:
				original_area += 4
			if game.landscape.ground_height(x, z) > Data.Journey.WATER_Y:
				playable_area += 4
	print("YUNLING_OPEN_WORLD_OK trails=%.1fm, destinations=%d, dry_land_m2=%d (old %d)" %
		[meters, Geo.SITES.size(), playable_area, original_area])
	quit()

func _check_survey_and_stones(mountain: Node3D) -> void:
	var image := Geo.RELIEF.get_image()
	assert(Vector2(image.get_size()) == Geo.CHART_BOUNDS.size * 2.0)
	for point: Vector2 in [Data.Journey.LAKE_CENTER, Data.Journey.spring_center, Vector2(8,-177), Vector2(144,30), Geo.SITES.yunling_star.point]:
		var pixel := image.get_pixelv(Vector2i((point - Geo.CHART_BOUNDS.position) * 2.0))
		var submerged := game.landscape.ground_height(point.x,point.y) < Data.Journey.water_level(point)
		assert((pixel.b > pixel.r) == submerged, "Chart water mismatch at %s" % point)
	var field := preload("res://games/cultivation/cultivation_field_models.gd")
	var variants := {}
	for i in field.VARIANTS:
		variants[field.mesh(field.Model.STONES, i)] = 0
	for child in mountain.get_children():
		if not child is MultiMeshInstance3D or not variants.has(child.multimesh.mesh):
			continue
		variants[child.multimesh.mesh] += child.multimesh.instance_count
		# The dummy renderer stores instance counts but does not retain their GPU transforms.
		if DisplayServer.get_name() == "headless":
			continue
		for index in child.multimesh.instance_count:
			var placed: Transform3D = child.multimesh.get_instance_transform(index)
			var foot := placed.origin + placed.basis.y * 0.045
			var point := Vector2(foot.x,foot.z)
			assert(absf(foot.y - Geo.floor_at(point)) < 0.02, "Stone contact at %s" % foot)
			assert(placed.basis.y.normalized().dot(Geo.floor_normal(point)) > 0.985, "Stone slope at %s" % foot)
	for count: int in variants.values():
		assert(count > 0, "Unused mountain stone variant")

func _check_summit_overlook(mountain: Node3D) -> void:
	var summit := Vector2(Geo.SITES.yunling_snow.point)
	var lookout := Vector2(Geo.SUMMIT.data.lookout[0],Geo.SUMMIT.data.lookout[1])
	var shrine := mountain.get_node("SummitShrine") as Node3D
	var routes: Array[PackedVector2Array] = Geo.trails.duplicate()
	routes.append(PackedVector2Array([summit,lookout]))
	var markers := mountain.find_children("yunling_snow_cairn*", "MeshInstance3D", true, false)
	assert(markers.size() == 4)
	for marker: MeshInstance3D in markers:
		var at := Vector2(marker.global_position.x, marker.global_position.z)
		for trail in routes:
			for i in range(1,trail.size()):
				var nearest := Geometry2D.get_closest_point_to_segment(at,trail[i-1],trail[i])
				assert(at.distance_to(nearest) > 2.0, "A cairn narrows the snow trail")
	# The stone plinth sits on one shelf all the way around its footprint.
	for side in 12:
		var edge := Vector2(shrine.position.x,shrine.position.z) + Vector2.from_angle(side*TAU/12.0)*2.1
		assert(absf(Geo.floor_at(edge)-shrine.position.y) < .51, "Unsupported shrine edge at %s" % edge)
	assert(await _walk_trail(PackedVector2Array([summit,lookout])))
	var eye := game.player.global_position + Vector3.UP*1.6
	var roof := Vector3(Data.Sect.COURT.x,65.0,Data.Sect.COURT.y)
	var sightline := PhysicsRayQueryParameters3D.create(eye,eye.lerp(roof,.75),1,[game.player.get_rid()])
	assert(game.landscape.get_world_3d().direct_space_state.intersect_ray(sightline).is_empty(), "Summit view is obstructed")
	print("SUMMIT_LOOKOUT_OK supported shrine, walkable rim and clear valley view")

func _check_spring_circuit(mountain: Node3D) -> void:
	var brook: Array = Data.Journey.SECT_SPRING.data.brook
	assert(mountain.find_child("SnowmeltBrook",true,false) is MeshInstance3D)
	for i in range(1,brook.size()-1):
		var a: Array = brook[i-1]
		var b: Array = brook[i]
		assert(b[2] < a[2])
		var at := Vector2(b[0],b[1])
		var depth := Data.Journey.water_level(at)-Geo.floor_at(at)
		assert(depth > .06 and depth < .84, "Unwadeable brook at %s, depth %.2f" % [at,depth])
	var pond := Data.Journey.spring_center
	for offset: float in [8.1,5.,1.]:
		var at := pond+Vector2.RIGHT*offset
		var depth := Data.Journey.water_level(at)-Geo.floor_at(at)
		assert(depth > .08 and (depth < .85 if offset > 7 else depth > 1.5))
	assert(await _walk_trail(PackedVector2Array([Geo.descent[-1],pond+Vector2(8.4,0),pond+Vector2(3.3,0)])))
	assert(game._swimming, "The pebbled shore must lead into swimming depth")
	var circuit := PackedVector2Array([Data.Sect.COURT,Vector2(-58,-218),Vector2(-48,-218),
		Vector2(-45,-211),Vector2(-45,-206),Vector2(-46,-199),Geo.bridge_start,Geo.bridge_end,Vector2(-68,-165)])
	circuit.append_array(Geo.trails[5].slice(-2))
	circuit.append_array(Geo.trails[6].slice(1))
	circuit.append_array(Geo.descent.slice(1))
	circuit.append_array(Geo.garden_walk.slice(1))
	assert(await _walk_trail(circuit))
	print("SNOWMELT_LOOP_OK continuous court, bridge, peak, stream, waterfall and lotus pool")

func _check_chain_bridge_and_garden(mountain: Node) -> void:
	var tree := mountain.get_node("AncientGinkgo")
	var crown := tree.find_child("*", true, false) as MeshInstance3D
	assert(crown != null and crown.get_aabb().size.y > 22 and crown.get_aabb().size.x > 21)
	var patch := mountain.get_node("SpringLotuses")
	assert(patch.get_child_count() >= 8 and patch.find_children("*", "CollisionObject3D", true, false).is_empty())
	for lotus: Node3D in patch.get_children():
		var p := lotus.global_position
		assert(is_equal_approx(p.y, Data.Journey.spring_level) and Geo.floor_at(Vector2(p.x,p.z)) < p.y - 0.08)
	var body := mountain.get_node("CloudChainBridge/DeckAndRails")
	var space := game.landscape.get_world_3d().direct_space_state
	var midpoint := Geo.bridge_start.lerp(Geo.bridge_end, 0.5)
	var deck := Geo.bridge_floor(midpoint)
	var bed := Geo.floor_at(midpoint)
	assert(deck - bed > 10.0)
	for t: float in [0.10, 0.3, 0.5, 0.7, 0.85]:
		var spot := Geo.bridge_start.lerp(Geo.bridge_end,t)
		var surface := Vector3(spot.x, Geo.bridge_floor(spot), spot.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(surface + Vector3.UP, surface - Vector3.UP))
		assert(hit.get("collider") == body and absf(hit.position.y - surface.y) < 0.035)
	var horizontal := Geo.bridge_direction.orthogonal()
	for sign_value: float in [-1,1]:
		var from := Vector3(midpoint.x, deck + 0.65, midpoint.y)
		var to := from + Vector3(horizontal.x,0,horizontal.y) * sign_value * 2.0
		var ray := PhysicsRayQueryParameters3D.create(from,to)
		ray.hit_back_faces = true
		assert(space.intersect_ray(ray).get("collider") == body)
	var path := PackedVector2Array([Vector2(-45,-206), Vector2(-46,-199), Geo.bridge_start, midpoint, Geo.bridge_end, Vector2(-68,-165)])
	assert(await _walk_trail(path))
	path.reverse()
	assert(await _walk_trail(path))
	for upper: bool in [true,false]:
		game._ground_teleport(midpoint, 0.0, INF if upper else -INF)
		for i in 15: await physics_frame
		var pos := game.player.position
		assert(game.player.is_on_floor() and game.party._valid_pose(pos, 0.0))
		assert(absf(pos.y - (deck if upper else bed)) < 0.30)
		assert((game._area() == Geo.BRIDGE_TITLE) == upper)
		assert(absf(game._spell_surface(midpoint).y - pos.y) < 0.30)
		game.progress.set_journey_checkpoint(game._capture_journey())
		game._ground_teleport(Data.Sect.START, 0)
		game._restore_journey()
		assert(game._location().distance_to(midpoint) < 0.25 and absf(game.player.position.y-pos.y) < 0.36)
	print("CROSSING_GARDEN_OK bidirectional crossing, rails, both checkpoint levels, ginkgo and lotus stands")

func _walk_trail(trail: PackedVector2Array) -> bool:
	game._ground_teleport(trail[0], 0.0)
	for i in 10: await physics_frame
	var forward := InputEventKey.new()
	forward.physical_keycode = KEY_W
	forward.pressed = true
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	for i in range(1, trail.size()):
		var limit := ceili(game._location().distance_to(trail[i]) * 30.0) + 90
		for frame in limit:
			var offset := trail[i] - game._location()
			if offset.length() < 0.55:
				break
			game.yaw = atan2(-offset.x, -offset.y)
			await physics_frame
		if game._location().distance_to(trail[i]) >= 0.55:
			push_error("Ridge path blocked between %s and %s at %s" % [trail[i-1], trail[i], game.player.position])
			return false
	forward.pressed = false
	Input.parse_input_event(forward)
	Input.flush_buffered_events()
	return true

