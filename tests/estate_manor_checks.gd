extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Villa := Game.Estate.Villa
var game: Game
var folder := ""
var file := "user://two-storey-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(190,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder=args[0]
		assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	var store := Game.Inventory.new(file)
	assert(store.set_preference("first_person",true))
	assert(store.set_preference("keys",{"view":KEY_V}))
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 8: await physics_frame
	game._focused=true
	game._sync_lock()
	assert(game.indoors and game._locked and not game._first_person_view())
	key(KEY_Z)
	key(KEY_V)
	assert(not game._first_person_view() and not game._bindings.has("view"))
	await explore_castle()
	await visit_courtyard()
	await explore_house()
	await cross_to_mainland()
	await bridge_transport_limit()
	await control_checks()
	await horse_checks()
	if not folder.is_empty(): await pictures()
	game.free()
	for path in [file,store.path,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_CASTLE_OK island spawn, courtyard services, pedestrian restrictions, bridge, stairs, legacy furnishings and riding")
	quit()

func key(code: Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	game._input(e)

func button(which: MouseButton, down: bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=which
	e.pressed=down
	game._input(e)

func forward(down: bool, code:=KEY_W) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func walk_to(p: Vector2, frames:=250) -> bool:
	return await walk_world_to(Game.Estate.CASTLE_SITE-p,frames)

func walk_world_to(p: Vector2, frames:=250) -> bool:
	forward(true)
	for i in frames:
		var at:=Vector2(game.player.position.x,game.player.position.z)
		var direction:=p-at
		if direction.length()<.23:
			forward(false)
			return true
		game.yaw=atan2(-direction.x,-direction.y)
		await physics_frame
	forward(false)
	print("Stopped at ", game.player.position, " while walking to ",p)
	for i in game.player.get_slide_collision_count():
		var hit := game.player.get_slide_collision(i)
		print("Collision at ",hit.get_position()," normal ",hit.get_normal()," with ",hit.get_collider())
	return false

func pause_feet() -> void:
	for i in 14: await physics_frame
	game._update_location()
	game._refresh()

func explore_castle() -> void:
	var estate := game.estate
	var castle := estate.outside.get_node("LakesideCastle") as Node3D
	assert(castle.scene_file_path.ends_with("lakeside_castle.glb"))
	var model_bounds := AABB()
	for part: MeshInstance3D in castle.find_children("*","MeshInstance3D",true,false):
		model_bounds = model_bounds.merge(part.global_transform*part.get_aabb())
	assert(model_bounds.size.x > 44.0 and model_bounds.size.z > 30.0 and model_bounds.size.y > 22.0)
	assert(await walk_to(Vector2(0,-17.5),490))
	await pause_feet()
	assert(game.indoors and game.hud.area.text == "藏书大厅")
	assert(game.hud.mini.inside and not game.hud.mini.upper_floor)
	assert(await walk_to(Vector2(0,4.6),490))
	var stair_x := Villa.stair.get_center().x
	assert(await walk_to(Vector2(stair_x,4.62)))
	assert(await walk_to(Vector2(stair_x,-4.7)))
	assert(await walk_to(Vector2(0,-4.8)))
	assert(await walk_to(Vector2(0,-16.0),310))
	await pause_feet()
	assert(game.indoors and game.hud.area.text == "城堡长廊")
	assert(game.hud.chart.upper_floor and absf(game.player.position.y-estate.castle_height-Villa.level_y)<.18)
	assert(estate.protection_at(Game.Estate.CASTLE_SITE-Vector2(0,-6),.65,true) != "")
	var builder := game.construction
	var reading_spot := Game.Estate.CASTLE_SITE-Vector2(-5,-12)
	assert(builder.error_at(Game.Inventory.DESK,reading_spot,"",true).is_empty())
	var row := builder.make_row(Game.Inventory.DESK,game.inventory.player_id(),reading_spot,0,{"upper":true})
	assert(row.upper and row.room == "城堡长廊")
	var original_desk := {"item":Game.Inventory.DESK,"owner":game.inventory.player_id(),"room":"书房","x":-13.0,"z":-2.0,"yaw":.25}
	var original_lamp := {"x":-2.9,"z":-1.4,"room":"二楼起居厅","upper":true}
	var marker := Game.Inventory.make_id()
	builder.apply_snapshot({marker:original_desk})
	assert(Vector2(builder.models[marker].position.x,builder.models[marker].position.z) == Game.Estate.CASTLE_SITE-Vector2(-13,-2))
	assert(absf(angle_difference(builder.models[marker].rotation.y,.25+PI)) < .001)
	assert(builder.position_of(original_lamp) == Game.Estate.CASTLE_SITE-Vector2(-2.9,-1.4))
	assert(builder.position_of({"room":"","x":-13.0,"z":-2.0}) == Vector2(-13,-2))
	builder.apply_snapshot(game.inventory.data.placements)
	game._walk_to(estate.castle_point(Vector3(0,.05,3.8)))
	await pause_feet()

func explore_house() -> void:
	var base:=game.estate.castle_height
	var cx:=Villa.stair.get_center().x
	assert(await walk_to(Vector2(0,4.6)))
	assert(await walk_to(Vector2(cx,4.62)))
	assert(await walk_to(Vector2(cx,.2)))
	assert(game.player.position.y-base>1.5 and game.player.position.y-base<2.65)
	assert(await walk_to(Vector2(cx,-4.65)))
	await pause_feet()
	assert(absf(game.player.position.y-base-Villa.level_y)<.18 and game.indoors)
	assert(game.hud.mini.upper_floor and game.hud.area.text=="二楼起居厅")
	assert(await walk_to(Vector2(.1,-4.8)))
	assert(await walk_to(Vector2(0,4.95)))
	await pause_feet()
	assert(game._near()=="door_balcony")
	var before:=game.player.position
	button(MOUSE_BUTTON_RIGHT,true)
	assert(not game._first_person_view())
	button(MOUSE_BUTTON_RIGHT,false)
	key(KEY_F)
	assert(game.estate.doors.balcony.opened and before.distance_to(game.player.position)<.01)
	for i in 47: await physics_frame
	assert(await walk_to(Vector2(0,8.6)))
	await pause_feet()
	assert(game.hud.area.text=="观湖阳台" and game.hud.chart.upper_floor)
	game.yaw=0
	forward(true)
	for i in 64: await physics_frame
	forward(false)
	var local_z := Game.Estate.CASTLE_SITE.y-game.player.position.z
	assert(local_z<Villa.balcony.end.y and local_z>9.1)
	assert(absf(game.player.position.y-base-Villa.level_y)<.18)
	assert(await walk_to(Vector2(0,4.7)))
	assert(await walk_to(Vector2(-3.0,2.2)))
	await pause_feet()
	var bag:=game.inventory
	var builder:=game.construction
	var point:=Game.Estate.CASTLE_SITE-Vector2(-2.9,-1.4)
	assert(bag.award_once("stairs-fixture",{Game.Inventory.DESK:1}))
	assert(builder.edit("place",bag.player_id(),Game.Inventory.make_id(),Game.Inventory.DESK,point,0,true).is_empty())
	assert(builder.edit("place",bag.player_id(),Game.Inventory.make_id(),Game.Inventory.DESK,point,0,true,{"upper":true,"undoable":true}).is_empty())
	var id:=builder.nearest(point,.5,true)
	assert(id!="" and id!=builder.nearest(point,.5,false))
	var copy:=Game.Inventory.new(file)
	builder.apply_snapshot(copy.data.placements)
	assert(builder.models[id].position.y>base+4 and copy.data.placements[id].upper)
	assert(not builder.error_at(Game.Inventory.LAMP,Game.Estate.CASTLE_SITE-Villa.stair.get_center(),"",true).is_empty())
	assert(not builder.error_at(Game.Inventory.LAMP, Vector2(42,33),"",true).is_empty())
	assert(builder.edit("undo",bag.player_id(),Game.Inventory.make_id(),"",point,0,true).is_empty())
	assert(await walk_to(Vector2(0,-4.9)))
	assert(await walk_to(Vector2(cx,-4.8)))
	assert(await walk_to(Vector2(cx,4.8)))
	await pause_feet()
	assert(absf(game.player.position.y-base)<.15 and not game.hud.chart.upper_floor)

func visit_courtyard() -> void:
	const Estate := Game.Estate
	const Courtyard := Estate.Courtyard
	var castle := game.estate
	assert(await walk_to(Vector2(0,-24.3),620))
	await pause_feet()
	assert(game.indoors and game.hud.mini.inside and castle.location_name(game.player.global_position)=="内庭公园")
	assert(castle.courtyard.staff.size()==3)
	assert(game.hud._activities_caption.text=="城堡导览" and game.hud.task.text.contains("内庭公园"))
	key(KEY_B)
	assert(game._page=="bag")
	for caption: Label in game.hud._page_body.find_children("Caption","Label",true,false):
		assert(caption.text != "庄园卡丁车")
	key(KEY_B)
	for transport: Node3D in [game.horse,game.activities.kart]:
		var parked := Vector2(transport.global_position.x,transport.global_position.z)
		assert(not Estate.Geo.pedestrian_only(parked))
		transport.global_position = game.player.global_position
	await pause_feet()
	assert(game.horse.global_position.is_equal_approx(castle.ground(Estate.HORSE_SITE)))
	assert(game.activities.kart.global_position.is_equal_approx(castle.ground(Estate.GARAGE+Vector2(0,2))+Vector3.UP*.12))
	for i in Courtyard.TITLES.size():
		var chart := game.hud.chart
		var arrival := Courtyard.map_arrival(i)
		var pin: Vector2 = Estate.CASTLE_SITE-arrival
		key(KEY_J)
		assert(game._page=="pastimes" and game.hud._page_title.text=="城堡导览")
		var guide_button := game.hud._page_body.get_child(i+1) as Button
		var caption := guide_button.find_child("Caption",true,false) as Label
		assert(caption.text.begins_with(Courtyard.TITLES[i]))
		guide_button.pressed.emit()
		assert(game._page.is_empty() and chart.waypoint.is_equal_approx(pin) and game.hud.mini.waypoint.is_equal_approx(pin))
		assert(chart._select_point(chart.project(pin)+Vector2(4,0)).is_equal_approx(pin))
		assert(Estate.Geo.pedestrian_only(pin) and not castle.drivable(pin))
		assert(Courtyard.room_at(arrival)==Courtyard.TITLES[i])
		if i < Courtyard.ACTIONS.size(): assert(Courtyard.nearest_service(arrival)==Courtyard.ACTIONS[i])
	assert(Estate.Geo.pedestrian_only(Estate.CASTLE_SITE) and Estate.Geo.pedestrian_only(Estate.Geo.LAKE_BRIDGE_WEST))
	assert(not castle.drivable(Estate.Geo.LAKE_BRIDGE_WEST) and not castle.drivable(Estate.Geo.LAKE_BRIDGE_EAST))
	assert(not Estate.Geo.pedestrian_only(Estate.HORSE_SITE) and castle.drivable(Estate.GARAGE))
	assert(not castle.drivable(Estate.GATE))
	game.activities.enter_car(game)
	assert(not game.activities.car)
	game._mount()
	assert(not game.mounted)
	game.room.mode = game.room.Mode.HOST
	for ride: int in [1,2]:
		game.room.update_presence(game.player.global_position,0.0,ride)
		assert(game.room.positions[game.inventory.player_id()][2]==0)
	game.room.positions.clear()
	game.room.mode = game.room.Mode.SOLO
	assert(await walk_to(Vector2(0,-28.7)))
	assert(await walk_to(Courtyard.SERVICE[0],410))
	game.health = 56
	game.combat.endurance = 28.0
	await pause_feet()
	assert(game._near()=="court_dining")
	key(KEY_F)
	assert(game._page=="talk" and game.health==100 and game.combat.endurance==100.0)
	game._show("")
	assert(await walk_to(Vector2(0,-28.7),410))
	assert(await walk_to(Vector2(0,-25.9)))
	assert(await walk_to(Courtyard.SERVICE[1],410))
	await pause_feet()
	assert(game._near()=="court_smith")
	var old_rank := game.armory.level("sword")
	var old_points := game.armory.credits()
	key(KEY_F)
	assert(game._page=="court_smith" and game.hud._page_panel.visible)
	(game.hud._page_body.get_child(1) as Button).pressed.emit()
	assert(game.armory.level("sword")==old_rank+1 and game.armory.credits()==old_points-old_rank*2)
	game._show("")
	assert(await walk_to(Vector2(0,-25.9),410))
	assert(await walk_to(Vector2(2.95,-30.45)))
	assert(await walk_to(Vector2(2.95,-34.0)))
	assert(await walk_to(Courtyard.SERVICE[2],370))
	await pause_feet()
	assert(game._near()=="court_fruit")
	game.health = 60
	key(KEY_F)
	assert(game._page=="court_fruit" and game.hud._page_panel.visible)
	(game.hud._page_body.get_child(0) as Button).pressed.emit()
	assert(game._page=="" and game.health==85)
	game.combat.endurance = 41.0
	key(KEY_F)
	(game.hud._page_body.get_child(1) as Button).pressed.emit()
	assert(game._page=="" and game.combat.endurance==76.0)
	print("ESTATE_COURTYARD_OK walked to four venues, tried fruit, had a meal and upgraded a blade")
	game._walk_to(castle.castle_point(Vector3(0,.05,3.8)))
	await pause_feet()

func cross_to_mainland() -> void:
	const Estate := Game.Estate
	const Geo := Estate.Geo
	assert(await walk_to(Vector2(0,4.70)))
	await pause_feet()
	assert(game._near()=="door_gate")
	key(KEY_F)
	for i in 32: await physics_frame
	assert(game.estate.gate_door.opened)
	var foot := game.estate.trails.roads[0] as AStar2D
	var route := foot.get_point_path(foot.get_closest_point(Estate.GATE),foot.get_closest_point(Geo.LAKE_OVERLOOK))
	assert(route.has(Geo.LAKE_BRIDGE_EAST) and route.has(Geo.LAKE_BRIDGE_WEST))
	assert(not Geo.playable(Vector2(-85,120)))
	for target: Vector2 in route:
		var at := Vector2(game.player.position.x,game.player.position.z)
		var frames := ceili(at.distance_to(target)*60.0/3.2)+100
		assert(await walk_world_to(target,frames))
		assert(game.player.is_on_floor())
	assert(not game.indoors and game.player.position.y > Geo.LAKE_LEVEL)
	assert(game.hud._activities_caption.text == "庄园活动")
	key(KEY_J)
	assert(game.hud._page_title.text == "庄园活动")
	key(KEY_J)

func bridge_transport_limit() -> void:
	const Geo := Game.Estate.Geo
	var landing := Geo.LAKE_BRIDGE_EAST+Vector2(1,9)
	game._walk_to(game.estate.ground(landing)+Vector3.UP*.08)
	await pause_feet()
	assert(not game.indoors and Geo.pedestrian_only(landing))
	var school := game.outings.school
	school.skills["recall"] = true
	school.whistle()
	assert(not school.calling)
	assert(not school.walkable(Vector2(-174,106),Vector2(-174,107),Vector2.DOWN))
	var headland := Vector2(-174,100)
	game.horse.position = game.estate.ground(headland)
	game.horse.rotation.y = 0.0
	game._walk_to(game.estate.ground(headland)+Vector3.UP*.08)
	await pause_feet()
	game._mount()
	assert(game.mounted)
	game.yaw = PI
	forward(true)
	for i in 136: await physics_frame
	forward(false)
	await pause_feet()
	var point := Vector2(game.player.position.x,game.player.position.z)
	assert(game.mounted and point.y > headland.y+3.0 and not Geo.pedestrian_only(point))
	assert(not Geo.pedestrian_only(Vector2(game.horse.position.x,game.horse.position.z)))
	game._dismount(true)
	assert(not game.mounted)
	game.horse.position = game.estate.ground(Game.Estate.HORSE_SITE)
	var garage := game.activities.kart.position
	game._walk_to(garage)
	await pause_feet()
	game.activities.enter_car(game)
	assert(game.activities.car)
	game._walk_to(game.estate.ground(landing)+Vector3.UP*.08)
	await pause_feet()
	var retreated := Vector2(game.player.position.x,game.player.position.z)
	assert(game.activities.car and not Geo.pedestrian_only(retreated))
	assert(not Geo.pedestrian_only(Vector2(game.activities.kart.position.x,game.activities.kart.position.z)))
	game.activities.leave_car(game)
	game.activities.park_at_garage(game)

func control_checks() -> void:
	var w:=game.estate
	game._walk_to(w.ground(Game.Estate.RANGE_SITE+Vector2(0,2)) + Vector3.UP*.04)
	await pause_feet()
	assert(not game.indoors and not game._first_person_view() and game.camera.get_cull_mask_value(game.LOCAL_AVATAR_LAYER))
	key(KEY_C)
	assert(game._crouched and game.character.motion.low_stance and game.player.get_child(0).shape.height<1.65)
	key(KEY_C)
	assert(not game._crouched and game.player.get_child(0).shape.height>1.7)
	var stamina:=game.stamina
	game.yaw=-PI*.5
	forward(true)
	forward(true,KEY_SHIFT)
	for i in 28: await physics_frame
	assert(game._sprinting() and is_equal_approx(game.stamina,stamina) and game.combat.motion_left<=0)
	assert(Vector2(game.player.velocity.x,game.player.velocity.z).length()>5.4)
	forward(false,KEY_SHIFT)
	forward(false)
	button(MOUSE_BUTTON_RIGHT,true)
	game._refresh()
	assert(game.combat.equipped==Game.Weapon.GUN and game._first_person_view() and not game.camera.get_cull_mask_value(game.LOCAL_AVATAR_LAYER))
	button(MOUSE_BUTTON_RIGHT,false)
	assert(not game._first_person_view() and game.camera.get_cull_mask_value(Game.Estate.PLACE_LABEL_LAYER))
	key(KEY_2)
	assert(game.combat.equipped==Game.Weapon.GUN and game.firearm.id=="auto_pistol")
	key(KEY_3)
	assert(game.combat.equipped==Game.Weapon.SWORD)
	button(MOUSE_BUTTON_LEFT,true)
	for i in 25: await physics_frame
	button(MOUSE_BUTTON_LEFT,false)
	assert(game.combat.active_skill==Game.Skill.CHARGED and not game._first_person_view())
	key(KEY_1)
	assert(game.combat.equipped==Game.Weapon.GUN and game.firearm.id=="carbine")
	var rounds:=game.firearm.rounds
	button(MOUSE_BUTTON_RIGHT,true)
	key(KEY_Z)
	for i in 3: await physics_frame
	assert(game._first_person_view() and game.firearm.view.visible and not game.camera.get_cull_mask_value(Game.Estate.PLACE_LABEL_LAYER))
	button(MOUSE_BUTTON_LEFT,true)
	for i in 42: await physics_frame
	button(MOUSE_BUTTON_LEFT,false)
	var fired:=game.firearm.rounds
	assert(rounds-fired>=3)
	button(MOUSE_BUTTON_RIGHT,false)
	for i in 12: await physics_frame
	assert(fired==game.firearm.rounds and not game._first_person_view() and not game.firearm.view.visible)
	key(KEY_R)
	assert(game.firearm.reload_left>0)
	button(MOUSE_BUTTON_RIGHT,true)
	game._show("map")
	game._show("")
	assert(not game._aim and not game._trigger_held and not game._first_person_view())
	game._equip(Game.Weapon.GUN)

func horse_checks() -> void:
	var mount:=game.horse
	assert(mount.knees.size()==4 and mount.ears.size()==2 and mount.saddle_height()>1.65 and mount.saddle_height()<1.84)
	game._walk_to(mount.position+Vector3(1,0,0))
	game._update_location()
	key(KEY_F)
	assert(game.mounted and not game._first_person_view())
	game.yaw=0.1
	forward(true)
	for i in 40: await physics_frame
	assert(mount.knees.any(func(k): return absf(k.rotation.x)>.12))
	assert(mount.reins.get_blend_shape_value(0)>.98)
	assert(mount.global_position.distance_to(game.player.position)<.1)
	var hips:=game.character.skeleton.global_transform*game.character.skeleton.get_bone_global_pose(game.character.motion.pelvis).origin
	assert(absf(hips.y-mount.seat.global_position.y)<.15)
	var rig:=game.character.skeleton
	for limb in game.character.motion.limbs:
		var ankle:=mount.body.to_local(rig.to_global(rig.get_bone_global_pose(limb.foot).origin))
		var wrist:=mount.body.to_local(rig.to_global(rig.get_bone_global_pose(limb.hand).origin))
		assert(ankle.distance_to(Vector3(limb.side*.435,1.025,.041))<.08)
		assert(wrist.distance_to(Vector3(limb.side*.270,2.018,.243))<.09)
	forward(false)
	for i in 45: await physics_frame
	key(KEY_F)
	assert(not game.mounted)
	await pause_feet()
	assert(mount.reins.get_blend_shape_value(0)<.02)

func picture(name: String, place: Vector3, facing: Vector3) -> void:
	game.camera.global_position=place
	game.camera.look_at(facing)
	game.camera.fov=62
	for i in 6: await RenderingServer.frame_post_draw
	assert(game.viewport.get_texture().get_image().save_jpg(folder.path_join(name+".jpg"),.94)==OK)

func stand_for_picture(point: Vector3, direction:=0.0) -> void:
	game._walk_to(point,direction)
	game.set_physics_process(true)
	for i in 15: await physics_frame
	game.set_physics_process(false)

func pictures() -> void:
	game.set_physics_process(false)
	game.estate.clock.follow_host(14.0)
	await stand_for_picture(game.estate.castle_point(Vector3(2,0,13)))
	game._update_daylight(0,true)
	await castle_picture("湖心岛城堡",Vector3(23,7.8,32),Vector3(0,5.2,1))
	await stand_for_picture(game.estate.castle_point(Vector3(Villa.stair.get_center().x,Villa.stair_height(1.1)+.04,1.1)))
	await castle_picture("从客厅看橡木楼梯",Vector3(.25,1.68,5.50),Vector3(4.85,2.05,-1.4))
	await stand_for_picture(game.estate.castle_point(Vector3(-3,Villa.level_y+.05,-1.0)))
	await castle_picture("二楼起居厅",Vector3(-11,Villa.level_y+1.80,-4.65),Vector3(1.8,Villa.level_y+1.25,3.25))
	await stand_for_picture(game.estate.castle_point(Vector3(-2,Villa.level_y+.05,8.4)))
	await castle_picture("观湖阳台",Vector3(4.85,Villa.level_y+1.75,7.75),Vector3(-2,Villa.level_y+.97,10.33))
	var mount:=game.horse
	mount.position=game.estate.ground(Game.Estate.HORSE_SITE+Vector2(-5,4))
	mount.rotation.y=0
	mount.idle(.02)
	await stand_for_picture(mount.position+Vector3(-4.5,0,4.5))
	game._update_daylight(0,true)
	await picture("栗子侧身",mount.position+Vector3(3.55,1.57,2.0),mount.position+Vector3(0,1.20,.08))
	await picture("栗子马头与鞍具",mount.position+Vector3(-1.78,1.99,2.0),mount.position+Vector3(0,1.83,.78))
	game._mount()
	for i in 8: game._physics_process(1.0/60.0)
	await picture("骑乘栗子",mount.position+Vector3(4.6,2.26,2.9),mount.position+Vector3(0,1.53,.02))
	game._dismount(true)
	await stand_for_picture(game.estate.ground(Game.Estate.RANGE_SITE+Vector2(0,4)))
	game._equip(Game.Weapon.GUN)
	game.set_physics_process(true)
	game.pitch=.025
	for i in 150: await physics_frame
	assert(game.firearm.reload_left==0)
	game._refresh()
	await controls_picture("训练场肩后视角")
	button(MOUSE_BUTTON_RIGHT,true)
	await controls_picture("训练场右键瞄准")
	button(MOUSE_BUTTON_RIGHT,false)

func castle_picture(title: String, at: Vector3, aim: Vector3) -> void:
	await picture(title,game.estate.castle_point(at),game.estate.castle_point(aim))

func controls_picture(title: String) -> void:
	for i in 24: await physics_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(title+".jpg"),.94)==OK)
