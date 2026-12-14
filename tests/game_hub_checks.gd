extends SceneTree

const Hub = preload("res://game.tscn")
const Profile = preload("res://scripts/character_profile.gd")
const Game = preload("res://scripts/exploration.gd")
const EntryResource = preload("res://scripts/game_entry.gd")
const Cultivation = preload("res://games/cultivation/cultivation_session.gd")
const Princess = preload("res://games/princess/princess_session.gd")
const Atlas = preload("res://games/cultivation/cultivation_map.gd")
const Shooter = preload("res://games/shooter/shooter_session.gd")
const Ruin = preload("res://games/shooter/ruin_session.gd")

var save_path := "user://game_hub_test_%d.json" % OS.get_process_id()
var preferences_path := save_path.get_basename() + ".cultivation.settings.cfg"
var progress_path := save_path.get_basename() + ".cultivation.json"

func _initialize() -> void:
	create_timer(30).timeout.connect(_timeout)
	call_deferred("_check_flow")

func _timeout() -> void:
	_clean_fixture()
	push_error("Game hub checks did not complete")
	quit(1)

func _check_flow() -> void:
	var hub := _open_hub()
	var native_mouse := DisplayServer.get_name() != "headless"
	var lobby_fps := Engine.max_fps
	assert(hub.screen.name == "Welcome")
	var input := hub.screen.find_child("Nickname", true, false) as LineEdit
	var create := hub.screen.find_child("CreateCharacter", true, false) as Button
	await process_frame
	assert(_hover_cursor(input, Input.CURSOR_IBEAM, native_mouse))
	assert(_hover_cursor(create, Input.CURSOR_POINTING_HAND, native_mouse))
	hub.screen.find_child("CreateMale", true, false).button_pressed = true
	assert(hub._welcome_avatar.masculine)
	hub.screen.find_child("CreateFemale", true, false).button_pressed = true
	assert(not hub._welcome_avatar.masculine)
	input.text = "   "
	create.pressed.emit()
	assert(hub.screen.name == "Welcome")
	assert(not FileAccess.file_exists(save_path))
	input.text = "  测试旅人  "
	input.text_submitted.emit(input.text)

	assert(hub.screen.name == "Lobby")
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	assert(tabs.current_tab == hub.LobbyTab.FACE)
	var studio = hub.screen.find_child("RoomEditor", true, false)
	assert(studio.name_field.text == "测试旅人")
	await process_frame
	assert(_hover_cursor(studio.viewport.get_parent(), Input.CURSOR_DRAG, native_mouse))
	studio._apply_preset(1)
	assert(studio.data.name == "测试旅人")
	(studio.parameters.find_child("FaceChoice2", true, false) as Button).pressed.emit()
	studio.save_button.pressed.emit()
	tabs.current_tab = hub.LobbyTab.GAMES
	assert(hub.screen.name == "Lobby")
	var saved := Profile.read(save_path)
	assert(saved.name == "测试旅人" and saved.face_width == Profile.face_choice("female", 2).face_width and saved.preset == -1)
	assert(hub.lobby_avatar.settings == saved)
	await process_frame
	var lobby_preview := hub.lobby_avatar.get_viewport().get_parent() as SubViewportContainer
	assert(_hover_cursor(lobby_preview, Input.CURSOR_DRAG, native_mouse))
	await _check_lobby_navigation(hub.screen, native_mouse)

	assert(hub.GAMES[0].title == "我的空间")
	var legacy_cultivation := "legacy-cultivation" in OS.get_cmdline_user_args()
	var legacy_deck := "deck-training" in OS.get_cmdline_user_args()
	var play_buttons: Array[String] = ["PlayCultivation", "PlayCargoShip"]
	for i in play_buttons.size():
		var play := hub.screen.find_child(play_buttons[i], true, false) as Button
		assert(_hover_cursor(play, Input.CURSOR_POINTING_HAND, native_mouse))
		var expected: EntryResource = hub.GAMES[0 if i==0 else 2]
		if i==0 and legacy_cultivation:
			expected = preload("res://games/cultivation/game.tres")
			hub._launch(expected)
		elif i==1 and legacy_deck:
			var training := (hub.GAMES[2] as Resource).duplicate() as EntryResource
			training.scene_path="res://games/shooter/game.tscn"
			hub._launch(training)
		else: play.pressed.emit()
		assert(hub.screen.name == "Lobby" and is_instance_valid(hub.get_node_or_null("GameLoading")))
		var loading := hub.get_node("GameLoading")
		var illustration := loading.find_child("LoadingIllustration", true, false) as TextureRect
		var meter := loading.find_child("LoadingProgress", true, false) as ProgressBar
		assert(illustration.texture == expected.cover)
		assert(illustration.get_global_rect() == root.get_visible_rect())
		assert(meter.get_global_rect().end == root.get_visible_rect().end and meter.size.x == root.get_visible_rect().size.x)
		await hub.game_entered
		assert(Profile.read_record(hub.Library.library_path(save_path)).recent.front() == String(expected.button_name))
		var game := hub.screen as Game
		assert(((game is Princess or game is Cultivation) and i == 0) or (game is Shooter and i == 1))
		assert(game.profile_path == save_path)
		assert(game.character.settings == saved)
		assert(game.world_cursor.mouse_default_cursor_shape == (Control.CURSOR_POINTING_HAND if game is Princess else Control.CURSOR_CROSS))
		assert(game.world_cursor.mouse_filter == Control.MOUSE_FILTER_PASS)
		for frame in 35:
			await physics_frame
		assert(game.player.is_on_floor())
		var in_first_person: bool = game._first_person_view() if game is Princess else game.first_person
		assert(game.camera.get_cull_mask_value(2) == (not in_first_person))
		if game is Ruin:
			assert(game.pointer_captured and game.district.gate_points.size() == 4)
			assert(_check_shooter_viewmodel(game))
			assert(game.find_child("RuinHealth", true, false).value == 100)
		elif game is Shooter:
			assert(legacy_deck and await _check_shooter(game,game.viewport.get_parent(),native_mouse))
		elif game is Princess:
			assert(game._locked and not game.hud.find_child("GameAimReticle",true,false))
			game._show("map")
			assert(game.hud.map_panel.visible and not game._locked)
			game._show("")
			assert(game._locked)
		else:
			var pointer := root.get_visible_rect().size * Vector2(0.40, 0.44)
			var help := game.journal.find_child("HelpButton", true, false) as Button
			assert(game._game_mouse_locked and game.aim_reticle == null)
			assert(not native_mouse or Input.mouse_mode == game._pointer_capture_mode())
			var heading: float = game.yaw
			_shooter_look(pointer, Vector2(46, 8))
			assert(not is_equal_approx(game.yaw, heading))
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			assert(not game._game_mouse_locked)
			game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
			assert(game._game_mouse_locked)
			_shooter_key(KEY_ALT, true)
			assert(not game._game_mouse_locked)
			assert(_hover_cursor(help, Input.CURSOR_POINTING_HAND, native_mouse))
			_shooter_key(KEY_ALT, false)
			assert(game._game_mouse_locked)
			game.journal.open_page("map")
			assert(not game._game_mouse_locked)
			heading = game.yaw
			_shooter_look(pointer, Vector2(25, 5))
			assert(is_equal_approx(game.yaw, heading))
			await process_frame
			_motion(pointer)
			var covered := root.gui_get_hovered_control()
			assert(covered == game.journal.dimmer or game.journal.dimmer.is_ancestor_of(covered))
			var chart := game.journal.page_content.find_child("AtlasChart", true, false) as Atlas
			var marker := chart._project(chart.sites.home.point)
			_motion(chart.get_global_transform() * marker)
			assert(chart.hover == "home")
			assert(chart.get_cursor_shape(marker) == Control.CURSOR_POINTING_HAND)
			assert(not native_mouse or Input.get_current_cursor_shape() == Input.CURSOR_POINTING_HAND)
			var search := game.journal.find_child("AtlasSearch", true, false) as LineEdit
			_motion(search.get_global_rect().get_center())
			assert(chart.hover.is_empty())
			assert(not native_mouse or Input.get_current_cursor_shape() == Input.CURSOR_IBEAM)
			var blank := Vector2(8.0, 8.0)
			_motion(chart.get_global_transform() * blank)
			assert(chart.hover.is_empty())
			assert(chart.get_cursor_shape(blank) == Control.CURSOR_ARROW)
			assert(not native_mouse or Input.get_current_cursor_shape() == Input.CURSOR_ARROW)
			game.journal.close_page()
			assert(game._game_mouse_locked and game.aim_reticle == null)
			assert(not native_mouse or Input.mouse_mode == game._pointer_capture_mode())
			assert(await _check_cultivation_map_loading(game as Cultivation))
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape)
		if game is Cultivation:
			assert(_check_cultivation_settings(game))
			assert(hub.screen.name == "Lobby" and Engine.max_fps == lobby_fps)
			hub._launch(preload("res://games/cultivation/game.tres"))
			await hub.game_entered
			var reloaded := hub.screen as Cultivation
			assert(reloaded.settings.values.volume == 37 and Engine.max_fps == 120)
			assert(is_equal_approx(reloaded.viewport.scaling_3d_scale, 0.85))
			(reloaded.journal.find_child("CultivationSettingsButton", true, false) as Button).pressed.emit()
			(reloaded.journal.find_child("CultivationExitButton", true, false) as Button).pressed.emit()
		elif game is Princess:
			assert(game.hud.menu.visible and not game._locked)
			game.hud.exit_requested.emit()
		else:
			assert(hub.screen == game and not (game as Shooter).pointer_captured)
			_shooter_key(KEY_ESCAPE, true, true)
			assert(hub.screen == game, "Holding Escape exited without a second key press")
			_shooter_key(KEY_ESCAPE, false)
			_shooter_key(KEY_ESCAPE, true)
			_shooter_key(KEY_ESCAPE, false)
		await process_frame
		assert(hub.screen.name == "Lobby")
		assert(Engine.max_fps == lobby_fps)
		assert(not native_mouse or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
		assert(hub.lobby_avatar.settings == saved)
		lobby_preview = hub.lobby_avatar.get_viewport().get_parent() as SubViewportContainer
		assert(_hover_cursor(lobby_preview, Input.CURSOR_DRAG, native_mouse))

	assert(await _check_shooter_exit_button(hub, native_mouse))
	tabs = hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = hub.LobbyTab.FACE
	studio = hub.screen.find_child("RoomEditor", true, false)
	assert(studio.data == saved)
	studio._set_bangs(2)
	var save := InputEventKey.new()
	save.keycode = KEY_S
	save.ctrl_pressed = true
	save.pressed = true
	root.push_input(save)
	await process_frame
	assert(hub.screen.name == "Lobby")
	assert(Profile.read(save_path).bangs == 2)
	root.remove_child(hub)
	hub.queue_free()
	hub = _open_hub()
	assert(hub.screen.name == "Lobby")
	assert(hub.lobby_avatar.settings == Profile.read(save_path))
	assert(hub.lobby_avatar.settings.name == "测试旅人")
	hub.queue_free()
	for frame in 8:
		await process_frame
	_clean_fixture()
	print("MORPH_GAME_HUB_CHECKS_OK: shared avatar, both game modes, cursor, shooter equipment, settings and profile reload")
	quit()

func _check_cultivation_map_loading(game: Cultivation) -> bool:
	var origin := game._location()
	var overworld := game.viewport
	game.journal.travel_requested.emit("practice")
	assert(game.is_loading() and not game.in_trial and game.viewport == overworld)
	assert(not game._game_mouse_locked)
	var stages: Array[float] = []
	var meter := game.loading_screen.find_child("LoadingProgress", true, false) as ProgressBar
	meter.value_changed.connect(func(value: float): stages.append(value))
	_shooter_key(KEY_M, true)
	_shooter_key(KEY_M, false)
	assert(game.journal.active_page.is_empty())
	while game.is_loading():
		await process_frame
	assert(stages.size() >= 3 and stages[-1] == 100.0)
	assert(game.in_trial and game.active_realm == "practice" and game.viewport != overworld)
	assert(game.player.is_on_floor() and not game.enemies.is_empty() and game._game_mouse_locked)
	game._teleport(Cultivation.Data.TRIAL_EXIT + Vector3.UP * 0.23, 0.0)
	_shooter_key(KEY_F, true)
	_shooter_key(KEY_F, false)
	assert(game.is_loading() and game.in_trial)
	while game.is_loading():
		await process_frame
	assert(not game.in_trial and game.viewport == overworld and game.player.is_on_floor())
	return game._location().distance_to(origin) < 0.12 and game._game_mouse_locked

func _check_shooter(game: Shooter, world: SubViewportContainer, native_mouse: bool) -> bool:
	assert(game.aim_reticle.visible and game.pointer_captured)
	assert(not native_mouse or Input.mouse_mode == game._pointer_capture_mode())
	var feedback := game.aim_reticle as Shooter.AimFeedback
	assert(feedback != null and feedback.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	var feedback_size := feedback.get_combined_minimum_size()
	assert(feedback_size.x >= 44.0 and feedback_size.y >= 44.0)
	assert(_check_shooter_viewmodel(game))
	var deck: Shooter.CargoShip=game._chart.ship
	assert(deck.containers.size() == 6 and deck.cases.size() == 7)
	assert(game._chart.point.distance_to(Vector2(game.player.position.x, game.player.position.z)) < 0.05)
	assert(game._section.text == "船尾 · 中线")
	var capacity := Shooter.MAGAZINE_CAPACITY
	var spare := game.reserve_rounds
	var ammunition := game.find_child("Ammunition", true, false) as Label
	assert(game.rounds == capacity and spare == 96 and ammunition.text == "24 / 96")
	assert(game._cartridges.is_visible_in_tree() and game._cartridges.rounds == capacity)
	_press_shooter_reload()
	assert(game.reload_left <= 0.0, "Reload started on a full magazine")
	var pointer := world.get_global_rect().get_center()
	var look := Vector2(22.0, -12.0)
	var starting_yaw := game.yaw
	var starting_pitch := game.pitch
	var hip_center := game.camera.global_position - game.camera.global_basis.z * 10.0
	var hip_screen_center := game.camera.unproject_position(hip_center)
	_shooter_look(pointer, look)
	var hip_turn := absf(angle_difference(starting_yaw, game.yaw))
	var hip_displacement := game.camera.unproject_position(hip_center) - hip_screen_center
	assert(hip_turn > 0.04 and game.pitch > starting_pitch + 0.02)
	assert(is_equal_approx(game.camera.rotation.y, game.yaw))
	_shooter_look(pointer, -look)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not game.aim_reticle.visible and not game.pointer_captured)
	assert(game.find_child("ShooterResumeButton", true, false).is_visible_in_tree())
	assert(not native_mouse or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(game.world_cursor.mouse_default_cursor_shape == Control.CURSOR_ARROW)
	_shooter_look(pointer, look)
	assert(absf(angle_difference(game.yaw, starting_yaw)) < 0.001 and is_equal_approx(game.pitch, starting_pitch),
		"Unlocked pointer movement changed the shooting view")
	assert(_hover_cursor(world, Input.CURSOR_ARROW, native_mouse))
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	await _shooter_frames(16)
	assert(game.rounds == capacity, "A click to recapture the mouse fired a shot")
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(game.aim_reticle.visible and game.pointer_captured)
	assert(not native_mouse or Input.mouse_mode == game._pointer_capture_mode())
	assert(game.world_cursor.mouse_default_cursor_shape == Control.CURSOR_CROSS)
	assert(game.camera.global_position.distance_to(game.player.global_position) < 2.1)
	var space := game.player.get_world_3d().direct_space_state
	var lane := PhysicsRayQueryParameters3D.create(Vector3(2, 1.25, 24), Vector3(2, 1.25, 12))
	assert(space.intersect_ray(lane).is_empty())
	var container := PhysicsRayQueryParameters3D.create(Vector3(-5, 1.25, 24), Vector3(-5, 1.25, 15))
	assert(not space.intersect_ray(container).is_empty())
	var rail := PhysicsRayQueryParameters3D.create(Vector3(14, 2, 0), Vector3(18, 2, 0))
	assert(not space.intersect_ray(rail).is_empty())

	if native_mouse:
		assert(await _check_shooter_pixels(game))
		assert(_save_shooter_preview("hip"))
	var hip_fov := game.camera.fov
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	assert(game.aiming)
	assert(await _wait_shooter(func(): return game.viewmodel.aim_weight > 0.98, "Right click did not raise the sight"))
	assert(game.camera.fov < hip_fov - 10.0, "Aiming did not narrow the view")
	assert(game.aim_reticle.modulate.a < 0.1, "Screen reticle obscured the raised sight")
	var sight := game.viewmodel.weapon.find_child("Sight", true, false) as Marker3D
	var projected := game.viewmodel.view_camera.unproject_position(sight.global_position)
	var view_size := Vector2(game.viewmodel.stage.size)
	assert(projected.distance_to(view_size * 0.5) < view_size.y * 0.035, "Aimed sight did not approach screen center")
	if native_mouse:
		assert(await _check_shooter_pixels(game))
		assert(_save_shooter_preview("ads"))
	starting_yaw = game.yaw
	var aim_center := game.camera.global_position - game.camera.global_basis.z * 10.0
	var aim_screen_center := game.camera.unproject_position(aim_center)
	_shooter_look(pointer, look)
	var aim_turn := absf(angle_difference(starting_yaw, game.yaw))
	var aim_displacement := game.camera.unproject_position(aim_center) - aim_screen_center
	assert(aim_turn > 0.02 and aim_turn < hip_turn, "Aiming did not reduce mouse sensitivity")
	assert(hip_displacement.length() > 1.0 and hip_displacement.distance_to(aim_displacement) < 1.2,
		"The same mouse motion moved an on-screen target by a different amount after aiming")
	_shooter_look(pointer, -look)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	assert(not game.aiming)
	assert(await _wait_shooter(func(): return absf(game.camera.fov - hip_fov) < 0.5, "Releasing aim did not restore the view"))

	var plate := (game.player.get_parent().find_child("Target01", true, false) as StaticBody3D)
	assert(plate != null and plate.is_visible_in_tree())
	var center := plate.get_node("PlateCenter") as Marker3D
	var direction := game.camera.global_position.direction_to(center.global_position)
	game.yaw = atan2(-direction.x, -direction.z)
	game.pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
	await _shooter_frames(3)
	var raw_aim := Vector2(game.pitch, game.yaw)
	var idle_gap := feedback.gap
	var arm_rig := game.viewmodel.arms.get_meta("arm_rig") as Skeleton3D
	assert(arm_rig != null)
	var trigger_bone := arm_rig.find_bone("J_Bip_R_Index1")
	assert(trigger_bone >= 0)
	var open_finger := arm_rig.get_bone_pose_rotation(trigger_bone)
	assert(absf(game.camera.rotation.x - raw_aim.x) < 0.001 and feedback.hit_flash <= 0.001)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(await _wait_shooter(func(): return game.target_hits == 1, "Left-click shot missed the aimed training plate"))
	assert(Profile.Collection.owned(save_path, {}).has("navy_cap"))
	var flash := game.viewmodel.weapon.get_node("Muzzle/MuzzleFlash") as Node3D
	var recoil := game.viewmodel._recoil
	var camera_kick := game.camera.rotation.x - raw_aim.x
	assert(flash.visible and recoil > 0.0)
	assert(arm_rig.get_bone_pose_rotation(trigger_bone).angle_to(open_finger) > 0.12, "Trigger finger did not curl on the live shot")
	assert(camera_kick > 0.005 and absf(camera_kick - game._view_kick) < 0.001, "Firing did not lift the world camera")
	assert(Vector2(game.pitch, game.yaw).is_equal_approx(raw_aim), "View kick changed the raw aim")
	assert(feedback.hit_flash > 0.0 and feedback.gap > idle_gap, "The shot did not change aim feedback")
	if native_mouse:
		await RenderingServer.frame_post_draw
		assert(_save_shooter_preview("hit"))
	await _shooter_frames(20)
	assert(not flash.visible and game.viewmodel._recoil < recoil * 0.1)
	assert(arm_rig.get_bone_pose_rotation(trigger_bone).angle_to(open_finger) < 0.01)
	assert(absf(game.camera.rotation.x - raw_aim.x) < camera_kick * 0.12 and game._view_kick < camera_kick * 0.12)
	assert(Vector2(game.pitch, game.yaw).is_equal_approx(raw_aim) and feedback.hit_flash <= 0.01)
	assert(game.rounds == capacity - 1 and game.reserve_rounds == spare and ammunition.text == "23 / 96",
		"Single trigger press spent the wrong ammunition")

	assert(await _check_shooter_reload(game, pointer, native_mouse))
	assert(game.rounds == capacity and game.reserve_rounds == spare - 1 and ammunition.text == "24 / 95")

	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	assert(await _wait_shooter(func(): return game.viewmodel.aim_weight > 0.98, "Could not aim before automatic fire"))
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(await _wait_shooter(func(): return game.rounds == capacity - 1, "Aim blocked the first shot"))
	assert(game._view_kick > 0.005 and game._view_kick < camera_kick, "Raised sights did not steady view kick")
	assert(Vector2(game.pitch, game.yaw).is_equal_approx(raw_aim))
	assert(await _wait_shooter(func(): return game.rounds <= capacity - 2, "Holding the trigger failed to repeat"))
	var remaining := game.rounds
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not game.aiming and not game.pointer_captured and not game.aim_reticle.visible)
	assert(is_zero_approx(game._view_kick) and feedback.hit_flash <= 0.001)
	await _shooter_frames(24)
	assert(game.rounds == remaining, "Held trigger continued to fire after losing focus")
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	assert(_hover_cursor(world, Input.CURSOR_ARROW, native_mouse))
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(game.pointer_captured and game.rounds == remaining)
	assert(await _check_shooter_empty_and_sprint(game, pointer, flash, native_mouse))
	assert(await _check_shooter_escape_resume(game, pointer, native_mouse))
	assert(await _check_shooter_movement(game))
	assert(await _check_shooter_feet(game, pointer, native_mouse))
	assert(await _check_shooter_cover(game, pointer, native_mouse))
	return true

func _check_shooter_reload(game: Shooter, pointer: Vector2, native_mouse: bool) -> bool:
	var model := game.viewmodel
	var magazine := model.weapon.find_child("Magazine", true, false) as Node3D
	assert(magazine != null, "The viewmodel has no removable magazine")
	var magazine_grip := magazine.get_node_or_null("MagazineGrip") as Marker3D
	var left := model.arms.find_child("LeftHandGrip", true, false) as Marker3D
	var right := model.arms.find_child("RightHandGrip", true, false) as Marker3D
	var support := model.weapon.find_child("SupportGrip", true, false) as Marker3D
	var trigger := model.weapon.find_child("TriggerGrip", true, false) as Marker3D
	assert(magazine_grip != null and left != null and right != null and support != null and trigger != null)
	var meter := game.find_child("ReloadProgress", true, false) as ProgressBar
	assert(meter != null and not meter.visible and game._cartridges.visible)
	var seated_position := magazine.position
	var arm_rig := model.arms.get_meta("arm_rig") as Skeleton3D
	assert(arm_rig != null)
	var wrist := arm_rig.find_bone("J_Bip_L_Hand")
	assert(wrist >= 0)
	var support_pose := arm_rig.get_bone_pose_rotation(wrist)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	assert(await _wait_shooter(func(): return model.aim_weight > 0.98, "Could not aim before manual reload"))
	_press_shooter_reload()
	assert(game.reload_left > 0.0 and game.rounds == Shooter.MAGAZINE_CAPACITY - 1 and game.aiming)
	assert(meter.visible and not game._cartridges.visible)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(await _wait_shooter(func(): return game.reload_left <= Shooter.RELOAD_TIME * 0.65,
		"Manual reload did not reach the magazine removal phase"))
	await _shooter_frames(2)
	assert(game.reload_left > 0.0 and game.rounds == Shooter.MAGAZINE_CAPACITY - 1 and game.target_hits == 1)
	assert(meter.is_visible_in_tree() and meter.value > 25.0 and meter.value < 65.0)
	assert(model.aim_weight < 0.5, "The weapon did not lower for reload")
	assert(magazine.position.distance_to(seated_position) > 0.07)
	assert(left.global_position.distance_to(magazine_grip.global_position) < 0.045, "Left hand did not follow the moving magazine")
	assert(left.global_position.distance_to(support.global_position) > 0.1)
	assert(right.global_position.distance_to(trigger.global_position) <= 0.018)
	assert(arm_rig.get_bone_pose_rotation(wrist).angle_to(support_pose) > 0.12, "Support wrist did not turn for the magazine")
	if native_mouse:
		await RenderingServer.frame_post_draw
		assert(_save_shooter_preview("reload"))
	assert(await _wait_shooter(func(): return game.reload_left <= 0.0, "Reload did not complete"))
	assert(await _wait_shooter(func(): return model.aim_weight > 0.98, "A held aim input did not resume after reload"))
	assert(game.rounds == Shooter.MAGAZINE_CAPACITY and game.target_hits == 1, "Held trigger fired after reloading")
	assert(not meter.visible)
	assert(magazine.position.is_equal_approx(seated_position) and _check_shooter_viewmodel(game))
	assert(arm_rig.get_bone_pose_rotation(wrist).angle_to(support_pose) < 0.01)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	return true

func _check_shooter_empty_and_sprint(game: Shooter, pointer: Vector2, flash: Node3D, native_mouse: bool) -> bool:
	var feedback := game.aim_reticle as Shooter.AimFeedback
	var idle_gap := feedback.gap
	game.stamina = 80.0
	_set_shooter_move(true)
	await _shooter_frames(26)
	assert(_shooter_speed(game) > 5.3 and game.stamina < 75.0, "Shift plus movement did not sprint")
	assert(game.viewmodel._run_weight > 0.8 and _check_shooter_viewmodel(game))
	assert(feedback.gap > idle_gap + 1.0, "The firing reticle did not expand with movement")
	if native_mouse:
		await RenderingServer.frame_post_draw
		assert(_save_shooter_preview("sprint"))
	var sprint_stamina := game.stamina
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	await _shooter_frames(23)
	assert(_shooter_speed(game) <= Shooter.AIM_PACE + 0.23 and game.stamina > sprint_stamina, "Aim did not override sprint")
	assert(game.viewmodel._run_weight < 0.2)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	await _shooter_frames(24)
	assert(_shooter_speed(game) > 5.3)

	game.rounds = 1
	game.reserve_rounds = 2
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(not game._can_sprint(), "Firing input did not override sprint")
	assert(await _wait_shooter(func(): return game.rounds == 0 and game.reload_left > 0.0,
		"Holding the trigger on empty did not start reload"))
	var pending_stamina := game.stamina
	await _shooter_frames(18)
	assert(game.reload_left > 0.0 and game.reserve_rounds == 2 and game.stamina > pending_stamina)
	assert(_shooter_speed(game) <= Shooter.WALK_PACE + 0.23, "Reload did not override sprint")
	_set_shooter_move(false)
	assert(await _wait_shooter(func(): return game.reload_left <= 0.0, "Empty reload did not complete"))
	await _shooter_frames(16)
	assert(game.rounds == 2 and game.reserve_rounds == 0, "Reload failed to conserve the limited reserve without a fresh trigger")
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(await _wait_shooter(func(): return game.rounds == 0, "A fresh trigger did not fire the reloaded ammunition"))
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	await _shooter_frames(13)
	var hits := game.target_hits
	var dry_cue := game.find_child("EmptyClick", true, false) as AudioStreamPlayer
	var status := game.find_child("WeaponStatus", true, false) as Label
	assert(dry_cue != null and status != null)
	var dry_clicks: Array[int] = []
	dry_cue.finished.connect(func(): dry_clicks.append(1))
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(await _wait_shooter(func(): return dry_clicks.size() == 1, "Empty trigger did not play a dry click"))
	await _shooter_frames(20)
	assert(game.rounds == 0 and game.reserve_rounds == 0 and game.reload_left <= 0.0)
	assert(game.target_hits == hits and not flash.visible and status.text == "弹药已耗尽")
	assert(dry_clicks.size() == 1 and not dry_cue.playing, "Holding an empty trigger repeated the dry click")
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(await _wait_shooter(func(): return dry_clicks.size() == 2, "A second fresh empty trigger did not click"))
	game.reserve_rounds = 1
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(await _wait_shooter(func(): return game.reload_left > 0.0, "Click on an empty magazine with reserve did not reload"))
	assert(await _wait_shooter(func(): return game.reload_left <= 0.0, "Click-initiated reload did not finish"))
	assert(game.rounds == 1 and game.reserve_rounds == 0 and game.target_hits == hits)
	return true

func _check_shooter_escape_resume(game: Shooter, pointer: Vector2, native_mouse: bool) -> bool:
	var hint := game.find_child("ShooterReleaseHint", true, false) as Control
	var resume := game.find_child("ShooterResumeButton", true, false) as Button
	var exit := game.find_child("ShooterExitButton", true, false) as Button
	assert(hint != null and resume != null and exit != null)
	assert(game.pointer_captured and hint.is_visible_in_tree() and not resume.is_visible_in_tree())
	var loaded := game.rounds
	game.reserve_rounds = 3
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	assert(game.aiming)
	_shooter_key(KEY_SPACE, true)
	_shooter_key(KEY_ESCAPE, true)
	_shooter_key(KEY_SPACE, false)
	_shooter_key(KEY_ESCAPE, false)
	assert(not game.pointer_captured and not game.aiming and not game.aim_reticle.visible)
	assert(not native_mouse or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	assert(not hint.is_visible_in_tree() and resume.is_visible_in_tree() and exit.is_visible_in_tree())
	assert(game.jump_buffer == 0.0 and not game.jump_held)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	_press_shooter_reload()
	_shooter_key(KEY_SPACE, true)
	_shooter_key(KEY_SPACE, false)
	_set_shooter_move(true)
	var stopped := game.player.global_position
	await _shooter_frames(21)
	_set_shooter_move(false)
	assert(game.rounds == loaded and game.reload_left == 0.0 and not game.aiming and game.jump_buffer == 0.0)
	assert(_shooter_speed(game) < 0.05 and game.player.global_position.distance_to(stopped) < 0.07,
		"Uncaptured movement or jump displaced the player")
	if native_mouse:
		await RenderingServer.frame_post_draw
		assert(_save_shooter_preview("released"))
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	assert(_hover_cursor(resume, Input.CURSOR_POINTING_HAND, native_mouse))
	var resume_at := resume.get_global_rect().get_center()
	_mouse_button(resume_at, MOUSE_BUTTON_LEFT, true)
	_mouse_button(resume_at, MOUSE_BUTTON_LEFT, false)
	await _shooter_frames(16)
	assert(game.pointer_captured and game.aim_reticle.visible and game.rounds == loaded)
	assert(hint.is_visible_in_tree() and not resume.is_visible_in_tree())
	return true

func _check_shooter_movement(game: Shooter) -> bool:
	game.player.global_position = game._spawn_position()
	game.player.velocity = Vector3.ZERO
	await _shooter_frames(24)
	assert(game.player.is_on_floor())
	_set_shooter_move(true, [KEY_W])
	await _shooter_frames(2)
	assert(_shooter_speed(game) >= 0.95, "Forward movement responded too slowly")
	await _shooter_frames(12)
	assert(_shooter_speed(game) >= Shooter.WALK_PACE - 0.03)
	_set_shooter_move(false, [KEY_W])
	await _shooter_frames(6)
	assert(_shooter_speed(game) < 0.05, "Releasing movement did not stop promptly")
	var ground := game.player.global_position.y
	_shooter_key(KEY_SPACE, true)
	_shooter_key(KEY_SPACE, false)
	await _shooter_frames(2)
	assert(game.player.velocity.y > 4.0 and game.player.global_position.y > ground + 0.1,
		"The FPS player did not leave the ground on the jump press")
	assert(await _wait_shooter(func(): return game.player.is_on_floor(), "The FPS player did not land"))
	return true

func _check_shooter_feet(game: Shooter, pointer: Vector2, native_mouse: bool) -> bool:
	var rig := game.character.skeleton
	assert(not game.lower_body.is_empty())
	for mesh in game.lower_body:
		assert(mesh.get_node(mesh.skeleton) == rig and (mesh.layers & game.camera.cull_mask) != 0)
	var initial_pitch := game.pitch
	var hip_height := game.viewmodel.pivot.position.y
	_shooter_look(pointer, Vector2(0, 1000))
	await _shooter_frames(22)
	assert(game.pitch < -1.35 and game.viewmodel.pivot.position.y < hip_height - 0.08)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, game.yaw)
	var foot_pixels: Array[Vector2i] = []
	for side in ["L", "R"]:
		var toe := rig.find_bone("J_Bip_%s_ToeBase" % side)
		var shoe := rig.to_global(rig.get_bone_global_pose(toe).origin) + forward * 0.03 + Vector3.UP * 0.02
		assert(game.camera.is_position_in_frustum(shoe), "The player's shoe is out of view when looking down")
		foot_pixels.append(Vector2i(game.camera.unproject_position(shoe)))
	if native_mouse:
		await RenderingServer.frame_post_draw
		assert(_save_shooter_preview("feet"))
		var visible := game.viewport.get_texture().get_image()
		for mesh in game.lower_body:
			mesh.hide()
		await RenderingServer.frame_post_draw
		var hidden := game.viewport.get_texture().get_image()
		for mesh in game.lower_body:
			mesh.show()
		for pixel in foot_pixels:
			var changed := 0
			for y in range(pixel.y - 8, pixel.y + 9):
				for x in range(pixel.x - 8, pixel.x + 9):
					if not visible.get_pixel(x, y).is_equal_approx(hidden.get_pixel(x, y)):
						changed += 1
			assert(changed >= 12, "The player's shoe did not render at %s" % pixel)
	game.pitch = initial_pitch
	await _shooter_frames(12)
	return true

func _check_shooter_cover(game: Shooter, pointer: Vector2, native_mouse: bool) -> bool:
	var lane := game.player.get_parent()
	var center := lane.get_node("TrainingTargets/Target01/PlateCenter") as Marker3D
	var direction := game.camera.global_position.direction_to(center.global_position)
	game.yaw = atan2(-direction.x, -direction.z)
	game.pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, true)
	assert(await _wait_shooter(func(): return game.viewmodel.aim_weight > 0.98, "Could not raise the sight in the open lane"))
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.45, 1.65, 0.12)
	collision.shape = shape
	wall.add_child(collision)
	var panel := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	panel.mesh = mesh
	wall.add_child(panel)
	lane.add_child(wall)
	wall.global_transform = Transform3D(game.camera.global_basis, game.camera.global_position + direction * 0.62)
	assert(await _wait_shooter(func(): return game.viewmodel._lower_weight > 0.92 and game.viewmodel.aim_weight < 0.03,
		"The gun stayed raised against a nearby wall"))
	assert(game.aiming and game.aim_reticle.modulate.a > 0.85 and game.viewmodel.pivot.rotation.x < -0.16)
	assert(_check_shooter_viewmodel(game))
	if native_mouse:
		assert(await _check_shooter_pixels(game))
		assert(_save_shooter_preview("cover"))
	var loaded := game.rounds
	var hits := game.target_hits
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, true)
	_mouse_button(pointer, MOUSE_BUTTON_LEFT, false)
	assert(await _wait_shooter(func(): return game.rounds == loaded - 1, "Could not shoot against the wall"))
	assert(game.target_hits == hits, "A shot passed through the wall into the training plate")
	_set_shooter_move(true, [KEY_S])
	assert(await _wait_shooter(func(): return game.viewmodel.aim_weight > 0.98, "Backing away did not restore held aim"))
	_set_shooter_move(false, [KEY_S])
	_mouse_button(pointer, MOUSE_BUTTON_RIGHT, false)
	wall.queue_free()
	return true

func _check_shooter_exit_button(hub, native_mouse: bool) -> bool:
	assert(hub.screen.name == "Lobby")
	(hub.screen.find_child("PlayCargoShip", true, false) as Button).pressed.emit()
	await hub.game_entered
	var game := hub.screen as Shooter
	assert(game != null and game.pointer_captured)
	await process_frame
	_shooter_key(KEY_ESCAPE, true)
	_shooter_key(KEY_ESCAPE, false)
	var exit := game.find_child("ShooterExitButton", true, false) as Button
	await process_frame
	assert(_hover_cursor(exit, Input.CURSOR_POINTING_HAND, native_mouse))
	var at := exit.get_global_rect().get_center()
	_mouse_button(at, MOUSE_BUTTON_LEFT, true)
	_mouse_button(at, MOUSE_BUTTON_LEFT, false)
	await process_frame
	return hub.screen.name == "Lobby" and (not native_mouse or Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)

func _check_shooter_viewmodel(game: Shooter) -> bool:
	var model = game.viewmodel
	assert(model is SubViewportContainer and model.is_visible_in_tree())
	assert(model.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(model.stage.own_world_3d and model.stage.transparent_bg)
	assert(model.view_camera.get_world_3d() != game.camera.get_world_3d())
	assert(model.stage.get_camera_3d() == model.view_camera and game.viewport.get_camera_3d() == game.camera)
	assert(game.character.render_layer == (1 << (Game.LOCAL_AVATAR_LAYER - 1)))
	assert(not game.camera.get_cull_mask_value(Game.LOCAL_AVATAR_LAYER))
	assert(model.pivot.is_ancestor_of(model.weapon) and model.pivot.is_ancestor_of(model.arms))
	var muzzle := model.weapon.find_child("Muzzle", true, false) as Marker3D
	var trigger := model.weapon.find_child("TriggerGrip", true, false) as Marker3D
	var support := model.weapon.find_child("SupportGrip", true, false) as Marker3D
	assert(muzzle != null and trigger != null and support != null)
	assert(muzzle.position.z < support.position.z and support.position.z < trigger.position.z)
	var right_hand := model.arms.find_child("RightHandGrip", true, false) as Marker3D
	var left_hand := model.arms.find_child("LeftHandGrip", true, false) as Marker3D
	assert(right_hand != null and left_hand != null)
	assert(right_hand.global_position.distance_to(trigger.global_position) <= 0.018, "Right palm missed the trigger grip")
	assert(left_hand.global_position.distance_to(support.global_position) <= 0.018, "Left palm missed the support grip")
	var rig: Skeleton3D = model.arms.get_meta("arm_rig")
	for side in ["L", "R"]:
		var forearm := rig.get_bone_global_pose(rig.find_bone("J_Bip_%s_LowerArm" % side))
		var hand_index := rig.find_bone("J_Bip_%s_Hand" % side)
		var hand := rig.get_bone_global_pose(hand_index)
		var forearm_span := hand.origin - forearm.origin
		var direction := hand.basis.x * (-1.0 if side == "L" else 1.0)
		assert(forearm_span.normalized().dot(direction) > 0.79, "The wrist bends sharply away from the forearm")
		assert(is_equal_approx(forearm_span.length(), rig.get_bone_rest(hand_index).origin.length()),
			"The wrist target stretched the forearm")
	assert(not model.weapon.find_children("*", "MeshInstance3D", true, false).is_empty())
	assert(not model.arms.find_children("*", "MeshInstance3D", true, false).is_empty())
	return true

func _check_shooter_pixels(game: Shooter) -> bool:
	await RenderingServer.frame_post_draw
	var model := game.viewmodel
	var overlay: Image = model.stage.get_texture().get_image()
	assert(overlay != null and not overlay.is_empty() and overlay.get_pixel(0, 0).a < 0.02)
	var visible := overlay.get_used_rect()
	assert(visible.size.x >= overlay.get_width() / 8.0 and visible.size.y >= overlay.get_height() / 8.0,
		"The first-person render contains no substantial weapon and hands: %s" % visible)
	for label in ["RightHandGrip", "LeftHandGrip"]:
		var grip := model.arms.find_child(label, true, false) as Marker3D
		assert(grip != null and model.view_camera.is_position_in_frustum(grip.global_position),
			"%s left the first-person frame" % label)
	return true

func _save_shooter_preview(stance: String) -> bool:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 2 or arguments[0] != "shooter-preview":
		return true
	var path := arguments[1]
	assert(path.is_absolute_path() and path.get_extension().to_lower() == "png")
	var image := root.get_texture().get_image()
	assert(image != null and not image.is_empty())
	return image.save_png(path if stance == "hip" else "%s-%s.png" % [path.get_basename(), stance]) == OK

func _set_shooter_move(pressed: bool, keys: Array[Key] = [KEY_W, KEY_SHIFT]) -> void:
	for key in keys:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func _shooter_speed(game: Shooter) -> float:
	return Vector2(game.player.velocity.x, game.player.velocity.z).length()

func _shooter_look(point: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = relative
	root.push_input(event, true)

func _press_shooter_reload() -> void:
	for pressed: bool in [true, false]:
		_shooter_key(KEY_R, pressed)

func _shooter_key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)

func _wait_shooter(check: Callable, message: String) -> bool:
	for frame in 150:
		if check.call():
			return true
		await physics_frame
	push_error(message)
	return false

func _shooter_frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	root.push_input(event, true)

func _check_lobby_navigation(lobby: Control, native_mouse: bool) -> void:
	var previous := lobby.find_child("PreviousGames", true, false) as Button
	var next := lobby.find_child("MoreGames", true, false) as Button
	var page := lobby.find_child("GamePage", true, false) as Label
	assert(previous.disabled and not next.disabled and page.text == "1 / 3")
	next.pressed.emit()
	await process_frame
	assert(not previous.disabled and not next.disabled and page.text == "2 / 3")
	next.pressed.emit()
	await process_frame
	assert(not previous.disabled and next.disabled)
	var courier := lobby.find_child("PlayCourier", true, false) as Button
	assert(_hover_cursor(courier, Input.CURSOR_POINTING_HAND, native_mouse))
	previous.pressed.emit()
	await process_frame
	previous.pressed.emit()
	await process_frame
	assert(previous.disabled and not next.disabled and page.text == "1 / 3")
	var settings := lobby.find_child("DisplaySettings", true, false) as Button
	settings.pressed.emit()
	var dialog := lobby.find_child("LobbySettings", true, false) as AcceptDialog
	assert(dialog.visible and dialog.has_focus() and dialog.exclusive)
	assert(dialog.find_child("LobbyFullscreen", true, false) != null)
	assert(dialog.find_child("LobbyQuitGame", true, false) != null)
	dialog.get_ok_button().pressed.emit()
	await process_frame
	assert(not lobby.has_node("LobbySettingsOverlay"))

func _hover_cursor(control: Control, shape: Input.CursorShape, native_mouse: bool) -> bool:
	assert(is_instance_valid(control) and control.is_visible_in_tree())
	var point := control.get_global_rect().get_center()
	assert(root.get_visible_rect().has_point(point), str(control.name))
	_motion(point)
	var hovered := root.gui_get_hovered_control()
	assert(hovered == control or (is_instance_valid(hovered) and control.is_ancestor_of(hovered)), str(control.name))
	assert(not native_mouse or Input.get_current_cursor_shape() == shape, "%s expected cursor %d, received %d" % [
		control.name, shape, Input.get_current_cursor_shape()])
	return true

func _mouse_button(point: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.button_mask = (1 << (button - 1)) if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)

func _clean_fixture() -> void:
	preload("cosmetic_fixture.gd").clear(save_path)
	for file: String in [save_path, preferences_path, progress_path, save_path.get_basename() + ".library.json"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

func _check_cultivation_settings(game: Cultivation) -> bool:
	assert(game.journal.active_page == "settings")
	var master := AudioServer.get_bus_index(&"Master")
	var previous_master := AudioServer.get_bus_volume_db(master)
	var bus := AudioServer.get_bus_index(&"Cultivation")
	assert(bus >= 0)
	var slider := game.journal.find_child("SettingsVolume", true, false) as HSlider
	assert(slider.value == 100)
	var apply := game.journal.find_child("SettingsApply", true, false) as Button
	slider.value = 0
	assert(not AudioServer.is_bus_mute(bus) and not apply.disabled)
	apply.pressed.emit()
	assert(AudioServer.is_bus_mute(bus))
	slider.value = 37
	apply.pressed.emit()
	assert(not AudioServer.is_bus_mute(bus))
	assert(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.37)))
	assert(AudioServer.get_bus_volume_db(master) == previous_master)
	(game.journal.find_child("SettingsListenButton", true, false) as Button).pressed.emit()
	var preview := game.sounds.get_node("CueAccent") as AudioStreamPlayer
	assert(preview.playing and preview.stream is AudioStreamWAV and preview.bus == &"Cultivation")
	(game.journal.find_child("SettingsFPS_120", true, false) as Button).pressed.emit()
	(game.journal.find_child("SettingsRenderScale_85", true, false) as Button).pressed.emit()
	apply.pressed.emit()
	assert(Engine.max_fps == 120 and is_equal_approx(game.viewport.scaling_3d_scale, 0.85))
	(game.journal.find_child("SettingsPartyButton", true, false) as Button).pressed.emit()
	assert(game.journal.active_page == "party")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	assert(game.journal.active_page == "settings")
	(game.journal.find_child("SettingsHelpButton", true, false) as Button).pressed.emit()
	assert(game.journal.active_page == "help")
	root.push_input(escape)
	assert(game.journal.active_page.is_empty())
	root.push_input(escape)
	assert(game.journal.active_page == "settings")
	(game.journal.find_child("CultivationExitButton", true, false) as Button).pressed.emit()
	return true

func _open_hub() -> Control:
	var hub := Hub.instantiate()
	hub.profile_path = save_path
	root.add_child(hub)
	return hub
