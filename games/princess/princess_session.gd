extends "res://scripts/exploration.gd"

const Estate := preload("res://games/princess/princess_world.gd")
const Travel := preload("res://games/princess/estate_travel.gd")
const Quests := preload("res://games/princess/estate_quest_log.gd")
const Journal := preload("res://games/princess/princess_progress.gd")
const Horse := preload("res://games/princess/princess_mount.gd")
const Wildling := preload("res://games/princess/princess_wildling.gd")
const HUD := preload("res://games/princess/princess_hud.gd")
const Map := preload("res://games/princess/princess_map.gd")
const WeaponGrip := preload("res://games/princess/estate_weapon_grip.gd")
const Island := preload("res://games/princess/island/sdf_island.gd")
const SWORD := preload("res://games/princess/assets/royal_sword.glb")
const Combat := preload("res://games/princess/princess_combat.gd")
const WorldSeed := preload("res://games/princess/estate_world_seed.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Construction := preload("res://games/princess/space_construction.gd")
const Visitors := preload("res://games/princess/estate_visitors.gd")
const Room := preload("res://games/princess/space_room.gd")
const Gallery := preload("res://games/princess/estate_gallery.gd")
const Activities := preload("res://games/princess/space_activities.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const Harbor := Estate.Geo.Harbor
const Caves := Estate.Underground.Plan
const Ferry := preload("res://games/princess/estate_ferry.gd")
const Gondola := preload("res://games/princess/estate_gondola.gd")
const Swimming := preload("res://games/princess/estate_swimming.gd")
var swim:=Swimming.new()
const SwimWake:=preload("res://games/princess/estate_swim_wake.gd")
var wake:SwimWake
var armory: Armory
const Supplies := preload("res://scripts/game_supplies.gd")
const HIT_MASK := 1 | Estate.Target.COLLISION_LAYER | Wildling.LAYER
const Weapon := Combat.Weapon
const Skill := Combat.Skill
const FIXED_KEYS := Combat.SKILL_KEYS + Combat.ITEM_KEYS + [KEY_ALT,KEY_SHIFT,KEY_SPACE,KEY_L,KEY_K,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F7,KEY_F8,KEY_F9,KEY_F10,KEY_F11,KEY_ENTER,KEY_DELETE,KEY_J,KEY_H,KEY_O,KEY_Y,KEY_B,KEY_F6,KEY_CTRL,KEY_7,KEY_8,KEY_9,KEY_0,KEY_TAB,KEY_N,KEY_U,KEY_I,KEY_V,KEY_Z,KEY_MINUS,KEY_Q,KEY_QUOTELEFT,KEY_NUMLOCK,KEY_PAGEUP,KEY_PAGEDOWN,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]
const QUICK_PAGES := {KEY_M:"map",KEY_L:"quest",KEY_I:"bag",KEY_H:"skills",KEY_O:"attributes",KEY_K:"riding",KEY_U:"craft",KEY_F11:"options",KEY_MINUS:"help"}

var sandbox := preload("res://games/princess/estate_sandbox.gd").new()
var estate: Estate
var journal: Journal
var horse: Horse
var hud: HUD
var cues:=preload("res://games/princess/estate_combat_cues.gd").new()
var combat_link:=preload("res://games/princess/estate_combat_link.gd").new()
var combat_audio:=preload("res://games/princess/estate_combat_audio.gd").new()
var inventory: Inventory
var construction: Construction
var room: Room
var activities := Activities.new()
var ferry := Ferry.new()
var gondola := Gondola.new()
var outings := preload("res://games/princess/estate_outings.gd").new()
var _auto_run := false
var _taps := {}
var _movement_time := 0.0
const CAMERA_DRAG_THRESHOLD := 5.0
const CAMERA_TURN_SPEED := 14.0 # radians per second
var _zone: Combat.AreaPreview
var _orbit_button := 0
var _dragged := false
var _press_point := Vector2.ZERO
var _skill_cursor := Vector2.INF
var _lock_cursor := Vector2.INF
var _orbit_last := Vector2.ZERO
var _orbit_cursor:=preload("res://games/princess/estate_orbit_cursor.gd").new()
var _presence_left := 0.0
var _visitor_view: Visitors
var _visitors: Dictionary[String, RiggedAvatar]:
	get: return _visitor_view.avatars
var yunlan: Island
var _last_room_mode := Room.Mode.SOLO
var _last_meal_ms := -8000
var building := false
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
var pet:=preload("res://games/princess/estate_pet.gd").new()
var target_ring: MeshInstance3D
var holstered := false
var _trial := ""
var _before_trial_stowed := false
var _before_trial_weapon := Weapon.SWORD
var weapon_hand: WeaponGrip
var weapon_view: Node3D
var _wildlings: Array[Wildling] = []
var _page := ""
var _locked := false
var _alt := false
var _focused := true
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
var _shoulder_offset := .55
var _camera_shake := true
var _last_jump := -1
var _camera_in_first_person := false
var _notice := 0.0
var _readout := 0.0
var _resume_map_region := -1
var _teleporting := false
var dungeons := preload("res://games/princess/estate_dungeons.gd").new()
var visits := preload("res://games/princess/estate_visits.gd").new()
var _tracked_job := ""
var _tracked_progress := -1
var _quest_marker := Vector2.INF

func _enter_tree() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	get_node("/root/GameCursor").use_pointing_hand(true)

func _prepare_session() -> void:
	journal = Journal.new(profile_path)
	inventory = Inventory.new(profile_path)
	armory = Armory.new(inventory)
	combat.gear=Combat.Gear.new(inventory)
	combat.refresh_gear()
	combat.load_bar(inventory.preference(Combat.BAR_SETTING,[]))
	indoors = true
	_view_degrees = float(inventory.preference("fov",68.0))
	_sensitivity = float(inventory.preference("sensitivity",1.0))
	_shoulder_offset = clampf(float(inventory.preference("shoulder",.55)),-1.45,1.45)
	_camera_shake = inventory.preference("shake",true)
	_bindings = inventory.preference("keys",{}).duplicate()
	_bindings.erase("view")
	for legacy: String in _bindings.keys():
		if not HUD.BINDINGS.has(legacy) or _bindings[legacy] in FIXED_KEYS: _bindings.erase(legacy)
	yaw = 0.0
	pitch = .18
	distance = 3.75
	_focused = DisplayServer.get_name() == "headless" or get_window().has_focus()

func _create_world() -> Node3D:
	Cursor.set_viewport_shape(world_cursor,Control.CURSOR_POINTING_HAND)
	estate = Estate.new()
	estate.models = models
	estate.clock.open(inventory)
	estate.name = "LakesideEstate"
	return estate

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(30,"第一步 · 规划二维地形、村道和建筑地块")
	Estate.Geo.generate_world(WorldSeed.for_store(inventory))
	preload("res://games/princess/estate_combat_warmup.gd").begin(self)
	await _initial_load_step(36,"第二步 · 生成三维地形与行走碰撞")
	viewport.add_child(world)
	# Finish only this game's 3D viewport. Menus and the HUD stay ungraded.
	var tone := ColorRect.new()
	tone.name = "LandscapeTone"
	tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://games/princess/assets/estate_tone.gdshader")
	tone.material = paint
	viewport.add_child(tone)
	tone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var staged := is_loading()
	sandbox.prepare(self)
	estate.build_landscape(not staged)
	sandbox.attach()
	var resume := Travel.restore(inventory, yaw)
	var initial := resume.site() if resume else Estate.SPAWN_SITE
	if staged:
		if not await estate.stream.prepare_landing(initial, _landing_progress.bind(36.0, 46.0, "出生地")):
			estate.stream.follow(initial, true, true)
	await _initial_load_step(50,"正在建造湖心岛城堡与跨湖石桥")
	estate.build_estate(true)
	yunlan = Island.new()
	yunlan.models = models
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
	sandbox.timber._construction = construction
	horse = Horse.new()
	horse.name = "栗子"
	_return_horse_to_stable()
	estate.outside.add_child(horse)
	activities.setup(self)
	await _initial_load_step(66,"正在准备衣帽间、收藏馆与庄园设施")
	estate.build_interior()
	estate.update_gate_signs(indoors)
	await estate.prepare_scenery(initial, _scenery_progress.bind(68.0, 76.0))


func _landing_progress(ready: int, total: int, start: float, finish: float, area: String) -> void:
	var percent := lerpf(start, finish, float(ready) / total)
	await _initial_load_step(percent, "正在加载%s区块 %d / %d" % [area, ready, total])


func _scenery_progress(fraction: float, start: float, finish: float) -> void:
	if is_loading():
		await loading_screen.stage(lerpf(start, finish, fraction), "正在准备附近场景")
	else:
		await get_tree().process_frame


func _spawn_position() -> Vector3:
	var resume := Travel.restore(inventory, yaw)
	if not resume:
		return estate.castle_point(Vector3(12,.12,-1) if journal.rested else Vector3(0,.12,3.8))
	indoors = false
	underground = false
	_resume_map_region = resume.region
	yaw = resume.yaw
	estate.stream.follow(resume.site(), true, true)
	return resume.position


func _prepare_trip(trip: Travel.Destination, cover: LoadingScreen) -> Vector3:
	await cover.stage(0, "正在准备传送")
	var ready := await estate.stream.prepare_landing(trip.site(), _landing_progress.bind(10.0, 65.0, "目的地"))
	if not ready: return Vector3.INF
	await estate.prepare_scenery(trip.site(), _scenery_progress.bind(65.0, 85.0))
	await cover.stage(90, "正在确认安全落点")
	if player.global_position.distance_squared_to(trip.position) > 64.0 * 64.0:
		estate.stream.follow(trip.site(), true, true)
	await get_tree().physics_frame
	return Travel.find_landing(player, trip)


func _arrive(trip: Travel.Destination, destination: Vector3) -> void:
	indoors = false
	if underground:
		estate.caves.structure.hide()
		camera.environment = null
		camera.far = 1450.0
	underground = false
	estate.update_gate_signs(false)
	combat.clear()
	_clear_weapon_input()
	_sync_weapon_visibility()
	_show("")
	_walk_to(destination, trip.yaw)
	_last_safe = destination
	_update_daylight(0.0, true)
	_resume_map_region = trip.region


func _teleport_map_view(view_id: int, region: int) -> void:
	if dungeons.active(): return
	if _teleporting or is_loading() or visits.active() or visits.crossing(): return
	if _in_transit():
		_note("请先下船或离开索道，再使用区域传送")
		return
	var trip := Travel.resolve(view_id, region, yaw)
	if not trip:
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
	var destination := await _prepare_trip(trip, cover)
	var message := "附近没有空旷的安全落点，请换一个传送点"
	if destination.is_finite():
		_arrive(trip, destination)
		var saved := Travel.save(inventory, destination, trip.yaw, trip.region)
		message = "已抵达%s · " % trip.title + ("下次进入会从此处继续" if saved else "暂时无法保存位置")
		await cover.stage(100, "传送完成")
	else:
		estate.stream.follow(previous, true, true)
	loading_screen = null
	cover.queue_free()
	set_physics_process(was_physics_processing)
	_teleporting = false
	_sync_lock()
	_note(message)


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
	_equip(clampi(int(inventory.preference("estate_weapon",0)),0,2))
	_set_holstered(true)
	character.skeleton_rebuilt.connect(_rebind_avatar)
	room = Room.new()
	room.name = "SpaceRoom"
	add_child(room)
	room.setup(inventory, construction, character_data)
	room.sandbox = sandbox
	room.world_seed_changed.connect(_switch_world_seed)
	_visitor_view = Visitors.new(estate, room, activities, _spawn_avatar, _attach_gear)
	room.deliver_hunt_rewards()
	outings.setup(self)
	pet.setup(self)
	room.changed.connect(_room_changed)
	room.visitor_left.connect(func(actor: String): activities.visitor_left(self,actor))
	room.message.connect(_room_notice)
	room.hunt_rewarded.connect(activities.loot_received.bind(self))
	room.activity_received.connect(func(kind: String, values: Dictionary, actor: String):
		if kind in ["combat_cast","combat_impact"]: combat_link.receive(self,kind,values,actor)
		else: activities.receive(self,kind,values,actor))
	_room_changed()
	_update_daylight(0.0, true)
	estate.update_gate_signs(indoors)
	_refresh()
	if _resume_map_region>=0: hud.focus_map_region(_resume_map_region)
	if not is_loading(): _loading_visibility_changed()

func _hud() -> void:
	hud = HUD.new()
	hud.craft = sandbox.craft
	hud.armory=armory
	hud.dungeons=dungeons
	add_child(hud)
	hud.build(str(character_data.get("name","旅人")))
	cues.setup(self)
	viewport.audio_listener_enable_3d=true
	add_child(combat_audio)
	var tracks:=clampi(int(inventory.preference("white_crag_track",0)),0,Estate.Geo.TIGER_TRAIL.size()-1)
	if tracks>0 and inventory.count(Inventory.TIGER_CLOTH)==0: hud._waypoints[0]=Estate.Geo.TIGER_TRAIL[tracks]
	hud.close_requested.connect(func(): _show(""))
	hud.map_teleport_requested.connect(_teleport_map_view)
	hud.page_requested.connect(_toggle_page)
	hud.exit_requested.connect(_exit)
	hud.slot_requested.connect(sandbox.select)
	hud.module_requested.connect(sandbox.home.choose)
	hud.slot_assigned.connect(sandbox.assign)
	hud.recipe_requested.connect(sandbox.make)
	hud.weapon_requested.connect(_switch_slot)
	hud.skill_requested.connect(_begin_skill)
	hud.skill_released.connect(_release_mouse_skill)
	hud.skill_assigned.connect(_assign_skill)
	hud.gear_assigned.connect(_assign_gear)
	hud.pet_requested.connect(_select_pet)
	hud.pet_mode_requested.connect(_pet_mode)
	hud.bar_reset.connect(_save_bar.bind(Combat.BAR_ORDER.duplicate()))
	hud.quick_item_requested.connect(_quick_item)
	hud.quick_item_assigned.connect(_assign_quick_item)
	hud.armory_action.connect(_armory_action)
	hud.commission_requested.connect(_commission)
	hud.dungeon_requested.connect(func(id: int):
		if _page!="quest": return
		if id==-1: dungeons.leave(self)
		else: dungeons.start(self,id))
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
	return underground or Estate.Geo.can_explore(Vector2(position.x,position.z))

func _minimum_movement_height() -> float:
	if _private_scene(): return visits.ORIGIN.y-3.0
	if not underground and sandbox.in_mine(): return -100.0
	if underground: return Caves.origin.y-5.
	if player.position.y < -2.3:
		var at:=Vector2(player.position.x,player.position.z)
		return minf(-8.,Estate.Geo.floor_at(at)-4.)
	return super._minimum_movement_height()

func _local_avatar_mask() -> int: return 1 << (LOCAL_AVATAR_LAYER - 1)
func _uses_sprint_stamina() -> bool: return false
func _movement_axis() -> Vector2:
	if not _locked and not (building and _focused): return Vector2.ZERO
	var x := float(_pressed("right") or Input.is_key_pressed(KEY_RIGHT))-float(_pressed("left") or Input.is_key_pressed(KEY_LEFT))
	var z := float(_pressed("back") or Input.is_key_pressed(KEY_DOWN))-float(_pressed("forward") or Input.is_key_pressed(KEY_UP) or _auto_run)
	return Vector2(x,z).normalized()

func _pressed(action: String) -> bool:
	return Input.is_physical_key_pressed(int(_bindings.get(action,HUD.BINDINGS[action][0])))

func _can_sprint() -> bool:
	return not activities.car and not _crouched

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
		if Estate.Geo.pedestrian_only(next) or not Estate.Geo.playable(next):
			player.velocity.x = 0.0
			player.velocity.z = 0.0
			if _notice < .15: _note("请按 F6 下马，再步行或游泳通过")
			return Vector3.ZERO
	return direction

func _movement_speed(running: bool) -> float:
	if swim.active: return Swimming.FAST if running else Swimming.CRUISE
	if activities.car:
		return absf(activities.speed)
	if combat.motion_left > 0.0: return combat.motion_speed
	if mounted: return 5.5 if outings.school.slowed else (16.5 if running else 7.5)
	if _crouched: return 1.65
	if combat.haste>0: return 8.5
	var wet:=smoothstep(.09,.98,_wading_depth())
	return lerpf(6.2,Swimming.FAST,wet) if running else lerpf(3.65,Swimming.CRUISE,wet)

func _wading_depth() -> float:
	return swim.immersion

func _sample_water() -> void:
	var was_swimming:=swim.active
	if indoors or mounted or activities.car or _private_scene() or _in_transit() or (not underground and sandbox.in_mine()):
		swim.reset()
	else:
		swim.sample(player.position,underground,Profile.height_factor(character_data))
	if was_swimming==swim.active: return
	player.floor_snap_length=0. if swim.active else .20
	_taps.clear()
	if swim.active:
		if building: _set_build(false)
		if sandbox.active: sandbox.toggle()
		_set_crouched(false)
		_clear_weapon_input()
		combat.clear()
		character.clear_combat_pose()
	_sync_weapon_visibility()
	_readout=0.

func _update_jump(delta: float) -> void:
	if not underground and not _private_scene():
		# Slide along the edge of the last atlas tile. Crossing it used to
		# return the player to the castle in the base movement controller.
		var at:=Vector2(player.position.x,player.position.z)
		var bounds:=Estate.Geo.BOUNDS.grow(-.32)
		var next:=at+Vector2(player.velocity.x,player.velocity.z)*delta
		if not bounds.has_point(next):
			var limited:=(next.clamp(bounds.position,bounds.end)-at)/delta
			player.velocity.x=limited.x
			player.velocity.z=limited.y
	if swim.active:
		jump_buffer=0.
		windup_left=0.
		edge_grace=0.
		jump_held=false
		player.velocity.y=swim.vertical_speed(player.position.y,player.velocity.y,Profile.height_factor(character_data),delta)
		return
	if mounted:
		if not player.is_on_floor(): player.velocity.y -= 23.0 * delta
	else:
		super._update_jump(delta)

func _steer_with_camera() -> bool:
	return _locked and _dragged and _orbit_button==MOUSE_BUTTON_RIGHT and not (mounted or activities.car or building)

func _face_movement() -> bool:
	if _steer_with_camera(): return false
	return (combat.aim_left<=0. and combat.motion_left<=0.) or mounted or activities.car or sandbox.active or building

func _movement_acceleration(directed: bool) -> float:
	if swim.active: return 9.5 if directed else 11.5
	if combat.motion_left>0. or combat.brake_left>0.: return 88.0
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
	if not is_instance_valid(hud) or is_loading() or not _focused or visits.crossing(): return
	if event is InputEventMouse and not _camera_grabbed:
		if not _orbit_cursor.accept(get_viewport(),event):
			get_viewport().set_input_as_handled()
			return
		_skill_cursor=event.position
		if _lock_cursor.is_finite() and _lock_cursor.distance_squared_to(event.position)>4.:
			_lock_cursor=Vector2.INF
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		# Aiming owns RMB. During an ordinary keyboard attack wait for
		# button-up to distinguish a cancel click from turning the camera.
		if combat.queued_slot>=0 or combat.holding_area() or (combat.held_slot>=0 and combat.held_key==KEY_NONE):
			_cancel_skill()
			get_viewport().set_input_as_handled()
			return
	if _zone and _zone_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_release_mouse_skill()
	if event is InputEventKey:
		var physical: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if not event.pressed and physical==combat.held_key and physical!=KEY_NONE:
			combat.stop_hold()
		if get_viewport().gui_get_focus_owner() is LineEdit and physical!=KEY_ESCAPE: return
		# Leave control shortcuts to the focused UI. Releases still end an ongoing cast.
		if event.pressed and event.ctrl_pressed and physical!=KEY_CTRL: return
		if _page=="options" and not hud.binding_wait.is_empty() and event.pressed and not event.echo:
			if physical!=KEY_ESCAPE:
				for action: String in HUD.BINDINGS:
					if action!=hud.binding_wait and int(_bindings.get(action,HUD.BINDINGS[action][0]))==physical:
						_note("这个按键已被使用")
						return
				if physical in FIXED_KEYS:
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
			if tool_key in [KEY_ESCAPE,KEY_F] or (tool_key==KEY_F4 and outings.photos.viewing):
				outings.put_away()
				_refresh()
				get_viewport().set_input_as_handled()
				return
			if tool_key in Combat.SKILL_KEYS or tool_key in Combat.ITEM_KEYS or tool_key in [KEY_8,KEY_B,KEY_F6,KEY_SHIFT,KEY_F5]: return
	if building:
		_build_input(event)
		return
	if sandbox.input(event):
		get_viewport().set_input_as_handled()
		return
	if activities.car and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if _private_scene() and key in [KEY_F6,KEY_F4,KEY_G,KEY_F9,KEY_F10,KEY_HOME,KEY_F5]:
			if event.pressed: _note("请先返回室外")
			return
		if key == KEY_ALT:
			_alt = event.pressed
			_sync_lock()
			return
		if not event.pressed:
			if _locked and not mounted: super._input(event)
			return
		if key in [KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT]:
			key = [KEY_W,KEY_A,KEY_S,KEY_D][[KEY_UP,KEY_LEFT,KEY_DOWN,KEY_RIGHT].find(key)]
		if key in [KEY_W,KEY_A,KEY_S,KEY_D] and _locked:
			_auto_run = false
			var now := _movement_time
			if now-float(_taps.get(key,-1.0))<.26 and not mounted and not activities.car:
				var dir: Vector2 = {KEY_W:Vector2.UP,KEY_S:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_D:Vector2.RIGHT}[key]
				_dash(dir)
				_taps.clear()
			else: _taps[key] = now
		if QUICK_PAGES.has(key):
			if key==KEY_H and event.shift_pressed: _toggle_page("quest")
			else: _toggle_page(QUICK_PAGES[key])
			get_viewport().set_input_as_handled()
			return
		match key:
			KEY_ESCAPE:
				if combat.queued_slot>=0 or combat.held_slot>=0:
					_cancel_skill()
				elif not _page.is_empty(): _show("")
				elif is_instance_valid(combat.target): combat.clear()
				elif not cues.clear_finisher(): _show("menu")
			KEY_J:
				outings.courses.editing=false
				_toggle_page("pastimes")
			KEY_F4:
				if _locked: outings.photos.toggle()
			KEY_B:
				if _locked and not mounted and not activities.car: _set_crouched(not _crouched)
			KEY_F6:
				if _locked and not swim.active and not activities.car:
					if mounted: _dismount()
					elif _near()=="mount": _mount()
					else: outings.school.whistle()
			KEY_F9:
				if _locked: outings.courses.add_gate(false)
			KEY_G:
				if _page in ["","map"]: activities.marks.request(self,_page=="map")
			KEY_V:
				if _locked and not activities.car: _dash()
			KEY_F10:
				if activities.car and _locked and activities._near(player.position,Estate.RACE_SITE,8): activities.request(self,"race_begin")
			KEY_F5: _toggle_build()
			KEY_P,KEY_Y: _toggle_page("lan")
			KEY_F,KEY_ENTER:
				if not _page.is_empty(): _show("")
				elif _locked and key==KEY_F: _interact()
			KEY_TAB:
				if _locked and not swim.active and not sandbox.active and not mounted and not activities.car:
					cues.clear_finisher()
					combat.cycle(self,-1 if event.shift_pressed else 1)
					_lock_cursor=_skill_cursor
			KEY_Q,KEY_QUOTELEFT,KEY_F1,KEY_F2,KEY_F3:
				if _locked:
					_switch_slot((combat.equipped+1)%3 if key in [KEY_Q,KEY_QUOTELEFT] else key-KEY_F1)
				# The same equip path refreshes the HUD for buttons and keys.
				get_viewport().set_input_as_handled()
				return
			_ when key in Combat.SKILL_KEYS:
				if _locked and not sandbox.active:
					_begin_skill(combat.bar_order[Combat.SKILL_KEYS.find(key)],key)
			_ when key in Combat.ITEM_KEYS:
				if _locked: _quick_item(Combat.ITEM_KEYS.find(key))
				get_viewport().set_input_as_handled()
				return
			KEY_8,KEY_NUMLOCK:
				if _locked and not activities.car: _auto_run = not _auto_run
			KEY_Z:
				if _locked and not swim.active and not mounted and not activities.car and not indoors:
					_set_holstered(not holstered)
					if not holstered: combat.keep_drawn()
			KEY_7:
				if _locked and event.shift_pressed: activities.marks.request(self,false)
				elif _locked:
					for mark in activities.marks.active.values():
						if mark.kind!="猎物": continue
						var called := activities.animal(int(mark.animal))
						if combat.valid_target(self,called):
							combat.target=called
							combat.automatic=false
							break
			KEY_HOME:
				var camp := Estate.Geo.camp_at(Vector2(player.position.x,player.position.z),12)
				if _locked and camp>=0 and journal.camps.has(str(camp)) and not activities.hunt_active: _rescue()
			KEY_PAGEUP,KEY_PAGEDOWN:
				distance=clampf(distance+(-.5 if key==KEY_PAGEUP else .5),3.,10.)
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
		if sandbox.active or outings.tool_active() or activities.car:
			_apply_mouse_look(_mouse_look.motion_from_event(event))
		elif _orbit_button!=0:
			_orbit_motion(event)
	elif event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if event.pressed:
				var hovered: Node = get_viewport().gui_get_hovered_control()
				while hovered and hovered!=self:
					if hovered is BaseButton: return
					hovered=hovered.get_parent()
			_orbit_input(event)
			return
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			distance=clampf(distance+(-.42 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .42),3.,10.)
			get_viewport().set_input_as_handled()

func _orbit_input(event: InputEventMouseButton) -> void:
	if event.pressed:
		if _orbit_button!=0: return
		_orbit_button = event.button_index
		_press_point = event.position
		_dragged = false
		return
	if _orbit_button!=event.button_index: return
	_orbit_button = 0
	if _dragged:
		_dragged = false
		if event.button_index==MOUSE_BUTTON_RIGHT:
			_sync_lock()
		else:
			# The left drag never captured the pointer. Leave it exactly
			# where the button was released, even after a very long drag.
			_skill_cursor=event.position
	elif event.position.distance_to(_press_point)<=CAMERA_DRAG_THRESHOLD and _skills_ready():
		if event.button_index==MOUSE_BUTTON_RIGHT and combat.held_slot>=0:
			_cancel_skill()
		else:
			_pick(_press_point,event.button_index==MOUSE_BUTTON_RIGHT or event.double_click)

func _orbit_motion(event: InputEventMouseMotion) -> void:
	if not _dragged:
		var offset := event.position-_press_point
		if offset.length()<=CAMERA_DRAG_THRESHOLD: return
		_dragged = true
		_orbit_last = event.position
		if _orbit_button==MOUSE_BUTTON_RIGHT:
			_orbit_cursor.begin(_press_point)
			_sync_lock()
		_apply_mouse_look(offset-offset.normalized()*CAMERA_DRAG_THRESHOLD)
	elif _orbit_button==MOUSE_BUTTON_LEFT:
		# Stay in viewport coordinates without recentering the pointer mid-drag.
		_apply_mouse_look(event.position-_orbit_last)
		_orbit_last = event.position
	else:
		_apply_mouse_look(_mouse_look.motion_from_event(event))

func _pick(point: Vector2,attack: bool) -> void:
	cues.clear_finisher()
	var pixel := point * Vector2(viewport.size) / get_viewport().get_visible_rect().size
	var origin := camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(origin,origin+camera.project_ray_normal(pixel)*60.,HIT_MASK,[player.get_rid()])
	ray.collide_with_areas = true
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
	var unit: Node3D = hit.get("collider")
	if unit and combat.targetable(unit):
		combat.target = unit
		_lock_cursor=_skill_cursor
		combat.automatic = false
		if attack and combat.equipped!=Weapon.BOW: _skill(0)
	else:
		combat.target=null
		combat.automatic=false
		if combat.equipped!=Weapon.BOW:
			combat.cast(self,0,true,Vector3.INF,null,pixel)
	_refresh()

# Input arrives in window coordinates. The camera belongs to the scaled
# 3D viewport. Keep Tab and click selections until the hand moves again.
func _attack_pixel() -> Vector2:
	if _camera_grabbed: return Vector2.INF
	var point:=_skill_cursor
	if not point.is_finite():
		if is_instance_valid(combat.target): return Vector2.INF
		point=get_viewport().get_mouse_position()
	if not get_viewport().get_visible_rect().has_point(point): return Vector2.INF
	if is_instance_valid(combat.target) and point.distance_squared_to(_lock_cursor)<=4.: return Vector2.INF
	var control:=get_viewport().gui_get_hovered_control()
	while control and control!=self:
		if control is BaseButton: return Vector2.INF
		control=control.get_parent_control()
	return point*Vector2(viewport.size)/get_viewport().get_visible_rect().size

func _skills_ready() -> bool:
	return _page.is_empty() and not (swim.active or sandbox.active or building or indoors or mounted or activities.car or underground or _in_transit() or outings.tool_active() or visits.active())

func _assign_skill(index:int,slot:int) -> void:
	var order:=combat.with_skill(index,slot)
	if not order.is_empty(): _save_bar(order)

func _save_bar(order:Array) -> void:
	if inventory.set_preference(Combat.BAR_SETTING,order):
		combat.load_bar(order)
		_refresh()
	else:
		_note("技能栏未能保存")
	if _page=="skills": _show("skills")

func _select_pet(id:String) -> void:
	if _page!="pets": return
	if not pet.select(self,id):
		_note("宠物选择未能保存")
		return
	_show("pets")
	_note("宠物已收回" if id.is_empty() else pet.Data.PETS[id].title+" · 已出战")

func _pet_mode(enabled:bool) -> void:
	if _page!="pets": return
	if not pet.set_automatic(self,enabled): _note("宠物模式未能保存")
	_show("pets")

func _assign_gear(slot:String,id:String) -> void:
	if _page!="attributes": return
	if combat.gear.equip(slot,id):
		combat.refresh_gear()
		_refresh()
	else:
		_note("装备未能保存，已恢复原配置")
	_show("attributes")

func _assign_quick_item(index:int,id:String) -> void:
	if _page!="bag": return
	if not sandbox.craft.set_quick_item(index,id):
		_note("物品栏未能保存")
	sandbox.refresh()

func _quick_item(index:int) -> void:
	if not _skills_ready() or _zone or health<=0 or index not in range(Combat.ITEM_KEYS.size()): return
	var id:String=sandbox.craft.quick_items()[index]
	var title:String=HUD.Craft.NAMES[id]
	if sandbox.craft.count(id)<=0:
		_note("没有%s · 按 I 更换物品"%title)
		return
	if health>=100 and combat.endurance>=100.:
		_note("生命与耐力已满")
		return
	var before:=health
	var stamina:=combat.endurance
	if not sandbox.eat(id):
		_note("未能保存，本次未使用%s"%title)
		return
	if health>before: cues.restored(health-before)
	_note("%s · 生命 +%d　耐力 +%d"%[title,health-before,roundi(combat.endurance-stamina)])
	_refresh()

func _begin_skill(slot:int,key:Key=KEY_NONE) -> void:
	if not _locked or not _skills_ready() or _zone or health<=0: return
	var area:bool=Combat.AreaPreview.PATTERNS[combat.equipped].has(slot)
	if area and _orbit_button!=0: return
	combat.hold(slot,key)
	if not area:
		_skill(slot)
		return
	if combat.remaining(slot)>0.: return
	combat.cancel_queued()
	_preview_skill(slot,key)

func _release_mouse_skill() -> void:
	if combat.held_slot<0 or combat.held_key!=KEY_NONE: return
	if _zone: _end_zone(true)
	else: combat.stop_hold()

func _preview_skill(slot:int,key:Key) -> void:
	if holstered: _set_holstered(false)
	combat.keep_drawn()
	combat.automatic=false
	_zone=Combat.AreaPreview.new()
	_zone.setup(self,slot,key,_skill_cursor)
	_refresh()

func _zone_input(event:InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_zone.cursor=event.position
		return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			if event.pressed: _end_zone(false)
			return true
		if event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed and _zone.trigger==KEY_NONE:
				_zone.cursor=event.position
				_end_zone(true)
				return false
			return true
	if event is InputEventKey:
		var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_ESCAPE and event.pressed:
			_end_zone(false)
			return true
		if key==_zone.trigger and key!=KEY_NONE:
			if not event.pressed: _end_zone(true)
			return true
		if key in Combat.SKILL_KEYS or key in Combat.ITEM_KEYS: return true
		if event.pressed and (event.echo or event.ctrl_pressed): return false
		if event.pressed and key in [KEY_ALT,KEY_F,KEY_N,KEY_F1,KEY_F2,KEY_F3,KEY_Q,KEY_QUOTELEFT,KEY_Z,KEY_TAB]:
			_end_zone(false)
	return false

func _zone_caption() -> void:
	var count:=" %d 个目标"%_zone.hit_count if _zone.hit_count else ""
	var hint:="连放中" if combat.repeating() else "松开释放／长按连放"
	hud.target_name.text="%s%s　%s　右键取消"%[combat.skill(_zone.slot)[0],count,hint] if _zone.allowed else "位置受阻 · 右键取消"

func _end_zone(release:bool,repeat_cast:=false) -> void:
	if not _zone: return
	var preview:=_zone
	_zone=null
	preview.hide()
	if not repeat_cast:
		release=release and not combat.repeating() and combat.remaining(preview.slot)<=0.
		combat.stop_hold()
	if release and _skills_ready():
		if not repeat_cast: preview.refresh(self)
		if preview.shape==Combat.AreaPreview.Shape.SELF and _skill_cursor.is_finite():
			var pixel:=_attack_pixel()
			if pixel.is_finite():
				var aim:Vector3=(combat.free_aim(self,pixel)-preview.origin).slide(Vector3.UP)
				if aim.length_squared()>.0025:
					preview.heading=aim.normalized()
					preview.pointer_heading=true
		if preview.allowed:
			if not repeat_cast and combat.buffer_skill(preview.slot,preview):
				_refresh()
				return
			combat.cast(self,preview.slot,true,preview.point,preview)
		else: _note("技能位置受阻，已取消")
	preview.queue_free()
	if release or _locked: _refresh()

func _skill(slot: int) -> void:
	if not _skills_ready(): return
	if slot==0 and combat.automatic and not combat.reaiming(self):
		combat.automatic = false
	else:
		if not combat.buffer_skill(slot): combat.cast(self,slot,true)
		if slot==0: combat.automatic = is_instance_valid(combat.target) and not outings.bells.busy()
	_refresh()

func _dash(axis:=Vector2.ZERO) -> void:
	if not _skills_ready(): return
	if axis.is_zero_approx(): axis=_movement_axis()
	var heading := Vector3(-sin(yaw),0,-cos(yaw)) if axis.is_zero_approx() else super._movement_direction(axis,0.0)
	# V and double taps share cancellation rules. A failed attempt must not
	# consume a prepared cast or switch off a deliberate auto-attack.
	if combat.dash(self,heading.normalized()):
		_cancel_skill()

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
			KEY_P,KEY_Y: _toggle_page("lan")
			_: return
	get_viewport().set_input_as_handled()

func _cave_restricts(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return _page.is_empty() and not outings.tool_active()
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		return key in Combat.SKILL_KEYS or key in Combat.ITEM_KEYS or key in [KEY_H,KEY_J,KEY_V,KEY_G,KEY_Y,KEY_7,KEY_8,KEY_F5,KEY_F6]
	return false

func _first_person_view() -> bool:
	return not building and outings.tool_active()

func _cancel_skill() -> void:
	combat.cancel_hold()
	combat.cancel_queued()
	if _zone: _end_zone(false)

func _clear_weapon_input() -> void:
	_cancel_skill()
	combat.automatic = false

func _set_crouched(low: bool) -> bool:
	if low and swim.active: return false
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
	if building and _dragged:
		yaw = wrapf(yaw - motion.x * .0034, -PI, PI)
		pitch = clampf(pitch + motion.y * .0031, -.28, 1.18)
	elif _locked:
		yaw = wrapf(yaw - motion.x*.0034,-PI,PI)
		pitch = clampf(pitch + motion.y*.0031,-.58,1.18)

func _process(delta:float) -> void:
	super._process(delta)
	_orbit_cursor.check(get_viewport())

func _sync_lock() -> void:
	var grabbed := _focused and not _alt and not is_loading() and _page.is_empty() and not building
	var continuous := grabbed and (sandbox.active or outings.tool_active() or activities.car or _in_transit())
	if continuous or not (grabbed or (building and _focused)):
		_orbit_button = 0
		_dragged = false
	if not grabbed: _auto_run = false
	var capture := continuous or (_dragged and _orbit_button==MOUSE_BUTTON_RIGHT)
	if not grabbed or capture: _skill_cursor=Vector2.INF
	if not _focused or continuous: _orbit_cursor.cancel()
	_locked = grabbed
	if capture != _camera_grabbed or (capture and Input.mouse_mode != _pointer_capture_mode()):
		if not capture:
			var restored:=_orbit_cursor.release(get_viewport())
			if restored.is_finite(): _skill_cursor=restored
		_camera_grabbed = capture
		# Change capture without switching to the shared crosshair/arrow pair.
		_mouse_look.set_released(not capture)
	if not grabbed:
		_clear_weapon_input()
		jump_buffer = 0.0
		windup_left = 0.0
		jump_held = false
	_refresh()

func _show(page: String, title := "", caption := "") -> void:
	if visits.crossing(): return
	if _private_scene() and page in ["map","pastimes","lan","gallery","garage"]:
		_note("请先回到室外")
		return
	if page.is_empty() and is_instance_valid(room) and room.mode == Room.Mode.CONNECTING:
		return
	if not page.is_empty() and outings.tool_active(): outings.put_away()
	_page = page
	if page!="options": hud.binding_wait=""
	hud.estate_settings=inventory.data.settings
	hud.supply_count = inventory.count(Inventory.AID_KIT)
	if page=="attributes":
		hud.hero_name=str(character_data.get("name","旅人"))
		hud.hero_health=health
	hud.shared_items = inventory.data.items
	hud.on_castle_island = Estate.Geo.ISLAND_GROUNDS.has_point(Vector2(player.position.x,player.position.z))
	if page == "bag":
		_fill_inventory_page()
	elif page == "quest":
		hud.activity_results = activities.results(self)
	hud.present(page,title,caption,journal,indoors,combat)
	if page=="gallery": _fill_gallery()
	elif page=="bestiary": preload("res://games/princess/estate_bestiary.gd").panel(self)
	elif page in outings.PAGES and outings.ready: outings.panel(page)
	elif page in Estate.Courtyard.SHOP_PAGES: Estate.Courtyard.panel(self,page)
	_sync_lock()

func _toggle_page(page: String) -> void:
	_show("" if _page == page else page)

func _toggle_build() -> void:
	if _private_scene() or visits.crossing(): return
	if swim.active:
		_note("上岸后可以进入创建模式")
	elif underground:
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
	_orbit_button = 0
	_dragged = false
	_moving_placement = ""
	_clear_weapon_input()
	combat.clear()
	_sync_weapon_visibility()
	hud.update_build(active, inventory)
	_sync_lock()

func _build_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_orbit_input(event)
	elif event is InputEventMouseMotion and _orbit_button!=0:
		_orbit_motion(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
			KEY_ESCAPE, KEY_F5: _set_build(false)
			KEY_F: _edit_selected("move")
			KEY_DELETE: _edit_selected("remove")
			KEY_Z: _undo_build()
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
		_note("已选中%s，移动到新位置再按 F" % Armory.display_name(construction.rows[selected].item))
	else:
		var reach := Construction.placement_reach(construction.rows[selected].item)
		_edit_construction(action, selected, _build_anchor(reach))

func _edit_construction(action: String, item: String, point: Vector2) -> void:
	room.submit(action, item, point.snapped(Vector2.ONE*.25) if _grid_snap else point, yaw+_placement_angle,{"undoable":true,"upper":estate.on_upper_floor(player.position)})
	_moving_placement = ""

func _undo_build() -> void:
	_moving_placement=""
	room.submit("undo","",Vector2(player.position.x,player.position.z),0)
	_update_preview()

func _preview_position(item: String) -> Vector2:
	var point := _build_anchor(Construction.placement_reach(item))
	return point.snapped(Vector2.ONE*.25) if _grid_snap else point

func _update_preview() -> void:
	if not building: return
	var item: String=construction.rows.get(_moving_placement,{}).get("item",_preview_item)
	if item.is_empty():
		construction.hide_preview()
		return
	var reason:=construction.preview_at(item,_preview_position(item),yaw+_placement_angle,_moving_placement,estate.on_upper_floor(player.position))
	if reason.is_empty() and _moving_placement.is_empty() and inventory.count(item)<=0: reason="背包内数量不足"
	hud.build_feedback.text="%s · %d° · %s" % [Armory.display_name(item),roundi(rad_to_deg(yaw+_placement_angle)),reason if not reason.is_empty() else "可以摆放"]

func _switch_world_seed(value: int) -> void:
	if not is_inside_tree() or not is_instance_valid(player) or Estate.Geo.world_plan.world_seed == value: return
	var position3d := player.global_position
	var site := Vector2(position3d.x, position3d.z)
	var outdoors := not indoors and not underground and not _private_scene() and not _in_transit()
	var offset := position3d.y - estate.ground(site).y if outdoors else 0.0
	activities.herds.reset(self)
	estate.switch_world(value, site if outdoors else Estate.SPAWN_SITE)
	activities.herds.setup(inventory)
	if outdoors:
		# A new plot may now occupy the visitor's old position. Use the
		# village entrance on the preserved through road in that case.
		for village in Estate.Geo.world_plan.villages:
			for plot: Dictionary in village.plots:
				if Estate.Geo.Villages.plot_distance(site, plot) < 1.0:
					site = village.paths[0][0]
					offset = .12
					break
		player.global_position = estate.ground(site) + Vector3.UP * maxf(.08, offset)
		_last_safe = player.global_position
		player.velocity = Vector3.ZERO
		_update_camera(1.0)


func _room_changed() -> void:
	if (_last_room_mode==Room.Mode.GUEST and room.mode==Room.Mode.SOLO) or (room.mode==Room.Mode.CONNECTING and _last_room_mode==Room.Mode.SOLO):
		activities.reset_activities(self)
	if _last_room_mode != room.mode: _update_daylight(0.0, true)
	if _last_room_mode==Room.Mode.HOST and room.mode!=Room.Mode.HOST:
		estate.stream.remote_floors([])
	combat_link.prune(room.members)
	_last_room_mode = room.mode
	horse.set_tiger_cloth(inventory.count(Inventory.TIGER_CLOTH)>0 and inventory.preference("tiger_cloth",true))
	outings.update_room()
	hud.course_button.visible=outings.host_world()
	if building and not room.can_build():
		_set_build(false)
	hud.update_build(building, inventory)
	if not weapon_available(combat.equipped): _equip(Weapon.SWORD)
	if not journal.displayed:
		for row: Dictionary in construction.rows.values():
			if row.get("exhibit",false) and row.item in Inventory.Specimens.ITEMS and row.owner == inventory.player_id():
				journal.displayed = true
				_save_progress()
				break
	hud.update_room(room)
	if _page=="gallery" and _gallery_signature()!=_gallery_hash: _show("gallery")
	_visitor_view.prune()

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
			if not underground and not visits.active(): estate.stream.follow_player(Vector2(player.position.x,player.position.z))
		var gear:="" if swim.active or indoors or underground or mounted or activities.car or _in_transit() or building or outings.tool_active() else _gear_id()
		var transport := Harbor.FERRY_RIDE if ferry.active() else (2 if activities.car else int(mounted))
		if gondola.active(): transport = Gondola.RIDE
		var companion:=pet.equipped if is_instance_valid(pet.view) and pet.view.visible else ""
		room.update_presence(visits.returning if visits.active() else player.global_position,character.rotation.y,transport,
			activities.selected_vehicle,_crouched,inventory.hunter_level(),gear,holstered,horse.tiger_cloth,
			armory.finish(gear),health,companion,pet.automatic)
	_visitor_view.step(delta, inventory.player_id())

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
	hud.legacy_medicines = Supplies.medicines(profile_path)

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
	var previous_rig := character.skeleton
	character.build(character_data)
	character.motion.low_stance=_crouched
	if character.skeleton == previous_rig: _rebuild_legs()
	room.update_outfit(character_data.wardrobe)
	_show("bag")

func _use_legacy_medicine(id: String) -> void:
	var medicine: Dictionary = Supplies.medicines(profile_path).get(id, {})
	if medicine.is_empty():
		_show("bag")
		return
	if health >= 100:
		_note("生命已满")
		return
	if Time.get_ticks_msec() - _last_meal_ms < 8000:
		_note("丹药尚在冷却")
		return
	var result: Error = medicine.provider.consume_medicine(profile_path, id)
	if result == ERR_DOES_NOT_EXIST:
		_show("bag")
		return
	if result != OK:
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

func _private_scene() -> bool:
	return visits.active() or dungeons.active()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player): return
	_movement_time+=delta
	if is_instance_valid(room):
		sandbox.tick(delta)
		pet.tick(self,delta)
	if visits.crossing():
		visits.step(self,delta)
		return
	if visits.active():
		_step_player(delta)
		visits.step(self,delta)
		if room.mode!=Room.Mode.SOLO:
			_update_visitors(delta)
			activities.step(self,delta)
		_tick_readout(delta)
		return
	if underground:
		_cave_tick(delta)
		return
	if _in_transit():
		_transit_tick(delta)
		return
	if _locked and not activities.car and not building and not sandbox.active:
		yaw = wrapf(yaw+(float(Input.is_key_pressed(KEY_0))-float(Input.is_key_pressed(KEY_9)))*delta*2.5,-PI,PI)
	if dungeons.active():
		_step_player(delta)
		_update_combat_pose()
		if _page.is_empty():
			_tick_combat(delta)
			dungeons.step(self,delta)
		_tick_readout(delta)
		return
	var previous := player.position
	_step_player(delta)
	if is_loading(): return
	estate.stream_scenery(Vector2(player.position.x, player.position.z), delta)
	_keep_transport_on_mainland(previous)
	_update_daylight(delta)
	if not _trial.is_empty() and not estate.practice.contains(player.global_position): _return_trial()
	activities.step(self, delta)
	outings.step(delta)
	estate.step_scenery(delta, player.global_position)
	yunlan.follow_player(delta, player.global_position)
	_update_visitors(delta)
	_update_location()
	_update_combat_pose()
	_update_mirror()
	_step_landmarks()
	if not indoors:
		var point := Vector2(player.position.x,player.position.z)
		if not Estate.Geo.can_explore(point):
			if _last_safe != Vector3.ZERO:
				_walk_to(_last_safe,yaw)
				_note("前方超出可通行区域")
			else: _rescue()
			return
		if player.is_on_floor() and swim.immersion<=0. and not sandbox.in_mine():
			_last_safe = player.global_position
		estate.stream.follow_player(point)
		if not mounted and not outings.school.calling:
			horse.idle(delta)
	if not _page.is_empty():
		# Outdoor encounters keep running behind a panel. Expire dodge,
		# guard and cooldowns on the same clock, with no casts or movement.
		combat.advance_timers(delta)
		if _page=="attributes" and hud.hero_health!=health: hud.hero_health=health
	else:
		_tick_combat(delta)
	if not indoors:
		if health <= 0:
			health = 100
			if not _page.is_empty(): _show("")
			_rescue()
			_note("已返回湖畔庄园安全点")
	if not _page.is_empty(): return
	_tick_readout(delta)


# Read the two foot plants from this frame's gait, including shortened strides.
func _step_player(delta:float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	_sample_water()
	# Treat the steep triangles of natural banks as slopes. Vertical walls,
	# buildings and the independent interior scenes keep normal collision.
	var outdoors:=not (indoors or underground or _private_scene() or mounted or activities.car)
	player.floor_max_angle=deg_to_rad(72. if outdoors else 45.)
	# The camera responds to every mouse event. Turn the avatar once per
	# physics tick, even when the mouse stops while strafing or backing up.
	var steering:=_steer_with_camera()
	if steering or (_locked and _skills_ready()):
		combat.update_facing(self,delta,steering)
	var grounded:=player.is_on_floor()
	var plant:=floori(character.motion.phase*2.)
	super._physics_process(delta)
	if swim.active or not grounded or not player.is_on_floor() or mounted or activities.car: return
	var gait=character.motion
	if plant==floori(gait.phase*2.) or gait.ground_blend<.15: return
	if windup_left>0. or combat.motion_left>0. or combat.brake_left>0.: return
	if player.get_real_velocity().slide(Vector3.UP).length_squared()<.16: return
	var at:=Vector2(player.position.x,player.position.z)
	var cue:=&"grass"
	if _wading_depth()>.09:
		cue=&"wade"
	elif indoors or _private_scene() or underground or Estate.Geo.on_road(at,Estate.Geo.LAKE_BRIDGE_PATH,Estate.Geo.BRIDGE_HALF_WIDTH):
		cue=&"stone"
	combat_audio.play(cue,-7. if _crouched else 3.*gait.run_blend)

func _animate_rider(delta: float, speed: float) -> void:
	# Only the horse strides. Advance the rider's idle pose once, then solve the saddle and reins.
	horse.follow_rider(player.global_position,character.rotation.y,speed,delta)
	character.animate(delta)
	horse.seat_rider(character,smoothstep(3.5,10.0,speed))

func _animate_player(delta:float, ground_speed:float, turn_rate:float) -> void:
	if mounted:
		_animate_rider(delta,ground_speed)
	elif swim.active:
		character.animate_swim(delta,ground_speed,swim.depth)
	else:
		super._animate_player(delta,ground_speed,turn_rate)
	if not wake and swim.immersion>.065:
		wake=SwimWake.new()
		player.add_child(wake)
	if wake: wake.step(self,delta,ground_speed)

func _update_combat_pose() -> void:
	if _first_person_view() and not mounted and not activities.car:
		character.rotation.y = yaw+PI

func _tick_combat(delta: float) -> void:
	if _zone:
		if _skills_ready() and combat.held_slot==_zone.slot:
			var previous:=_zone.hit_count
			var available:=_zone.allowed
			_zone.refresh(self)
			if previous!=_zone.hit_count or available!=_zone.allowed: _zone_caption()
		else: _end_zone(false)
	combat.tick(self,delta)
	if not holstered and not _zone and combat.held_slot<0 and _skills_ready() and combat.ready_to_stow():
		_set_holstered(true)
		_refresh()

func _transit_tick(delta: float) -> void:
	if ferry.active(): ferry.step(self, delta)
	else: gondola.step(self, delta)
	_update_daylight(delta)
	_update_visitors(delta)
	estate.stream.follow_player(Vector2(player.position.x, player.position.z))
	_update_camera(delta)
	_tick_readout(delta)


func _cave_tick(delta: float) -> void:
	_step_player(delta)
	estate.caves.update_lights(player.global_position,delta)
	_update_visitors(delta)
	if not Caves.has_passenger(player.global_position):
		_walk_to(_cave_safe,yaw)
		_note("已回到洞道安全处")
	elif player.is_on_floor() and _wading_depth()<.12:
		_cave_safe = player.global_position
	_tick_readout(delta)


func _tick_readout(delta: float) -> void:
	_notice = maxf(0.0, _notice - delta)
	if _notice == 0.0: hud.notice.hide()
	_readout -= delta
	if _readout <= 0.0:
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
	if mounted or activities.car or swim.immersion>.06:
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
		camera.set_cull_mask_value(Estate.PLACE_LABEL_LAYER,true)
		camera.set_cull_mask_value(17,first and not activities.car)
	camera.set_cull_mask_value(19,first and not outings.tool_active() and not activities.car and (indoors or mounted or combat.equipped==Weapon.SWORD))
	if first:
		Estate.Field.frame_actor()
		var eye_height := character.eye_y * character.model.scale.y * character.scale.y - (.36 if _crouched else 0.0)
		camera.global_position = character.global_position + Vector3.UP * eye_height
		if activities.car:
			camera.global_position = activities.kart.to_global(Vector3(-.36,1.19,-.28) if activities.selected_vehicle=="touring" else Vector3(0,.98,-.06))
		else:
			camera.global_position += Vector3(-sin(yaw),0,-cos(yaw))*.13
		if swim.active: camera.global_position.y=maxf(camera.global_position.y,swim.level+.22)
		camera.rotation = Vector3(-pitch+(.012*sin(_shake_time*72)*(_shake_time/.18) if _camera_shake else 0.0),yaw,0.0)
		var field := 43.0 if outings.photos.viewing else _view_degrees
		camera.fov = field if changed else lerpf(camera.fov,field,1.0-exp(-12.0*delta))
		return
	var focus_height := 2.67 if mounted else (1.04 if _crouched else 1.45) * Profile.height_factor(character_data)
	if activities.car: focus_height = 1.50
	var pivot := player.global_position + Vector3.UP * focus_height
	if swim.active: pivot.y=maxf(pivot.y,swim.level+.22)
	# Fixed by the player, never by a click or the current target. Keep
	# the character in frame at the tight end of the zoom/FOV sliders.
	var aspect:=float(viewport.size.x)/maxi(1,viewport.size.y)
	var limit:=maxf(.55,distance*tan(deg_to_rad(_view_degrees*.5))*aspect*.65)
	var offset := 0.0 if mounted or activities.car else (.28 if indoors else clampf(_shoulder_offset,-limit,limit))
	var shoulder := Vector3(cos(yaw),0,-sin(yaw)) * (1.35 if building else offset)
	if building: pivot-=Vector3(sin(yaw),0,cos(yaw))*1.25
	var orbit := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var span := minf(3.05,distance) if indoors or underground else distance+(1.05 if mounted else 0.0)
	var destination := pivot + shoulder + orbit * span
	if swim.immersion>0.: destination.y=maxf(destination.y,swim.level+.28)
	elif destination.y<pivot.y and not (indoors or underground or _private_scene()):
		# A low orbit can cross the water before the player leaves the bank.
		var shore:=Vector2(destination.x,destination.z)
		var level:=Estate.Geo.surface_water(shore)
		if destination.y<level+.28 and Estate.Geo.floor_at(shore)<level:
			destination.y=level+.28
	var wall_ray := PhysicsRayQueryParameters3D.create(pivot,destination,1,[player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(wall_ray)
	if not hit.is_empty(): destination = hit.position + hit.normal*.24
	camera.global_position = destination if changed else camera.global_position.lerp(destination,1.0-exp(-12.5*delta))
	if swim.immersion>0.: camera.global_position.y=maxf(camera.global_position.y,swim.level+.18)
	var focus := pivot + shoulder
	if camera.global_position.distance_squared_to(focus) > .0001:
		camera.look_at(focus)
	Estate.Field.frame_actor(camera.to_local(pivot))
	var field := _view_degrees
	camera.fov = field if changed else lerpf(camera.fov,field,1.0-exp(-9.0*delta))

func _walk_to(point: Vector3, facing := 0.0) -> void:
	_taps.clear()
	var was_swimming:=swim.active
	swim.reset()
	if wake: wake.reset()
	player.floor_snap_length=.20
	if was_swimming: _sync_weapon_visibility()
	if not underground and not _private_scene() and player.global_position.distance_squared_to(point)>64*64:
		estate.prepare_scenery(Vector2(point.x, point.z))
		estate.stream.follow(Vector2(point.x,point.z),true,true)
	player.velocity = Vector3.ZERO
	player.global_position = point
	character.position = Vector3.ZERO
	character.rotation.y = facing+PI
	yaw = facing
	pitch = .15
	if mounted: _animate_rider(0.0,0.0)
	_update_camera(1.0)

func _update_location() -> void:
	var arrived := estate.in_residence(player.global_position)
	if arrived == indoors: return
	indoors = arrived
	estate.update_gate_signs(indoors)
	combat.clear()
	_clear_weapon_input()
	_sync_weapon_visibility()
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
	if swim.active or _in_transit() or visits.crossing(): return ""
	if dungeons.active(): return "vault_exit" if dungeons.can_exit(player.position) else ""
	if visits.active(): return visits.near(self)
	if not indoors and not underground and not mounted and not activities.car:
		var entrance:=visits.closest(self)
		if entrance:
			var nearby:=estate.port_town.nearby(player.global_position)
			if estate.port_town.speakers.has(nearby):
				var resident: Node3D=estate.port_town.speakers[nearby][0]
				if resident.global_position.distance_to(player.position)<entrance.global_position.distance_to(player.position):
					return nearby
			return "visit_enter"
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
	if swim.active: return
	if sandbox.active and sandbox.pickup(): return
	var farm := sandbox.home.nearby()
	if farm and sandbox.home.tend(farm): return
	var near := _near()
	if near=="vault_exit":
		dungeons.leave(self)
		return
	if near.begins_with("visit_"):
		visits.interact(self,near)
		return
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
		_sync_weapon_visibility()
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
	_sync_weapon_visibility()
	_walk_to(landing,yaw)
	horse.idle(0.0)
	# Forget support offsets sampled from saddle height before solving the landing stance.
	if character.motion.contact_body == player: character.motion.follow_ground(player)
	character.animate(0.0)
	_note("已下马")

func _refill() -> void:
	health = 100
	combat.endurance = 100.0


func _equip(next: int, rebuild := false) -> void:
	if not activities.car and not building: _wear_weapon(next,rebuild)

func _sync_weapon_visibility() -> void:
	if is_instance_valid(weapon_hand):
		weapon_hand.visible = not (swim.active or indoors or underground or mounted or building or activities.car or _in_transit() or outings.tool_active())

func _wear_weapon(next: int,rebuild: bool) -> void:
	if next not in range(Combat.TITLES.size()): return
	if is_instance_valid(weapon_hand):
		if next == combat.equipped and not rebuild and weapon_hand.get_meta("item_id","")==_gear_id():
			if holstered and not sandbox.active:
				_set_holstered(false)
				_refresh()
			else:
				_sync_weapon_visibility()
			return
		character.skeleton.remove_child(weapon_hand)
		weapon_hand.queue_free()
	combat.equipped = next
	_clear_weapon_input()
	# Repainting a back-mounted item while gathering must leave the tool in hand.
	holstered = sandbox.active
	weapon_hand=_attach_gear(character,_gear_id(),holstered)
	weapon_view=weapon_hand.get_child(0)
	_sync_weapon_visibility()
	if _camera_in_first_person: _update_camera(0.0)
	if _page == "bag": hud.refresh_page(_page,journal,indoors,combat)
	_refresh()

func _gear_id() -> String:
	return Armory.IDS[combat.equipped]

func _attach_gear(avatar: RiggedAvatar,id: String,stowed: bool,finish := "") -> WeaponGrip:
	var grip:=WeaponGrip.new()
	if finish.is_empty(): finish=armory.finish(id)
	grip.equip(avatar, id, stowed, finish, (1 << 18) if avatar == character else 0)
	return grip

func has_practice_weapon(id: String) -> bool:
	return _trial==id and is_instance_valid(player) and estate.practice.contains(player.global_position)

func _take_practice(id: String) -> void:
	if not Estate.RangeRack.SLOTS.has(id): return
	if _trial.is_empty():
		_before_trial_stowed=holstered
		_before_trial_weapon=combat.equipped
	_trial=id
	_equip(Armory.slot_for(id),true)
	combat.keep_drawn()
	_clear_weapon_input()
	_note("已拿起%s · 靶场试用，离场归还" % Estate.RangeRack.title(id))

func _return_trial() -> void:
	_trial=""
	_wear_weapon(_before_trial_weapon,true)
	if _before_trial_stowed: _set_holstered(true)
	_note("已归还靶场武器，换回随身装备")

func _set_holstered(stowed: bool) -> void:
	if not is_instance_valid(weapon_hand) or holstered==stowed: return
	holstered=stowed
	# Drawing for the first cast must preserve the button that initiated it.
	if stowed:
		_clear_weapon_input()
		combat.end_chain()
	weapon_hand.set_stowed(stowed)
	_sync_weapon_visibility()

func _switch_slot(slot: int) -> void:
	if slot<0 or slot>=3 or swim.active or activities.car or mounted or _in_transit() or underground or building or outings.tool_active(): return
	if sandbox.active: sandbox.toggle()
	_trial=""
	_equip(slot)
	combat.keep_drawn()
	# A trial can already have equipped this slot, and a failed save leaves
	# it in hand. Compare the stored choice so the next press retries.
	if inventory.preference("estate_weapon",-1)!=slot and not inventory.set_preference("estate_weapon",slot):
		_note(Combat.TITLES[slot]+" · 未能保存选择，请重试")
		return
	_note(Combat.TITLES[slot])

func _sync_commission_waypoint(explicit := false) -> void:
	var id := str(inventory.preference("tracking",""))
	if not Quests.JOBS.has(id) or Quests.paid(id,inventory): id=""
	if id.is_empty() and _tracked_job.is_empty(): return
	var progress := Quests.progress(id,inventory,journal)
	if not explicit and _tracked_job==id and _tracked_progress==progress: return
	# Respect a map pin, race or other activity taking over navigation.
	var took_over := not _tracked_job.is_empty() and hud._waypoints[0]!=_quest_marker
	_tracked_job=id
	_tracked_progress=progress
	if took_over and not explicit: return
	_quest_marker=Vector2.INF
	if not id.is_empty() and progress<int(Quests.JOBS[id][2]):
		_quest_marker=Quests.destination(self,id)
	hud._waypoints[0]=_quest_marker

func _commission(id: String) -> void:
	if _page!="quest" or not Quests.JOBS.has(id) or Quests.paid(id,inventory): return
	var job: Array=Quests.JOBS[id]
	if Quests.progress(id,inventory,journal)<job[2]:
		if not inventory.set_preference("tracking",id):
			_note("无法保存任务追踪")
			return
		_sync_commission_waypoint(true)
		_show("")
		_note("已标记 · "+job[1])
		return
	var before:=inventory.hunter_level()
	if not Quests.claim(id,inventory,journal):
		_note("未能保存奖励，请重试")
		return
	var text: String=job[0]+" · 训练点 +%d"%job[4]
	if before<inventory.hunter_level(): text+="　升至 Lv.%d"%inventory.hunter_level()
	if before<Inventory.LEVEL_CAP and inventory.hunter_level()==Inventory.LEVEL_CAP: text+="　副本已开放"
	_show("quest")
	_note(text)
	_refresh()

func _armory_action(action: String,id: String,finish: String) -> void:
	var slot:=Armory.slot_for(id)
	if _page!="armory" or slot<0: return
	match action:
		"equip":
			if armory.choose(id): _switch_slot(slot)
		"refine":
			if armory.refine(id): _note("%s 精炼 +%d　战力 %d"%[Armory.title(id),armory.refinement(id),armory.power(id)])
			else: _note("精炼未完成，请检查等级、星晶和存档")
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
	var target := hit.collider as Estate.Target
	var delay:=0.
	if target and combat.equipped!=Weapon.SWORD:
		delay=Combat.contact_delay(combat.equipped,combat.active_skill,combat.blade_step,player.global_position,position)
	if delay>0.:
		var pulse:=target.create_tween()
		pulse.tween_interval(delay)
		pulse.tween_callback(_spark.bind(position,Color("ffd99b"),.32))
	elif not hit.collider is Wildling: _spark(position,Color("ffd99b"),.32)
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
	if is_instance_valid(target) and combat.equipped != Weapon.SWORD and outings.bells.busy() and inventory.player_id() in outings.bells.state.team:
		outings.bells.ask("bell_target",{"note":target.get_meta("target_id")})
		return
	if is_instance_valid(target) and target.hit(delay):
		armory.train()
		if reward: combat.energy = minf(100.0,combat.energy+32.0)
		journal.targets |= 1 << int(target.get_meta("target_id"))
		activities.request(self, "range_mark", {"id": target.get_meta("target_id")})
		_save_progress()
		_note("靶盘命中  %d / 3" % journal.target_count())
		return
	var animal := hit.collider as Wildling
	if is_instance_valid(animal):
		if dungeons.active():
			dungeons.hit(self,animal,damage,reward)
			return
		if outings.runes.blocked(int(animal.get_meta("space_wolf"))):
			_note("岩盾挡住了攻击 · 激活两侧符石")
			return
		combat.target=animal
		_shake_time=.18
		if reward: combat.energy = minf(100.0,combat.energy+28.0)
		var gear:=_gear_id()
		var strike:={"id":animal.get_meta("space_wolf"),"weapon":Combat.WIRE_WEAPONS[combat.equipped],
			"skill":combat.active_skill,"step":combat.blade_step,"model":gear,
			"level":armory.level(gear),"refinement":armory.refinement(gear),"ring":combat.gear.equipped("ring")}
		if room.mode!=Room.Mode.GUEST and hit.has("rank"): strike["cast_rank"]=hit.rank
		activities.request(self,"hunt_hit",strike)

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
	tween.tween_property(spark,"scale",Vector3.ONE*.03,life*1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(spark.queue_free)

func _effect(mesh: Mesh, tint: Color, at: Vector3) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tint
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var region:Node3D=dungeons.arena if dungeons.active() else (estate.inside if indoors else estate.outside)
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

func _temporary(node: Node,t: float) -> void:
	var timer := node.create_tween()
	timer.tween_interval(t)
	timer.tween_callback(node.queue_free)

func _note(caption: String) -> void:
	hud.notice.text = caption
	hud.notice.show()
	_notice = 2.6

func map_position() -> Vector3:
	if visits.active(): return visits.returning
	if dungeons.active(): return dungeons.origin
	return player.global_position

func _refresh() -> void:
	if not is_instance_valid(hud) or not is_instance_valid(player): return
	if _camera_in_first_person != _first_person_view(): _update_camera(1.0)
	var map_point := map_position()
	var p := Vector2(map_point.x,map_point.z)
	var upstairs := estate.on_upper_floor(map_point)
	var inside_castle := indoors and (not Estate.castle_ground_room(Estate.castle_local(p)).is_empty() or upstairs)
	hud.area.text = estate.location_name(map_point)
	if underground: hud.area.text = Caves.location(Caves.local_xz(map_point))
	elif ferry.active(): hud.area.text = "湖上渡船"
	elif gondola.active(): hud.area.text = "群岛高索道"
	elif Estate.Geo.on_yunlan(p): hud.area.text = "漂游岛"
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
		if zone >= 0: hud.area.text = Estate.Geo.region_title(zone)
		elif Estate.Geo.Atlas.terrain_weight(p)>.65: hud.area.text = Estate.Geo.Atlas.region_name(p)
		else: hud.area.text = "湖心岛" if Estate.Geo.ISLAND_GROUNDS.has_point(p) else "湖畔庄园"
	if is_instance_valid(room):
		_sync_commission_waypoint()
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
		activity = "走近居民按 F 交谈 · M 返回湖畔城堡" if Estate.Geo.YUNLAN_COURT.has_point(p) else "沿花径前往漂游小院 · F 推开院门"
	elif inside_castle: activity="J 查看餐厅、铁匠铺、水果店和内庭公园的位置"
	elif Estate.Geo.ISLAND_GROUNDS.has_point(p): activity="步行区 · 进入城堡后按 J 查看导览"
	if swim.active: activity="正在游泳 · 水深 %.1f 米"%swim.depth
	if dungeons.active():
		hud.area.text=dungeons.RUNS[dungeons.index].name
		activity=dungeons.description()
	elif visits.active():
		hud.area.text=visits.interior.title if player.position.z>-1.35 else visits.interior.back_room
		activity="靠近居民按 F 交谈 · 前门返回街上"
	hud.update_play_controls(activities.car,inside_castle,swim.active)
	hud.update_tools(outings.photos.viewing,outings.fish.stage,outings.fish.tension)
	# Keep the existing rank and hunt counter until the hit is actually seen.
	if not activities.awaiting_contact() or _private_scene() or not _page.is_empty():
		hud.task.text = activity if not activity.is_empty() else journal.task(indoors)
		if not swim.active and not dungeons.active() and not underground and not _in_transit() and not outings.tool_active() and not activities.hunt_active:
			var hint:=Quests.hint(inventory,journal)
			if not hint.is_empty(): hud.task.text+="\n"+hint
		if sandbox.home.editing: hud.task.text = sandbox.home.hint
		hud.update_growth(inventory,armory.power(_gear_id()))
	hud.active_slot=Armory.slot_for(_gear_id())
	hud.update_combat(combat,false,_page.is_empty() and not swim.active and not indoors and not underground and not mounted and not activities.car and not _in_transit(),health,mounted,_zone.slot if _zone else -1)
	hud.update_hotbar(sandbox.index,sandbox.active,swim.active)
	sandbox.home.update_panel()
	if _zone: _zone_caption()
	var finishing:=cues.finisher_point()
	if holstered and is_instance_valid(weapon_hand) and weapon_hand.visible and not sandbox.active: hud.weapon.text += " · Z 拔出"
	if is_instance_valid(target_ring):
		target_ring.visible = not _zone and not indoors and not mounted and (finishing.is_finite() or is_instance_valid(combat.target))
		if target_ring.visible:
			var point: Vector3 = finishing if finishing.is_finite() else combat.target.global_position
			var floor_y:=dungeons.Vault.BASE.y if dungeons.active() else estate.ground(Vector2(point.x,point.z)).y
			target_ring.global_position = Vector3(point.x,floor_y+.08,point.z)
	var nearest:=_near()
	var prompt: String = {
		"door_gate":"F  推开城堡大门","door_balcony":"F  推开阳台门","door_bedroom":"F  推开卧室门","door_study":"F  推开书房门","door_dressing":"F  推开衣帽间门",
		"wardrobe":"F  打开衣橱","garage":"F  打开跑车收藏馆","feed":"F  喂栗子",
		"exhibit":"F  查看标本与铭牌","gun_rack":"F  陈列或取回法杖","blade_rack":"F  陈列或取回长剑",
		"room":"F  休息并记录旅程","mount":"F  骑上栗子","dismount":"F  下马",
		"supplies":"F  休整",
		"hunt":"F  开始此地狩猎",
		"enter_car":"F  驾驶车辆",
		"leave_car":"F  下车",
	}.get(nearest,Estate.Courtyard.PROMPTS.get(nearest,outings.PROMPTS.get(nearest,estate.port_town.prompt(nearest))))
	if nearest=="vault_exit": prompt="F  返回出发点" if dungeons.cleared else "F  放弃挑战并返回"
	if nearest.begins_with("visit_"): prompt=visits.prompt(self,nearest)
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
	var farm := sandbox.home.nearby()
	if farm: prompt = sandbox.home.prompt(farm)
	hud.update_prompt(prompt if _page.is_empty() and not building else "",false,int(_bindings.get("interact",KEY_F)))
	hud.update_map(map_point,inside_castle,yaw,upstairs,underground)
	var spots:=PackedVector2Array()
	if dungeons.active():
		for beast in dungeons.roster:
			spots.append(Vector2(beast.position.x,beast.position.z))
		hud.mini.show_interior("vault",player.position,spots)
	elif visits.active():
		var host:=visits.interior.host.position
		spots.append(Vector2(host.x,host.z))
		hud.mini.show_interior("room",player.position,spots)
	else:
		hud.mini.show_interior("",Vector3.ZERO,spots)
	hud.mini.set_wildlife(activities._field_pack)

func _exit_tree() -> void:
	get_node("/root/GameCursor").use_pointing_hand(false)
	_mouse_look.set_released(true)
	if outings.ready: outings.cargo.persist()
	if dungeons.active():
		if not dungeons.was_inside: Travel.save(inventory,dungeons.origin,dungeons.heading)
		return
	if visits.active():
		Travel.save(inventory,visits.returning,visits.facing)
		return
	if is_inside_tree() and is_instance_valid(inventory) and is_instance_valid(player) and player.is_inside_tree() and not indoors and not underground \
			and not _in_transit() and not mounted and not activities.car:
		var save_at:=_last_safe if swim.immersion>=.18 else player.global_position
		if save_at!=Vector3.ZERO: Travel.save(inventory, save_at, yaw)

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

func _rebind_avatar() -> void:
	# The old model owns the detached nodes until the end of the frame.
	# Bind directly instead of switching slots, which would change player state.
	_rebuild_legs()
	weapon_hand = _attach_gear(character, _gear_id(), holstered)
	weapon_view = weapon_hand.get_child(0)
	_sync_weapon_visibility()
	if mounted: _animate_rider(0.0,player.get_real_velocity().slide(Vector3.UP).length())
	if sandbox.active:
		sandbox.hand.equip(self, sandbox.hand.item)

func _rebuild_legs() -> void:
	for part in _legs + _travel_arms:
		if is_instance_valid(part):
			part.hide()
			part.queue_free()
	_legs = preload("res://engine/character/first_person_body.gd").mount(character)
	_travel_arms = preload("res://engine/character/first_person_body.gd").mount(character,true)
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
		_note("已发现 "+str(Estate.Geo.NAMES[camp])+"营地 · 按 Home 返回庄园")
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
			"shoulder": _shoulder_offset = clampf(float(value),-1.45,1.45)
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
	return weapon>=0 and weapon<Armory.IDS.size()
