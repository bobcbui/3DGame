extends "res://scripts/exploration.gd"

const Estate := preload("res://games/princess/princess_world.gd")
const Journal := preload("res://games/princess/princess_progress.gd")
const Horse := preload("res://games/princess/princess_mount.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
const HUD := preload("res://games/princess/princess_hud.gd")
const Map := preload("res://games/princess/princess_map.gd")
const Motion := preload("res://scripts/character_motion.gd")
const Island := preload("res://games/sdf/sdf_island.gd")
const HybridRig := preload("res://games/sdf/hybrid_rig.gd")
const SWORD := preload("res://games/princess/assets/royal_sword.glb")
const Combat := preload("res://games/princess/princess_combat.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Construction := preload("res://games/princess/space_construction.gd")
const Room := preload("res://games/princess/space_room.gd")
const Gallery := preload("res://games/princess/estate_gallery.gd")
const Activities := preload("res://games/princess/space_activities.gd")
const Firearm := preload("res://games/princess/space_firearm.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const Harbor := Estate.Geo.Harbor
const Caves := Estate.Underground.Plan
const Ferry := preload("res://games/princess/estate_ferry.gd")
const Gondola := preload("res://games/princess/estate_gondola.gd")
var armory: Armory
const LegacyProgress := preload("res://games/cultivation/cultivation_progress.gd")
const HIT_MASK := 1 | Estate.Target.COLLISION_LAYER | Wildling.LAYER
const Weapon := Combat.Weapon
const Skill := Combat.Skill
const CHARGE_SECONDS := .34
const QUICK_PAGES := {KEY_M: "map", KEY_L: "quest", KEY_B: "bag", KEY_K: "skills", KEY_F1: "help"}

var estate: Estate
var journal: Journal
var horse: Horse
var hud: HUD
var inventory: Inventory
var construction: Construction
var room: Room
var activities := Activities.new()
var ferry := Ferry.new()
var gondola := Gondola.new()
var outings := preload("res://games/princess/estate_outings.gd").new()
var firearm := Firearm.new()
var _presence_left := 0.0
var _visitors: Dictionary[String, RiggedAvatar] = {}
var yunlan: Island
var _avatar_seed := HybridRig.DEFAULT_SEED
var _visitor_rides: Dictionary[String, Node3D] = {}
var _last_room_mode := Room.Mode.SOLO
var _last_meal_ms := -8000
var building := false
var _build_drag := false
var _camera_grabbed := false
var _moving_placement := ""
var _preview_item := ""
var _gallery_hash := 0
var gallery: Gallery
var indoors := false
var underground := false
var _cave_safe := Vector3.ZERO
var mounted := false
var health := 100
var combat := Combat.new()
var target_ring: MeshInstance3D
var holstered := false
var _trial := ""
var _before_trial_stowed := false
var _before_trial_weapon := Weapon.GUN
var _before_trial_gun := "carbine"
var weapon_hand: BoneAttachment3D
var weapon_view: Node3D
var _wildlings: Array[Wildling] = []
var _page := ""
var _locked := false
var _alt := false
var _focused := true
var _aim := false
var _trigger_held := false
var _crouched := false
var _bindings := {}
var _shake_time := 0.0
var _grid_snap := true
var _placement_angle := 0.0
var _last_safe := Vector3.ZERO
var _legs: Array[MeshInstance3D] = []
var _travel_arms: Array[MeshInstance3D] = []
var _mirror_camera: Camera3D
var _mirror_view: SubViewport
var _view_degrees := 68.0
var _sensitivity := 1.0
var _camera_shake := true
var _last_jump := -1
var _camera_in_first_person := false
var _charge_held := false
var _charge_time := 0.0
var _notice := 0.0
var _readout := 0.0
var _resume_map_region := -1
var _teleporting := false
var _scenery_check_left := 0.0

func _prepare_session() -> void:
	# Exploration uses the flat profile for collision, wardrobe and room state.
	# Invalid packets fall back to the same saved profile as an empty launch.
	if character_data.has("version"):
		var packet := character_data
		character_data = HybridRig.DNA.decode(packet)
		if not character_data.is_empty():
			_avatar_seed = int(packet.seed)
	journal = Journal.new(profile_path)
	inventory = Inventory.new(profile_path)
	armory = Armory.new(inventory)
	combat.melee_id = armory.selection(2)
	indoors = true
	_view_degrees = float(inventory.preference("fov",68.0))
	_sensitivity = float(inventory.preference("sensitivity",1.0))
	_camera_shake = inventory.preference("shake",true)
	_bindings = inventory.preference("keys",{}).duplicate()
	_bindings.erase("view")
	for legacy: String in _bindings.keys():
		if not HUD.BINDINGS.has(legacy) or _bindings[legacy] in [KEY_C,KEY_P,KEY_X,KEY_CTRL,KEY_4]: _bindings.erase(legacy)
	yaw = 0.0
	pitch = .18
	distance = 3.75
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()

func _spawn_avatar(parent: Node3D, data: Dictionary, facing: float, layer_mask := 1) -> RiggedAvatar:
	var actor := HybridRig.new()
	if parent == player:
		actor.appearance_seed = _avatar_seed
	actor.outdoor_fabric = true
	return RiggedAvatar.spawn_in_world(parent, data, facing, layer_mask, actor)

func _create_world() -> Node3D:
	estate = Estate.new()
	estate.clock.open(inventory)
	estate.name = "LakesideEstate"
	return estate

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(36,"正在铺设湖岸、草甸与猎场地形")
	viewport.add_child(world)
	var staged := is_loading()
	estate.build_landscape(not staged)
	var initial := _initial_stream_position()
	if staged:
		estate.stream.plan(initial)
		while estate.stream.landing_chunks_pending()>0:
			if not estate.stream.load_landing_chunk(): break
			var ready := 9-estate.stream.landing_chunks_pending()
			await _initial_load_step(36.0+ready/9.0*10.0,"正在加载出生地区块 %d / 9" % ready)
	await _initial_load_step(50,"正在建造湖心岛城堡与跨湖石桥")
	estate.build_estate(true)
	yunlan = Island.new()
	yunlan.name = "YunlanIsland"
	yunlan.position = Estate.Geo.yunlan_origin()
	estate.outside.add_child(yunlan)
	if staged:
		yunlan.progress_changed.connect(func(percent: float, detail: String):
			if is_loading(): loading_screen.update_progress(52.0 + 0.12 * percent, detail))
	await yunlan.build(Estate.Geo.yunlan_terrain(), staged)
	construction = Construction.new()
	construction.name = "Construction"
	estate.outside.add_child(construction)
	construction.setup(estate, inventory)
	horse = Horse.new()
	horse.name = "栗子"
	_return_horse_to_stable()
	estate.outside.add_child(horse)
	activities.setup(self)
	await _initial_load_step(66,"正在准备衣帽间、收藏馆与庄园设施")
	estate.build_interior()
	estate.update_gate_signs(indoors)
	await _prepare_nearby_scenery(initial,loading_screen,68.0,76.0)

func _initial_stream_position() -> Vector2:
	var saved: Variant = inventory.preference("last_map_teleport",{})
	if saved is Dictionary and not saved.is_empty():
		var point := Vector2(float(saved.get("x",INF)),float(saved.get("z",INF)))
		if _safe_map_point(point): return point
	return Estate.SPAWN_SITE

func _prepare_nearby_scenery(point: Vector2, cover: LoadingScreen, start: float, finish: float) -> void:
	var jobs := estate.pending_scenery(point)
	for index in jobs.size():
		estate.load_scenery(jobs[index])
		if is_instance_valid(cover):
			await cover.stage(lerpf(start,finish,float(index+1)/jobs.size()),"正在准备附近场景")
		else:
			await get_tree().process_frame

func _spawn_position() -> Vector3:
	var saved: Variant = inventory.preference("last_map_teleport",{})
	if saved is Dictionary and not saved.is_empty():
		var point := Vector2(float(saved.get("x",INF)),float(saved.get("z",INF)))
		if _safe_map_point(point):
			indoors=false
			underground=false
			_resume_map_region=int(saved.get("region",_region_for_map_point(point)))
			if _resume_map_region<0 or _resume_map_region>=Estate.Geo.Atlas.DATA.data.regions.size():
				_resume_map_region=_region_for_map_point(point)
			yaw=float(saved.get("yaw",yaw))
			estate.stream.follow(point,true,true)
			var floor := estate.ground(point).y
			var saved_height := float(saved.get("y",floor+.10))
			var height := saved_height if saved_height>=floor and saved_height-floor<=4.5 else floor+.10
			return Vector3(point.x,height,point.y)
	return estate.castle_point(Vector3(12,.12,-1) if journal.rested else Vector3(0,.12,3.8))

func _safe_map_point(point: Vector2) -> bool:
	return point.is_finite() and Estate.Geo.Atlas.BOUNDS.has_point(point) \
		and Estate.Geo.playable(point) and Estate.Geo.wading_depth(point)<.18

func _region_for_map_point(point: Vector2) -> int:
	var nearest := INF
	var result := -1
	for region: Dictionary in Estate.Geo.Atlas.DATA.data.regions:
		var anchor := Estate.Geo.Atlas.to_world(Vector2(region.x,region.y))
		var gap := point.distance_squared_to(anchor)
		if gap>=nearest: continue
		nearest=gap
		result=int(region.id)
	return result

func _store_map_return_point(point: Vector3, region: int, facing: float) -> void:
	if not _safe_map_point(Vector2(point.x,point.z)): return
	if region<0 or region>=Estate.Geo.Atlas.DATA.data.regions.size():
		region=_region_for_map_point(Vector2(point.x,point.z))
	inventory.set_preference("last_map_teleport",{
		"x":point.x,"y":point.y,"z":point.z,"yaw":facing,"region":region})

func _map_destination(view: Dictionary) -> Vector3:
	var point: Vector2
	var height := 0.0
	if view.below:
		point=view.entry
		height=Estate.Geo.floor_at(point)
	else:
		point=Vector2(view.stand.x,view.stand.z)
		height=view.stand.y
	if not _safe_map_point(point): return Vector3.INF
	var ground := estate.ground(point).y
	if height<ground or height-ground>4.5: height=ground
	return Vector3(point.x,height+.10,point.y)

func _map_landing_clear(position: Vector3) -> bool:
	var collision := player.get_child(0) as CollisionShape3D
	if collision==null or collision.shape==null: return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=collision.shape
	query.transform=Transform3D(Basis.IDENTITY,position+collision.position)
	query.exclude=[player.get_rid()]
	query.collision_mask=player.collision_mask
	query.margin=.02
	return player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _safe_map_landing(destination: Vector3) -> Vector3:
	var origin := Vector2(destination.x,destination.z)
	if player.global_position.distance_squared_to(destination)>64.0*64.0:
		estate.stream.follow(origin,true,true)
	await get_tree().physics_frame
	var offsets: Array[Vector2]=[Vector2.ZERO]
	for ring in range(1,9):
		var radius := float(ring)*.65
		for spoke in 12:
			offsets.append(Vector2.from_angle(TAU*float(spoke)/12.0)*radius)
	for offset in offsets:
		var point := origin+offset
		if not _safe_map_point(point): continue
		var height := destination.y if offset.is_zero_approx() else estate.ground(point).y+.10
		var candidate := Vector3(point.x,height,point.y)
		if _map_landing_clear(candidate): return candidate
	return Vector3.INF

func _teleport_map_view(view_id: int, region: int) -> void:
	if _teleporting or is_loading(): return
	if _in_transit():
		_note("请先下船或离开索道，再使用区域传送")
		return
	var entries := Map.Views.travel_entries()
	var selected: Dictionary = entries.get(view_id,{})
	if not selected.is_empty() and region>=0 and int(selected.region)!=region:
		selected={}
	var destination := _map_destination(selected) if not selected.is_empty() else Vector3.INF
	if not destination.is_finite():
		var nearest := INF
		var anchor := Vector2.ZERO
		if not selected.is_empty():
			anchor=Vector2(selected.entry.x,selected.entry.y) if selected.below else Vector2(selected.stand.x,selected.stand.z)
		elif region>=0 and region<Estate.Geo.Atlas.DATA.data.regions.size():
			var row: Dictionary=Estate.Geo.Atlas.DATA.data.regions[region]
			anchor=Estate.Geo.Atlas.to_world(Vector2(row.x,row.y))
		for candidate: Dictionary in entries.values():
			if region>=0 and int(candidate.region)!=region: continue
			var target := _map_destination(candidate)
			if not target.is_finite(): continue
			var gap := Vector2(target.x,target.z).distance_squared_to(anchor)
			if gap>=nearest: continue
			nearest=gap
			selected=candidate
			destination=target
	if not destination.is_finite():
		_note("这个区域暂时没有安全传送点")
		return
	if activities.car: activities.leave_car(self)
	if mounted:
		_dismount(true)
		_return_horse_to_stable()
	_crouched=false
	character.motion.low_stance=false
	_set_capsule(false)
	_teleporting = true
	var previous := Vector2(player.global_position.x,player.global_position.z)
	var was_physics_processing := is_physics_processing()
	set_physics_process(false)
	var cover := LoadingScreen.new()
	cover.build("我的空间",preload("res://games/princess/assets/estate_cover.webp"))
	add_child(cover)
	loading_screen = cover
	_sync_lock()
	await cover.stage(0,"正在准备传送")
	var target := Vector2(destination.x,destination.z)
	estate.stream.plan(target)
	while estate.stream.landing_chunks_pending()>0:
		if not estate.stream.load_landing_chunk(): break
		var ready := 9-estate.stream.landing_chunks_pending()
		await cover.stage(10.0+ready/9.0*55.0,"正在加载目的地区块 %d / 9" % ready)
	await _prepare_nearby_scenery(target,cover,65.0,85.0)
	await cover.stage(90,"正在确认安全落点")
	if estate.stream.landing_chunks_pending()>0:
		destination = Vector3.INF
	else:
		destination=await _safe_map_landing(destination)
	if not destination.is_finite():
		estate.stream.follow(previous,true,true)
		loading_screen = null
		cover.queue_free()
		set_physics_process(was_physics_processing)
		_teleporting = false
		_sync_lock()
		_note("附近没有空旷的安全落点，请换一个传送点")
		return
	region=int(selected.region)
	indoors=false
	if underground:
		estate.caves.structure.hide()
		camera.environment = null
		camera.far = 1450.0
	underground=false
	estate.update_gate_signs(false)
	combat.clear()
	_clear_weapon_input()
	if is_instance_valid(weapon_hand): weapon_hand.visible=true
	var facing := deg_to_rad(float(selected.yaw)) if not selected.below else yaw
	_show("")
	_walk_to(destination,facing)
	_last_safe = destination
	_update_daylight(0.0,true)
	_resume_map_region=region
	_store_map_return_point(destination,region,facing)
	await cover.stage(100,"传送完成")
	loading_screen = null
	cover.queue_free()
	set_physics_process(was_physics_processing)
	_teleporting = false
	_sync_lock()
	_refresh()
	_note("已抵达%s · 下次进入会从此处继续" % str(selected.name))

func _finish_session_setup() -> void:
	camera.fov = 59.0
	camera.far = 1450.0
	_setup_mirror()
	_rebuild_legs()
	character.enable_outdoor_fabric()
	var ring := TorusMesh.new()
	ring.inner_radius = .52
	ring.outer_radius = .58
	ring.rings = 30
	ring.ring_segments = 7
	target_ring = _effect(ring,Color("f7c477"),Vector3.ZERO)
	if indoors: target_ring.reparent(estate.outside)
	target_ring.hide()
	firearm.setup(self)
	firearm.select(self,armory.selection(0))
	_equip(Weapon.GUN)
	room = Room.new()
	room.name = "SpaceRoom"
	add_child(room)
	room.setup(inventory, construction, character_data)
	room.deliver_hunt_rewards()
	outings.setup(self)
	room.changed.connect(_room_changed)
	room.visitor_left.connect(func(actor: String): activities.visitor_left(self,actor))
	room.message.connect(_room_notice)
	room.activity_received.connect(func(kind: String, values: Dictionary, actor: String): activities.receive(self, kind, values, actor))
	_room_changed()
	_update_daylight(0.0, true)
	estate.update_gate_signs(indoors)
	_refresh()
	if _resume_map_region>=0: hud.focus_map_region(_resume_map_region)
	if not is_loading(): _loading_visibility_changed()

func _hud() -> void:
	hud = HUD.new()
	hud.armory=armory
	add_child(hud)
	hud.build(str(character_data.get("name","旅人")))
	var tracks:=clampi(int(inventory.preference("white_crag_track",0)),0,Estate.Geo.TIGER_TRAIL.size()-1)
	if tracks>0 and inventory.count(Inventory.TIGER_CLOTH)==0: hud._waypoints[0]=Estate.Geo.TIGER_TRAIL[tracks]
	hud.close_requested.connect(func(): _show(""))
	hud.map_teleport_requested.connect(_teleport_map_view)
	hud.page_requested.connect(_toggle_page)
	hud.exit_requested.connect(_exit)
	hud.skill_requested.connect(func(index: int):
		if not _in_transit() and not underground: combat.cast(self,index))
	hud.weapon_requested.connect(_switch_slot)
	hud.armory_action.connect(_armory_action)
	hud.weapon_action_requested.connect(func():
		_weapon_action()
		_refresh())
	hud.interaction_requested.connect(_interact)
	hud.build_requested.connect(_toggle_build)
	hud.placement_requested.connect(_place_item)
	hud.item_hovered.connect(func(item: String):
		if building:
			_preview_item=item
			_update_preview())
	hud.course_requested.connect(func():
		if not building or not outings.host_world(): return
		_set_build(false)
		outings.courses.editing=true
		_show("routes"))
	hud.edit_requested.connect(func(action: String):
		if building and action=="undo": _undo_build())
	hud.mark_requested.connect(func(): activities.marks.request(self,true))
	hud.gallery_route_requested.connect(func():
		hud._waypoints[0]=Estate.STAND
		_show("")
		_note("已标记装备收藏馆"))
	hud.supply_requested.connect(_use_supply)
	hud.host_requested.connect(func(): _room_notice(room.host()))
	hud.join_requested.connect(func(address: String): _room_notice(room.join(address)))
	hud.leave_room_requested.connect(func(): room.leave())
	hud.room_permission_requested.connect(func(id: String, allowed: bool): room.authorize(id, allowed))
	hud.vehicle_requested.connect(_select_vehicle)
	hud.option_changed.connect(_option_changed)
	hud.garage_action.connect(_garage_action)
	hud.outfit_requested.connect(_wear)
	hud.legacy_medicine_requested.connect(_use_legacy_medicine)
	hud.update_build(false, inventory)

func _within_movement_bounds(position: Vector3) -> bool:
	# The surface atlas defines both teleport destinations and valid movement bounds.
	# Underground movement is bounded by the cave plan in _cave_tick().
	return underground or Estate.Geo.BOUNDS.has_point(Vector2(position.x,position.z))

func _minimum_movement_height() -> float:
	return Caves.origin.y-5.0 if underground else super._minimum_movement_height()

func _local_avatar_mask() -> int: return 1 << (LOCAL_AVATAR_LAYER - 1)
func _uses_sprint_stamina() -> bool: return false
func _movement_axis() -> Vector2:
	if not _locked and not (building and _focused): return Vector2.ZERO
	return Vector2(float(_pressed("right"))-float(_pressed("left")),float(_pressed("back"))-float(_pressed("forward"))).normalized()

func _pressed(action: String) -> bool:
	return Input.is_physical_key_pressed(int(_bindings.get(action,HUD.BINDINGS[action][0])))

func _can_sprint() -> bool:
	return not activities.car and not _crouched and not _charge_held and not _aim and not _trigger_held and _wading_depth() < .17

func _sprinting() -> bool:
	return _locked and not mounted and _can_sprint() and _sprint_held() and not _movement_axis().is_zero_approx()

func _movement_direction(axis: Vector2, delta: float) -> Vector3:
	if activities.car:
		var car_direction := activities.drive(axis, delta)
		var p := Vector2(player.position.x,player.position.z)
		if not estate.drivable(p+Vector2(car_direction.x,car_direction.z)*absf(activities.speed)*delta):
			activities.speed=0
			return Vector3.ZERO
		return car_direction
	if combat.motion_left > 0.0 and _locked:
		return combat.motion
	var direction := super._movement_direction(axis,delta)
	if mounted and not axis.is_zero_approx():
		var point := Vector2(player.position.x,player.position.z)
		var next := point+Vector2(direction.x,direction.z)*(.65+_movement_speed(_sprint_held())*delta)
		if Estate.Geo.pedestrian_only(next):
			player.velocity.x = 0.0
			player.velocity.z = 0.0
			if _notice < .15: _note("湖心岛是步行区，请在桥头下马")
			return Vector3.ZERO
	return direction

func _movement_speed(running: bool) -> float:
	if activities.car:
		return absf(activities.speed)
	if combat.motion_left > 0.0: return combat.motion_speed
	if mounted: return 5.5 if outings.school.slowed else (16.5 if running else 7.5)
	if _crouched: return 1.65
	if _aim or _charge_held: return 2.55
	return (6.2 if running else 3.65) * lerpf(1.0,.59,smoothstep(.09,.83,_wading_depth()))

func _wading_depth() -> float:
	if underground:
		var water := Caves.basin_surface(Caves.local_xz(player.position))
		return clampf(Caves.origin.y+water-player.position.y,0.0,1.45)
	if indoors: return 0.0
	var point := Vector2(player.position.x,player.position.z)
	var depth := Estate.Geo.wading_depth(point)
	if depth == 0.0: return 0.0
	return clampf(depth-(player.position.y-Estate.Geo.floor_at(point)),0.0,depth)

func _update_jump(delta: float) -> void:
	if underground:
		var at := Caves.local_xz(player.global_position)
		var water := Caves.basin_surface(at)
		if water-Caves.floor_height(at)>1.16 and player.position.y<Caves.origin.y+water+.12:
			var target := Caves.origin.y+water-.75
			player.velocity.y = lerpf(player.velocity.y,clampf((target-player.position.y)*5.3,-3.3,3.8),1.0-exp(-11.0*delta))
			return
	if mounted:
		if not player.is_on_floor(): player.velocity.y -= 23.0 * delta
	else:
		super._update_jump(delta)

func _movement_acceleration(directed: bool) -> float:
	if combat.motion_left > 0.0: return 88.0
	return (13.2 if directed else 22.0) if mounted else super._movement_acceleration(directed)

func _world_camera_input(_event: InputEvent) -> void:
	pass

func _loading_visibility_changed() -> void:
	_alt = Input.is_physical_key_pressed(KEY_ALT)
	_sync_lock()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focused = false
		_alt = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true
		_alt = Input.is_physical_key_pressed(KEY_ALT)
	else:
		return
	if is_instance_valid(hud): _sync_lock()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(hud) or is_loading() or not _focused: return
	if event is InputEventKey:
		var physical: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if _page in ["gallery","routes"] and get_viewport().gui_get_focus_owner() is LineEdit and physical!=KEY_ESCAPE: return
		if _page=="options" and not hud.binding_wait.is_empty() and event.pressed and not event.echo:
			if physical!=KEY_ESCAPE:
				for action: String in HUD.BINDINGS:
					if action!=hud.binding_wait and int(_bindings.get(action,HUD.BINDINGS[action][0]))==physical:
						_note("这个按键已被使用")
						return
				if physical in [KEY_ALT,KEY_SHIFT,KEY_SPACE,KEY_Q,KEY_E,KEY_R,KEY_B,KEY_L,KEY_K,KEY_F1,KEY_ENTER,KEY_DELETE,KEY_J,KEY_H,KEY_Y,KEY_C,KEY_P,KEY_X,KEY_CTRL,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5]:
					_note("这个按键已有固定操作")
					return
				_bindings[hud.binding_wait]=physical
				inventory.set_preference("keys",_bindings)
			hud.binding_wait=""
			_show("options")
			get_viewport().set_input_as_handled()
			return
		for action: String in HUD.BINDINGS:
			if physical==int(_bindings.get(action,HUD.BINDINGS[action][0])):
				event=event.duplicate()
				event.physical_keycode=HUD.BINDINGS[action][0]
				break
			elif physical==HUD.BINDINGS[action][0] and physical not in _bindings.values():
				return
	if _in_transit():
		_transit_input(event)
		return
	if underground and _cave_restricts(event): return
	if outings.tool_active() and _page.is_empty():
		if event is InputEventMouseButton and _locked and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.button_index==MOUSE_BUTTON_LEFT:
				if outings.fish.active(): outings.fish.press(event.pressed)
				elif event.pressed: outings.photos.capture()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var tool_key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
			if tool_key in [KEY_ESCAPE,KEY_F] or (tool_key==KEY_P and outings.photos.viewing):
				outings.put_away()
				_refresh()
				get_viewport().set_input_as_handled()
				return
			if tool_key in [KEY_1,KEY_2,KEY_3,KEY_Q,KEY_E,KEY_R,KEY_C,KEY_X,KEY_CTRL,KEY_4,KEY_SHIFT,KEY_F5]: return
	if building:
		_build_input(event)
		return
	if activities.car and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_ALT:
			_alt = event.pressed
			_sync_lock()
			return
		if not event.pressed:
			if _locked and not mounted: super._input(event)
			return
		match key:
			KEY_ESCAPE:
				if not _page.is_empty(): _show("")
				elif _charge_held: _charge_held = false
				elif _aim: _aim = false
				else: _show("menu")
			KEY_M,KEY_L,KEY_B,KEY_K,KEY_F1:
				_toggle_page(QUICK_PAGES[key])
			KEY_J:
				outings.courses.editing=false
				_toggle_page("pastimes")
			KEY_P:
				if _locked: outings.photos.toggle()
			KEY_C:
				if _locked and not mounted and not activities.car: _set_crouched(not _crouched)
			KEY_H:
				if _locked: outings.school.whistle()
			KEY_Y:
				if _locked: outings.courses.add_gate(false)
			KEY_G:
				if _page in ["","map"]: activities.marks.request(self,_page=="map")
			KEY_V:
				if activities.car and _page.is_empty() and activities._near(player.position,Estate.RACE_SITE,8): activities.request(self,"race_begin")
			KEY_F5:
				_toggle_build()
			KEY_F6:
				_toggle_page("lan")
			KEY_5:
				if _page.is_empty() or _page == "bag": _use_supply()
			KEY_F,KEY_ENTER:
				if not _page.is_empty(): _show("")
				elif _locked and key == KEY_F: _interact()
			KEY_1,KEY_2,KEY_3:
				if _locked: _switch_slot(key-KEY_1)
			KEY_E,KEY_Q:
				if _locked:
					_charge_held = false
					combat.cast(self,Skill.TECHNIQUE if key == KEY_E else Skill.BURST,_ranged_aiming())
			KEY_R:
				if _locked and combat.equipped == Weapon.GUN: _weapon_action()
			KEY_4:
				if _locked: combat.cast(self, Skill.CHARGED, combat.equipped != Weapon.SWORD)
			KEY_X:
				if _locked and not mounted and not activities.car and not indoors: _set_holstered(not holstered)
			KEY_CTRL:
				if _locked and not mounted and not activities.car and not _crouched: _dash()
			KEY_T:
				var camp := Estate.Geo.camp_at(Vector2(player.position.x,player.position.z),12)
				if _locked and camp>=0 and journal.camps.has(str(camp)) and not activities.hunt_active: _rescue()
			KEY_SPACE:
				if _locked and mounted and player.is_on_floor(): player.velocity.y = 7.2
				elif _locked and not activities.car and _set_crouched(false): super._input(event)
			KEY_SHIFT:
				if _locked and _crouched: _set_crouched(false)
			_:
				if _locked and not mounted and not activities.car: super._input(event)
				return
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if not _locked: return
	if event is InputEventMouseMotion:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if indoors or mounted or activities.car: return
				if holstered:
					if event.pressed: _set_holstered(false)
					return
				if combat.equipped == Weapon.GUN:
					_trigger_held = event.pressed and firearm.id not in ["sniper","revolver"]
					if event.pressed: combat.cast(self, Skill.NORMAL, true)
				elif event.pressed:
					_charge_held = true
					_charge_time = 0.0
				elif _charge_held:
					_charge_held = false
					combat.cast(self, Skill.CHARGED if _charge_time >= CHARGE_SECONDS else Skill.NORMAL)
			MOUSE_BUTTON_RIGHT:
				if event.pressed and holstered and not indoors and not mounted: _set_holstered(false)
				_aim = event.pressed and _ranged_ready()
				_update_camera(0.0)

			MOUSE_BUTTON_WHEEL_UP:
				if not _first_person_view(): distance = maxf(3.0,distance-.42)
			MOUSE_BUTTON_WHEEL_DOWN:
				if not _first_person_view(): distance = minf(10.0,distance+.42)
		_refresh()
		get_viewport().set_input_as_handled()

func _dash() -> void:
	if mounted: return
	_clear_weapon_input()
	var axis := _movement_axis()
	var heading := Vector3(-sin(yaw),0,-cos(yaw)) if axis.is_zero_approx() else super._movement_direction(axis,0.0)
	combat.dash(self,heading.normalized())

func _in_transit() -> bool:
	return ferry.active() or gondola.active()

func _transit_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _locked:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
	if not event is InputEventKey or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if key==KEY_ALT:
		_alt = event.pressed
		_sync_lock()
	elif event.pressed:
		match key:
			KEY_ESCAPE: _show("menu" if _page.is_empty() else "")
			KEY_M: _toggle_page("map")
			KEY_F6: _toggle_page("lan")
			_: return
	get_viewport().set_input_as_handled()

func _cave_restricts(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return _page.is_empty() and not outings.tool_active()
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		return key in [KEY_H,KEY_J,KEY_V,KEY_G,KEY_Y,KEY_T,KEY_F5,KEY_1,KEY_2,KEY_3,KEY_Q,KEY_E,KEY_R,KEY_4,KEY_X,KEY_CTRL]
	return false

func _ranged_ready() -> bool:
	return not holstered and not indoors and not underground and not mounted and not activities.car and not _in_transit() and not building and not outings.tool_active() and combat.equipped == Weapon.GUN

func _ranged_aiming() -> bool:
	return _aim and _ranged_ready()

func _first_person_view() -> bool:
	return not building and (outings.tool_active() or _ranged_aiming())

func _weapon_action() -> void:
	if not _page.is_empty() or indoors or underground or mounted or activities.car or _in_transit() or holstered: return
	if combat.equipped == Weapon.GUN: firearm.request_reload(self)
	elif not _crouched: _dash()

func _clear_weapon_input() -> void:
	_aim = false
	_trigger_held = false
	_charge_held = false
	_charge_time = 0.0

func _set_crouched(low: bool) -> bool:
	if low == _crouched: return true
	if not low:
		var standing := CapsuleShape3D.new()
		standing.radius = (player.get_child(0).shape as CapsuleShape3D).radius - .006
		standing.height = 1.95 * Profile.height_factor(character_data) - .035
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = standing
		query.collision_mask = 1
		query.exclude = [player.get_rid()]
		query.transform.origin = player.global_position + Vector3.UP*(standing.height*.5+.07)
		if not player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return false
	_crouched = low
	character.motion.low_stance = low
	_set_capsule(false)
	return true

func _apply_mouse_look(motion: Vector2) -> void:
	motion *= _sensitivity
	if building and _build_drag:
		yaw = wrapf(yaw - motion.x * .0034, -PI, PI)
		pitch = clampf(pitch + motion.y * .0031, -.28, 1.18)
	elif _locked:
		var sensitivity := .57 if _ranged_aiming() else 1.0
		yaw = wrapf(yaw - motion.x*.0034*sensitivity,-PI,PI)
		pitch = clampf(pitch + motion.y*.0031*sensitivity,-.58,1.18)
		if firearm.view != null and firearm.view.visible:
			firearm.view.look_moved(motion)

func _sync_lock() -> void:
	if not _focused:
		_build_drag = false
	var grabbed := _focused and not _alt and not is_loading() and _page.is_empty() and not building
	var capture := grabbed or (building and _build_drag and _focused)
	_locked = grabbed
	if capture != _camera_grabbed or (capture and Input.mouse_mode != _pointer_capture_mode()):
		_camera_grabbed = capture
		_set_pointer_capture(capture)
	if not grabbed:
		_clear_weapon_input()
		jump_buffer = 0.0
		windup_left = 0.0
		jump_held = false
	_refresh()

func _show(page: String, title := "", caption := "") -> void:
	if page.is_empty() and is_instance_valid(room) and room.mode == Room.Mode.CONNECTING:
		return
	if not page.is_empty() and outings.tool_active(): outings.put_away()
	_page = page
	if page!="options": hud.binding_wait=""
	hud.estate_settings=inventory.data.settings
	hud.supply_count = inventory.count(Inventory.AID_KIT)
	hud.shared_items = inventory.data.items
	hud.on_castle_island = Estate.Geo.ISLAND_GROUNDS.has_point(Vector2(player.position.x,player.position.z))
	if page == "bag":
		_fill_inventory_page()
	elif page == "quest":
		hud.activity_results = activities.results(self)
	hud.present(page,title,caption,journal,indoors,combat)
	if page=="gallery": _fill_gallery()
	elif page in outings.PAGES and outings.ready: outings.panel(page)
	elif page in Estate.Courtyard.SHOP_PAGES: Estate.Courtyard.panel(self,page)
	_sync_lock()

func _toggle_page(page: String) -> void:
	_show("" if _page == page else page)

func _toggle_build() -> void:
	if underground:
		_note("回到地表后可以进入创建模式")
	elif _in_transit():
		_note("抵达后可以进入创建模式")
	elif building:
		_set_build(false)
	elif mounted or activities.car or not _page.is_empty():
		_note("请下马或下车后进入创建模式")
	elif not room.can_build():
		_note("请让房主在局域网面板授权共建")
	elif inventory.ensure_saved() != OK:
		_note("无法写入创建存档")
	else:
		_set_build(true)

func _set_build(active: bool) -> void:
	var was_building:=building
	building = active
	_preview_item=""
	if not active and is_instance_valid(construction):
		construction.hide_preview()
		if was_building and room.can_build(): room.submit("finish","",Vector2.ZERO,0)
	_build_drag = false
	_moving_placement = ""
	_clear_weapon_input()
	combat.clear()
	if is_instance_valid(weapon_hand):
		weapon_hand.visible = not active and not indoors and not mounted
	hud.update_build(active, inventory)
	_sync_lock()

func _build_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_build_drag = event.pressed
		_sync_lock()
	elif event is InputEventMouseMotion and _build_drag:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
			KEY_ESCAPE, KEY_F5: _set_build(false)
			KEY_F: _edit_selected("move")
			KEY_DELETE: _edit_selected("remove")
			KEY_Z:
				if event.ctrl_pressed: _undo_build()
			KEY_G:
				_grid_snap = not _grid_snap
				_note("网格吸附已开启" if _grid_snap else "自由摆放")
			KEY_R:
				_placement_angle = wrapf(_placement_angle+PI/12,-PI,PI)
				_note("摆放朝向 %d°" % roundi(rad_to_deg(yaw+_placement_angle)))
			_: return
	else:
		return
	get_viewport().set_input_as_handled()

func _build_anchor(reach: float) -> Vector2:
	return Vector2(player.position.x, player.position.z) - Vector2(sin(yaw), cos(yaw)) * reach

func _place_item(item: String) -> void:
	if not building or not Construction.PROPS.has(item):
		return
	_preview_item=item
	var point:=_preview_position(item)
	var blocked:=construction.error_at(item,point,"",estate.on_upper_floor(player.position))
	if not blocked.is_empty():
		_note(blocked)
		return
	_edit_construction("place", item, point)

func _edit_selected(action: String) -> void:
	if not building:
		return
	var selected := _moving_placement if not _moving_placement.is_empty() else construction.nearest(_build_anchor(2.2), 2.9,estate.on_upper_floor(player.position))
	if selected.is_empty() or not construction.rows.has(selected):
		_moving_placement = ""
		_note("请面朝要编辑的摆件并靠近")
	elif action == "move" and _moving_placement.is_empty():
		_moving_placement = selected
		_note("已选中%s，移动到新位置再按 F" % Inventory.ITEMS[construction.rows[selected].item].title)
	else:
		var reach := float(Construction.PROPS[construction.rows[selected].item].radius) + 1.9
		_edit_construction(action, selected, _build_anchor(reach))

func _edit_construction(action: String, item: String, point: Vector2) -> void:
	room.submit(action, item, point.snapped(Vector2.ONE*.25) if _grid_snap else point, yaw+_placement_angle,{"undoable":true,"upper":estate.on_upper_floor(player.position)})
	_moving_placement = ""

func _undo_build() -> void:
	_moving_placement=""
	room.submit("undo","",Vector2(player.position.x,player.position.z),0)
	_update_preview()

func _preview_position(item: String) -> Vector2:
	var point:=_build_anchor(float(Construction.PROPS[item].radius)+1.9)
	return point.snapped(Vector2.ONE*.25) if _grid_snap else point

func _update_preview() -> void:
	if not building: return
	var item: String=construction.rows.get(_moving_placement,{}).get("item",_preview_item)
	if item.is_empty():
		construction.hide_preview()
		return
	var reason:=construction.preview_at(item,_preview_position(item),yaw+_placement_angle,_moving_placement,estate.on_upper_floor(player.position))
	if reason.is_empty() and _moving_placement.is_empty() and inventory.count(item)<=0: reason="背包内数量不足"
	hud.build_feedback.text="%s · %d° · %s" % [Inventory.ITEMS[item].title,roundi(rad_to_deg(yaw+_placement_angle)),reason if not reason.is_empty() else "可以摆放"]

func _room_changed() -> void:
	if (_last_room_mode==Room.Mode.GUEST and room.mode==Room.Mode.SOLO) or (room.mode==Room.Mode.CONNECTING and _last_room_mode==Room.Mode.SOLO):
		activities.reset_activities(self)
	if _last_room_mode != room.mode: _update_daylight(0.0, true)
	_last_room_mode = room.mode
	horse.set_tiger_cloth(inventory.count(Inventory.TIGER_CLOTH)>0 and inventory.preference("tiger_cloth",true))
	outings.update_room()
	hud.course_button.visible=outings.host_world()
	if building and not room.can_build():
		_set_build(false)
	hud.update_build(building, inventory)
	if not weapon_available(combat.equipped):
		if combat.equipped==Weapon.GUN: _select_firearm("carbine")
		else: _equip(Weapon.GUN)
	if not journal.displayed:
		for row: Dictionary in construction.rows.values():
			if row.get("exhibit",false) and row.item in Inventory.Specimens.ITEMS and row.owner == inventory.player_id():
				journal.displayed = true
				_save_progress()
				break
	hud.update_room(room)
	if _page=="gallery" and _gallery_signature()!=_gallery_hash: _show("gallery")
	for id: String in _visitors.keys():
		if not room.avatars.has(id):
			_visitors[id].queue_free()
			_visitors.erase(id)
			if _visitor_rides.has(id):
				_visitor_rides[id].queue_free()
				_visitor_rides.erase(id)

func _room_notice(caption: String) -> void:
	if caption.is_empty():
		return
	_note(caption)
	if _page == "lan":
		hud._room_summary.text = caption

func _update_visitors(delta: float) -> void:
	_presence_left -= delta
	if _presence_left <= 0.0:
		_presence_left = .08
		if room.mode == Room.Mode.HOST:
			var others := []
			for id: String in room.positions:
				if id != inventory.player_id() and room.positions[id][2] not in [Harbor.FERRY_RIDE,Gondola.RIDE] and not Caves.has_passenger(room.positions[id][0]):
					others.append(room.positions[id][0])
			estate.stream.remote_floors(others)
			if not underground: estate.stream.follow(Vector2(player.position.x,player.position.z))
		var gear:="" if indoors or underground or mounted or activities.car or _in_transit() or building or outings.tool_active() else _gear_id()
		var transport := Harbor.FERRY_RIDE if ferry.active() else (2 if activities.car else int(mounted))
		if gondola.active(): transport = Gondola.RIDE
		room.update_presence(player.global_position,character.rotation.y,transport,activities.selected_vehicle,_crouched,inventory.hunter_level(),gear,holstered,horse.tiger_cloth,armory.finish(gear))
	for id: String in room.positions:
		if id == inventory.player_id() or not room.avatars.has(id):
			continue
		var state: Array = room.positions[id]
		var point: Vector3 = state[0]
		var ground := point
		var riding: int = int(state[2])
		if riding in [1,2] and Estate.Geo.pedestrian_only(Vector2(point.x,point.z)):
			riding = 0
		var vehicle: String = state[3]
		if riding == 2:
			point.y += .39
		if not _visitors.has(id):
			var avatar := _spawn_avatar(estate, room.avatars[id], 0.0)
			avatar.global_position = point
			_visitors[id] = avatar
			var label := Label3D.new()
			label.text = room.members[id].name
			label.position.y = 2.2
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.modulate = Color("ffebbf")
			label.pixel_size = .004
			label.visibility_range_end = 36.0
			avatar.add_child(label)
		var visitor := _visitors[id]
		if visitor.settings.wardrobe != room.avatars[id].wardrobe:
			visitor.build(room.avatars[id])
		var previous_mount: Node3D = _visitor_rides.get(id)
		var origin := previous_mount.global_position if riding == 1 and is_instance_valid(previous_mount) else visitor.global_position
		var gap := origin.distance_to(point)
		var displayed := point if gap > 9.0 else origin.lerp(point,1.0-exp(-16.0*delta))
		if riding in [1,2] and Estate.Geo.pedestrian_only(Vector2(displayed.x,displayed.z)):
			displayed = point
		visitor.global_position = displayed
		visitor.rotation.y = lerp_angle(visitor.rotation.y, float(state[1]), 1.0 - exp(-16.0 * delta))
		visitor.motion.low_stance = state.size() > 4 and state[4] == true and riding == 0
		visitor.animate(delta, 0.0 if riding in [Harbor.FERRY_RIDE,Gondola.RIDE] else minf(gap * 8.0, 6.5))
		_sync_visitor_gear(visitor,str(state[6]) if state.size()>6 and riding==0 else "",state.size()>7 and state[7],gap>.72,str(state[9]) if state.size()>9 else "original")
		_sync_visitor_ride(id, visitor, ground, riding, vehicle, delta, minf(gap * 8.0, 10.0))
		var mount_view: Horse=_visitor_rides.get(id) as Horse
		if mount_view: mount_view.set_tiger_cloth(state.size()>8 and state[8])

func _sync_visitor_gear(avatar: RiggedAvatar,id: String,stowed: bool,sprint: bool,finish := "original") -> void:
	var grip:=avatar.skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D
	if grip and (id!=grip.get_meta("item_id") or finish!=grip.get_meta("finish") or stowed!=(grip.bone_name=="J_Bip_C_Chest")):
		avatar.motion.set_right_weapon(null)
		avatar.skeleton.remove_child(grip)
		grip.queue_free()
		grip=null
	if Armory.slot_for(id)<0: return
	if not grip: grip=_attach_gear(avatar,id,stowed,finish)
	if not stowed and id in Armory.FIELD_DAMAGE:
		avatar.motion.carry_firearm(grip.get_child(0),avatar.global_basis.z,sprint)


func _sync_visitor_ride(id: String, avatar: RiggedAvatar, ground: Vector3, riding: int, vehicle: String, delta: float, speed: float) -> void:
	var kind := "ferry" if riding==Harbor.FERRY_RIDE else ("" if riding==0 else ("horse" if riding==1 else vehicle))
	if riding==Gondola.RIDE: kind = "gondola"
	var ride: Node3D = _visitor_rides.get(id)
	if is_instance_valid(ride) and ride.get_meta("ride") != kind:
		ride.queue_free()
		_visitor_rides.erase(id)
		ride = null
	avatar.visible = kind != "touring"
	if kind.is_empty():
		return
	if not is_instance_valid(ride):
		match riding:
			Harbor.FERRY_RIDE: ride = Ferry.Vessel.instantiate()
			Gondola.RIDE: ride = Gondola.Cabin.instantiate()
			1: ride = Horse.new()
			_: ride = activities.make_vehicle(kind)
		ride.set_meta("ride", kind)
		estate.outside.add_child(ride)
		_visitor_rides[id] = ride
	var point := avatar.global_position
	point.y = ground.y
	if riding==Harbor.FERRY_RIDE:
		ride.global_position = avatar.global_position-Vector3.UP*Harbor.PASSENGER_Y
		ride.rotation.y = avatar.rotation.y-PI
	elif riding==Gondola.RIDE:
		ride.global_position = avatar.global_position-Vector3.UP*.079
		ride.rotation.y = avatar.rotation.y-PI
	elif ride is Horse:
		ride.follow_rider(point,avatar.rotation.y,speed,delta)
		ride.seat_rider(avatar,smoothstep(3.5,10.0,speed))
	else:
		ride.global_position = point
		ride.rotation.y = avatar.rotation.y
		if ride is Activities.Kart:
			ride.step(delta, speed, 0.0, false, false)
			avatar.motion.seat_driver(ride.to_global(Activities.Kart.WHEEL_CENTER + Vector3.LEFT * .15),
				ride.to_global(Activities.Kart.WHEEL_CENTER + Vector3.RIGHT * .15))

func _use_supply() -> void:
	if health >= 100:
		_note("生命已满")
	elif inventory.consume(Inventory.AID_KIT):
		health = mini(health + 32, 100)
		_note("使用废墟急救包 · 恢复生命")
		if _page == "bag": _show("bag")
	else:
		_note("背包里没有可用的废墟急救包")

func _fill_inventory_page() -> void:
	var owned := Profile.Collection.owned(profile_path, character_data.wardrobe)
	hud.active_outfit = character_data.wardrobe
	hud.carried_outfits.clear()
	for slot: String in Profile.Wardrobe.SLOTS:
		for row: Array in Profile.Wardrobe.ITEMS[slot]:
			if owned.has(row[0]):
				if not hud.carried_outfits.has(slot):
					hud.carried_outfits[slot] = []
				hud.carried_outfits[slot].append(row)
	hud.legacy_medicines.clear()
	var path := LegacyProgress.path_for_profile(profile_path)
	if not path.is_empty() and Profile.read_record(path).get("format") == LegacyProgress.FORMAT:
		var supplies := LegacyProgress.new(path)
		for id: String in LegacyProgress.Data.Equipment.CONSUMABLES:
			if supplies.count(id) > 0:
				hud.legacy_medicines[id] = {"title": LegacyProgress.Data.Equipment.CONSUMABLES[id].name, "count": supplies.count(id)}

func _wear(slot: String, id: String) -> void:
	if slot not in Profile.Wardrobe.SLOTS or (not id.is_empty() and not Profile.Collection.owned(profile_path, character_data.wardrobe).has(id)):
		return
	var outfit: Dictionary = character_data.wardrobe.duplicate()
	if id.is_empty():
		outfit.erase(slot)
	else:
		outfit[slot] = id
	var appearance := character_data.merged({"wardrobe": outfit}, true)
	if not profile_path.is_empty() and Profile.write(appearance, profile_path) != OK:
		_note("无法保存装扮，请稍后尝试")
		return
	character_data = Profile.validate(appearance)
	character.build(character_data)
	character.motion.low_stance=_crouched
	_rebuild_legs()
	room.update_outfit(character_data.wardrobe)
	_show("bag")

func _use_legacy_medicine(id: String) -> void:
	var path := LegacyProgress.path_for_profile(profile_path)
	var medicine: Dictionary = LegacyProgress.Data.Equipment.CONSUMABLES.get(id, {})
	if medicine.is_empty() or path.is_empty() or Profile.read_record(path).get("format") != LegacyProgress.FORMAT:
		return
	if health >= 100:
		_note("生命已满")
		return
	if Time.get_ticks_msec() - _last_meal_ms < 8000:
		_note("丹药尚在冷却")
		return
	var supplies := LegacyProgress.new(path)
	if supplies.count(id) <= 0:
		_show("bag")
		return
	supplies.adjust(id, -1)
	if supplies.save() != OK:
		_note("写入共享药品库存失败")
		return
	_last_meal_ms = Time.get_ticks_msec()
	health = mini(100, health + roundi(float(medicine.heal) * .72))
	_show("bag")

func _update_daylight(delta: float, force := false) -> void:
	var hour := estate.clock.hours()
	if force:
		estate.lighting.apply(hour, player.global_position)
	elif not estate.lighting.step(delta, hour, player.global_position):
		return
	hud.update_clock(hour)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	if underground:
		_cave_tick(delta)
		return
	if _in_transit():
		if ferry.active(): ferry.step(self,delta)
		else: gondola.step(self,delta)
		_update_daylight(delta)
		_update_visitors(delta)
		estate.stream.follow(Vector2(player.position.x,player.position.z))
		_update_camera(delta)
		_notice = maxf(0.0,_notice-delta)
		if _notice==0.0: hud.notice.hide()
		_readout -= delta
		if _readout <= 0.0:
			_readout = .085
			_refresh()
		return
	if _charge_held: _charge_time = minf(CHARGE_SECONDS,_charge_time+delta)
	var previous := player.position
	super._physics_process(delta)
	if is_loading(): return
	_scenery_check_left -= delta
	if _scenery_check_left <= 0.0:
		_scenery_check_left = .25
		var jobs := estate.pending_scenery(Vector2(player.position.x,player.position.z))
		if not jobs.is_empty(): estate.load_scenery(jobs[0])
	_keep_transport_on_mainland(previous)
	_update_daylight(delta)
	if not _trial.is_empty() and not estate.practice.contains(player.global_position): _return_trial()
	activities.step(self, delta)
	outings.step(delta)
	estate.courtyard.step(delta,player.global_position)
	yunlan.follow_player(delta,player.global_position)
	estate.riverside.step(delta,player.global_position)
	estate.woodland.step(delta,player.global_position,estate.clock.hours())
	estate.country.step(delta,player.global_position)
	estate.coast.step(delta,player.global_position,estate.lighting.lamp_strength)
	estate.port_town.step(delta,player.global_position)
	_update_visitors(delta)
	_update_location()
	if _first_person_view() and not mounted and not activities.car:
		character.rotation.y = yaw+PI
	if not holstered and combat.equipped==Weapon.GUN and not indoors and not mounted and not activities.car and not building and not outings.tool_active():
		character.motion.carry_firearm(weapon_view,Vector3(-sin(yaw),-sin(pitch)*.30,-cos(yaw)),_sprinting())
	_update_mirror()
	_step_landmarks()
	if not indoors:
		var point := Vector2(player.position.x,player.position.z)
		if not Estate.Geo.playable(point) or player.position.y < -2.3:
			if _last_safe != Vector3.ZERO:
				_walk_to(_last_safe,yaw)
				_note("前方超出可通行区域")
			else: _rescue()
			return
		if player.is_on_floor() and Estate.Geo.wading_depth(point) <= 0.0:
			_last_safe = player.global_position
		estate.stream.follow(point)
		var speed := Vector2(player.get_real_velocity().x,player.get_real_velocity().z).length()
		if mounted:
			horse.follow_rider(player.global_position,character.rotation.y,speed,delta)
			character.animate(delta,0.0,true)
			horse.seat_rider(character,smoothstep(3.5,10.0,speed))
		elif not outings.school.calling:
			horse.idle(delta)
	if not _page.is_empty(): return
	combat.tick(self,delta)
	if _trigger_held and _locked and combat.equipped == Weapon.GUN and not outings.tool_active():
		combat.cast(self, Skill.NORMAL, true)
	firearm.tick(self, delta, not holstered and not outings.tool_active() and combat.equipped == Weapon.GUN and not indoors and not mounted and not activities.car and not building)
	if not indoors:
		if health <= 0:
			health = 100
			_rescue()
			_note("已返回湖畔庄园安全点")
	_notice = maxf(0.0,_notice-delta)
	if _notice == 0.0: hud.notice.hide()
	_readout -= delta
	if _readout <= 0.0:
		_readout = .085
		_refresh()

func _cave_tick(delta: float) -> void:
	super._physics_process(delta)
	estate.caves.update_lights(player.global_position,delta)
	_update_visitors(delta)
	if not Caves.has_passenger(player.global_position):
		_walk_to(_cave_safe,yaw)
		_note("已回到洞道安全处")
	elif player.is_on_floor() and _wading_depth()<.12:
		_cave_safe = player.global_position
	_notice = maxf(0.0,_notice-delta)
	if _notice==0.0: hud.notice.hide()
	_readout -= delta
	if _readout<=0.0:
		_readout = .085
		_refresh()

func _keep_transport_on_mainland(previous: Vector3) -> void:
	if not mounted and Estate.Geo.pedestrian_only(Vector2(horse.position.x,horse.position.z)):
		outings.school.calling = false
		_return_horse_to_stable()
	var parked := activities.kart.position
	if not activities.car and Estate.Geo.pedestrian_only(Vector2(parked.x,parked.z)):
		activities.park_at_garage(self)
	if not (mounted or activities.car): return
	var at := Vector2(player.position.x,player.position.z)
	if not Estate.Geo.pedestrian_only(at): return
	if Estate.Geo.pedestrian_only(Vector2(previous.x,previous.z)):
		previous = estate.ground(Estate.HORSE_SITE if mounted else Estate.RACE_SITE)+Vector3.UP*.08
	if activities.car: activities.speed = 0.0
	_walk_to(previous,yaw)
	if _notice < .15: _note("湖心岛是步行区，请在桥头下马或停车")

func _return_horse_to_stable() -> void:
	horse.position = estate.ground(Estate.HORSE_SITE)
	horse.rotation.y = .32

func _update_foot_contacts() -> void:
	if mounted or activities.car:
		for mark in contact_marks: mark.hide()
	else:
		super._update_foot_contacts()

func _update_camera(delta: float) -> void:
	_shake_time=maxf(0,_shake_time-delta)
	var first := _first_person_view()
	var changed := first != _camera_in_first_person
	if changed:
		_camera_in_first_person = first
		camera.set_cull_mask_value(LOCAL_AVATAR_LAYER,not first)
		camera.set_cull_mask_value(Estate.PLACE_LABEL_LAYER,not _ranged_aiming())
		camera.set_cull_mask_value(17,first and not activities.car)
	camera.set_cull_mask_value(19,first and not outings.tool_active() and not activities.car and (indoors or mounted or combat.equipped==Weapon.SWORD))
	if first:
		var eye_height := character.eye_y * character.model.scale.y * character.scale.y - (.36 if _crouched else 0.0)
		camera.global_position = character.global_position + Vector3.UP * eye_height
		if activities.car:
			camera.global_position = activities.kart.to_global(Vector3(-.36,1.19,-.28) if activities.selected_vehicle=="touring" else Vector3(0,.98,-.06))
		else:
			camera.global_position += Vector3(-sin(yaw),0,-cos(yaw))*.13
		camera.rotation = Vector3(-pitch+(.012*sin(_shake_time*72)*(_shake_time/.18) if _camera_shake else 0.0),yaw,0.0)
		var field := 43.0 if outings.photos.viewing else (_view_degrees-16.0 if _ranged_aiming() else _view_degrees)
		if _ranged_aiming() and firearm.id=="sniper": field=25.0
		camera.fov = field if changed else lerpf(camera.fov,field,1.0-exp(-12.0*delta))
		return
	var focus_height := 2.67 if mounted else (1.04 if _crouched else 1.45) * Profile.height_factor(character_data)
	if activities.car: focus_height = 1.50
	var pivot := player.global_position + Vector3.UP * focus_height
	var offset := 0.0 if mounted or activities.car else (.28 if indoors else .55)
	var shoulder := Vector3(cos(yaw),0,-sin(yaw)) * (1.35 if building else offset)
	if building: pivot-=Vector3(sin(yaw),0,cos(yaw))*1.25
	var orbit := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var span := minf(3.05,distance) if indoors or underground else distance+(1.05 if mounted else 0.0)
	var destination := pivot + shoulder + orbit * span
	var wall_ray := PhysicsRayQueryParameters3D.create(pivot,destination,1,[player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(wall_ray)
	if not hit.is_empty(): destination = hit.position + hit.normal*.24
	camera.global_position = destination if changed else camera.global_position.lerp(destination,1.0-exp(-12.5*delta))
	var focus := pivot + shoulder
	if camera.global_position.distance_squared_to(focus) > .0001:
		camera.look_at(focus)
	var field := _view_degrees
	camera.fov = field if changed else lerpf(camera.fov,field,1.0-exp(-9.0*delta))

func _walk_to(point: Vector3, facing := 0.0) -> void:
	if not underground and player.global_position.distance_squared_to(point)>64*64:
		for job: Dictionary in estate.pending_scenery(Vector2(point.x,point.z)):
			estate.load_scenery(job)
		estate.stream.follow(Vector2(point.x,point.z),true,true)
	player.velocity = Vector3.ZERO
	player.global_position = point
	character.position = Vector3.ZERO
	character.rotation.y = facing+PI
	yaw = facing
	pitch = .15
	_update_camera(1.0)

func _update_location() -> void:
	var arrived := estate.in_residence(player.global_position)
	if arrived == indoors: return
	indoors = arrived
	estate.update_gate_signs(indoors)
	combat.clear()
	_clear_weapon_input()
	weapon_hand.visible = not indoors and not mounted and not activities.car
	_note(estate.location_name(player.global_position) if indoors else "湖畔庭院")

func _open_door(door: Estate.Door, offset: float) -> void:
	var step := door.global_position-player.global_position
	character.rotation.y = atan2(step.x,step.z)
	_clear_weapon_input()
	character.play_combat_pose("door_push")
	door.push_open(1.0 if offset > 0.0 else -1.0)

func _rescue() -> void:
	combat.clear()
	_clear_weapon_input()
	if activities.car:
		activities.leave_car(self)
		activities.kart.position = estate.ground(Estate.RACE_SITE) + Vector3.UP * .12
	if mounted:
		_dismount(true)
		_return_horse_to_stable()
	_walk_to(_spawn_position())

func _island_interaction() -> Dictionary:
	return yunlan.nearest_interaction(yunlan.to_local(player.global_position))

func _near() -> String:
	if _in_transit(): return ""
	if underground:
		var exit := estate.caves.nearby(player.global_position,true)
		return "cave_%d" % exit if exit>=0 else ""
	if not indoors and Estate.Geo.on_yunlan(Vector2(player.position.x,player.position.z)):
		if not _island_interaction().is_empty(): return "yunlan"
	var outing:=outings.interaction()
	if not outing.is_empty() and outing!="fish_bank": return outing
	if mounted: return "dismount"
	if activities.car: return "leave_car"
	if not indoors:
		var entry := estate.caves.nearby(player.global_position,false)
		if entry>=0: return "cave_%d" % entry
		var stop := Gondola.nearby(player.global_position)
		if stop>=0: return "gondola_%d" % stop
		var close := estate.port_town.nearby(player.global_position)
		if not close.is_empty(): return close
	var p := Vector2(player.position.x,player.position.z)
	for key: String in estate.doors:
		var door: Estate.Door = estate.doors[key]
		var reach := 2.45 if key == "gate" else 1.9
		if not door.opened and player.global_position.distance_to(door.global_position)<reach: return "door_"+key
	if estate.on_upper_floor(player.global_position) or (indoors and player.position.y-estate.castle_height>1.75): return ""
	if indoors:
		var service := Estate.Courtyard.nearest_service(Estate.castle_local(p))
		if not service.is_empty(): return service
	var pickup:=estate.practice.nearest(player.position)
	if not pickup.is_empty(): return "range_"+pickup
	var track:=activities.herds.clue_at(p)
	if track>=0: return "tiger_track_"+str(track)
	if p.distance_to(Estate.GUN_STAND)<2.3: return "gun_rack"
	if p.distance_to(Estate.BLADE_STAND)<2.3: return "blade_rack"
	if p.distance_to(Estate.STAND)<2.65: return "exhibit"
	if p.distance_to(Estate.GARAGE)<3.0: return "garage"
	if p.distance_to(Estate.MIRROR_APPROACH)<1.75: return "wardrobe"
	if p.distance_to(Estate.ROOM_REST) < 2.1: return "room"
	if p.distance_to(Estate.STABLE_SITE+Vector2(3,2)) < 2.2: return "feed"
	if not activities.hunt_active and Estate.Geo.camp_at(p,8.0)>=0: return "hunt"
	if player.position.distance_to(estate.ground(Estate.RANGE_SITE)) < 2.1: return "supplies"
	if not Estate.Geo.pedestrian_only(p):
		if player.position.distance_to(horse.position) < 2.75: return "mount"
		if player.position.distance_to(activities.kart.position) < 2.95: return "enter_car"
	return outing

func _interact() -> void:
	var near := _near()
	if near == "yunlan":
		var target := _island_interaction()
		if target.id in ["gate", "hall"]:
			_clear_weapon_input()
			character.play_combat_pose("door_push")
		_note(yunlan.interact(target))
		return
	if near.begins_with("cave_"):
		_use_cave_portal(int(near.trim_prefix("cave_")))
		return
	if near.begins_with("ferry_"):
		ferry.begin(self,int(near.trim_prefix("ferry_")))
		return
	if near.begins_with("gondola_"):
		gondola.begin(self,int(near.trim_prefix("gondola_")))
		return
	if estate.port_town.converse(self,near): return
	if Estate.Courtyard.interact(self,near): return
	if near.begins_with("range_"):
		_take_practice(near.trim_prefix("range_"))
		return
	if near.begins_with("tiger_track_"):
		activities.herds.inspect_track(self,int(near.get_slice("_",2)))
		return
	if outings.interact(near): return
	if near.begins_with("door_"):
		var key := near.trim_prefix("door_")
		var door: Estate.Door = estate.doors[key]
		var delta := door.to_local(player.global_position)
		_open_door(door,delta.z if key in ["gate","dressing","balcony"] else -delta.x)
		return
	match near:
		"wardrobe": _show("bag")
		"garage": _show("garage")
		"exhibit": _display_trophy()
		"gun_rack": _use_weapon_rack(Estate.GUN_STAND,Inventory.CRYSTAL_CARBINE)
		"blade_rack": _use_weapon_rack(Estate.BLADE_STAND,Inventory.PERSONAL_SWORD)
		"feed":
			journal.fed = true
			_save_progress()
			_note("栗子吃完了草料")
		"mount": _mount()
		"dismount": _dismount()
		"enter_car": activities.enter_car(self)
		"leave_car": activities.leave_car(self)
		"hunt": activities.request(self, "hunt_begin")
		"room":
			_refill()
			journal.rested = true
			_save_progress()
			_show("talk","我的房间","你在窗边写下今天的见闻。生命与闪避耐力已补满，下一次会从自己的房间醒来。")
		"supplies":
			_refill()
			activities.request(self, "range_begin")
			_note("已在庄园训练场休整")
	_refresh()

func _use_cave_portal(index: int) -> void:
	var cave := estate.caves
	if index<0 or index>=Caves.Layout.data.portals.size() or _in_transit() or mounted or activities.car or building: return
	var portal: Dictionary = Caves.Layout.data.portals[index]
	if cave.nearby(player.global_position,underground)!=index: return
	combat.clear()
	_clear_weapon_input()
	outings.put_away()
	_set_crouched(false)
	underground = not underground
	cave.structure.visible = underground
	if underground:
		camera.environment = cave.environment
		camera.far = 114.0
		estate.lighting.sun.hide()
		estate.lighting.moon.hide()
		weapon_hand.hide()
		_cave_safe = cave.arrivals[index]+Vector3.UP*.09
		_walk_to(_cave_safe,portal.heading+PI)
		cave.update_lights(player.global_position,1.0)
		_note(Caves.room_name(int(portal.room)))
	else:
		camera.environment = null
		camera.far = 1450.0
		var threshold := cave.thresholds[index]+Vector3.UP*.08
		_walk_to(threshold,portal.heading+PI)
		_last_safe = threshold
		weapon_hand.visible = not holstered
		_update_daylight(0.0,true)
		_note("已返回"+Caves.Atlas.source_point(int(portal.place)).name)
	_refresh()

func _save_progress() -> void:
	if journal.save() != OK:
		_note("庄园记录暂时未能保存")

func _mount() -> void:
	if indoors or mounted or not _set_crouched(false): return
	if Estate.Geo.pedestrian_only(Vector2(player.position.x,player.position.z)) or Estate.Geo.pedestrian_only(Vector2(horse.position.x,horse.position.z)):
		_note("湖心岛是步行区，请在本岸骑马")
		return
	mounted = true
	journal.ridden = true
	combat.clear()
	_clear_weapon_input()
	weapon_hand.hide()
	_walk_to(horse.position+Vector3.UP*.075,horse.rotation.y-PI)
	_set_capsule(true)
	_save_progress()
	_note("已骑上栗子 · Shift 加速，F 下马")

func _set_capsule(riding: bool) -> void:
	var col := player.get_child(0) as CollisionShape3D
	var shape := col.shape as CapsuleShape3D
	shape.radius = .46 if riding else .27*(1.0+(float(character_data.get("body_build",50.0))-50.0)*.002)
	shape.height = 2.65 if riding else (1.52 if _crouched else 1.95)*Profile.height_factor(character_data)
	col.position.y = .025+shape.height*.5

func _dismount(force := false) -> void:
	if not mounted: return
	if not force and Vector2(player.velocity.x,player.velocity.z).length() > 3.8:
		_note("先放慢速度再下马")
		return
	var landing := player.position
	var right := horse.global_basis.x
	var space := player.get_world_3d().direct_space_state
	for side: Vector3 in [right,-right,-horse.global_basis.z]:
		var point := horse.position + side * 1.09
		var view := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.8,point-Vector3.UP*.88,1,[player.get_rid()])
		var floor_hit := space.intersect_ray(view)
		if floor_hit.is_empty() or floor_hit.normal.y < .65:
			continue
		var wall := PhysicsRayQueryParameters3D.create(horse.position+Vector3.UP*.60, floor_hit.position+Vector3.UP*.68,1,[player.get_rid()])
		if not space.intersect_ray(wall).is_empty(): continue
		landing = floor_hit.position + Vector3.UP * .06
		break
	if landing == player.position and not force:
		_note("旁边太陡，走到平地再下马")
		return
	mounted = false
	_clear_weapon_input()
	_set_capsule(false)
	weapon_hand.show()
	_walk_to(landing,yaw)
	_note("已下马")

func _refill() -> void:
	health = 100
	combat.endurance = 100.0


func _equip(next: int, rebuild := false) -> void:
	if not activities.car and not building: _wear_weapon(next,rebuild)

func _wear_weapon(next: int,rebuild: bool) -> void:
	if next not in range(Combat.TITLES.size()): return
	if not weapon_available(next):
		if is_instance_valid(weapon_hand): _note("先从展位取回这件装备")
		elif next==Weapon.SWORD: _equip(Weapon.GUN)
		return
	if holstered:
		holstered=false
		rebuild=true
	if is_instance_valid(weapon_hand):
		if next == combat.equipped and not rebuild and weapon_hand.get_meta("item_id","")==_gear_id():
			weapon_hand.visible=not outings.tool_active() and not indoors and not mounted and not building and not activities.car
			return
		character.skeleton.remove_child(weapon_hand)
		weapon_hand.queue_free()
	combat.equipped = next
	_clear_weapon_input()
	if next==Weapon.GUN: firearm.ensure_view(self)
	weapon_hand=_attach_gear(character,_gear_id(),false)
	weapon_view=weapon_hand.get_child(0)


	for piece: Node in weapon_view.find_children("*","MeshInstance3D",true,false):
		(piece as MeshInstance3D).layers = _local_avatar_mask() | ((1 << 18) if next==Weapon.SWORD else 0)
	if weapon_view is MeshInstance3D:
		(weapon_view as MeshInstance3D).layers = _local_avatar_mask() | ((1 << 18) if next==Weapon.SWORD else 0)
	weapon_hand.visible = not indoors and not mounted and not building and not activities.car and not outings.tool_active()
	if _camera_in_first_person: _update_camera(0.0)
	if _page == "bag": hud.refresh_page(_page,journal,indoors,combat)
	_refresh()

func _gear_id() -> String:
	if combat.equipped==Weapon.GUN: return firearm.id
	return combat.melee_id

func _attach_gear(avatar: RiggedAvatar,id: String,stowed: bool,finish := "") -> BoneAttachment3D:
	var grip:=BoneAttachment3D.new()
	grip.name="RoyalWeaponGrip"
	grip.set_meta("item_id",id)
	grip.bone_name="J_Bip_R_Hand"
	avatar.skeleton.add_child(grip)
	var blade:=id in Armory.MELEE
	var model: Node3D
	if blade:
		model=SWORD.instantiate() if id=="sword" else load("res://games/princess/assets/estate_%s.glb"%id).instantiate()
	else:
		model=Firearm.Model.make(id)
	if finish.is_empty(): finish=armory.finish(id)
	grip.set_meta("finish",finish)
	Armory.apply_finish(model,finish)
	grip.add_child(model)
	model.transform=Motion.RIGHT_WEAPON_GRIP
	if stowed: _carry_on_back(avatar,grip,model)
	else:
		avatar.motion.set_right_weapon(grip)
		if not blade: model.transform=Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.035,0))
	return grip

func _carry_on_back(avatar: RiggedAvatar,grip: BoneAttachment3D,model: Node3D) -> void:
	avatar.motion.set_right_weapon(null)
	grip.bone_name="J_Bip_C_Chest"
	model.transform=Transform3D(Basis.from_euler(Vector3(-.48,0,-.65)),Vector3(.09,.06,.15))

func has_practice_weapon(id: String) -> bool:
	return _trial==id and is_instance_valid(player) and estate.practice.contains(player.global_position)

func _take_practice(id: String) -> void:
	if not Estate.RangeRack.SLOTS.has(id): return
	if _trial.is_empty():
		_before_trial_stowed=holstered
		_before_trial_weapon=combat.equipped
		_before_trial_gun=firearm.id
	_trial=id
	if id in Armory.MELEE:
		combat.melee_id=id
		_equip(Weapon.SWORD,true)
	else: _select_firearm(id)
	_clear_weapon_input()
	_note("已拿起%s · 靶场试用，离场归还" % Estate.RangeRack.title(id))

func _return_trial() -> void:
	_trial=""
	combat.melee_id=armory.selection(2)
	var gun:=_before_trial_gun if firearm.allowed(inventory,_before_trial_gun) else Firearm.Arsenal.CARBINE
	firearm.select(self,gun)
	_wear_weapon(_before_trial_weapon if weapon_available(_before_trial_weapon) else Weapon.GUN,true)
	if _before_trial_stowed: _set_holstered(true)
	_note("已归还靶场武器，换回随身装备")

func _set_holstered(stowed: bool) -> void:
	if not is_instance_valid(weapon_hand) or holstered==stowed: return
	holstered=stowed
	_clear_weapon_input()
	if stowed:
		_carry_on_back(character,weapon_hand,weapon_view)
	else:
		_equip(combat.equipped,true)

func _select_firearm(id: String) -> void:
	var replaced:=id!=firearm.id
	if firearm.select(self,id): _equip(Weapon.GUN,replaced)

func _switch_slot(slot: int) -> void:
	if slot<0 or slot>=Armory.SLOTS.size() or activities.car or _in_transit() or underground or building: return
	_trial=""
	var id:=armory.selection(slot)
	if slot==2:
		armory.choose(id)
		var changed:=combat.melee_id!=id
		combat.melee_id=id
		_equip(Weapon.SWORD,changed)
	else:
		armory.choose(id)
		_select_firearm(id)

func _armory_action(action: String,id: String,finish: String) -> void:
	var slot:=Armory.slot_for(id)
	if _page!="armory" or slot<0: return
	match action:
		"equip":
			if armory.choose(id): _switch_slot(slot)
		"upgrade":
			if armory.upgrade(id): _note("%s已升至 Lv.%d"%[Armory.title(id),armory.level(id)])
		"paint":
			if armory.paint(id,finish) and _gear_id()==id:
				var stowed:=holstered
				_wear_weapon(combat.equipped,true)
				if stowed: _set_holstered(true)
	_show("armory")

func _select_vehicle(id: String) -> void:
	var needed: String = {"touring": Inventory.TOURING, "sprint": Inventory.SPRINT}.get(id, "")
	if not needed.is_empty() and inventory.count(needed) <= 0:
		return
	if activities.car or not is_instance_valid(activities.kart):
		_note("停车后可更换车辆")
		return
	if player.global_position.distance_to(activities.kart.global_position) > 8.0 and player.global_position.distance_to(estate.ground(Estate.GARAGE))>6.0:
		_note("请到跑车收藏馆附近更换车辆")
		return
	activities.select_vehicle(self, id)
	_show("")
	_note("车辆已停在你面前")

func _trace(a: Vector3,b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,HIT_MASK,[player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query)

func _hit(hit: Dictionary, damage: int, reward := true) -> void:
	if hit.is_empty(): return
	var position: Vector3 = hit.position
	_spark(position,Color("ffd99b"),.32)
	if hit.collider.has_meta("relay_bell"):
		outings.bells.ask("bell_strike",{"note":hit.collider.get_meta("relay_bell")})
		return
	if hit.collider is Estate.SparringPost:
		if combat.equipped==Weapon.SWORD:
			estate.sparring_post.hit(player.global_position.direction_to(position))
			journal.sword_hits += 1
			armory.train()
			_save_progress()
			_note("剑术练习 · 有效命中 %d" % journal.sword_hits)
		return
	var target := hit.collider as Estate.Target
	if is_instance_valid(target) and combat.equipped == Weapon.GUN and outings.bells.busy() and inventory.player_id() in outings.bells.state.team:
		outings.bells.ask("bell_target",{"note":target.get_meta("target_id")})
		return
	if is_instance_valid(target) and target.hit():
		armory.train()
		if reward: combat.energy = minf(100.0,combat.energy+32.0)
		journal.targets |= 1 << int(target.get_meta("target_id"))
		activities.request(self, "range_mark", {"id": target.get_meta("target_id")})
		_save_progress()
		_note("靶盘命中  %d / 3" % journal.target_count())
		return
	var animal := hit.collider as Wildling
	if is_instance_valid(animal):
		if outings.runes.blocked(int(animal.get_meta("space_wolf"))):
			_note("岩盾挡住了攻击 · 激活两侧符石")
			return
		combat.target=animal
		_shake_time=.18
		if reward: combat.energy = minf(100.0,combat.energy+28.0)
		activities.request(self, "hunt_hit", {"id":animal.get_meta("space_wolf"),"weapon":Combat.WIRE_WEAPONS[combat.equipped],"skill":combat.active_skill,"model":_gear_id(),"level":armory.level(_gear_id())})

func _line(start: Vector3, end: Vector3, tint: Color, width: float) -> MeshInstance3D:
	var size := BoxMesh.new()
	size.size = Vector3(width,width,maxf(.018,start.distance_to(end)))
	var result := _effect(size,tint,start.lerp(end,.5))
	if not start.is_equal_approx(end):
		var up := Vector3.RIGHT if absf(start.direction_to(end).dot(Vector3.UP)) > .95 else Vector3.UP
		result.look_at(end,up)
	return result

func _spark(point: Vector3, tint: Color, life: float) -> void:
	var core := SphereMesh.new()
	core.radius = .09
	core.height = .18
	core.radial_segments = 8
	core.rings = 3
	var spark := _effect(core,tint,point)
	var tween := spark.create_tween()
	tween.tween_property(spark,"scale",Vector3.ONE*.03,life)
	tween.tween_callback(spark.queue_free)

func _effect(mesh: Mesh, tint: Color, at: Vector3) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var region := estate.inside if indoors else estate.outside
	region.add_child(view)
	view.global_position = at
	return view

func _burst(at: Vector3, tint: Color, size: float) -> void:
	var ring := TorusMesh.new()
	ring.outer_radius = size
	ring.inner_radius = size-.068
	ring.rings = 34
	ring.ring_segments = 6
	var field := _effect(ring,tint,at)
	field.scale = Vector3(.24,1,.24)
	var fade := field.create_tween().set_parallel()
	fade.tween_property(field,"scale",Vector3(1,.50,1),.36)
	fade.tween_property(field.material_override,"albedo_color",tint.darkened(.60),.36)
	fade.chain().tween_callback(field.queue_free)

func _sword_sweep(forward: Vector3, reach: float, full: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var extent := TAU if full else 2.30
	var bearing := atan2(forward.x,forward.z)
	var r := minf(reach,2.92)
	for i in 25:
		var a := bearing-extent*.5+extent*i/25.0
		var b := a+extent/25.0
		var left := Vector3(sin(a),.04*cos(a*2),cos(a))
		var right := Vector3(sin(b),.04*cos(b*2),cos(b))
		for v: Vector3 in [left*(r-.19),left*r,right*(r-.19),right*(r-.19),left*r,right*r]:
			tool.add_vertex(v)
	var effect := _effect(tool.commit(),Color("bfeeff"),player.global_position+Vector3.UP*.86)
	effect.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tween := effect.create_tween()
	tween.tween_property(effect,"scale",Vector3(1.21,.7,1.21),.19)
	tween.tween_callback(effect.queue_free)

func _temporary(node: Node,t: float) -> void:
	var timer := node.create_tween()
	timer.tween_interval(t)
	timer.tween_callback(node.queue_free)

func _note(caption: String) -> void:
	hud.notice.text = caption
	hud.notice.show()
	_notice = 2.6

func _refresh() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player): return
	if _camera_in_first_person != _first_person_view(): _update_camera(1.0)
	var map_point := player.global_position
	var p := Vector2(map_point.x,map_point.z)
	var upstairs := estate.on_upper_floor(map_point)
	var inside_castle := indoors and (not Estate.castle_ground_room(Estate.castle_local(p)).is_empty() or upstairs)
	hud.area.text = estate.location_name(map_point)
	if underground: hud.area.text = Caves.location(Caves.local_xz(map_point))
	elif ferry.active(): hud.area.text = "湖上渡船"
	elif gondola.active(): hud.area.text = "群岛高索道"
	elif Estate.Geo.on_yunlan(p): hud.area.text = "云岚岛"
	elif hud.area.text.is_empty(): hud.area.text = Harbor.display_name(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Highlands.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Ruins.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Riverside.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Woodland.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Country.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Coast.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Winter.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Frontier.name_at(p)
	if hud.area.text.is_empty(): hud.area.text = Estate.Wetlands.name_at(p)
	if hud.area.text.is_empty():
		var zone := Estate.Geo.biome(p)
		if Estate.Geo.Atlas.terrain_weight(p)>.65: hud.area.text = Estate.Geo.Atlas.region_name(p)
		elif zone >= 0: hud.area.text = Estate.Geo.region_title(zone)
		else: hud.area.text = "湖心岛" if Estate.Geo.ISLAND_GROUNDS.has_point(p) else "湖畔庄园"
	if is_instance_valid(room):
		var direction:=estate.trails.direction_at(p,hud._waypoints[0],yaw,activities.car) if not indoors and not underground else ""
		hud.junction_readout.text=direction
		hud.junction_readout.visible=not direction.is_empty()
	_update_preview()
	var activity := outings.status()
	if activity.is_empty(): activity=activities.status(self)
	if ferry.active(): activity=ferry.status()
	elif gondola.active(): activity=gondola.status()
	if underground: activity="地下洞网 · M 查看洞道和出口"
	elif Estate.Geo.on_yunlan(p) and not ferry.active():
		activity = "走近居民按 F 交谈 · M 返回湖畔城堡" if Estate.Geo.YUNLAN_COURT.has_point(p) else "沿花径前往云岚小院 · F 推开院门"
	elif inside_castle: activity="J 查看餐厅、铁匠铺、水果店和内庭公园的位置"
	elif Estate.Geo.ISLAND_GROUNDS.has_point(p): activity="步行区 · 进入城堡后按 J 查看导览"
	hud.update_play_controls(activities.car,inside_castle)
	hud.update_tools(outings.photos.viewing,outings.fish.stage,outings.fish.tension)
	hud.task.text = activity if not activity.is_empty() else journal.task(indoors)
	hud.firearm_caption = firearm.caption()+(" · 试用" if not _trial.is_empty() else "")
	hud.active_slot=Armory.slot_for(_gear_id())
	hud.update_combat(combat,firearm.reload_left > 0.0,_page.is_empty() and not indoors and not underground and not mounted and not activities.car and not _in_transit(),health,mounted)
	hud.aim_mark.visible = _locked and _ranged_ready() and not _aim
	if holstered and not mounted: hud.weapon.text="已收起 · X 拔出"
	if is_instance_valid(target_ring):
		target_ring.visible = not indoors and not mounted and is_instance_valid(combat.target)
		if target_ring.visible:
			var point: Vector3 = combat.target.global_position
			target_ring.global_position = Vector3(point.x,estate.ground(Vector2(point.x,point.z)).y+.08,point.z)
	var nearest:=_near()
	var prompt: String = {
		"door_gate":"F  推开城堡大门","door_balcony":"F  推开阳台门","door_bedroom":"F  推开卧室门","door_study":"F  推开书房门","door_dressing":"F  推开衣帽间门",
		"wardrobe":"F  打开衣橱","garage":"F  打开跑车收藏馆","feed":"F  喂栗子",
		"exhibit":"F  查看标本与铭牌","gun_rack":"F  陈列或取回枪械","blade_rack":"F  陈列或取回长剑",
		"room":"F  休息并记录旅程","mount":"F  骑上栗子","dismount":"F  下马",
		"supplies":"F  休整",
		"hunt":"F  开始此地狩猎",
		"enter_car":"F  驾驶车辆",
		"leave_car":"F  下车",
	}.get(nearest,Estate.Courtyard.PROMPTS.get(nearest,outings.PROMPTS.get(nearest,estate.port_town.prompt(nearest))))
	if nearest == "yunlan":
		var target := _island_interaction()
		var action := "交谈 · " if target.id == "npc" else ("查看" if target.id == "bed" else "开关")
		prompt="F  "+action+str(target.name)
	if nearest.begins_with("range_"): prompt="F  拿起"+Estate.RangeRack.title(nearest.trim_prefix("range_"))
	if nearest.begins_with("gondola_"): prompt="F  搭乘缆车去往"+Gondola.NAMES[1-int(nearest.trim_prefix("gondola_"))]
	if nearest.begins_with("tiger_track_"): prompt="F  辨认白虎踪迹"
	if nearest.begins_with("cave_"):
		var portal: Dictionary = Caves.Layout.data.portals[int(nearest.trim_prefix("cave_"))]
		prompt = "F  返回"+Caves.Atlas.source_point(int(portal.place)).name if underground else "F  进入"+Caves.room_name(int(portal.room))
	if _charge_held:
		prompt = "松开左键释放" if _charge_time >= CHARGE_SECONDS else "蓄力中…"
	hud.update_prompt(prompt if _page.is_empty() and not building else "",_charge_held)
	hud.update_map(map_point,inside_castle,yaw,upstairs,underground)

func _exit_tree() -> void:
	if outings.ready: outings.cargo.persist()
	if is_inside_tree() and is_instance_valid(inventory) and is_instance_valid(player) and player.is_inside_tree() and not indoors and not underground \
			and not _in_transit() and not mounted and not activities.car:
		var point := Vector2(player.global_position.x,player.global_position.z)
		if _safe_map_point(point): _store_map_return_point(player.global_position,_region_for_map_point(point),yaw)
	_mouse_look.set_released(true)

func _display_trophy() -> void:
	_show("gallery")

func _gallery_signature() -> int:
	var id:=construction.nearest(Estate.STAND,.65)
	var counts: Array=[]
	for item: String in Inventory.Specimens.ITEMS: counts.append(inventory.count(item))
	return hash([id,construction.rows.get(id,{}),room.can_build(),inventory.data.specimens,counts])

func _fill_gallery() -> void:
	var id:=construction.nearest(Estate.STAND,.65)
	_gallery_hash=_gallery_signature()
	gallery=Gallery.new()
	hud._page_body.add_child(gallery)
	gallery.build(hud,inventory,construction.rows.get(id,{}),id,room.can_build())
	gallery.submitted.connect(func(action: String,item: String,details: Dictionary,degrees: float):
		if _page=="gallery" and _near()=="exhibit" and room.can_build():
			room.submit(action,item,Estate.STAND,deg_to_rad(degrees),details))

func _rebuild_legs() -> void:
	for part in _legs + _travel_arms:
		if is_instance_valid(part):
			part.hide()
			part.queue_free()
	_legs = preload("res://games/shooter/shooter_lower_body.gd").mount(character)
	_travel_arms = preload("res://games/shooter/shooter_lower_body.gd").mount(character,true)
	for part in _travel_arms: part.layers = 1 << 18
	for part in _legs:
		part.layers = 1 << 16
	camera.set_cull_mask_value(17,_first_person_view())
	camera.set_cull_mask_value(LOCAL_AVATAR_LAYER,not _first_person_view())

func _setup_mirror() -> void:
	_mirror_view = SubViewport.new()
	_mirror_view.size = Vector2i(324,540)
	_mirror_view.world_3d = camera.get_world_3d()
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror_view)
	_mirror_camera = Camera3D.new()
	_mirror_camera.set_cull_mask_value(17,false)
	_mirror_camera.set_cull_mask_value(18,false)
	_mirror_camera.set_cull_mask_value(19,false)
	_mirror_view.add_child(_mirror_camera)
	var pane := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(1.12,1.94)
	pane.mesh = plane
	pane.layers = 1 << 17
	var silver := StandardMaterial3D.new()
	silver.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	silver.albedo_texture = _mirror_view.get_texture()
	silver.uv1_scale = Vector3(-1,1,1)
	silver.uv1_offset = Vector3(1,0,0)
	pane.material_override = silver
	pane.position = Vector3(0,1.13,.073)
	estate.mirror.add_child(pane)

func _update_mirror() -> void:
	var p := estate.mirror.to_local(camera.global_position)
	var close := p.z>.18 and p.z<6 and absf(p.x)<3.8 and absf(p.y-1.3)<2.0
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if close else SubViewport.UPDATE_DISABLED
	if close:
		# Place the near plane just beyond the glass so its frame and backing cannot mask the reflection.
		var glass := .073
		var depth := p.z-glass
		var near_clip := depth+.09
		var projection_scale := near_clip/depth
		_mirror_camera.global_position = estate.mirror.to_global(Vector3(p.x,p.y,2*glass-p.z))
		_mirror_camera.global_basis = estate.mirror.global_basis*Basis(Vector3.UP,PI)
		_mirror_camera.set_frustum(1.94*projection_scale,Vector2(p.x,1.13-p.y)*projection_scale,near_clip,80)

func _step_landmarks() -> void:
	var p := Vector2(player.position.x,player.position.z)
	var camp := Estate.Geo.camp_at(p,12)
	var clue:=Estate.Trails.clue(p,4.2)
	if clue.x>=0 and clue.y>int(journal.tracks.get(str(clue.x),-1)):
		journal.tracks[str(clue.x)]=clue.y
		_save_progress()
		_note("%s · %s" % [Estate.Geo.NAMES[clue.x],Estate.Trails.CLUES[clue.x][clue.y]])
		if clue.y in [1,3] and not mounted and not activities.hunt_active: activities.request(self,"trail_begin")
	if camp>=0 and not journal.camps.has(str(camp)):
		journal.camps[str(camp)] = true
		_save_progress()
		_note("已发现 "+str(Estate.Geo.NAMES[camp])+"营地 · 按 T 返回庄园")
	if mounted:
		for i in Estate.JUMPS.size():
			if p.distance_to(Estate.JUMPS[i])<2 and player.position.y-estate.ground(p).y>.32 and _last_jump!=i:
				_last_jump=i
				journal.jumps |= 1 << i
				_save_progress()
				_note("已越过障碍 %d / 3" % (i+1))

func _garage_action(action: String) -> void:
	if _page!="garage" or player.global_position.distance_to(estate.ground(Estate.GARAGE))>6.0: return
	if action=="ghost":
		inventory.set_preference("show_ghost",not inventory.preference("show_ghost",true))
		_show("garage")
	elif action=="drive":
		_show("")
		activities.kart.global_position=estate.ground(Estate.GARAGE+Vector2(0,8.7))+Vector3.UP*.07
		activities.kart.rotation.y=PI
		activities.enter_car(self)
	elif action.begins_with("#"):
		activities.paints[activities.selected_vehicle]=action
		inventory.set_preference("vehicle_paints",activities.paints)
		activities.select_vehicle(self,activities.selected_vehicle)
		_note("已保存车漆")
	else:
		_select_vehicle(action)
		_show("garage")

func _option_changed(key: String,value: Variant) -> void:
	if key=="bind":
		hud.binding_wait=str(value)
	else:
		if not inventory.set_preference(key,value): return
		match key:
			"fov": _view_degrees = float(value)
			"sensitivity": _sensitivity = float(value)
			"shake": _camera_shake = bool(value)
	if key in ["bind","shake"]: _show("options")

func _use_weapon_rack(stand: Vector2, item: String) -> void:
	if not room.can_build():
		_note("请让房主授权使用展位")
		return
	var occupied:=construction.nearest(stand,.6)
	if not occupied.is_empty():
		room.submit("remove",occupied,stand,0)
	elif inventory.count(item)>0:
		room.submit("place",item,stand,0)
	else:
		_note("背包里没有这件可陈列的装备")

func weapon_available(weapon: int) -> bool:
	if weapon==Weapon.GUN: return firearm.allowed(inventory,firearm.id) or has_practice_weapon(firearm.id)
	return weapon==Weapon.SWORD and combat.melee_id in Armory.MELEE
