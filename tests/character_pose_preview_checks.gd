extends SceneTree
## Exercise the lobby menu on its real avatar. The motion player is local
## to the preview and must not leak into the accepted appearance.
const Hub := preload("res://game.tscn")
const Editor := preload("res://scripts/lobby_character_editor.gd")
const Profile := preload("res://scripts/character_profile.gd")
const TryOn := preload("res://engine/character/pose_preview.gd")
const Pose := TryOn.Pose
const Exploration := preload("res://scripts/exploration.gd")
var editor: Editor
var menu: PopupMenu
var runs := 0

func _initialize() -> void:
	_run.call_deferred()

func _check_world_arc() -> void:
	var game := Exploration.new()
	game.player = CharacterBody3D.new()
	root.add_child(game.player)
	var original := Engine.physics_ticks_per_second
	for hz: int in [30, 60, 120]:
		Engine.physics_ticks_per_second = hz
		var dt := 1. / hz
		game.windup_left = dt * .5
		game.jump_held = true
		game.player.velocity = Vector3.ZERO
		var peak := 0.
		for tick in range(1, hz):
			game._update_jump(dt)
			game.player.position.y += game.player.velocity.y * dt
			var frame := TryOn.jump_at(tick * dt)
			if game.player.position.y <= 0.:
				assert(frame.is_zero_approx())
				break
			assert(absf(frame.x - game.player.position.y) < .00001)
			assert(absf(frame.y - game.player.velocity.y) < .00001)
			peak = maxf(peak, frame.x)
		game.player.position.y = 0.
		print("world jump Hz=", hz, " peak (m)=", peak)
		assert(absf(peak - TryOn.peak_rise() * TryOn.Motion.WORLD_SCALE) < .00001)
		assert(peak > 1.10 and peak < 1.23)
	Engine.physics_ticks_per_second = original
	game.player.free()
	game.free()

func _run() -> void:
	_check_world_arc()
	var path := "user://pose-preview-%d.json" % OS.get_process_id()
	assert(Profile.write(Profile.defaults(), path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = hub.LobbyTab.FACE
	editor = hub._room_editor
	editor.set_process(false)
	menu = editor.pose_menu.get_popup()
	_check_finishes_and_outfit()
	for rig in 3:
		var state := Profile.defaults("male" if rig == 2 else "female")
		state.outfit_base = mini(1, rig)
		editor._apply_state(state)
		var data := editor.data.duplicate(true)
		var previous := editor.undo_stack.size()
		for hz: int in [30, 60, 120]:
			_exercise(1. / hz, hz)
		assert(editor.data == data and editor.undo_stack.size() == previous)
		assert(editor.avatar.settings == data)
		await process_frame
	# A paused jumping preview can still be inspected from all sides.
	_choose(Pose.JUMP)
	_step(1. / 60., 60)
	_click(editor.PAUSE_ID)
	_click(editor.SLOW_ID)
	var lift := editor.avatar.position.y
	assert(lift > 1.9)
	editor.framing_buttons[1].pressed.emit()
	editor.angle_buttons[3].pressed.emit()
	_step(1. / 60., 54)
	assert(absf(angle_difference(editor.avatar.rotation.y, -PI / 4.)) < .001)
	assert(is_equal_approx(editor.camera.v_offset, lift))
	# Switching templates or comparing with the original must not register
	# a landing while the character is suspended at the top of an arc.
	var air_time: float = editor.avatar.motion.air_time
	var landing_age: float = editor.avatar.motion.landing_age
	var old_rig := editor.avatar.skeleton.get_instance_id()
	assert(not editor.avatar.motion.was_grounded)
	editor._set_gender("female")
	assert(editor.avatar.skeleton.get_instance_id() != old_rig)
	assert(not editor.avatar.motion.was_grounded)
	old_rig = editor.avatar.skeleton.get_instance_id()
	editor._apply_state(editor.data.merged({"wardrobe":{"top":"mint_jacket"}}, true))
	editor.compare_button.button_down.emit()
	assert(editor.avatar.skeleton.get_instance_id() != old_rig)
	assert(not editor.avatar.motion.was_grounded)
	assert(is_equal_approx(editor.avatar.motion.air_time, air_time))
	assert(is_equal_approx(editor.avatar.motion.landing_age, landing_age))
	_step(1. / 60., 15)
	editor.compare_button.button_up.emit()
	assert(not editor.avatar.motion.was_grounded)
	assert(is_equal_approx(editor.avatar.motion.air_time, air_time))
	assert(is_equal_approx(editor.avatar.motion.landing_age, landing_age))
	assert(editor.fit_paused and is_equal_approx(editor.avatar.position.y, lift))
	_click(editor.SHADE_ID)
	tabs.current_tab = hub.LobbyTab.GAMES
	assert(tabs.current_tab == hub.LobbyTab.FACE and editor.visible and editor.fit_paused)
	assert(editor.toast_label.text.contains("未解锁") and Profile.read(path) == Profile.defaults())
	editor._apply_state(editor.data.merged({"wardrobe":{"top":"cream_knit"}}, true))
	tabs.current_tab = hub.LobbyTab.GAMES
	assert(Profile.read(path).wardrobe.top == "cream_knit")
	assert(not editor.visible and editor.fit_action == Pose.IDLE)
	assert(not editor.fit_paused and not editor.fit_slow and editor.original_lights.is_empty())
	assert(is_zero_approx(editor.camera.v_offset) and editor.avatar.position.is_zero_approx())
	assert(editor.avatar.motion.gesture == editor.avatar.motion.Gesture.REST)
	_check_rest()
	for pose in [Pose.RUN, Pose.SLOPE, Pose.RAISE, Pose.TURN, Pose.JUMP]:
		tabs.current_tab = hub.LobbyTab.FACE
		editor.set_process(false)
		_choose(pose)
		_step(1. / 60., 70)
		_click(editor.PAUSE_ID)
		tabs.current_tab = hub.LobbyTab.GAMES
		_check_rest()
	assert(not Profile.read(path).has("fit_action"))
	hub.free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("CHARACTER_POSE_PREVIEW_OK trajectories=", runs)
	quit()

func _check_finishes_and_outfit() -> void:
	var original := editor.data.duplicate(true)
	for gender in Profile.GENDERS:
		editor._set_gender(gender)
		editor._select_category(Editor.Pane.COLORS)
		editor.parameters.find_child("iris_gloss2", true, false).pressed.emit()
		assert(editor.avatar.settings.iris_gloss == 86.)
		editor._select_category(Editor.Pane.HAIR)
		editor.parameters.find_child("hair_sheen0", true, false).pressed.emit()
		editor._set_bangs(9)
		assert(editor.avatar.settings.hair_sheen == 12.)
		editor._undo()
		editor._redo()
		assert(editor.avatar.settings.hair_style == 9 and editor.data.hair_sheen == 12.)
		editor._set_wardrobe_mode(true)
		editor._apply_state(editor.data.merged({"wardrobe":{"top":"cream_knit"}}, true))
		var outfit := editor.data.duplicate(true)
		var history := editor.undo_stack.size()
		assert(editor.compare_button.visible)
		editor.compare_button.button_down.emit()
		assert(editor.avatar.settings == outfit.merged({"wardrobe":{}}, true))
		editor.compare_button.button_up.emit()
		assert(editor.avatar.settings == outfit and editor.data == outfit)
		assert(editor.undo_stack.size() == history)
		editor._set_wardrobe_mode(false)
		editor._apply_state(Profile.defaults(gender))
	editor._apply_state(original)

func _check_rest() -> void:
	var actor := editor.avatar
	var motion = actor.motion
	assert(motion.was_grounded and is_zero_approx(motion.airborne))
	assert(is_zero_approx(motion.impact) and is_zero_approx(motion.anticipation))
	assert(is_zero_approx(motion.gait) and motion.ground_normal.is_equal_approx(Vector3.UP))
	assert(motion._gesture_pose.is_empty() and motion._gesture_from.is_empty())
	var hip := actor.skeleton.get_bone_pose_position(motion.pelvis)
	for limb in motion.limbs:
		var foot := actor.skeleton.get_bone_global_pose(limb.foot)
		assert(absf(foot.origin.y - limb.rest_ankle.y) < .014)
	actor.animate(1. / 60.)
	assert(hip.distance_to(actor.skeleton.get_bone_pose_position(motion.pelvis)) < .005)

func _step(dt: float, frames: int) -> void:
	for i in frames:
		editor._process(dt)

func _click(id: int) -> void:
	assert(menu.get_item_index(id) >= 0)
	menu.id_pressed.emit(id)

func _choose(id: int) -> void:
	_click(id)
	assert(menu.is_item_checked(menu.get_item_index(id)) and editor.fit_action == id)

func _exercise(dt: float, hz: int) -> void:
	var actor := editor.avatar
	editor.framing_buttons[1].pressed.emit()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	editor._preview_input(wheel)
	var distance := editor.target_zoom
	_choose(Pose.STRIDE)
	_step(dt, hz)
	assert(absf(actor.motion.gait - TryOn.Motion.WALK_SPEED) < .1)
	_step(dt, hz * 2)
	assert(absf(actor.motion.gait - TryOn.Motion.RUN_SPEED) < .1)
	_step(dt, hz * 3)
	assert(actor.motion.gait < .001)
	_choose(Pose.IDLE)
	assert(is_equal_approx(editor.target_zoom, distance))
	_choose(Pose.WALK)
	assert(editor.view_mode == 2)
	_step(dt, hz)
	assert(absf(actor.motion.gait - TryOn.Motion.WALK_SPEED) < .1)
	_choose(Pose.RUN)
	_click(editor.SLOW_ID)
	_step(dt, hz)
	assert(is_equal_approx(editor.fit_clock, .5))
	assert(actor.motion.gait > TryOn.Motion.RUN_SPEED * .89)
	_click(editor.PAUSE_ID)
	var rig := actor.skeleton
	var hold := rig.get_bone_pose(actor.motion.limbs[0].thigh)
	_step(dt, hz)
	assert(is_equal_approx(editor.fit_clock, .5) and rig.get_bone_pose(actor.motion.limbs[0].thigh) == hold)
	_click(editor.SLOW_ID)
	var ground_zoom := editor.target_zoom
	_choose(Pose.JUMP)
	assert(editor.target_zoom > ground_zoom + 3.)
	assert(not editor.fit_paused and not editor.fit_slow)
	var peak := 0.
	var launch := 0.
	var impact := 0.
	for i in hz * 2:
		editor._process(dt)
		launch = maxf(launch, actor.motion.anticipation)
		peak = maxf(peak, actor.position.y)
		if i * dt > 1.25: impact = maxf(impact, actor.motion.impact)
	assert(launch > .4 and impact > .7)
	assert(absf(peak - TryOn.peak_rise()) < .012)
	assert(actor.motion.was_grounded and actor.position.is_zero_approx())
	assert(is_zero_approx(editor.camera.v_offset))
	_choose(Pose.RUN)
	assert(is_equal_approx(editor.target_zoom, ground_zoom))
	_choose(Pose.IDLE)
	assert(is_equal_approx(editor.target_zoom, distance) and editor.view_mode == 1)
	_choose(Pose.RAISE)
	editor.framing_buttons[0].pressed.emit()
	_choose(Pose.IDLE)
	assert(editor.view_mode == 0)
	runs += 1
