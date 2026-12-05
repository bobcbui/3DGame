extends SceneTree

const Houses := preload("res://games/cultivation/cultivation_houses.gd")
const Atlas := Houses.Atlas
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
var game: Session
var pictures := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var total := 0
	var sites := 0
	var families := {}
	for y in 10:
		for x in 10:
			var region := Atlas.site(Vector2i(x,y))
			if region.kind>1 or region.id=="home": continue
			var lots := Houses.plots(region)
			assert(lots.size() >= (5 if region.kind==1 else 4),"%s only has %d plots" % [region.id,lots.size()])
			sites += 1
			total += lots.size()
			for lot: Dictionary in lots:
				families[lot.style] = true
				assert(not lot.walls.grow(.32).has_point(Houses.safe_checkpoint(lot.point)))
				for point: Vector2 in Houses._reserves(region.id):
					assert(not lot.yard.grow(2.0).has_point(point))
			Houses._plans.erase(region.id)
			assert(Houses.plots(region)==lots)
	assert(families.size()==Houses.Patterns.data.size())
	if not OS.get_cmdline_user_args().is_empty():
		pictures = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(pictures)
	game = Session.new()
	game.character_data = Profile.defaults()
	game.profile_path = ""
	game.map_loading_enabled = false
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not game.initial_content_built:
		await game.initial_content_ready
	await _settle()
	assert(game.player.is_on_floor())
	var old_houses := get_nodes_in_group("cultivation_houses")
	assert(old_houses.size()==8,"Expected a house at each original residential site")
	for house: Node3D in old_houses:
		var span: Vector2 = house.get_meta("floor_size")
		var foot := house.to_global(Vector3(0,0,span.y*.5+(2.7 if house.name.contains("stilt") else .85)))
		# A stone approach can stand above the terrain at a terraced doorway.
		var floor_space := game.landscape.get_world_3d().direct_space_state
		var footing := floor_space.intersect_ray(PhysicsRayQueryParameters3D.create(
			foot+Vector3.UP*.42,foot-Vector3.UP*.42,1,[game.player.get_rid()]))
		assert(not footing.is_empty() and footing.normal.y>.65,str(house.name))
		for id: String in game.Data.Cities.SITES:
			for p: Vector2 in [game.Data.city_gate_point(id),game.Data.Cities.practice_point(id)]:
				var local := house.to_local(Vector3(p.x,house.global_position.y,p.y))
				assert(absf(local.x)>span.x*.5+.32 or absf(local.z)>span.y*.5+.32,"%s / %s" % [id,house.name])
	var court: Vector2 = game.Data.Sect.COURT
	var origin := Vector3(court.x,game.player.position.y,court.y)
	await _photo("云岭宗门",origin+Vector3(-2.3,3.1,-3.9),origin+Vector3(.2,4.6,11.3))
	for cell in [Vector2i(1,0),Vector2i(3,0),Vector2i(0,1)]:
		var region := Atlas.site(cell)
		game._travel(region.id)
		game.journal.close_page()
		await _settle()
		assert(game.player.is_on_floor())
		var lots := Houses.plots(region)
		var space := game.landscape.get_world_3d().direct_space_state
		for lot: Dictionary in lots:
			var front := Vector3(sin(lot.yaw),0,cos(lot.yaw))
			var door := Vector3(lot.point.x,lot.level+2.1,lot.point.y)
			var ray := PhysicsRayQueryParameters3D.create(door+front*(Houses.dimensions(lot.style,lot.variant).y*.5+1.8),door,1,[game.player.get_rid()])
			var hit := space.intersect_ray(ray)
			assert(not hit.is_empty() and hit.collider.get_parent().is_in_group("cultivation_houses"),str(lot))
			var sill: Vector2 = lot.point+Vector2(front.x,front.z)*(Houses.dimensions(lot.style,lot.variant).y*.5+(.18+2.44 if lot.style=="stilt" else .76))
			if lot.level-Atlas.height(sill)>.16:
				var start := Vector3(sill.x,lot.level+.55,sill.y)+front*.40
				hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*2.6,1,[game.player.get_rid()]))
				assert(not hit.is_empty() and hit.normal.y>.75 and hit.position.y>Atlas.height(Vector2(start.x,start.z))+.03,"Threshold at %s" % sill)
		var p := Vector3(region.point.x,Atlas.height(region.point),region.point.y)
		var hero: Vector3 = game.player.position
		if cell == Vector2i(1,0):
			var home: Dictionary = lots[0]
			var face := Vector3(sin(home.yaw),0,cos(home.yaw))
			var side := Vector3(face.z,0,-face.x)
			var door := Vector3(home.point.x,home.level,home.point.y)
			game._ground_teleport(home.point+Vector2(face.x,face.z)*6.1,home.yaw+PI)
			await _settle()
			await _photo("花坞街边人家",door+face*16+side*6.3+Vector3.UP*3.1,door+Vector3.UP*3.4)
		if cell == Vector2i(3,0):
			var middle := Vector2.ZERO
			for lot: Dictionary in lots:
				middle += Vector2(lot.point)
			middle /= lots.size()
			var aim := Vector3(middle.x,p.y+2.2,middle.y)
			await _photo("星渡古城街区",aim+Vector3(34,27,45),aim,52)
		if cell == Vector2i(0,1):
			await _photo("水镇街口",hero+Vector3(-3,4,-5),p+Vector3(19,4.7,18))
	print("SETTLEMENT_HOUSES_OK sites=%d houses=%d styles=%d" % [sites,total,families.size()])
	game.queue_free()
	await process_frame
	quit()

func _settle() -> void:
	for i in 28:
		await physics_frame

func _photo(title: String, eye: Vector3, aim: Vector3, fov := 68.0) -> void:
	if pictures.is_empty(): return
	var camera := Camera3D.new()
	camera.fov = fov
	game.landscape.add_child(camera)
	camera.position = eye
	camera.look_at(aim)
	camera.make_current()
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	assert(game.viewport.get_texture().get_image().save_png(pictures.path_join(title+".png"))==OK)
	game.camera.make_current()
	camera.queue_free()
