extends SceneTree

const Bell := preload("res://games/cultivation/cultivation_bell_mechanics.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Frost := preload("res://games/cultivation/cultivation_frost_mechanics.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const STEP := 1.0 / 60.0

var profile_path := "user://cultivation_realm_mechanics_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation realm mechanic checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	_open_session()
	assert(_check_frost_interrupt())
	assert(_check_guarded_frost_hit())
	assert(await _check_frost_pillar())
	assert(_check_frost_dash())
	assert(_check_bell_warning_and_release())
	assert(_check_bell_timeout_and_cleanup())
	var finished_session := game
	finished_session.queue_free()
	await finished_session.tree_exited
	_open_session()
	assert(game.progress.equipped_mantle == Data.FROST_TROPHY and game.progress.count(Data.FROST_TROPHY) == 1)
	assert(is_instance_valid(game.mantle_view) and game.mantle_view.get_parent() == game.character.skeleton)
	assert(game.progress.realm_clears.frost == 3 and game.progress.realm_clears.bell == 1)
	assert(game.progress.stage == Data.Quest.ARRIVAL)
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_REALM_MECHANICS_OK")
	quit()

func _check_frost_interrupt() -> bool:
	_start_realm("frost")
	var frost := game.frost_mechanics
	game.realm_guardian.position = Data.TRIAL
	game._teleport(Data.TRIAL + Vector3(0, 0.24, 2.2), 0.0)
	game._tick_realm_mechanics(0.56, false)
	assert(frost.windup_left > 0.0 and frost._lane.visible)
	game._refresh_hud()
	var cast := game.journal.boss_hud.find_child("BossCastTitle", true, false) as Label
	assert(cast.is_visible_in_tree() and cast.text == "寒魄扑击")
	game._cast_art("hushbell", Data.SKILLS.hushbell)
	assert(frost.windup_left == 0.0 and not frost.active and not frost._lane.visible)
	assert(not cast.is_visible_in_tree())
	assert(frost.clean and frost.shattered == 0)
	game._tick_realm_mechanics(1.99, false)
	assert(frost.windup_left == 0.0)
	game._tick_realm_mechanics(0.02, false)
	assert(frost.windup_left > 0.0)
	_exit_trial()
	game.qi = 100.0
	return true

func _check_guarded_frost_hit() -> bool:
	_start_realm("frost")
	_defeat_minions()
	var frost := game.frost_mechanics
	var guardian := game.realm_guardian
	game._hit(guardian, floori(guardian.health * 0.5) + 1)
	guardian.position = Data.TRIAL
	game._teleport(Data.TRIAL + Vector3(0, 0.24, 2.2), 0.0)
	game._tick_realm_mechanics(0.56, false)
	assert(frost.phase == 2 and is_equal_approx(frost.windup_left, 1.08))
	_press(KEY_E)
	assert(game.ward_health == 30.0)
	var before := game.health
	game._tick_realm_mechanics(1.09, false)
	game._tick_realm_mechanics(0.3, false)
	assert(not frost.clean and game.health == before and game.ward_health == 9.0)
	game._hit(guardian, 9999)
	assert(game.enemies.is_empty() and is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has("frost"))
	_claim_chest()
	assert(game.progress.realm_clears.frost == 1 and game.progress.count(Data.FROST_TROPHY) == 0)
	assert(game.progress.count("stone") == 1)
	assert(game.frost_mechanics == null and game.realm_guardian == null)
	return true

func _check_frost_pillar() -> bool:
	_start_realm("frost")
	_defeat_minions()
	await physics_frame
	await physics_frame
	var frost := game.frost_mechanics
	var guardian := game.realm_guardian
	var encounter := frost._root
	assert(is_instance_valid(encounter) and encounter.is_visible_in_tree())
	var pillars := encounter.get_children().filter(func(item: Node): return item is StaticBody3D and not item.is_queued_for_deletion())
	assert(pillars.size() == 4)
	for pillar: StaticBody3D in pillars:
		var collider := pillar.get_child(0) as CollisionShape3D
		assert(is_instance_valid(collider) and not collider.disabled and collider.shape is CylinderShape3D)
		assert(frost.blocks_walk(pillar.global_position))
		var center := pillar.global_position + Vector3.UP
		var query := PhysicsRayQueryParameters3D.create(center - Vector3.RIGHT * 0.8, center + Vector3.RIGHT * 0.8)
		assert(game.player.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == pillar)
	var pillar_index := 2
	var offset: Vector2 = Frost.PILLAR_OFFSETS[pillar_index]
	var pillar: Vector3 = Data.TRIAL + Vector3(offset.x, 0, offset.y)
	guardian.position = pillar - Vector3.BACK * 2.0
	game._teleport(pillar + Vector3.BACK * 1.10 + Vector3.UP * 0.23, 0.0)
	game._tick_realm_mechanics(0.56, false)
	assert(frost.phase == 1 and is_equal_approx(frost.windup_left, 1.25))
	var lane_color: Color = frost._lane_fill.material_override.albedo_color
	assert(frost._lane.visible and lane_color.b > lane_color.r)
	# Move across the lane after the warning. The locked rush must still hit the pillar.
	game._teleport(game.player.position + Vector3.RIGHT * 1.9, 0.0)
	game._tick_realm_mechanics(1.24, false)
	assert(frost.windup_left > 0.0 and frost.shattered == 0)
	game._tick_realm_mechanics(0.02, false)
	game._tick_realm_mechanics(0.25, false)
	assert(frost.shattered == 1 << pillar_index and frost.clean)
	assert(is_equal_approx(frost.exposed, 3.2) and is_equal_approx(frost.damage_multiplier(), 1.5))
	assert(not frost._lane.visible and not frost.blocks_walk(pillar) and pillars[pillar_index].is_queued_for_deletion())
	game._refresh_hud()
	var detail := game.journal.boss_hud.find_child("BossDetail", true, false) as Label
	assert(detail.is_visible_in_tree() and "破柱失衡" in detail.text)
	var previous_health := guardian.health
	var normal_hit := roundi(32 * Data.rank_damage_scale(game.progress.rank_index()))
	game.qi = 100.0
	_press(KEY_1)
	assert(guardian.health == previous_health - roundi(normal_hit * 1.5))
	game._tick_realm_mechanics(3.19, false)
	assert(frost.exposed > 0.0)
	game._tick_realm_mechanics(0.02, false)
	assert(frost.exposed == 0.0 and frost.damage_multiplier() == 1.0)
	game._hit(guardian, 9999)
	assert(game.progress.count(Data.FROST_TROPHY) == 0 and game.progress.realm_clears.frost == 1)
	_claim_chest()
	assert(game.progress.count(Data.FROST_TROPHY) == 1 and game.progress.realm_clears.frost == 2)
	var coins := game.progress.spirit_stones
	_press(KEY_F)
	assert(game.progress.count(Data.FROST_TROPHY) == 1 and game.progress.spirit_stones == coins)
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	_button("BagItem_" + Data.FROST_TROPHY).pressed.emit()
	_button("Mantle_" + Data.FROST_TROPHY).pressed.emit()
	assert(game.progress.equipped_mantle == Data.FROST_TROPHY)
	assert(is_instance_valid(game.mantle_view) and game.mantle_view.get_parent() == game.character.skeleton)
	_press(KEY_ESCAPE)
	return true

func _check_frost_dash() -> bool:
	_start_realm("frost")
	_defeat_minions()
	var frost := game.frost_mechanics
	var guardian := game.realm_guardian
	guardian.position = Data.TRIAL
	game._teleport(Data.TRIAL + Vector3(0, 0.24, 1.48), 0.0)
	game._tick_realm_mechanics(0.56, false)
	game._tick_realm_mechanics(1.26, false)
	var before := game.health
	game.qi = 100.0
	game.cooldowns.erase("dash")
	_press(KEY_Q)
	assert(game.dash_left > 0.0)
	for frame in 5:
		game._physics_process(STEP)
	assert(guardian.position.z > game.player.position.z and game.player.position.z < Data.TRIAL.z + 1.0)
	assert(frost.clean and game.health == before)
	game._hit(guardian, 9999)
	_claim_chest()
	assert(game.progress.realm_clears.frost == 3 and game.progress.count(Data.FROST_TROPHY) == 1)
	return true

func _check_bell_warning_and_release() -> bool:
	_start_realm("bell")
	_defeat_minions()
	var bell := game.bell_mechanics
	game._teleport(Data.TRIAL + Vector3(0, 0.24, 1.5), 0.0)
	game._tick_realm_mechanics(3.99, false)
	assert(bell.bell_warning == 0.0)
	game._tick_realm_mechanics(0.02, false)
	assert(is_equal_approx(bell.bell_warning, 1.15) and not bell.held())
	game._refresh_hud()
	var cast := game.journal.boss_hud.find_child("BossCastTitle", true, false) as Label
	assert(cast.is_visible_in_tree() and cast.text == "钟牢")
	var original_center := bell.bell_center
	game._teleport(Data.TRIAL + Vector3(-2, 0.24, 1.5), 0.0)
	game._tick_realm_mechanics(0.21, false)
	assert(bell.bell_center.x != original_center.x and is_equal_approx(bell.bell_center.x, game.player.position.x))
	game._tick_realm_mechanics(0.95, false)
	assert(bell.held() and is_equal_approx(bell.bell_left, 11.0) and bell.bell_side in range(4))
	game._refresh_hud()
	var detail := game.journal.boss_hud.find_child("BossDetail", true, false) as Label
	assert(not cast.is_visible_in_tree() and detail.is_visible_in_tree() and "11 秒" in detail.text)
	assert("内震" in game._prompt())
	var held_point := game.player.position
	var guardian_hp := game.realm_guardian.health
	game.qi = 100.0
	game.cooldowns.clear()
	game.basic_cooldown = 0.0
	for key: Key in [KEY_SPACE, KEY_Q, KEY_1, KEY_J]:
		_press(key)
	assert(game.jump_buffer == 0.0 and game.windup_left == 0.0 and game.dash_left == 0.0)
	assert(game.qi == 100.0 and game.cooldowns.is_empty() and game.basic_cooldown == 0.0)
	assert(game.realm_guardian.health == guardian_hp)
	game.player.velocity = Vector3(8.0, 5.0, -3.0)
	Input.parse_input_event(_key_event(KEY_D, true))
	game._physics_process(STEP)
	Input.parse_input_event(_key_event(KEY_D, false))
	assert(game.player.position.is_equal_approx(held_point) and game.player.velocity.is_zero_approx())
	_press(KEY_F)
	assert(bell.inner_hits == 1 and bell.held())
	game._tick_realm_mechanics(0.64, false)
	_press(KEY_F)
	assert(bell.inner_hits == 1 and bell.held())
	game._tick_realm_mechanics(0.02, false)
	_press(KEY_F)
	assert(not bell.held() and bell.bell_echo > 0.0)
	_press(KEY_Q)
	assert(game.dash_left > 0.0)
	game.dash_left = 0.0
	return true

func _check_bell_timeout_and_cleanup() -> bool:
	var bell := game.bell_mechanics
	game._tick_realm_mechanics(9.99, false)
	assert(not bell.guard_paused())
	game._tick_realm_mechanics(0.02, false)
	game._tick_realm_mechanics(Bell.WARNING_TIME + 0.01, false)
	assert(bell.held() and bell.bell_count == 2)
	game._tick_realm_mechanics(10.99, false)
	assert(bell.held())
	game._tick_realm_mechanics(0.02, false)
	assert(not bell.held() and not bell.guard_paused() and bell.bell_echo == 0.0)
	_next_bell_hold(bell)
	var prison := game.current_map.find_child("BellPrison", true, false) as Node3D
	assert(prison != null and prison.visible and bell.bell_count == 3)
	game._hit(game.realm_guardian, 9999)
	assert(not bell.held() and not prison.visible and game.realm_guardian == null)
	assert(is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has("bell"))
	_claim_chest()
	assert(game.progress.realm_clears.bell == 1)
	assert(game.bell_mechanics == null and prison.is_queued_for_deletion())
	_start_realm("bell")
	_next_bell_hold(game.bell_mechanics)
	var replacement := game.bell_mechanics
	_start_realm("trial")
	assert(not replacement.held() and game.bell_mechanics == null and game.frost_mechanics == null)
	_exit_trial()
	return true

func _next_bell_hold(bell: Bell) -> void:
	game._tick_realm_mechanics(bell.bell_wait + 0.01, false)
	assert(bell.bell_warning > 0.0)
	game._tick_realm_mechanics(Bell.WARNING_TIME + 0.01, false)
	assert(bell.held())

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.defaults()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _start_realm(realm: String) -> void:
	_press(KEY_G)
	assert(game.journal.active_page == "challenges")
	_button("RealmMode_%s_normal" % realm).pressed.emit()
	assert(game.in_trial and game.active_realm == realm and game.oath_id.is_empty())

func _defeat_minions() -> void:
	assert(is_instance_valid(game.realm_guardian))
	for foe in game.enemies.duplicate():
		if foe != game.realm_guardian:
			game._hit(foe, 9999)
	assert(game.enemies.size() == 1)

func _claim_chest() -> void:
	assert(is_instance_valid(game.oath_chest))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.oath_chest == null)

func _exit_trial() -> void:
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)

func _button(name: String) -> Button:
	var button := game.journal.page_content.find_child(name, true, false) as Button
	assert(button != null and not button.disabled, "Missing button " + name)
	return button

func _key_event(key: Key, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	return event

func _press(key: Key) -> void:
	root.push_input(_key_event(key, true))
	root.push_input(_key_event(key, false))
