extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WalkRoute := preload("res://games/cultivation/cultivation_walk_route.gd")
const Trails := preload("res://games/cultivation/cultivation_ground_trails.gd")
const Journey := Data.Journey
const OPEN_GROUND := Vector2(18.0, 15.0)
const FIRST_TARGET := Vector2(18.0, 11.0)
const BRIDGE_IDS := ["west_reach", "mist", "stone", "bamboo", "west", "bell", "reed", "tide", "east_reach"]

var game: Session

func _initialize() -> void:
	create_timer(66.0, true, false, true).timeout.connect(func():
		push_error("Cultivation third-person controls checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	game = Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "寻路试客"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	Engine.time_scale = 2.0
	assert(_check_natural_trails())
	_check_gate_captions()
	assert(await _check_third_person_controls())
	if not await _check_crossing_support():
		push_error("A bridge route was not usable")
		quit(1)
		return
	assert(await _check_water())
	_check_crossing_help()
	print("MORPH_CULTIVATION_WALK_ORDER_OK")
	quit()

func _check_natural_trails() -> bool:
	var landscape := game.landscape
	assert(landscape.find_child("WaypointRoads", true, false) == null)
	var terrain := landscape.find_child("TerrainCollision", true, false).get_parent() as MeshInstance3D
	var grass := landscape.get_node("FieldGrass") as MultiMeshInstance3D
	var ground_paint := terrain.material_override as ShaderMaterial
	var grass_paint := grass.material_override as ShaderMaterial
	var mask: Texture2D = ground_paint.get_shader_parameter("ground_trails")
	assert(mask == grass_paint.get_shader_parameter("ground_trails"))
	assert(ground_paint.get_shader_parameter("has_ground_trails") and grass_paint.get_shader_parameter("has_ground_trails"))
	var sites := Data.atlas_sites()
	for route in Data.Waypoints.routes():
		var points := Journey.road_path(sites[route[0]].point, sites[route[1]].point, str(route[0]))
		assert(Trails.is_bare(points[floori(points.size() * 0.5)], mask), "A marked route has no bare terrain")
	assert(not Trails.is_bare(Vector2(105, 105), mask))
	for point in Trails.GATE_APPROACH:
		assert(Trails.is_bare(point, mask), "Missing dirt on the approach to the gate")
	var gravel := landscape.get_node("GateVerge/StoneCluster") as MultiMeshInstance3D
	assert(gravel.multimesh.instance_count > 0)
	return true

func _check_gate_captions() -> void:
	var plate := game.landscape.guide.get_parent().get_node("Nameplate") as CultivationNearbyCaption
	var eye := plate.global_position
	plate.update_distance(eye + Vector3.BACK * 12.0)
	assert(not plate.get_layer_mask_value(1))
	plate.update_distance(eye + Vector3.BACK * 4.75)
	assert(plate.get_layer_mask_value(1) and is_equal_approx(plate.modulate.a, 0.5))
	plate.update_distance(eye)
	assert(plate.modulate.a == 1.0 and plate.outline_modulate.a == 1.0)
	var fill := game.landscape.get_node("ExplorerSkyFill") as Light3D
	assert(fill.light_cull_mask & game.character.render_layer)
	assert(not (fill.light_cull_mask & 1))

func _check_third_person_controls() -> bool:
	assert(await _place(OPEN_GROUND))
	assert(game._game_mouse_locked and game.aim_reticle == null)
	assert(game.find_child("GameAimReticle", true, false) == null)
	var start := game._location()
	var point := _screen_for(_floor_at(FIRST_TARGET))
	_mouse_button(point, true)
	assert(game.basic_cooldown > 0.0, "Left click should swing on empty ground")
	await _frames(18)
	_mouse_button(point, false)
	assert(game._location().distance_to(start) < 0.03)
	var yaw_before := game.yaw
	var pitch_before := game.pitch
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(81, 25)
	motion.position = root.get_visible_rect().get_center()
	root.push_input(motion, true)
	assert(game.yaw < yaw_before and game.pitch > pitch_before)
	var forward := Vector2(-sin(game.yaw), -cos(game.yaw))
	_hold_key(KEY_W, true)
	await _frames(15)
	_hold_key(KEY_W, false)
	assert(start.direction_to(game._location()).dot(forward) > 0.98)
	assert(game._location().distance_to(start) > 0.55)
	await _frames(10)

	var ground_height := game.player.position.y
	var jump_cooldown := game.jump_cooldown
	_hold_key(KEY_W, true)
	_hold_key(KEY_SPACE, true)
	var peak := ground_height
	for frame in 22:
		await physics_frame
		peak = maxf(peak, game.player.position.y)
	_hold_key(KEY_W, false)
	_hold_key(KEY_SPACE, false)
	assert(peak > ground_height + 0.45 and game.jump_cooldown == jump_cooldown and game._jump_left == 0.0)
	assert(await _await_floor())

	assert(await _place(OPEN_GROUND))
	start = game._location()
	_button_at(root.get_visible_rect().get_center(), MOUSE_BUTTON_RIGHT, true)
	yaw_before = game.yaw
	root.push_input(motion, true)
	assert(game.yaw < yaw_before, "Right mouse must not interfere with free camera look")
	await _frames(5)
	_button_at(root.get_visible_rect().get_center(), MOUSE_BUTTON_RIGHT, false)
	assert(game._location().is_equal_approx(start), "Right mouse must not start a sprint")
	game.stamina = 0.0
	game.sprint_exhausted = true
	game.qi = 0.0
	_hold_key(KEY_SHIFT, true)
	assert(game._sprint_burst_left > 0.0 and game.qi == 0.0, "A Shift tap must sprint without resources")
	_hold_key(KEY_SHIFT, false)
	await _frames(5)
	assert(game._location().distance_to(start) > 0.3 and game.stamina == 0.0)
	await _frames(20)
	assert(await _place(OPEN_GROUND))
	game.qi = 0.0
	_hold_key(KEY_W, true)
	await _frames(35)
	_hold_key(KEY_W, false)
	var walking_qi := game.qi
	assert(await _place(OPEN_GROUND))
	game.qi = 0.0
	_hold_key(KEY_W, true)
	_hold_key(KEY_SHIFT, true)
	await _frames(35)
	var velocity := game.player.get_real_velocity()
	assert(game._sprint_burst_left == 0.0 and Vector2(velocity.x, velocity.z).length() > Session.MOVE_SPEED + 0.5,
		"Holding Shift must sustain running after the initial burst")
	assert(game.stamina == 0.0 and is_equal_approx(game.qi, walking_qi), "Running must not drain resources")
	_hold_key(KEY_SHIFT, false)
	_hold_key(KEY_W, false)
	assert(await _place(OPEN_GROUND))

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await process_frame
	await process_frame
	assert(DisplayServer.get_name() == "headless" or Input.mouse_mode == game._pointer_capture_mode(),
		"Gameplay should restore capture if the window releases it")
	var stale_alt := InputEventKey.new()
	stale_alt.keycode = KEY_ALT
	stale_alt.location = KEY_LOCATION_LEFT
	stale_alt.pressed = true
	root.push_input(stale_alt, true)
	assert(not game._game_mouse_locked)
	root.push_input(motion, true)
	assert(game._game_mouse_locked, "Mouse motion with no Alt modifier should recover a missed Alt release")

	_hold_key(KEY_ALT, true, KEY_LOCATION_LEFT)
	assert(not game._game_mouse_locked)
	yaw_before = game.yaw
	motion.alt_pressed = true
	root.push_input(motion, true)
	motion.alt_pressed = false
	assert(game.yaw == yaw_before)
	_hold_key(KEY_ALT, true, KEY_LOCATION_RIGHT)
	_hold_key(KEY_ALT, false, KEY_LOCATION_LEFT)
	assert(not game._game_mouse_locked, "Releasing one Alt key must keep the pointer visible while the other is held")
	var help := game.journal.find_child("HelpButton", true, false) as Button
	_mouse_button(help.get_global_rect().get_center(), true)
	_mouse_button(help.get_global_rect().get_center(), false)
	assert(game.journal.active_page == "help")
	_hold_key(KEY_ALT, false, KEY_LOCATION_RIGHT)
	assert(not game._game_mouse_locked, "Releasing Alt must keep the pointer visible in an open menu")
	_key(KEY_ESCAPE)
	assert(game._game_mouse_locked)
	_hold_key(KEY_ALT, true, KEY_LOCATION_LEFT)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert(not game._game_mouse_locked)
	_hold_key(KEY_ALT, false, KEY_LOCATION_LEFT)
	assert(game._game_mouse_locked)
	_key(KEY_M)
	assert(game.journal.active_page == "map" and not game._game_mouse_locked)
	_hold_key(KEY_W, true)
	start = game._location()
	await _frames(8)
	_hold_key(KEY_W, false)
	assert(start.is_equal_approx(game._location()))
	_key(KEY_ESCAPE)
	assert(game._game_mouse_locked and game.aim_reticle == null)
	return true

func _check_crossing_support() -> bool:
	await _frames(2)
	assert(Journey.BRIDGES.size() == BRIDGE_IDS.size())
	for index in BRIDGE_IDS.size():
		var bridge: Dictionary = Journey.BRIDGES[index]
		assert(bridge.id == BRIDGE_IDS[index])
		var center := _bridge_center(bridge)
		assert(Journey.bridge_at(center).id == bridge.id)
		var collider := _bridge_collider_name(bridge)
		var start: Vector2 = Journey.bridge_approach(bridge, 1)
		var end: Vector2 = Journey.bridge_approach(bridge, -1)
		var direction := end - start
		for sample in [0.36, 0.5, 0.64]:
			var support := _support_at(start + direction * sample)
			assert(_bridge_name(support) == collider, "Missing physical deck at %s: %s" % [bridge.id, support])
			assert(not Data.WeaponArts.is_submerged(support.position), "Submerged deck at " + bridge.id)
		var south := _support_at(start)
		var north := _support_at(end)
		assert(not south.is_empty() and not north.is_empty(), "Missing bank approach at " + bridge.id)
		assert(not Data.WeaponArts.is_submerged(south.position) and not Data.WeaponArts.is_submerged(north.position))
		for direction_index in 2:
			var endpoints: Array = [[south.position, north.position], [north.position, south.position]][direction_index]
			var route := WalkRoute.find(game, endpoints[0], endpoints[1])
			print("BRIDGE_ROUTE id=%s direction=%d start=%s end=%s points=%d" % [bridge.id, direction_index, endpoints[0], endpoints[1], route.size()])
			if route.is_empty() or not _route_collider_names(endpoints[0], route).has(collider):
				return false
		assert(game._party_ground_landing(center, false).distance_to(center) < 0.10, "Unsafe party landing on " + bridge.id)
	return true

func _check_water() -> bool:
	var shore_bridge: Dictionary = Journey.BRIDGES[0]
	var next_bridge: Dictionary = Journey.BRIDGES[1]
	var x := float(shore_bridge.x + next_bridge.x) * 0.5
	var water := Vector2(x, Journey.river_center(x))
	var shore := Journey.dry_bank(water + Vector2.DOWN)
	assert(await _place(shore))
	assert(Data.WeaponArts.is_submerged(_floor_at(water)))
	game.pitch = 1.01
	game._update_camera(1.0)
	# Aim at the visible surface so the sloping near bank does not occlude the ray.
	var pointer := _screen_for(Vector3(water.x, Journey.WATER_Y, water.y))
	var aim := WalkRoute.aim(game, pointer)
	assert(not aim.is_finite(), "Water %s resolved to dry target %s" % [water, aim])
	_mouse_button(pointer, true)
	await _frames(3)
	_mouse_button(pointer, false)
	assert(game._location().distance_to(shore) < 0.09)
	return true

func _route_collider_names(start: Vector3, route: PackedVector3Array) -> Dictionary[String, bool]:
	var bridges: Dictionary[String, bool] = {}
	for end in route:
		var count := maxi(1, ceili(_planar(start).distance_to(_planar(end)) / 0.46))
		for index in range(1, count + 1):
			var sample := _planar(start.lerp(end, float(index) / count))
			var support := _support_at(sample)
			assert(not support.is_empty() and not Data.WeaponArts.is_submerged(support.position), "Unsafe route at %s" % sample)
			var collider := _bridge_name(support)
			if not collider.is_empty():
				bridges[collider] = true
		start = end
	return bridges

static func _bridge_center(bridge: Dictionary) -> Vector2:
	return Vector2(bridge.x, (float(bridge.north_z) + float(bridge.south_z)) * 0.5)

static func _bridge_collider_name(bridge: Dictionary) -> String:
	return "WestBridge" if bridge.id == "west" else "Bridge_" + bridge.id

func _check_crossing_help() -> void:
	_key(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	search.text = "陆桥过河"
	search.text_changed.emit(search.text)
	var entries := game.journal.page_content.find_children("*", "Label", true, false)
	assert(entries.any(func(node: Label) -> bool: return "陆桥过河" in node.text))
	_key(KEY_F1)

func _place(point: Vector2, facing := 0.0) -> bool:
	game.pitch = 0.54
	game.distance = 10.0
	game._ground_teleport(point, facing)
	return await _await_floor()

func _await_floor() -> bool:
	await _frames(3)
	for frame in 75:
		if game.player.is_on_floor():
			return true
		await physics_frame
	return false

func _screen_for(point: Vector3) -> Vector2:
	assert(not game.camera.is_position_behind(point))
	var screen := game.camera.unproject_position(point)
	assert(root.get_visible_rect().has_point(screen), "Fixture target is outside the gameplay view")
	return screen

func _floor_at(point: Vector2) -> Vector3:
	return Vector3(point.x, game.landscape.road_height_at(point.x, point.y), point.y)

func _support_at(point: Vector2) -> Dictionary:
	var floor := _floor_at(point)
	var query := PhysicsRayQueryParameters3D.create(floor + Vector3.UP * 0.64, floor + Vector3.DOWN * 0.28, 1)
	query.exclude = [game.player.get_rid()]
	return game.player.get_world_3d().direct_space_state.intersect_ray(query)

func _bridge_name(support: Dictionary) -> String:
	var node := support.get("collider") as Node
	while node != null and node != game.landscape:
		var name := String(node.name)
		if name == "WestBridge" or name.begins_with("Bridge_"):
			return name
		node = node.get_parent()
	return ""

static func _planar(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _mouse_button(pixel: Vector2, down: bool) -> void:
	_button_at(pixel, MOUSE_BUTTON_LEFT, down)

func _button_at(pixel: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pixel
	event.global_position = pixel
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if down else 0
	event.pressed = down
	root.push_input(event, true)

func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)

func _hold_key(key: Key, pressed: bool, location := KEY_LOCATION_UNSPECIFIED) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.location = location
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
