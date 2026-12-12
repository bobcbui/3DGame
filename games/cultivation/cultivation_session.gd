extends "res://scripts/exploration.gd"

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const World := preload("res://games/cultivation/cultivation_world.gd")
const RealmMap := preload("res://games/cultivation/cultivation_realm_map.gd")
const RealmScene := preload("res://games/cultivation/cultivation_realm_map.tscn")
const Journal := preload("res://games/cultivation/cultivation_hud.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Services := preload("res://games/cultivation/cultivation_services.gd")
const WeaponView := preload("res://games/cultivation/cultivation_weapon_view.gd")
const SpellRuntime := preload("res://games/cultivation/cultivation_spell_runtime.gd")
const SpellVfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const Recovery := preload("res://games/cultivation/cultivation_recovery.gd")
const WalkRoute := preload("res://games/cultivation/cultivation_walk_route.gd")
const DirectionalJump := preload("res://games/cultivation/cultivation_directional_jump.gd")
const DirectionalDash := preload("res://games/cultivation/cultivation_directional_dash.gd")
const DashView := preload("res://games/cultivation/cultivation_dash_view.gd")
const CombatPose := preload("res://games/cultivation/cultivation_combat_pose.gd")
const GameCursor := preload("res://scripts/game_cursor.gd")
const Practice := preload("res://games/cultivation/cultivation_practice.gd")
const Settings := preload("res://games/cultivation/cultivation_settings.gd")
const GameSound := preload("res://games/cultivation/cultivation_audio.gd")
const CombatFeedback := preload("res://games/cultivation/cultivation_combat_feedback.gd")
const ProtectionView := preload("res://games/cultivation/cultivation_protection_view.gd")
const OathView := preload("res://games/cultivation/cultivation_oath_view.gd")
const CampView := preload("res://games/cultivation/cultivation_pine_camp_view.gd")
const FerryView := preload("res://games/cultivation/cultivation_ferry_view.gd")
const RoadView := preload("res://games/cultivation/cultivation_road_view.gd")
const WaterView := preload("res://games/cultivation/cultivation_water_view.gd")
const RoadEvent := preload("res://games/cultivation/cultivation_road_event.gd")
const CityView := preload("res://games/cultivation/cultivation_city_view.gd")
const ChapterView := preload("res://games/cultivation/cultivation_chapter_view.gd")
const StationBook := preload("res://games/cultivation/cultivation_station_book.gd")
const StationPatrols := preload("res://games/cultivation/cultivation_station_patrols.gd")
const CommissionBook := preload("res://games/cultivation/cultivation_commission_book.gd")
const WolfView := preload("res://games/cultivation/cultivation_wolf_trail_view.gd")
const FrostMechanics := preload("res://games/cultivation/cultivation_frost_mechanics.gd")
const BellMechanics := preload("res://games/cultivation/cultivation_bell_mechanics.gd")
const WardrobeDresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const WardrobeEffects := preload("res://games/cultivation/cultivation_wardrobe_effect_view.gd")
const Party := preload("res://games/cultivation/cultivation_party.gd")
const Coop := preload("res://games/cultivation/cultivation_coop.gd")
const Wild := preload("res://games/cultivation/cultivation_wild.gd")
const PartyAvatar := preload("res://games/cultivation/cultivation_party_avatar.gd")
const Journey := Data.Journey
const START_POINT := Data.Sect.START
const MENUS := {KEY_G: "challenges", KEY_H: "shop", KEY_F1: "help", KEY_M: "map", KEY_L: "quest", KEY_B: "bag", KEY_K: "skills", KEY_Y: "wardrobe", KEY_P: "party"}
const PINE_COURIER_SPEED := 2.35
const PINE_CACHE_STONES := 32
const WOLF_CLUE_RADIUS := 1.88
const WOLF_HOWL_RADIUS := 2.32
const ROAD_BELL_RADIUS := 4.5
const ROAD_BELL_RESET_RADIUS := 6.39
const CHAPTER_SEAL_OFFSETS := [Vector2(-3.0, 4.7), Vector2(0, 7.4), Vector2(3.2, 4.55)]
const CAMP_APPROACH := Vector2(0, 3.65)
const PRACTICE_TARGETS := [Vector3(-2.7, 0, 1.1), Vector3(2.7, 0, -0.5), Vector3(0, 0, -3.6)]
const PRACTICE_COUNTER_DAMAGE := 42
const FIRE_PRACTICE_OFFSET := Vector3(1.55, 0.0, -0.50)
const FIRE_PRACTICE_RETRY := 0.70
const SHARED_EFFECT_RADIUS := 22.0
const JOURNEY_SAVE_SECONDS := 8.0
const REGION_CROSSING_MARGIN := 1.2
const WAYPOINT_ARRIVAL_RADIUS := 1.22
const QUICK_INPUT_LIMIT := 6
const QUICK_INPUT_LIFETIME_MS := 1800
const MOVE_SPEED := 4.1
const LOOK_SENSITIVITY := 0.0034
const SPRINT_BURST_SPEED := 9.0
const SPRINT_BURST_SECONDS := 0.18
const SPRINT_BURST_COOLDOWN := 0.38
const SPELL_ASSIST_ALIGNMENT := 0.82
const UNSPECIFIED_ALT := 1 << KEY_LOCATION_UNSPECIFIED
const WADE_SPEED := 2.75
const SWIM_SPEED := 2.85
const SHORE_CLIMB_ANGLE := deg_to_rad(69.0)
enum PineCargo { NONE, PURSUIT, CAUGHT, ESCAPED, CLAIMED }

var progress: Progress
var landscape: World
var current_map: Node3D:
	get: return _realm_map if is_instance_valid(_realm_map) else landscape
var _realm_map: RealmMap
var _overworld_viewport: SubViewport
var _overworld_cursor: Control
var _overworld_camera := Vector2.ZERO
var journal: Journal
var combat_feedback: CombatFeedback
var protection_view: ProtectionView
var _station_surface_probe: WalkRoute.Search
var _station_surface_frame := -1
var health := 100.0
var qi := 100.0
var recovery_left := 0.0
var _journey_ground := Vector2.INF
var _journey_on_chain_bridge := false
var _journey_elapsed := 0.0
var _journey_write_pending := false
var _journey_closing := false
var _game_mouse_locked := false
var _window_focused := true
var _held_alt_keys := 0
var _water_depth := 0.0
var _swimming := false
var _wake_left := 0.0
var _swim_boundary_notice := false
var _dry_floor_snap := 0.20
var _dry_floor_angle := deg_to_rad(45.0)
var _sprint_burst_left := 0.0
var _sprint_burst_cooldown := 0.0
var _combat_movement := false
var _sprint_direction := Vector3.ZERO
var jump_cooldown := 0.0
var _jump_left := 0.0
var _jump_origin := Vector3.ZERO
var _jump_landing := Vector3.ZERO
var _jump_facing := 0.0
var _network_jump_scope := 0
var _network_jump_id := 0
var in_trial := false
var active_realm := ""
var realm_decoration: Node3D
var oath_id := ""
var oath_lit := false
var oath_view: BoneAttachment3D
var oath_chest: Node3D
var realm_chest_seed := -1
var realm_chest_ready := false
var mantle_view: Node3D
var wish_outfit_views: Dictionary[String, Node3D] = {}
var wardrobe_view := WardrobeDresser.new()
var pine_route := ""
var pine_cargo := PineCargo.NONE
var pine_ward := false
var pine_courier: Enemy
var outside_realm := Data.GATE + Vector2(0, 2.3)
var _outside_facing := 0.0
var dash_direction := Vector3.ZERO
var dash_left := 0.0
var _dodged_this_step := false
var dash_speed := 22.0
var _directional_dash_active := false
var _directional_dash_surface: Callable
var _network_dash_active := false
var _network_dash_scope := 0
var _network_dash_id := 0
var _combat_pose_scope := 0
var _network_combat_pose := CombatPose.Replica.new()
var ward_left := 0.0
var ward_health := 0.0
var enemies: Array[Enemy] = []
var cooldowns: Dictionary = {}
var basic_cooldown := 0.0
var weapon_combat_left := 0.0
var _pending_weapon_sale := ""
var _quick_switch_request := 0
var _proficiency_ticket := 0
var _pending_proficiency := 0
var _quick_switch_scope := 0
var _quick_switch_slot := -1
var _quick_switch_weapon := ""
var _quick_inputs: Array[Dictionary] = []
var medicine_cooldown := 0.0
var held_prop: BoneAttachment3D
var practice_elapsed := 0.0
var practice: Practice
var _practice_before: Dictionary = {}
var _practice_stats: Dictionary = {}
var _practice_cast_id := ""
var _practice_cast_hits: Array[int] = []
var _practice_borrowed_tide := false
var _practice_rune_previews: Dictionary[String, String] = {}
var practice_city := ""
var fire_drill := false
var _online_practice_entry: Dictionary = {}
var _online_practice_anchor: Dictionary = {}
var _after_online_practice: Callable
var fire_interrupts := 0
var _fire_loan := false
var _fire_was_interrupted := false
var spells := SpellRuntime.new()
var _network_spell_fields: Dictionary[String, Node3D] = {}
var road_event := RoadEvent.new()
var shared_road_wolves: Dictionary[int, Enemy] = {}
var _road_shared := false
var _heard_road_bell := false
var ferry_side := 0
var ferry_elapsed := 0.0
var _ferry_serial := 0
var _ferry_passenger := 0
var _ferry_lane := 0
const Way := Data.Frontier.Huawu
var frontier_journey := preload("res://games/cultivation/cultivation_frontier_journey.gd").new(self)
var opening := preload("res://games/cultivation/cultivation_opening_journey.gd").new(self)
var revival := preload("res://games/cultivation/cultivation_revival_journey.gd").new(self)
var quest_interactions := preload("res://games/cultivation/cultivation_quest_interactions.gd").new(self)
var chapter_view: Node3D
var chapter_view_key := ""
var station_patrols := StationPatrols.new()
var wolf_clue_view: Node3D
var wolf_clue_key := ""
var wolf_medicine_rack: Node3D
var realm_guardian: Enemy
var frost_mechanics: FrostMechanics
var bell_mechanics: BellMechanics
var party: Party
var _party_notice := ""
var _ground_region := "青岚"
var coop: Coop
var wild: Wild
var _wild_effect := 0
var _wild_notice := 0
var _wild_dash_id := 0
var _wild_retreat_revision := 0
var _wild_actor_tag := 0
var coop_trial := false
var coop_teammates: Dictionary[int, PartyAvatar] = {}
var _coop_foes: Dictionary[int, Enemy] = {}
var _coop_local: Dictionary = {}
var _coop_return := Vector2.ZERO
var _coop_return_facing := 0.0
var _coop_frame_number := 0
var _coop_effect_number := 0
var _coop_notice_number := 0
var _coop_dash := false
var _coop_retreat_revision := 0
var _coop_rewarded := false
var settings: Settings
var sounds: GameSound

var map_loading_enabled := false

func _prepare_session() -> void:
	progress = Progress.new(Progress.path_for_profile(profile_path))
	if Data.Yunling.configure_seed(progress.world_seed):
		World.Houses._plans.clear()
	if not progress.path.is_empty() and not FileAccess.file_exists(progress.path):
		progress.save()
	health = progress.max_health()
	settings = Settings.new()
	settings.name = "CultivationSettings"
	if not profile_path.is_empty():
		settings.settings_path = profile_path.get_basename() + ".cultivation.settings.cfg"
	add_child(settings)
	sounds = GameSound.new()
	sounds.name = "CultivationAudio"
	add_child(sounds)
	jumped.connect(sounds.play_cue.bind("jump"))

func _attach_initial_world(world: Node3D) -> void:
	if not is_loading():
		await super._attach_initial_world(world)
		return
	landscape.defer_construction = true
	viewport.add_child(landscape)
	await landscape.build_world(loading_screen)

func _finish_session_setup() -> void:
	map_loading_enabled = is_loading()
	journal.dimmer.visibility_changed.connect(_on_page_visibility)
	var window := get_window()
	window.focus_entered.connect(_set_window_focused.bind(true))
	window.focus_exited.connect(_set_window_focused.bind(false))
	_window_focused = DisplayServer.get_name() == "headless" or window.has_focus()
	_held_alt_keys = _current_alt_mask()
	_update_game_mouse()
	settings.apply_viewport(viewport)
	camera.far = 505.0
	yaw = PI
	character.rotation.y = 0.0
	character.motion.follow_ground(player)
	character.enable_outdoor_fabric()
	revival.sync()
	frontier_journey.sync()
	_update_camera(1.0)
	_remember_journey_ground(true)
	_restore_journey()
	landscape.bind_explorer(player)
	_ground_region = Data.world_region_at(_location())
	if map_loading_enabled:
		landscape.prepare_camera_area(camera.global_position)

func _local_avatar_mask() -> int:
	return super._local_avatar_mask() | World.EXPLORER_LIGHT_MASK

func _process(delta: float) -> void:
	if is_loading():
		return
	_update_game_mouse()
	super._process(delta)
	_advance_journey_save(delta)
	_caption_clock += delta
	if _caption_clock >= .08 and is_instance_valid(player):
		_caption_clock = 0.0
		landscape.refresh_captions(player, _caption_actor, _caption_has_action, _combat_movement)
	if _network_jump_scope != 0 and _network_jump_scope != _combat_scope():
		_network_jump_scope = 0
		_network_jump_id = 0
	if _network_dash_scope != 0 and _network_dash_scope != _combat_scope():
		_network_dash_scope = 0
		_network_dash_id = 0
		if _network_dash_active:
			_cancel_directional_dash()
	if _quick_switch_request > 0 and _quick_switch_scope != _combat_scope():
		_clear_quick_switch()
	if not _quick_inputs.is_empty() and Time.get_ticks_msec() - int(_quick_inputs[0].time) > QUICK_INPUT_LIFETIME_MS:
		_quick_inputs.clear()

func _notification(what: int) -> void:
	if is_node_ready():
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
			_set_window_focused(false)
		elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
			_set_window_focused(true)
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] \
			and initial_content_built and not _journey_closing and not is_queued_for_deletion():
		_save_journey(false)

func _set_window_focused(focused: bool) -> void:
	if _window_focused == focused:
		return
	_window_focused = focused
	_held_alt_keys = _current_alt_mask() if focused else 0
	if not focused:
		_quick_inputs.clear()
		_stop_control_motion()
	_update_game_mouse()

func _exit_tree() -> void:
	if _game_mouse_locked:
		super._set_pointer_capture(false)
		_game_mouse_locked = false
	if initial_content_built and not _journey_closing and is_instance_valid(party) and is_instance_valid(player):
		_save_journey(progress.opening.active)
	super._exit_tree()

func _advance_journey_save(delta: float) -> void:
	if _journey_closing or progress.path.is_empty():
		return
	_journey_elapsed += delta
	if _journey_elapsed >= JOURNEY_SAVE_SECONDS:
		_journey_elapsed = fposmod(_journey_elapsed, JOURNEY_SAVE_SECONDS)
		_save_journey(false)

func _save_journey(force := true) -> Error:
	if progress.path.is_empty():
		return OK
	var changed := progress.set_journey_checkpoint(_capture_journey())
	if not (force or changed or _journey_write_pending):
		return OK
	if force:
		_journey_elapsed = 0.0
	var result := progress.save()
	if result != OK and not _journey_write_pending and journal.is_inside_tree():
		journal.notify("萝莉修仙传进度保存失败，稍后将重试")
	_journey_write_pending = result != OK
	return result

func _capture_journey() -> Dictionary:
	var origin := party.guest_checkpoint()
	var facing := yaw
	var point: Vector2
	if not origin.is_empty():
		point = origin.point
		facing = origin.facing
	elif frontier_journey.sailing:
		point = frontier_journey.departure
	elif ferry_side != 0:
		point = Journey.landing(ferry_side)
	elif in_trial:
		point = outside_realm
		facing = _outside_facing
	else:
		_remember_journey_ground()
		point = _journey_ground
	if not _is_journey_ground(point):
		point = _journey_ground
	if not point.is_finite():
		return {}
	var on_bridge := point == _journey_ground and _journey_on_chain_bridge
	if practice != null:
		return {"point": point, "bridge_deck": on_bridge, "facing": facing, "health": _practice_before.health, "qi": _practice_before.qi,
			"cooldowns": _practice_before.cooldowns.duplicate(), "basic_cooldown": _practice_before.basic,
			"medicine_cooldown": _practice_before.medicine, "jump_cooldown": _practice_before.jump,
			"recovery_left": _practice_before.recovery_left}
	return {"point": point, "bridge_deck": on_bridge, "facing": facing, "health": health, "qi": qi,
		"cooldowns": cooldowns.duplicate(), "basic_cooldown": basic_cooldown,
		"medicine_cooldown": medicine_cooldown, "jump_cooldown": jump_cooldown, "recovery_left": recovery_left}

func _restore_journey() -> void:
	var saved := progress.journey_checkpoint
	if saved.is_empty():
		return
	var point := landscape.house_checkpoint(saved.point)
	if not _is_journey_ground(point) and Data.Yunling.on_ground_chart(point, Data.MAP_LIMIT):
		var river := absf(point.y - Journey.river_center(point.x)) <= Journey.river_half_width(point.x) + 0.25
		var bank := Journey.dry_bank(point) if river else Vector2.INF
		point = bank if _is_journey_ground(bank) else _nearest_dry_land(point)
	if _is_journey_ground(point):
		var creek_deck := Way.deck_height(point,landscape.ground_height(point.x,point.y),INF,progress.huawu_stage==Way.Stage.OPEN)
		var layer := INF if saved.get("bridge_deck", false) or is_finite(creek_deck) else -INF
		var landing := _party_ground_landing(point, false, layer)
		if landing.is_finite():
			_ground_teleport(landing, saved.facing, layer)
	health = float(saved.health)
	qi = float(saved.qi)
	cooldowns = saved.cooldowns.duplicate()
	basic_cooldown = float(saved.basic_cooldown)
	medicine_cooldown = float(saved.medicine_cooldown)
	jump_cooldown = float(saved.jump_cooldown)
	recovery_left = float(saved.recovery_left)
	_refresh_hud()

func _is_journey_ground(point: Vector2) -> bool:
	if not Data.Yunling.on_ground_chart(point, Data.MAP_LIMIT):
		return false
	var ground := landscape.road_height_at(point.x, point.y)
	return ground >= Journey.water_level(point)

func _remember_journey_ground(known_landing := false) -> void:
	var point := _location()
	if _jump_left > 0.0 or _water_depth > 0.0 or not _is_journey_ground(point):
		return
	var surface := landscape.road_height_at(point.x, point.y, player.position.y)
	if known_landing or (player.is_on_floor() and absf(player.position.y - surface) <= 0.70):
		_journey_ground = point
		_journey_on_chain_bridge = absf(Data.Yunling.bridge_floor(point) - surface) < 0.05

func _create_world() -> Node3D:
	landscape = World.new()
	combat_feedback = CombatFeedback.new()
	combat_feedback.name = "CombatFeedback"
	landscape.add_child(combat_feedback)
	return landscape

func _load_realm_map(id: String) -> void:
	_cover_immediate_map_change(_realm_loading_title(id))
	_overworld_viewport = viewport
	_overworld_cursor = world_cursor
	_overworld_camera = Vector2(distance, pitch)
	var overworld_surface := viewport.get_parent() as SubViewportContainer
	var surface := SubViewportContainer.new()
	surface.name = "RealmViewportContainer"
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.stretch = true
	surface.gui_input.connect(_world_camera_input)
	add_child(surface)
	move_child(surface, overworld_surface.get_index())
	viewport = SubViewport.new()
	viewport.name = "RealmViewport"
	viewport.own_world_3d = true
	viewport.size = _overworld_viewport.size
	viewport.msaa_3d = _overworld_viewport.msaa_3d
	surface.add_child(viewport)
	world_cursor = GameCursor.add_viewport_surface(viewport, Control.CURSOR_CROSS)
	_realm_map = RealmScene.instantiate() as RealmMap
	_realm_map.realm_id = id
	viewport.add_child(_realm_map)
	overworld_surface.hide()
	landscape.set_process(false)
	_move_scene_actors(_realm_map)

func _unload_realm_map() -> void:
	if not is_instance_valid(_realm_map):
		return
	_cover_immediate_map_change("返回青岚岛")
	var surface := viewport.get_parent() as SubViewportContainer
	viewport = _overworld_viewport
	world_cursor = _overworld_cursor
	distance = _overworld_camera.x
	pitch = _overworld_camera.y
	landscape.set_process(true)
	_move_scene_actors(landscape)
	(viewport.get_parent() as SubViewportContainer).show()
	remove_child(surface)
	surface.queue_free()
	_realm_map = null
	_overworld_viewport = null
	_overworld_cursor = null

func _move_scene_actors(parent: Node3D) -> void:
	player.reparent(parent, false)
	camera.reparent(parent, false)
	camera.make_current()
	for mark in contact_marks:
		mark.hide()
		mark.reparent(parent, false)
	combat_feedback.reparent(parent, false)
	settings.apply_viewport(viewport)
	GameCursor.set_viewport_shape(world_cursor, Control.CURSOR_CROSS if _game_mouse_locked else Control.CURSOR_ARROW)

func _spawn_position() -> Vector3:
	return Vector3(START_POINT.x, landscape.road_height_at(START_POINT.x, START_POINT.y) + 0.28, START_POINT.y)

func _movement_limit() -> float:
	return Data.Frontier.BOUNDS.end.y + 2.0

func _hud() -> void:
	protection_view = ProtectionView.new()
	protection_view.name = "ProtectionView"
	player.add_child(protection_view)
	journal = Journal.new()
	journal.progress = progress
	journal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(journal)
	journal.setup(character_data.get("name", "旅人"), _exit)
	journal.refresh_quest_rewards()
	journal.setting_requested.connect(settings.set_option)
	journal.sound_preview_requested.connect(sounds.play_cue.bind("discover"))
	settings.changed.connect(_sync_settings)
	_sync_settings()
	journal.travel_requested.connect(_travel)
	journal.city_travel_requested.connect(_travel_city)
	journal.city_marker_requested.connect(_toggle_travel_marker)
	journal.point_marker_requested.connect(_set_point_marker)
	journal.marker_clear_requested.connect(_clear_travel_marker)
	journal.city_recall_requested.connect(_recall_city)
	journal.hearth_visit_requested.connect(quest_interactions.visit_hearth)
	journal.huawu_tracking_requested.connect(frontier_journey.toggle_tracking)
	journal.chapter_track_requested.connect(_toggle_chapter)
	journal.chapter_travel_requested.connect(_travel_to_chapter)
	journal.chapter_claim_requested.connect(_claim_chapter)
	journal.commission_accept_requested.connect(_accept_commission)
	journal.commission_track_requested.connect(_toggle_commission_tracking)
	journal.commission_travel_requested.connect(_travel_to_commission)
	journal.commission_claim_requested.connect(_claim_commission)
	journal.station_travel_requested.connect(_travel_station_contract)
	journal.realm_rule_requested.connect(_choose_realm)
	journal.realm_wish_requested.connect(_set_realm_wish)
	journal.realm_redeem_requested.connect(_redeem_realm_wish)
	journal.wardrobe_profile = Profile.validate(character_data)
	journal.wardrobe_apply_requested.connect(_apply_wardrobe)
	journal.wardrobe_save_requested.connect(_save_wardrobe)
	journal.wardrobe_effect_requested.connect(_set_wardrobe_effect)
	journal.loadout_requested.connect(_assign_loadout)
	journal.purchase_requested.connect(_purchase)
	journal.bulk_purchase_requested.connect(_purchase)
	journal.sale_requested.connect(_sell_weapon)
	_update_held_prop()
	wardrobe_view.bind(character, journal.wardrobe_profile)
	_sync_wardrobe()
	journal.slot_requested.connect(_assign)
	journal.proficiency_requested.connect(_change_skill_level)
	journal.star_form_requested.connect(_choose_star_form)
	journal.tide_rune_requested.connect(_choose_weapon_rune)
	journal.practice_borrow_requested.connect(_toggle_practice_tide)
	journal.practice_rune_requested.connect(_preview_practice_rune)
	journal.practice_rune_confirm_requested.connect(_confirm_practice_rune)
	journal.practice_mode_requested.connect(_set_practice_mode)
	journal.practice_weapon_requested.connect(_practice_borrow_weapon)
	journal.practice_skill_requested.connect(_practice_assign_skill)
	journal.practice_reset_requested.connect(_practice_action)
	journal.practice_exit_requested.connect(_leave_practice_panel)
	journal.practice_star_requested.connect(_practice_preview_star)
	journal.practice_star_confirm_requested.connect(_practice_confirm_star)
	journal.study_requested.connect(_study)
	journal.item_requested.connect(_use_item)
	journal.cast_requested.connect(_cast_hotbar_slot)
	journal.jump_requested.connect(_jump_from_hotbar)
	journal.guide_toggle_requested.connect(_toggle_guide)
	journal.section_opened.connect(_on_welcome_page)
	journal.herb_tracking_requested.connect(_toggle_herb_tracking)
	journal.herb_pause_requested.connect(_pause_spring_herb)
	journal.sect_visit_requested.connect(_visit_sect_teacher)
	journal.revival_tracking_requested.connect(revival.toggle_tracking)
	journal.opening_requested.connect(opening.ledger_action)
	journal.forge_requested.connect(_forge_weapon)
	journal.interaction_requested.connect(_interact)
	journal.weapon_requested.connect(_select_weapon)
	journal.medicine_requested.connect(_use_medicine_slot)
	landscape.sync_progress(progress.stage, progress.gathered)
	landscape.sync_pine(progress)
	road_event.reset(progress.road_rewarded)
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at)
	_moor_ferry(1)
	_update_travel_marker()
	station_patrols.setup(landscape, landscape.road_height_at, progress.station_book, _spawn_foe)
	station_patrols.refresh(_location())
	_setup_party()
	_refresh_hud()

func _sync_settings() -> void:
	journal.set_settings_state(settings.values, settings.can_change_display())

func _setup_party() -> void:
	var scope := Node.new()
	scope.name = "CultivationMultiplayer"
	add_child(scope)
	party = Party.new()
	party.name = "Party"
	scope.add_child(party)
	var config := "" if profile_path.is_empty() else profile_path.get_basename() + ".party.json"
	party.setup(landscape, _party_pose, _party_transfer_allowed, config, landscape.ferry_view,
		_ferry_landing_point, _party_ferry_boarding_allowed)
	party.ferry_departed.connect(_depart_ferry)
	party.ferry_arrived.connect(_shared_ferry_arrived)
	party.ferry_denied.connect(func(): journal.notify("请在渡口灯下站稳并脱离战斗，再按 F 登船"))
	party.city_gate_at = _city_gate_at
	party.city_landing = func(id: String): return _ground_landing_point(Data.city_gate_point(id))
	party.allow_city_travel = _party_can_city_travel
	party.city_arrived.connect(_city_travel_confirmed)
	party.city_travel_denied.connect(_city_travel_denied)
	party.medicine_used.connect(_settle_party_medicine)
	party.can_refund_proficiency = _party_can_refund_proficiency
	party.proficiency_applied.connect(_apply_room_proficiency)
	party.proficiency_resolved.connect(_proficiency_resolved)
	coop = Coop.new()
	coop.name = "CoopChannel"
	scope.add_child(coop)
	coop.setup(party, _party_pose)
	coop.entered.connect(_enter_coop_trial)
	coop.failed.connect(_settle_coop_failure)
	coop.frame_changed.connect(_sync_coop_trial)
	coop.room_runs_changed.connect(_sync_room_runs)
	coop.jump_resolved.connect(_refresh_jump_control.unbind(1))
	coop.weapon_switch_resolved.connect(_weapon_switch_resolved.bind(true))
	coop.defeat_rewarded.connect(_settle_coop_defeat)
	coop.reward_received.connect(_claim_coop_reward)
	coop.cache_claimed.connect(_settle_coop_cache)
	coop.notice.connect(journal.notify)
	wild = Wild.new()
	wild.name = "WildChannel"
	scope.add_child(wild)
	wild.setup(party, landscape.road_height_at, _on_wild_ground, _may_fight_wild, _combat_build,
		_world_motion_surface, _capture_protection, _station_patrol_surface, coop.has_assignment, _world_spell_sweep,
		landscape.water_depth_at)
	wild.frame_changed.connect(_sync_wild_frame)
	wild.jump_resolved.connect(_refresh_jump_control.unbind(1))
	wild.weapon_switch_resolved.connect(_weapon_switch_resolved.bind(false))
	wild.preparation_rejected.connect(_restore_wild_preparation)
	wild.sale_preparation_resolved.connect(_settle_weapon_sale)
	wild.camp_credit.connect(_receive_patrol_credit)
	wild.road_completed.connect(_complete_road)
	wild.practice_entered.connect(_online_practice_entered)
	wild.practice_exited.connect(_online_practice_exited)
	wild.practice_denied.connect(_online_practice_denied)
	party.state_changed.connect(_party_state_changed)
	party.guest_arrived.connect(_party_arrived)
	party.guest_returned.connect(_party_returned)
	journal.party_host_requested.connect(_host_party)
	journal.party_join_requested.connect(_join_party)
	journal.party_leave_requested.connect(party.leave_game)
	_sync_party_identity()
	journal.set_party_state(party.status())

func _party_pose() -> Dictionary:
	var retreat := _coop_retreat_revision if coop_trial else 0
	if not in_trial and is_instance_valid(wild) and wild.local_tag == _wild_actor_tag:
		retreat = _wild_retreat_revision
	return {"point": player.position, "facing": character.rotation.y, "view": yaw,
		"world": not in_trial and ferry_side == 0, "ferry": ferry_side, "retreat_revision": retreat,
		"journey_ground": _journey_ground}

func _sync_party_identity() -> void:
	if is_instance_valid(party):
		party.update_identity(character_data, progress.wardrobe_outfit(), progress.held_weapon(), progress.wardrobe_muted)

func _party_state_changed(info: Dictionary) -> void:
	var sharing: bool = info.mode in ["host", "guest"]
	var was_sharing := _road_shared
	if sharing:
		party.sync_proficiency(progress.rank_index(), progress.skill_levels)
	if sharing != _road_shared:
		var resume := _road_resume_snapshot() if info.mode == "host" else {}
		_road_shared = sharing
		_reset_road()
		if not resume.is_empty() and wild.resume_host_road(resume):
			road_event.apply_snapshot(resume)
			RoadView.sync(landscape.road_view, road_event, landscape.road_height_at)
	station_patrols.set_shared(sharing)
	if _on_wild_ground():
		station_patrols.refresh(_location())
	if info.mode == "offline":
		journal.set_city_travel_pending(false)
		_pending_proficiency = 0
		journal.set_proficiency_state(false, _can_refund_proficiency())
		var restore_host_practice := not _online_practice_anchor.is_empty() and not _journey_closing
		if restore_host_practice:
			_resume_online_practice(_online_practice_anchor)
		_clear_online_practice_transition()
		_clear_network_spell_fields()
		if coop_trial:
			_leave_trial()
		if was_sharing:
			_clear_protection()
		_ferry_serial = 0
		_wild_effect = 0
	journal.set_party_state(info)
	var detail := str(info.get("message", ""))
	if not detail.is_empty() and detail != _party_notice:
		journal.notify(detail)
	_party_notice = detail

func _host_party(port: int) -> void:
	if in_trial or ferry_side != 0:
		journal.notify("回到大地图后可开房")
		return
	party.host_game(port)

func _join_party(address: String) -> void:
	if in_trial or ferry_side != 0:
		journal.notify("回到大地图后可加入房间")
		return
	party.join_game(address)

func _party_arrived(point: Vector3, facing: float) -> void:
	_clear_realm()
	var landing := Vector2(point.x, point.z)
	_ground_teleport(_party_ground_landing(landing), facing + PI)
	_refresh_hud()

func _party_returned(point: Vector3, facing: float) -> void:
	if journal.active_page != "party":
		journal.close_page()
	_clear_realm()
	_clear_online_practice_transition()
	_teleport(point, facing)
	station_patrols.refresh(_location())
	_refresh_hud()

func _party_ground_landing(center: Vector2, allow_unsafe_fallback := true, reference_y := INF) -> Vector2:
	var space := landscape.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.29
	shape.height = 1.84
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = [player.get_rid()]
	for index in 9:
		var point := center if index == 0 else center + Vector2.RIGHT.rotated(float(index - 1) * TAU / 8.0) * 1.35
		if not _is_journey_ground(point):
			continue
		var ground := landscape.road_height_at(point.x, point.y, reference_y)
		query.transform.origin = Vector3(point.x, ground + 1.12, point.y)
		if space.intersect_shape(query, 1).is_empty():
			return point
	if not allow_unsafe_fallback:
		return Vector2.INF
	return _nearest_dry_land(center)

func _nearest_dry_land(origin: Vector2) -> Vector2:
	var center := Data.Yunling.clamp_ground(origin, Data.MAP_LIMIT)
	if _is_journey_ground(center):
		return center
	for radius: float in [1.6, 3.1, 5.0, 7.8, 11.5, 16.0, 23.0]:
		for bearing in 16:
			var candidate := center + Vector2.from_angle(float(bearing) * TAU / 16.0) * radius
			if _is_journey_ground(candidate):
				return candidate
	return START_POINT

func _party_transfer_allowed(point: Vector3) -> bool:
	var ground := landscape.road_height_at(point.x, point.z)
	if absf(point.y - ground) > 2.3:
		return false
	var flat := Vector2(point.x, point.z)
	for site: Dictionary in Data.atlas_sites().values():
		if flat.distance_squared_to(site.point) <= 3.8 * 3.8:
			return true
	for id: String in Data.Cities.SITES:
		if flat.distance_squared_to(Data.city_gate_point(id)) <= 3.2 * 3.2:
			return true
	if not Data.Cities.practice_city_at(flat, 2.1).is_empty():
		return true
	for camp: Dictionary in Data.Stations.CAMPS.values():
		if flat.distance_squared_to(camp.point) <= 4.9 * 4.9:
			return true
	var start := _spawn_position()
	for destination: Vector2 in [Vector2(start.x, start.z), Journey.FERRY_NORTH, Journey.FERRY_SOUTH, Journey.ROAD_START,
		Data.Commissions.HUNTER_POINT, Data.Commissions.WHEEL_POINT, Data.Commissions.PRINTS_POINT, Data.Commissions.DEN_POINT]:
		if flat.distance_squared_to(destination) <= 3.8 * 3.8:
			return true
	return false

func _exit() -> void:
	if _journey_closing:
		return
	_journey_closing = true
	_update_game_mouse()
	_save_journey()
	if is_instance_valid(party):
		party.leave_game(false)
	super._exit()

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(journal) or not _window_focused or _journey_closing:
		return
	if event is InputEventMouse:
		if event is InputEventMouseMotion and _sync_mouse_motion(event):
			get_viewport().set_input_as_handled()
			return
		if _game_mouse_locked:
			_game_mouse_input(event)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_ALT or event.keycode == KEY_ALT:
			if not event.echo:
				_update_alt_cursor(event)
			if journal.active_page.is_empty():
				get_viewport().set_input_as_handled()
			return
		if key == KEY_SPACE and not event.pressed:
			jump_held = false
		if not event.pressed or event.echo:
			return
		if journal.active_page == "help":
			if key in [KEY_ESCAPE, KEY_F1]:
				journal.close_page()
				get_viewport().set_input_as_handled()
				return
			if journal.help_search.has_focus():
				return
		var typing := journal.is_editing_wardrobe_name() or journal.is_editing_party_address() or (journal.active_page == "shop" and journal.shop_search.has_focus())
		if (typing or journal.is_editing_skill_search() or journal.is_editing_atlas_search()) and key != KEY_ESCAPE:
			return
		var slot := Data.SKILL_KEYS.find(key)
		var weapon_slot := Data.WEAPON_KEYS.find(key)
		var medicine_slot := Data.MEDICINE_KEYS.find(key)
		if journal.active_page == "dialogue" and key in [Data.INTERACT_KEY, KEY_ESCAPE]:
			journal.close_page()
		elif journal.active_page == "dialogue":
			return
		elif key == KEY_U and (active_realm == "practice" or fire_drill):
			jump_buffer = 0.0
			_refresh_hud()
			journal.open_page("practice")
		elif MENUS.has(key):
			jump_buffer = 0.0
			_refresh_hud()
			journal.open_page(MENUS[key])
		elif not journal.active_page.is_empty() and key == KEY_ESCAPE:
			journal.close_page()
		elif key == KEY_ESCAPE:
			jump_buffer = 0.0
			journal.open_page("settings")
		elif key == KEY_T and journal.active_page in ["", "city_travel", "map"]:
			_recall_city()
		elif journal.active_page == "skills" and slot >= 0:
			if not journal.prepare_skill_shortcut(slot):
				return
		elif not journal.active_page.is_empty():
			return
		elif (ferry_side != 0 or party.travel_pending or wild.practice_pending) and key != KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			return
		elif key == Data.INTERACT_KEY:
			_interact()
		elif key == KEY_SPACE:
			if _bell_held():
				journal.notify("钟牢中按 F 内震")
			elif _can_use_world_controls() and dash_left <= 0.0 and _jump_left <= 0.0 and not (wild.jump_pending or coop.jump_pending):
				jump_buffer = 0.12
		elif key == KEY_SHIFT:
			_begin_sprint_burst()
		elif key == KEY_J:
			_basic_attack()
		elif slot >= 0:
			_cast_slot(slot)
		elif weapon_slot >= 0:
			_select_weapon(weapon_slot)
		elif medicine_slot >= 0:
			_use_medicine_slot(medicine_slot)
		else:
			return
		get_viewport().set_input_as_handled()
		return

func _world_camera_input(_event: InputEvent) -> void:
	# Only the locked world handles mouse movement and attacks. The free pointer is for the UI.
	pass

func _current_alt_mask() -> int:
	return UNSPECIFIED_ALT if Input.is_physical_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_ALT) else 0

func _update_alt_cursor(event: InputEventKey) -> void:
	var side := 1 << event.location
	if event.pressed:
		_held_alt_keys |= side
	elif side == UNSPECIFIED_ALT:
		_held_alt_keys = 0
	else:
		_held_alt_keys &= ~(side | UNSPECIFIED_ALT)
	_update_game_mouse()

func _update_game_mouse() -> void:
	if not is_instance_valid(journal):
		return
	var locked := _window_focused and _held_alt_keys == 0 and journal.active_page.is_empty() \
		and not _journey_closing and not is_loading()
	var mode := _pointer_capture_mode() if locked else Input.MOUSE_MODE_VISIBLE
	if _game_mouse_locked != locked or Input.mouse_mode != mode:
		_game_mouse_locked = locked
		super._set_pointer_capture(locked)

func _sync_mouse_motion(event: InputEventMouseMotion) -> bool:
	# Actual movement reports the current modifiers even if Alt was released outside the window.
	if event.alt_pressed and _held_alt_keys == 0:
		_held_alt_keys = UNSPECIFIED_ALT
	elif not event.alt_pressed and (not event.screen_relative.is_zero_approx() or not event.relative.is_zero_approx()):
		_held_alt_keys = 0
	var was_captured := _game_mouse_locked and Input.mouse_mode == _pointer_capture_mode()
	_update_game_mouse()
	# The motion that restores capture was measured with a free pointer.
	return _game_mouse_locked and not was_captured and DisplayServer.get_name() != "headless"

func _loading_visibility_changed() -> void:
	if not is_loading():
		_held_alt_keys = _current_alt_mask()
	_update_game_mouse()

func _loading_landing_ready() -> bool:
	return super._loading_landing_ready() and (not coop_trial or not _coop_local.is_empty())

func _start_map_loading(title: String) -> LoadingScreen:
	var cover := LoadingScreen.new()
	cover.build(title, preload("res://assets/terrace/island-hero.png"))
	add_child(cover)
	loading_screen = cover
	_stop_control_motion()
	_loading_visibility_changed()
	return cover

func _load_map_transition(title: String, enter: Callable) -> void:
	if not map_loading_enabled or is_loading() or _journey_closing:
		enter.call()
		return
	var cover := _start_map_loading(title)
	await cover.stage(16, "正在准备前往目的地")
	await cover.stage(45, "正在布置目的地场景")
	if _journey_closing or is_queued_for_deletion():
		return
	enter.call()
	await _finish_map_loading(cover)

func _cover_immediate_map_change(title: String) -> void:
	if not map_loading_enabled or is_loading() or _journey_closing:
		return
	var cover := _start_map_loading(title)
	cover.update_progress(45, "正在布置目的地场景")
	_finish_map_loading.call_deferred(cover)

func _finish_map_loading(cover: LoadingScreen) -> void:
	if loading_screen != cover:
		return
	await cover.stage(83, "正在准备附近人物与场景")
	if coop_trial and _coop_local.is_empty():
		cover.update_progress(89, "正在同步同游秘境")
		var deadline := Time.get_ticks_msec() + 5000
		while coop_trial and _coop_local.is_empty() and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		if coop_trial and _coop_local.is_empty():
			_leave_trial(_outside_facing)
			journal.notify("同游秘境同步超时，已返回青岚岛")
	if not in_trial:
		landscape.prepare_camera_area(camera.global_position)
	await reveal_loaded_world()

func _realm_loading_title(id: String) -> String:
	if id==Data.Frontier.Waterworks.REALM: return Data.Frontier.Waterworks.TITLE
	return "进入%s" % str(Data.site(id).get("title", "秘境"))

func _on_page_visibility() -> void:
	if journal.dimmer.visible:
		_stop_control_motion()
		_quick_inputs.clear()
	_update_game_mouse()
	_refresh_jump_control()

func _stop_control_motion() -> void:
	_sprint_burst_left = 0.0
	jump_buffer = 0.0
	windup_left = 0.0
	jump_held = false
	if is_instance_valid(player):
		player.velocity.x = 0.0
		player.velocity.z = 0.0

func _game_mouse_input(event: InputEventMouse) -> void:
	if event is InputEventMouseMotion:
		_apply_mouse_look(_mouse_look.motion_from_event(event))
		return
	if not event is InputEventMouseButton:
		return
	if not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if _can_use_world_controls() and not _attack_bell_wall():
				_basic_attack()
		MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(2.7, distance - 0.4)
		MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(10.0, distance + 0.4)

func _apply_mouse_look(motion: Vector2) -> void:
	var sensitivity := LOOK_SENSITIVITY * float(settings.values.sensitivity) / 100.0
	var vertical := -motion.y if settings.values.invert_y else motion.y
	yaw = wrapf(yaw - motion.x * sensitivity, -PI, PI)
	pitch = clampf(pitch + vertical * sensitivity, -0.32, 1.10)

func _can_use_world_controls() -> bool:
	return not frontier_journey.sailing and not is_loading() and _window_focused and health > 0.0 and journal.active_page.is_empty() \
		and ferry_side == 0 and not party.travel_pending and not wild.practice_pending

func _can_sprint() -> bool:
	return _can_use_world_controls() and not _combat_movement and (practice != null or weapon_combat_left <= 0.0) and _water_depth <= 0.0 and not _bell_held() and dash_left <= 0.0 and _jump_left <= 0.0

func _uses_sprint_stamina() -> bool:
	return false

func _begin_sprint_burst() -> void:
	if not _can_sprint() or not player.is_on_floor() or _sprint_burst_cooldown > 0.0:
		return
	var axis := _movement_axis()
	_sprint_direction = super._movement_direction(Vector2.UP if axis.is_zero_approx() else axis, 0.0)
	_sprint_burst_left = SPRINT_BURST_SECONDS
	_sprint_burst_cooldown = SPRINT_BURST_COOLDOWN

func _movement_direction(axis: Vector2, delta: float) -> Vector3:
	if not _window_focused:
		return Vector3.ZERO
	return _sprint_direction if _sprint_burst_left > 0.0 else super._movement_direction(axis, delta)

func _movement_speed(running: bool) -> float:
	if _water_depth > 0.0:
		return WADE_SPEED
	if _sprint_burst_left > 0.0:
		return SPRINT_BURST_SPEED
	return RUN_SPEED if running else MOVE_SPEED

func _movement_acceleration(directed: bool) -> float:
	if not player.is_on_floor():
		return super._movement_acceleration(directed)
	if _sprint_burst_left > 0.0:
		return 52.0
	return 29.0 if directed else 34.0

func _jump_from_hotbar() -> void:
	_request_directional_jump(_camera_spell_target())

func _can_directional_jump() -> bool:
	return is_instance_valid(party) and not _swimming and health > 0.0 and journal.active_page.is_empty() \
		and ferry_side == 0 and not party.travel_pending and not wild.practice_pending and coop.pending == 0 and not _bell_held() \
		and dash_left <= 0.0 and not _coop_dash and _jump_left <= 0.0 and jump_cooldown <= 0.0 \
		and not wild.jump_pending and not coop.jump_pending \
		and player.is_on_floor()

func _refresh_jump_control() -> void:
	journal.set_jump_state(jump_cooldown, _can_directional_jump())

func _request_directional_jump(target: Vector3) -> void:
	if not target.is_finite() or not _can_directional_jump():
		return
	if coop_trial:
		coop.request_jump(target)
		_refresh_jump_control()
		return
	if _uses_wild_combat():
		wild.request_jump(target)
		_refresh_jump_control()
		return
	var probe := WalkRoute.Search.new(self)
	var route := DirectionalJump.plan(player.position, target, character.rotation.y, probe.open_point)
	if route.is_empty():
		return
	jump_cooldown = DirectionalJump.COOLDOWN
	_begin_directional_jump(route.origin, route.landing, route.facing, DirectionalJump.DURATION)
	_refresh_jump_control()

func _world_motion_surface() -> Callable:
	var probe := WalkRoute.Search.new(self, true)
	return func(point: Vector2) -> Vector3: return probe.open_point(point)

func _world_spell_sweep() -> Callable:
	return Data.WeaponArts.displacement_sweep(current_map.get_world_3d().direct_space_state,
		player.collision_mask, [player.get_rid()])

func _station_patrol_surface(point: Vector2) -> Vector3:
	if Data.Sect.GROUNDS.grow(0.65).has_point(point):
		return Vector3.INF
	var frame := Engine.get_physics_frames()
	if frame != _station_surface_frame:
		_station_surface_frame = frame
		_station_surface_probe = WalkRoute.Search.new(self, true)
	return _station_surface_probe.open_point(point)

func _begin_directional_jump(origin: Vector3, landing: Vector3, facing: float, remaining: float) -> void:
	_sprint_burst_left = 0.0
	_jump_origin = origin
	_jump_landing = landing
	_jump_facing = facing
	_jump_left = remaining
	player.velocity = Vector3.ZERO
	character.rotation.y = facing
	jumped.emit()
	_impact(origin, 0.42, Color("9ee6c2"))

func _advance_directional_jump(delta: float) -> void:
	var previous := player.position
	_jump_left = maxf(0.0, _jump_left - delta)
	player.position = DirectionalJump.sample(_jump_origin, _jump_landing, _jump_left)
	character.rotation.y = _jump_facing
	var motion := (player.position - previous) / delta
	character.animate(delta, 0.0, false, motion.y)
	_update_foot_contacts()
	_update_camera(delta)
	if _jump_left <= 0.0:
		_show_jump_landing(player.position)

func _show_jump_landing(point: Vector3) -> void:
	_impact(point, 0.48, Color("bde9bb"))
	if not in_trial:
		_remember_journey_ground(true)

func _sync_directional_jump(row: Dictionary, scope: int) -> void:
	jump_cooldown = float(row.get("jump_cooldown", jump_cooldown))
	var id := int(row.get("jump_id", 0))
	if id <= 0 or (scope < 0 and int(row.get("jump_scope", -1)) != party.teleport_revision()):
		return
	if _network_jump_scope != scope:
		_network_jump_scope = scope
		_network_jump_id = 0
	var new_jump := id > _network_jump_id
	_network_jump_id = maxi(_network_jump_id, id)
	if row.get("jump_cancelled", false) or health <= 0.0 or _bell_held():
		_jump_left = 0.0
		return
	var remaining := float(row.jump_left)
	if new_jump:
		_begin_directional_jump(row.jump_origin, row.jump_landing, float(row.jump_facing), remaining)
		player.position = DirectionalJump.sample(_jump_origin, _jump_landing, remaining)
	if remaining <= 0.0 and (new_jump or _jump_left > 0.0):
		_jump_left = 0.0
		player.position = row.jump_landing
		_show_jump_landing(player.position)

func _start_directional_dash(direction: Vector3, duration: float, speed: float) -> bool:
	if health <= 0.0 or _jump_left > 0.0 or _bell_held() or ferry_side != 0 or party.travel_pending:
		return false
	_sprint_burst_left = 0.0
	var probe := WalkRoute.Search.new(self)
	_directional_dash_surface = func(point: Vector2) -> Vector3: return probe.open_point(point)
	_directional_dash_active = true
	dash_direction = direction
	dash_left = duration
	dash_speed = speed
	player.velocity = Vector3.ZERO
	character.rotation.y = atan2(direction.x, direction.z)
	return true

func _start_legacy_dash(direction: Vector3, duration: float, speed: float) -> void:
	_sprint_burst_left = 0.0
	_cancel_directional_dash()
	dash_direction = direction
	dash_left = duration
	dash_speed = speed

func _advance_directional_dash(delta: float) -> bool:
	var before := player.position
	var elapsed := minf(delta, dash_left)
	var movement := DirectionalDash.step(before, dash_direction, dash_speed * elapsed, _directional_dash_surface)
	player.position = movement.point
	var moved := not player.position.is_equal_approx(before)
	if moved:
		DashView.show_step(current_map, before, player.position, Data.SKILLS.dash.color)
	dash_left = maxf(0.0, dash_left - elapsed)
	if movement.blocked or dash_left <= 0.000001:
		_cancel_directional_dash()
	return moved

func _cancel_directional_dash() -> void:
	_directional_dash_active = false
	_directional_dash_surface = Callable()
	_network_dash_active = false
	dash_left = 0.0

func _sync_directional_dash(row: Dictionary, scope: int) -> bool:
	if not row.get("dash_authoritative", false):
		if _network_dash_active:
			_cancel_directional_dash()
		return false
	if scope < 0 and int(row.get("dash_scope", -1)) != party.teleport_revision():
		return true
	if _network_dash_scope != scope:
		_network_dash_scope = scope
		_network_dash_id = 0
	var id := int(row.dash_id)
	if id <= _network_dash_id and not _network_dash_active:
		return true
	_network_dash_id = id
	if row.get("dash_cancelled", false) or health <= 0.0 or _bell_held():
		_cancel_directional_dash()
		return true
	var before := player.position
	_sprint_burst_left = 0.0
	player.position = row.dash_point
	player.velocity = Vector3.ZERO
	character.rotation.y = float(row.dash_facing)
	dash_direction = row.dash_direction
	dash_left = float(row.dash_left)
	dash_speed = float(row.dash_speed)
	_network_dash_active = dash_left > 0.0
	DashView.show_step(current_map, before, player.position, Data.SKILLS.dash.color)
	_update_camera(1.0 / 24.0)
	return true

func _can_order_bell() -> bool:
	return coop_trial and coop.run_id > 0 and bell_mechanics != null and bell_mechanics.held() and not _bell_held()

func _attack_bell_wall() -> bool:
	if not _can_order_bell() or not player.is_on_floor():
		return false
	for side in BellMechanics.FACES.size():
		var stance := bell_mechanics.face_stance(side)
		if not stance.is_finite() or not _at_bell_stance(player.position, stance):
			continue
		if basic_cooldown <= 0.0 and _quick_switch_request == 0:
			coop.strike_bell_face(side, bell_mechanics.bell_count)
		return true
	return false

func _at_bell_stance(point: Vector3, stance: Vector3) -> bool:
	var gap := Vector2(point.x - stance.x, point.z - stance.z)
	var from_center := Vector2(point.x - bell_mechanics.bell_center.x, point.z - bell_mechanics.bell_center.z)
	return gap.length_squared() <= BellMechanics.FACE_STANCE_REACH * BellMechanics.FACE_STANCE_REACH and from_center.length_squared() > BellMechanics.BELL_RADIUS * BellMechanics.BELL_RADIUS

func _combat_scope() -> int:
	if coop_trial:
		return coop.run_id
	return -wild.local_tag if wild.attached and _may_fight_wild() else 0

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	opening.tick(delta)
	revival.tick(delta)
	if frontier_journey.tick(delta):
		return
	_sprint_burst_cooldown = maxf(0.0, _sprint_burst_cooldown - delta)
	_sprint_burst_left = maxf(0.0, _sprint_burst_left - delta)
	_dodged_this_step = false
	weapon_combat_left = maxf(0.0, weapon_combat_left - delta)
	var engaged := _movement_in_combat()
	if engaged != _combat_movement:
		_combat_movement = engaged
		if engaged:
			_sprint_burst_left = 0.0
		journal.show_combat_movement(engaged)
	if journal.active_page == "bag":
		journal.weapon_preparation_locked = _weapon_preparation_locked()
	if ferry_side != 0:
		jump_cooldown = maxf(0.0, jump_cooldown - delta)
		_tick_recovery(delta)
		_ride_ferry(delta)
		return
	if party.travel_pending or wild.practice_pending or not journal.active_page.is_empty():
		return
	_update_water_state()
	var shared_wild := _uses_wild_combat()
	var combat_spells := spells
	if not shared_wild and not coop_trial:
		jump_cooldown = maxf(0.0, jump_cooldown - delta)
	var directional_step := _directional_dash_active or _network_dash_active
	var dodging := _network_dash_active
	if _directional_dash_active:
		dodging = _advance_directional_dash(delta)
	elif not _network_dash_active and dash_left > 0:
		var dash_step := minf(delta, dash_left)
		dash_left -= dash_step
		if player.move_and_collide(dash_direction * dash_speed * dash_step) != null:
			dash_left = 0
		else:
			dodging = true
	_dodged_this_step = dodging
	if not shared_wild:
		ward_left = maxf(0, ward_left - delta)
		if ward_left == 0:
			ward_health = 0
		if not coop_trial:
			combat_spells.tick_protection(self, delta)
	if _bell_held():
		_hold_bell_player(delta)
	elif _jump_left > 0.0:
		_advance_directional_jump(delta)
	elif directional_step or _coop_dash:
		character.animate(delta, 6.75)
		if directional_step:
			_update_foot_contacts()
		_update_camera(delta)
	elif _swimming:
		_move_swimmer(delta)
	else:
		var previous_phase: float = character.motion.phase
		super._physics_process(delta)
		if not in_trial and player.is_on_floor() and not dodging and not _swimming:
			if floori(previous_phase*2.0) != floori(character.motion.phase*2.0):
				sounds.bridge_footfall(player.position, character.motion.phase >= .5)
	if coop_trial:
		if player.position.y < Data.TRIAL.y - 0.65:
			_leave_trial()
		else:
			for foe: Enemy in enemies:
				foe.animate_replica(delta)
			_refresh_hud()
		return
	if not in_trial:
		_update_water_state()
		_limit_sea_travel()
		_update_water_wake(delta)
		if player.is_on_floor():
			_remember_journey_ground()
			_update_ground_region()
			_check_waypoint_arrival()
		_tick_road(delta)
		station_patrols.tick(delta, _location())
		station_patrols.animate_shared(delta)
		_register_nearby_station()
		if _listen_for_wolf():
			return
	if not in_trial:
		_refresh_frontier_camp()
	if not shared_wild:
		qi = minf(100.0, qi + 9.0 * delta)
		basic_cooldown = maxf(0.0, basic_cooldown - delta)
		medicine_cooldown = maxf(0.0, medicine_cooldown - delta)
		for id in cooldowns:
			cooldowns[id] = maxf(0.0, float(cooldowns[id]) - delta)
		_check_lotus()
		_tick_recovery(delta)
	if practice != null:
		practice.tick(delta)
	elif active_realm == "practice" and not enemies.is_empty():
		practice_elapsed += delta
		if practice_elapsed >= Data.PRACTICE_TIME:
			for target in enemies:
				target.queue_free()
			enemies.clear()
			journal.notify("练功时间到。可以从舆图重新进入。")
	if in_trial and player.global_position.y < Data.TRIAL.y - 0.65:
		_leave_trial()
		if wild.practice_pending:
			return
	_tick_realm_mechanics(delta, dodging)
	for enemy in enemies.duplicate():
		if enemy not in enemies:
			continue
		if fire_drill and health <= 0.0 and enemy == realm_guardian:
			continue
		if enemy == realm_guardian and ((frost_mechanics != null and frost_mechanics.active) or \
			(bell_mechanics != null and bell_mechanics.guard_paused())):
			continue
		if enemy.encounter=="archive":
			if journal.active_page.is_empty(): enemy.step(delta,self,frontier_journey.water)
			continue
		if enemy == pine_courier:
			if enemy.flee(delta, Data.TRIAL + Data.PINE_ESCAPE, PINE_COURIER_SPEED):
				_escape_pine_courier()
		else:
			if practice == null and active_realm != "practice":
				enemy.raise_level(progress.rank_index() + 1)
			if enemy.encounter in ["road", "chapter", "frontier"]:
				enemy.position.y = landscape.road_height_at(enemy.position.x, enemy.position.z)
			var before: Vector3 = enemy.position
			enemy.tick(delta, player.global_position)
			if frost_mechanics != null and frost_mechanics.blocks_walk(enemy.global_position):
				enemy.position = before
	for enemy in station_patrols.enemies.duplicate():
		if enemy in station_patrols.enemies:
			enemy.raise_level(progress.rank_index() + 1)
			enemy.tick(delta, player.global_position)
	if not shared_wild and health > 0.0 and combat_spells == spells:
		combat_spells.tick_effects(self, delta)
	_refresh_hud()

func _location() -> Vector2:
	return Vector2(player.position.x, player.position.z)

func _update_ground_region() -> void:
	var frontier := _frontier_here()
	if not frontier.is_empty():
		if _ground_region != frontier.id:
			_ground_region = frontier.id
			journal.notify("%s  ·  %s  Lv.%d" % [frontier.province, frontier.title, frontier.level])
		return
	var region := Data.world_region_at(_location(), _ground_region, REGION_CROSSING_MARGIN)
	if region.is_empty() or region == _ground_region:
		return
	_ground_region = region
	journal.notify("进入%s · %s" % [region, Data.WORLD_REGIONS[region]])

func _tick_recovery(delta: float) -> void:
	health = Recovery.heal(health, _effective_max_health(), recovery_left, delta)
	recovery_left = Recovery.remaining(recovery_left, delta)

func _near(point: Vector2, radius := 2.5) -> bool:
	return _location().distance_to(point) <= radius

func _city_origin() -> String:
	if in_trial or ferry_side != 0:
		return ""
	return _city_gate_at(player.position)

func _city_gate_at(point: Vector3) -> String:
	var id := Data.nearest_city(Vector2(point.x, point.z), Data.CITY_GATE_RADIUS)
	if id.is_empty():
		return ""
	var gate := landscape.city_gates[id]
	return id if absf(point.y - gate.position.y) < 1.25 else ""

func _city_practice_origin() -> String:
	var id := Data.Cities.practice_city_at(_location())
	if id.is_empty():
		return ""
	var table: Node3D = landscape.city_practice[id]
	return id if absf(player.position.y - table.position.y) < 1.15 else ""

func _travel_city(origin_id: String, destination_id: String) -> void:
	if not Data.Cities.SITES.has(destination_id) or _wait_for_travel():
		return
	if _defer_until_online_practice_exit(_travel_city.bind(origin_id, destination_id)):
		return
	if not origin_id.is_empty():
		if origin_id != _city_origin():
			journal.notify("到传送阵台旁再选择跨城传送")
			return
		if origin_id == destination_id:
			return
		if party.mode in ["host", "guest"]:
			_request_room_city_travel(origin_id, destination_id)
			return
	_city_travel_confirmed(origin_id, destination_id, false)

func _recall_city() -> void:
	if not _online_practice_entry.is_empty() and _defer_until_online_practice_exit(_recall_city):
		return
	if party.city_travel_pending:
		journal.notify("正在等待房主确认传送")
		return
	if in_trial or ferry_side != 0 or party.ferry_pending:
		journal.notify("请先离开秘境或等灯船靠岸，再回最近主城")
		return
	if party.mode in ["host", "guest"]:
		_request_room_city_travel("", "")
		return
	_city_travel_confirmed("", Data.nearest_city(_location()), true)

func _request_room_city_travel(origin: String, destination: String) -> void:
	if coop.pending > 0 or wild.practice_pending:
		journal.notify("请等当前进入请求处理完成")
		return
	if not party.request_city_travel(origin, destination):
		journal.notify("暂时无法提交传送，请重试")
	elif party.city_travel_pending:
		_refresh_jump_control()
		journal.set_city_travel_pending(true)
		journal.notify("正在等待房主确认传送")

func _party_can_city_travel(id: int) -> bool:
	return not coop.has_assignment(id) and (id != 1 or (not in_trial and ferry_side == 0 and coop.pending == 0 and not wild.practice_pending))

func _city_travel_confirmed(origin: String, destination: String, returning: bool) -> void:
	var title: String = Data.site(destination).get("title", "主城")
	_load_map_transition("前往%s" % title, _apply_city_travel.bind(origin, destination, returning))

func _apply_city_travel(origin: String, destination: String, returning: bool) -> void:
	if not origin.is_empty():
		CityView.flash(landscape.city_gates[origin])
	_arrive_at_city(destination, returning)
	if returning and progress.wish_outfits.get("waist", "") == "star_bells" and "star_bells" not in progress.wardrobe_muted:
		WardrobeEffects.play_chime(self)

func _city_travel_denied(detail: String) -> void:
	journal.set_city_travel_pending(false)
	_refresh_jump_control()
	journal.notify(detail)

func _arrive_at_city(id: String, choose_destination := false) -> void:
	journal.close_page()
	journal.set_city_travel_pending(false)
	_clear_realm()
	_ground_teleport(Data.city_gate_point(id), 0.0)
	if choose_destination:
		# Settle on the gate before the chooser suspends the regular movement step.
		var ground_snap := player.floor_snap_length
		player.floor_snap_length = maxf(ground_snap, 0.45)
		player.move_and_slide()
		player.apply_floor_snap()
		player.floor_snap_length = ground_snap
		player.reset_physics_interpolation()
		_update_camera(1.0)
	landscape.prepare_waypoint(id)
	CityView.flash(landscape.city_gates[id])
	sounds.play_cue("return_bell")
	_refresh_hud()
	journal.notify("已抵达%s传送阵" % Data.atlas_sites()[id].title)
	if choose_destination:
		journal.open_city_travel(id)

func _update_travel_marker() -> void:
	journal.tracked_site = progress.marker_position()

func _toggle_travel_marker(id: String) -> void:
	if id.is_empty() or progress.travel_marker == id:
		_clear_travel_marker()
		return
	if progress.set_travel_marker(id):
		_publish_waypoint("已设路标 · %s" % Data.site(id).title)

func _set_point_marker(point: Vector2) -> void:
	if point.is_finite() and progress.set_travel_marker("", point, journal.point_layer(point)):
		_publish_waypoint("已设置自定路标")
	elif journal.active_page == "map":
		journal.refresh_page(false)

func _clear_travel_marker() -> void:
	if progress.set_travel_marker(""):
		_publish_waypoint("已清除路标")

func _check_waypoint_arrival() -> void:
	var point := progress.marker_position()
	if in_trial or not point.is_finite() or not _near(point, WAYPOINT_ARRIVAL_RADIUS):
		return
	if not progress.travel_marker_layer.is_empty():
		var levels := landscape.atlas_levels(point)
		var target := levels.y if progress.travel_marker_layer == "deck" else levels.x
		if absf(player.position.y-target) > minf(2.2,maxf(.65,(levels.y-levels.x)*.45)):
			return
	if _jump_left <= 0.0:
		progress.set_travel_marker("")
		_publish_waypoint("已抵达路标", false)

func _publish_waypoint(message: String, play_cue := true) -> void:
	_update_travel_marker()
	_update_waypoint_navigation()
	if play_cue:
		sounds.play_cue("mark")
	_save_journey()
	journal.refresh_page()
	journal.notify(message)

func _update_waypoint_navigation() -> void:
	var offset := Vector2.INF
	var caption := "自定路标"
	if not in_trial and ferry_side == 0 and journal.tracked_site.is_finite():
		offset = (journal.tracked_site - _location()).rotated(yaw)
		if not progress.travel_marker_layer.is_empty():
			caption += " · 桥面" if progress.travel_marker_layer == "deck" else " · 谷底"
		if not progress.travel_marker.is_empty():
			caption = str(Data.site(progress.travel_marker).title)
	journal.update_waypoint_navigation(caption, offset)

func _update_water_state() -> void:
	if in_trial or ferry_side != 0:
		return
	var point := player.position
	var bed := landscape.ground_height(point.x, point.z)
	var here := _location()
	var shore := absf(bed - Journey.water_level(here)) < 3.0 if here.y < -100.0 else Journey.is_water_bank(here)
	if here.distance_squared_to(Data.Frontier.Waterworks.POND)<150: shore=true
	player.floor_max_angle = SHORE_CLIMB_ANGLE if shore else _dry_floor_angle
	_water_depth = Journey.water_depth_at_height(point, bed, _swimming)
	var afloat := _water_depth > Journey.SHALLOW_LIMIT - (0.16 if _swimming else 0.0)
	if afloat == _swimming:
		return
	_swimming = afloat
	player.floor_snap_length = 0.0 if _swimming else _dry_floor_snap
	if _swimming:
		_cancel_directional_dash()
		_jump_left = 0.0
		_sprint_burst_left = 0.0
		jump_buffer = 0.0
		windup_left = 0.0
		edge_grace = 0.0
		character.clear_combat_pose()
		for mark in contact_marks:
			mark.hide()

func _move_swimmer(delta: float) -> void:
	var direction := _movement_direction(_movement_axis(), delta)
	var bank := player.position + direction * 0.85
	var bank_height := landscape.ground_height(bank.x, bank.z) + 0.15
	var level := Journey.water_level(_location())
	var surface := clampf(bank_height, level - Journey.SWIM_DRAFT, level - 0.18)
	var drift := Vector2(player.velocity.x, player.velocity.z)
	drift = drift.move_toward(Vector2(direction.x, direction.z) * SWIM_SPEED, 12.0 * delta)
	player.velocity = Vector3(drift.x, clampf((surface - player.position.y) * 8.5, -3.8, 4.4), drift.y)
	player.move_and_slide()
	var speed := drift.length()
	if speed > 0.12:
		var heading := atan2(drift.x, drift.y)
		character.rotation.y = lerp_angle(character.rotation.y, heading, 1.0 - exp(-12.0 * delta))
	character.animate_swim(delta, speed, _water_depth)
	_update_camera(delta)

var _orbit_query := PhysicsShapeQueryParameters3D.new()
var _orbit_length := -1.0
var _orbit_heading := 0.0
var _orbit_pitch := 0.0
var _window_fov := -1.0

func _update_camera(delta: float) -> void:
	if frontier_journey and frontier_journey.water.observing:
		if _window_fov<0: _window_fov=camera.fov
		frontier_journey.water.frame_view()
		return
	if frontier_journey and frontier_journey.watching_bridge:
		var window = landscape.frontier_view.market_rooms.get("inn")
		if not in_trial and is_instance_valid(window) and window.is_inside_tree() and frontier_journey.action()=="window":
			if _window_fov<0: _window_fov=camera.fov
			camera.fov=43.0
			camera.global_position=window.to_global(Vector3(5.00,4.98,1.40))
			camera.rotation=Vector3(-pitch,yaw,0)
			return
		frontier_journey.watching_bridge=false
	if _window_fov>=0:
		camera.fov=_window_fov
		_window_fov=-1.0
		_orbit_length=-1.0
	if first_person:
		super._update_camera(delta)
		return
	if _orbit_query.shape==null:
		var sphere := SphereShape3D.new()
		sphere.radius=.21
		_orbit_query.shape=sphere
		_orbit_query.collision_mask=1
		_orbit_query.exclude=[player.get_rid()]
	var snap := delta>=.8 or _orbit_length<0
	var turn := 1.0 if snap else 1.0-exp(-16*delta)
	_orbit_heading=lerp_angle(_orbit_heading,yaw,turn)
	_orbit_pitch=lerpf(_orbit_pitch,pitch,turn)
	var target := player.global_position+Vector3.UP*1.40*Profile.height_factor(character_data)
	var axis := Vector3(sin(_orbit_heading)*cos(_orbit_pitch),sin(_orbit_pitch),cos(_orbit_heading)*cos(_orbit_pitch))
	_orbit_query.transform=Transform3D(Basis.IDENTITY,target)
	_orbit_query.motion=axis*distance
	var sweep := player.get_world_3d().direct_space_state.cast_motion(_orbit_query)
	var safe := distance if sweep[0]>=1 else maxf(.13,distance*sweep[0]-.06)
	var clearance := maxf(.13,safe-.18) if safe<distance else safe
	if snap: _orbit_length=clearance
	else:
		var damping := 19.0 if clearance<_orbit_length else 4.5
		_orbit_length=minf(safe,lerpf(_orbit_length,clearance,1.0-exp(-delta*damping)))
	camera.global_position=target+axis*_orbit_length
	camera.look_at(target)
	if not _swimming:
		return
	var surface := Journey.water_level(_location())
	if camera.position.y < surface + 0.38:
		camera.position.y = surface + 0.38
		camera.look_at(player.position + Vector3.UP * 1.42)

func _limit_sea_travel() -> void:
	var here := _location()
	var edge := Data.Yunling.clamp_travel(here, Journey.SWIM_LIMIT)
	if here != edge:
		player.position.x = edge.x
		player.position.z = edge.y
		if not is_equal_approx(here.x, edge.x):
			player.velocity.x = 0.0
		if not is_equal_approx(here.y, edge.y):
			player.velocity.z = 0.0
		if not _swim_boundary_notice:
			_swim_boundary_notice = true
			journal.notify("外海水流太急，无法继续远游")
	elif here == Data.Yunling.clamp_travel(here, Journey.SWIM_LIMIT, 1.5):
		_swim_boundary_notice = false

func _update_water_wake(delta: float) -> void:
	_wake_left = maxf(0.0, _wake_left - delta)
	if _water_depth <= 0.0 or _wake_left > 0.0:
		return
	var motion := player.get_real_velocity()
	var moving := Vector2(motion.x, motion.z).length_squared() > 0.24
	if moving or _swimming:
		_wake_left = (0.28 if _swimming else 0.24) if moving else 0.67
		WaterView.pulse(landscape, player.position, Vector3(sin(character.rotation.y), 0, cos(character.rotation.y)), _swimming)

func _go_to_journey_landmark(spot: Vector2) -> void:
	if _wait_for_travel():
		return
	if _defer_until_online_practice_exit(_go_to_journey_landmark.bind(spot)):
		return
	_load_map_transition("前往目的地", _arrive_at_journey_landmark.bind(spot))

func _arrive_at_journey_landmark(spot: Vector2) -> void:
	journal.close_page()
	if road_event.phase in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		_reset_road()
	_ground_teleport(spot, 0.0)
	_refresh_hud()

func _hear_ferry_story() -> void:
	progress.ferry_story_heard = true
	_commit()
	journal.show_dialogue("渡人 · 温澄", "船头的铜铃是我师父挂的。雾里看不见岸，就等一声回铃再摇桨。两岸的灯一直亮着，想过水就到灯下按 F。")

func _board_ferry(side: int) -> void:
	if party.travel_pending:
		return
	if side not in [-1, 1] or Journey.ferry_side(_location()) != side or not _local_ferry_boarding_allowed():
		journal.notify("先站稳并脱离战斗，再登灯船")
		return
	if party.mode in ["host", "guest"]:
		if party.mode == "guest":
			journal.notify("正在等待房主确认登船")
		party.board_ferry(side)
		return
	_depart_ferry(side, 0, 0)

func _local_ferry_boarding_allowed() -> bool:
	return ferry_side == 0 and not in_trial and coop.pending == 0 and not wild.practice_pending \
		and health > 0.0 and _jump_left <= 0.0 and not wild.jump_pending and dash_left <= 0.0 and player.is_on_floor() \
		and recovery_left <= 0.0 and weapon_combat_left <= 0.0 and enemies.is_empty()

func _party_ferry_boarding_allowed(id: int, point: Vector3) -> bool:
	if coop.has_assignment(id):
		return false
	if id == 1:
		return _local_ferry_boarding_allowed() and wild.ferry_boarding_allowed(id)
	var bank := WalkRoute.Search.new(self, true).ground(Vector2(point.x, point.z))
	return bank.is_finite() and absf(point.y - bank.y) <= Data.WeaponArts.AIRBORNE_CLEARANCE \
		and wild.ferry_boarding_allowed(id)

func _depart_ferry(side: int, lane: int, serial: int) -> void:
	_reset_road()
	station_patrols.clear()
	spells.clear()
	_clear_network_spell_fields()
	ferry_side = side
	ferry_elapsed = 0.0
	_ferry_serial = serial
	_ferry_lane = lane
	_ferry_passenger = party.multiplayer.get_unique_id() if serial != 0 else 0
	var launch := FerryView.set_passenger(landscape.ferry_view, _ferry_passenger, side, 0.0, true, lane)
	_teleport(launch.deck, float(launch.facing) + PI)
	sounds.play_cue("ferry")
	journal.notify("灯船离岸")
	_refresh_hud()

func _ride_ferry(delta: float) -> void:
	var predicted := minf(Journey.FERRY_SECONDS, ferry_elapsed + delta)
	if _ferry_serial > 0:
		var ride: Dictionary = party.ferry_rides.get(_ferry_passenger, {})
		var confirmed := float(ride.elapsed) if int(ride.get("serial", 0)) == _ferry_serial else 0.0
		predicted = clampf(predicted, confirmed, confirmed + 0.24)
	ferry_elapsed = minf(Journey.FERRY_SECONDS, maxf(ferry_elapsed, predicted))
	var frame := FerryView.set_passenger(landscape.ferry_view, _ferry_passenger, ferry_side, ferry_elapsed, true, _ferry_lane)
	player.position = frame.deck
	character.animate(delta)
	_update_camera(delta)
	if _ferry_serial == 0 and ferry_elapsed >= Journey.FERRY_SECONDS:
		_finish_ferry(-ferry_side)
	_refresh_hud()

func _shared_ferry_arrived(shore: int, serial: int) -> void:
	if serial == _ferry_serial and shore == -ferry_side and ferry_side != 0:
		_finish_ferry(shore)
		_refresh_hud()

func _finish_ferry(shore: int) -> void:
	FerryView.clear_passenger(landscape.ferry_view, _ferry_passenger, shore)
	ferry_side = 0
	ferry_elapsed = Journey.FERRY_SECONDS
	_ferry_serial = 0
	_ground_teleport(Journey.landing(shore), yaw)
	journal.notify("灯船已靠岸")

func _ferry_landing_point(side: int) -> Vector3:
	return _ground_landing_point(Journey.landing(side))

func _wait_for_travel() -> bool:
	if party.city_travel_pending:
		journal.notify("正在等待房主确认传送")
		return true
	if _ferry_serial == 0 and not party.ferry_pending:
		return false
	journal.notify("等灯船靠岸后可继续传送")
	return true

func _moor_ferry(side: int) -> void:
	var berth := FerryView.berth(side)
	var direction := berth.direction_to(FerryView.berth(-side))
	FerryView.move_boat(landscape.ferry_view, Vector3(berth.x, Journey.WATER_Y, berth.y), direction, false)

func _cancel_ferry() -> void:
	if ferry_side != 0:
		FerryView.clear_passenger(landscape.ferry_view, _ferry_passenger, ferry_side)
		ferry_side = 0
		ferry_elapsed = 0.0
		_ferry_serial = 0

func _road_activity() -> String:
	if in_trial or ferry_side != 0:
		return ""
	match road_event.phase:
		RoadEvent.Phase.WAITING:
			if _near(Journey.ROAD_START, 14.0):
				return "西桥急铃 · 可护送药车或调查拖痕"
		RoadEvent.Phase.ESCORT:
			if road_event.time_left > 0.0:
				return "西桥急铃 · 余 %d 秒，击退 %d 只妖狼" % [ceili(road_event.time_left), _road_wolf_count()]
			return "西桥急铃 · 跟紧药车，护送过桥"
		RoadEvent.Phase.TRACK:
			return "西桥急铃 · 循拖痕找到引妖符" if _road_wolf_count() > 0 else "西桥急铃 · 靠近引妖符按 F 收掉"
	return ""

func _interact_road(action: String) -> void:
	if _road_shared:
		wild.interact_road(action)
		return
	match action:
		"escort":
			road_event.start(action)
			journal.notify("跟紧药车。遇到狼群，先击退它们再过桥。")
		"track":
			road_event.start(action)
			_spawn_road_wolf(RoadEvent.TRACK_WOLF)
			journal.notify("沿拖痕去南岸草坡，击退守符妖狼后按 F 收掉引妖符。")
		"dispel":
			if enemies.is_empty():
				_complete_road()
			else:
				journal.notify("妖狼还在守着引妖符")
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at)
	_refresh_hud()

func _tick_road(delta: float) -> void:
	_listen_for_road_bell()
	if _road_shared:
		for wolf: Enemy in shared_road_wolves.values():
			wolf.animate_replica(delta)
		return
	if road_event.phase not in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		return
	match road_event.tick(delta, _location(), not enemies.is_empty()):
		"ambush":
			for spot: Vector2 in RoadEvent.AMBUSH_WOLVES:
				_spawn_road_wolf(spot)
			sounds.play_cue("road_bell")
			journal.notify("妖狼拦住药车。%d 秒内击退它们。" % Journey.ROAD_SECONDS)
		"timeout":
			_reset_road()
			journal.notify("药车退回南岸。回到西桥可以再试。")
		"abandon":
			_reset_road()
			journal.notify("已离开药商附近，回到西桥可重新选择。")
		"complete":
			_complete_road()
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at, delta)

func _listen_for_road_bell() -> void:
	if in_trial or ferry_side != 0 or party.travel_pending or not journal.active_page.is_empty():
		return
	var distance := _location().distance_squared_to(Journey.ROAD_START)
	if distance > ROAD_BELL_RESET_RADIUS * ROAD_BELL_RESET_RADIUS:
		_heard_road_bell = false
	elif not _heard_road_bell and not progress.road_rewarded and road_event.phase == RoadEvent.Phase.WAITING \
			and _jump_left <= 0.0 and player.is_on_floor() and distance <= ROAD_BELL_RADIUS * ROAD_BELL_RADIUS:
		_heard_road_bell = true
		sounds.play_cue("road_bell")

func _spawn_road_wolf(spot: Vector2) -> void:
	var center := Vector3(spot.x, landscape.road_height_at(spot.x, spot.y), spot.y)
	_spawn_foe(RoadEvent.WOLF_SPEC, center)

func _road_wolf_count() -> int:
	if _road_shared:
		return shared_road_wolves.size()
	var count := 0
	for foe: Enemy in enemies:
		if foe.encounter == "road":
			count += 1
	return count

func _road_resume_snapshot() -> Dictionary:
	if road_event.phase not in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		return {}
	var resume := road_event.snapshot()
	var wolves: Array[Dictionary] = []
	for wolf: Enemy in enemies:
		if wolf.encounter == "road" and wolf.health > 0:
			wolves.append({"point": wolf.position, "center": wolf.center, "health": wolf.health})
	resume["wolves"] = wolves
	return resume

func _sync_road_frame(state: Dictionary) -> void:
	if state.is_empty():
		return
	if not progress.road_rewarded:
		if int(state.phase) == RoadEvent.Phase.DONE:
			return
		if road_event.time_left <= 0.0 and float(state.time_left) > 0.0:
			sounds.play_cue("road_bell")
		road_event.apply_snapshot(state)
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at, Wild.UPDATE_INTERVAL)
	var seen: Array[int] = []
	if not progress.road_rewarded:
		for row: Dictionary in state.wolves:
			var id := int(row.id)
			var first := not shared_road_wolves.has(id)
			if first:
				var wolf := Enemy.new()
				wolf.configure_encounter(RoadEvent.WOLF_SPEC, row.get("center", row.point))
				landscape.add_child(wolf)
				shared_road_wolves[id] = wolf
			shared_road_wolves[id].set_meta("pursuit_key", id)
			shared_road_wolves[id].apply_replica(row, first)
			seen.append(id)
	for id: int in shared_road_wolves.keys():
		if id not in seen:
			_remove_view(shared_road_wolves[id])
			shared_road_wolves.erase(id)

func _reset_road() -> void:
	if _road_shared:
		wild.reset_road()
	for wolf: Enemy in shared_road_wolves.values():
		_remove_view(wolf)
	shared_road_wolves.clear()
	road_event.reset(progress.road_rewarded)
	for enemy in enemies.duplicate():
		if enemy.encounter == "road":
			enemies.erase(enemy)
			_remove_view(enemy)
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at)

func _complete_road() -> void:
	if progress.road_rewarded:
		return
	var previous_max := progress.max_health()
	progress.road_rewarded = true
	progress.spirit_stones += Journey.ROAD_STONES
	progress.xp += Journey.ROAD_XP
	health += progress.max_health() - previous_max
	road_event.reset(true)
	RoadView.sync(landscape.road_view, road_event, landscape.road_height_at)
	sounds.play_cue("treasure")
	_commit()
	journal.notify("西桥急铃已完成，获得 %d 枚灵石与 %d 点修为" % [Journey.ROAD_STONES, Journey.ROAD_XP])

func _nearest_herb() -> int:
	for i in Data.HERBS.size():
		if i not in progress.gathered and _near(Data.HERBS[i], 2.05):
			return i
	return -1

func _destination() -> Vector2:
	if not in_trial and progress.huawu_stage in range(Way.Stage.CART,Way.Stage.OPEN):
		if progress.huawu_tracked:
			return Way.TARGETS[progress.huawu_stage]
		if frontier_journey.on_route() and progress.commission_book.tracked.is_empty() and progress.chapter_book.tracked.is_empty():
			return Vector2.INF
	if ferry_side != 0:
		return Journey.landing(-ferry_side)
	match road_event.phase:
		RoadEvent.Phase.ESCORT:
			return road_event.cart
		RoadEvent.Phase.TRACK:
			return Journey.ROAD_SIGIL
	var herb := progress.tracked_herb_point()
	if not in_trial and herb.is_finite():
		return herb
	var commission := progress.commission_book.tracked
	if not commission.is_empty():
		return progress.commission_destination(commission)
	var chapter_step := progress.chapter_book.current()
	if not chapter_step.is_empty():
		return _chapter_point(chapter_step)
	var station := _station_destination()
	if not in_trial and station != Vector2.INF:
		return station
	if not in_trial and progress.opening.tracked:
		return progress.opening.next_step().point
	if not in_trial and progress.revival.tracked:
		return progress.revival.next_step().point
	if progress.guide_active():
		return Data.Sect.RECEPTION
	if progress.tailoring in [Data.Sect.Tailoring.ACCEPTED, Data.Sect.Tailoring.FITTED]:
		return Data.Sect.TAILOR
	if progress.stage == Data.Quest.ARRIVAL:
		return Vector2.INF
	match progress.stage:
		Data.Quest.ARRIVAL, Data.Quest.REPORT, Data.Quest.RETURN:
			return Data.GUIDE
		Data.Quest.DEWDROPS:
			var next := Vector2.INF
			for i in Data.HERBS.size():
				if i not in progress.gathered and _location().distance_squared_to(Data.HERBS[i]) < _location().distance_squared_to(next):
					next = Data.HERBS[i]
			return next
		Data.Quest.TRIAL:
			return Data.CORE_SITES.trial.point if active_realm == "trial" else Data.GATE
	return Vector2.INF

func _area() -> String:
	if ferry_side != 0:
		return "回钟渡 · 灯船"
	if in_trial:
		if frontier_journey.water.inside(): return Data.Frontier.Waterworks.TITLE
		if not practice_city.is_empty():
			return _practice_city_title()
		if active_realm == Data.PINE_PRACTICE:
			return "松岫试法台"
		if Data.CORE_SITES.has(active_realm):
			return Data.CORE_SITES[active_realm].title
		return Data.site(active_realm).title
	var here := _location()
	var frontier := _frontier_here()
	if not frontier.is_empty():
		return "%s · %s Lv.%d" % [frontier.province, frontier.title, frontier.level]
	if absf(player.position.y - Data.Yunling.bridge_floor(here)) < 2.0:
		return Data.Yunling.BRIDGE_TITLE
	if Journey.in_spring_pool(here):
		return "映泉潭"
	if Data.Sect.GROUNDS.has_point(here):
		return "萝莉宗"
	if here.y < -90.0 and Data.Yunling.floor_at(here) > -6.75:
		if _water_depth > 0.0:
			return "听瀑潭" if here.distance_squared_to(Vector2(8, -177)) < 26.0 * 26.0 else "云岭外海"
		return Data.Yunling.area_name(here)
	if _water_depth > 0.0:
		if Journey.lake_distance(_location()) < 1.17:
			return "云汀湖"
		if Journey.coast_distance(_location()) > -5.0:
			return "青岚外海"
		return "岛中河道"
	var shore := Journey.ferry_side(_location())
	if shore != 0:
		return "回钟渡 · 南岸" if shore > 0 else "回钟渡 · 北岸"
	if _near(Journey.ROAD_AMBUSH, 5.5) or _near(Journey.ROAD_SIGIL, 3.0):
		return "回钟渡 · 西桥"
	var region := landscape.region_at(_location())
	if not region.is_empty():
		return region
	if _near(Data.GATE, 7.0):
		return "照脉门"
	if _near(Data.HERBS[1], 10.0):
		return "药雾坡"
	return _ground_region + "野外"

func _near_yunling_stele() -> String:
	if _location().y > -100.0:
		return ""
	for id: String in Data.Yunling.SITES:
		var site: Vector2 = Data.Yunling.SITES[id].point
		if _near(site, 2.85) and absf(player.position.y - landscape.road_height_at(site.x, site.y)) < 1.8:
			return id
	return ""

func _read_yunling_stele(id: String) -> void:
	var actions: Array[Dictionary] = []
	_add_station_choices(id, actions)
	var site: Dictionary = Data.Yunling.SITES[id]
	journal.show_dialogue(site.title + " · 山碑", site.description, actions)

var _caption_actor := ""
var _caption_clock := 0.0
var _caption_has_action := false

func _actor_prompt(id: String, words: String) -> String:
	_caption_actor = id
	return OS.get_keycode_string(Data.INTERACT_KEY) + "  " + words

func _prompt() -> String:
	_caption_actor = ""
	var prefix := OS.get_keycode_string(Data.INTERACT_KEY) + "  "
	var opening_action := opening.action()
	if not opening_action.is_empty():
		if opening.Book.NOVICES.has(opening_action): return _actor_prompt("opening_"+opening_action,opening.caption(opening_action))
		return prefix+opening.caption(opening_action)
	var sect_action := revival.action()
	if not sect_action.is_empty():
		if revival.Book.DISCIPLES.has(sect_action): return _actor_prompt("revival_"+sect_action,revival.caption(sect_action))
		return prefix+revival.caption(sect_action)
	var local_action := frontier_journey.action()
	if not local_action.is_empty():
		return prefix + frontier_journey.caption(local_action)
	if frontier_journey.water.inside(): return ""
	var action := _frontier_action(_frontier_here())
	if not action.is_empty():
		return prefix + action
	if ferry_side != 0:
		return ""
	if in_trial:
		if _bell_held():
			return prefix + "内震  %d / 2" % bell_mechanics.inner_hits
		if _near_coop_bell():
			return prefix + "敲击钟壁"
		match _pine_interaction():
			"rescue":
				return prefix + "营救顾燧"
			"cargo":
				return prefix + "追截劫货"
			"cache":
				return prefix + "开启押运箱"
		if _can_claim_oath():
			return prefix + "开匣并带队返程" if coop_trial else prefix + "开匣返程"
		if _near_trial_chest():
			return prefix + "查看封印 · 余敌 %d" % enemies.size()
		var exit_label := "离开试法台" if not practice_city.is_empty() else "归山阵"
		return prefix + exit_label if _near(_return_site(), 2.25) else ""
	if quest_interactions.hearing() and quest_interactions.at(quest_interactions.Scenery.BELL,2.0):
		return prefix+"辨认渡口钟声"
	var hearth := quest_interactions.hearth_prompt()
	if not hearth.is_empty():
		if quest_interactions.at(quest_interactions.Scenery.HEARTH + Vector2(2.7,1.7),1.75):
			return _actor_prompt("kiln_apprentice", hearth)
		return prefix+hearth
	if _can_pick_spring_herb():
		return prefix + "采摘凝露穗"
	if _near(Data.Sect.PHARMACIST):
		return _actor_prompt("sect_pharmacist", "与药师青蘅交谈")
	if _water_depth > 0.0:
		return "%s · 水深 %.1f 米" % ["游泳" if _swimming else "涉水", _water_depth]
	if _near(Data.Sect.RECEPTION):
		return _actor_prompt("sect_host", "与桃枝交谈")
	if _near(Data.Sect.TAILOR):
		return _actor_prompt("sect_tailor", "与绮罗交谈")
	if not _near_yunling_stele().is_empty():
		return prefix + "查看云岭山碑"
	if not _city_origin().is_empty():
		return prefix + "开启九城传送"
	if not _city_practice_origin().is_empty():
		return prefix + "进入试法台"
	var chapter_action := _chapter_interaction()
	if not chapter_action.is_empty():
		return prefix + chapter_action
	var wolf_action := _wolf_action()
	if not wolf_action.is_empty():
		if _wolf_near(Data.Commissions.HUNTER_POINT):
			return _actor_prompt("wolf_hunter",wolf_action)
		return prefix + wolf_action
	var realm_gate := _near_realm_gate()
	if not realm_gate.is_empty():
		return prefix + Data.site(realm_gate).title + "入口"
	match road_event.action(_location()):
		"escort":
			return prefix + "护送药车"
		"track":
			return prefix + "查看草间拖痕"
		"dispel":
			return prefix + "查看引妖符" if _road_wolf_count() > 0 else prefix + "收掉引妖符"
	var shore := Journey.ferry_side(_location())
	if shore != 0:
		return prefix + ("乘灯船去北岸" if shore > 0 else "乘灯船回南岸")
	if _near(Data.GUIDE):
		return _actor_prompt("guide", "与许照交谈")
	if _near(Data.GATE):
		return prefix + "进入照脉秘境"
	var actor := landscape.nearest_actor(_location())
	if actor == "pine_master":
		return _actor_prompt(landscape.CampView.CAPTIVE_ID, ("联系顾燧" if landscape.pine_master_is_projection() else "与顾燧交谈"))
	if actor == "pine_scout":
		return _actor_prompt("pine_scout", "与林雁回交谈")
	if not actor.is_empty():
		return _actor_prompt(actor, "与%s交谈" % Data.GROUND_ACTORS[actor].actor)
	if _nearest_herb() >= 0:
		return prefix + "采集青露草"
	return ""

func _refresh_hud() -> void:
	quest_interactions.sync_world()
	if is_instance_valid(landscape.spring_herb):
		landscape.spring_herb.visible = progress.spring_herb == Data.Sect.Herb.SEARCH and not progress.herb_paused
	var tested_weapon := _effective_weapon()
	_sync_room_runs()
	_refresh_jump_control()
	journal.weapon_preparation_locked = _weapon_preparation_locked()
	journal.set_proficiency_state(_pending_proficiency > 0,
		not in_trial and health > 0.0 and recovery_left <= 0.0 and not journal.weapon_preparation_locked)
	journal.shop_ground_access = _can_trade_in_world()
	journal.shop_near_pine = _at_pine_merchant()
	journal.shop_sale_pending = not _pending_weapon_sale.is_empty()
	journal.in_rune_practice = active_realm == "practice"
	journal.practice_rune_weapon = tested_weapon if journal.in_rune_practice and Data.Equipment.accepts_tide_rune(tested_weapon) else ""
	journal.practice_rune = _tide_rune() if journal.in_rune_practice else ""
	journal.practice_weapon_borrowed = practice != null or _practice_borrowed_tide
	journal.set_practice_state(_practice_state())
	_sync_chapter_view()
	_sync_wolf_view()
	var objective := progress.guide_objective()
	var activity := "宗门入门"
	if not progress.guide_active():
		if progress.tailoring in [Data.Sect.Tailoring.ACCEPTED, Data.Sect.Tailoring.FITTED]:
			activity = "装扮任务"
			objective = progress.tailoring_objective()
		elif progress.stage > Data.Quest.ARRIVAL and not progress.skill_task_complete():
			activity = "技能任务"
			objective = progress.skill_objective()
		else:
			activity = "自由探索"
			objective = "按 L 查看技能任务与装扮任务"
	if fire_drill:
		activity = "火印演练"
		objective = _fire_practice_objective()
	elif practice != null:
		activity = "自由试法"
		objective = "本轮 %d 次出手 · %d 命中 · %d 伤害" % [
			int(_practice_stats.get("casts", 0)), int(_practice_stats.get("hits", 0)), roundi(float(_practice_stats.get("damage", 0.0)))]
	elif active_realm == "practice":
		activity = "练功计时"
		if not enemies.is_empty():
			objective = "剩余 %d 靶 · %.1f 秒" % [enemies.size(), maxf(0, Data.PRACTICE_TIME - practice_elapsed)]
		else:
			objective = "计时结束 · 从舆图可再练" if practice_elapsed >= Data.PRACTICE_TIME else "三靶全破 · %.2f 秒" % practice_elapsed
		if progress.practice_best_ms > 0:
			objective += " · 最快 %.2f 秒" % (progress.practice_best_ms / 1000.0)
		objective += "   U 试法台"
	elif in_trial:
		activity = "同游秘境" if coop_trial else "秘境挑战"
		objective = "剩余 %d 只" % enemies.size() if not enemies.is_empty() else "挑战完成 · 从归山阵离开"
		if is_instance_valid(oath_chest):
			objective = "靠近宝匣按 F 结算并返回出发处"
		if frost_mechanics != null:
			if frost_mechanics.exposed > 0.0:
				objective = "趁守灵失衡集中出手"
			elif frost_mechanics.windup_left > 0.0:
				objective = "向侧面躲开蓝色扑击路径"
			elif progress.count(Data.FROST_TROPHY) == 0 and not enemies.is_empty():
				objective += " · 踏雪无痕%s" % ("仍可达成" if frost_mechanics.clean else "未达成")
		elif _bell_held():
			objective = "钟牢 · %d / 2 次内震 · %d 秒" % [bell_mechanics.inner_hits, ceili(bell_mechanics.bell_left)]
		elif _can_order_bell():
			objective = "队友困在钟牢 · 走近裂面按 F 或左键" if bell_mechanics.bell_marked else "队友困在钟牢 · 走近钟壁按左键"
		elif bell_mechanics != null and bell_mechanics.bell_warning > 0.0:
			objective = "钟牢将成 · 准备按 F 内震"
		elif active_realm == Data.PINE_CAMP:
			activity = "山寨行动"
			objective = _pine_status(objective)
		elif active_realm == Data.PINE_PRACTICE:
			activity = "火印演练"
			if pine_ward:
				objective = "替命符可挡一次火印 · " + objective
		if is_instance_valid(realm_guardian) and realm_guardian.rite_phase > 0 and realm_guardian.windup > 0.0:
			objective = "离开地面预警标出的区域"
	if not in_trial and ferry_side == 0 and road_event.phase not in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		var tracked_chapter := progress.chapter_book.tracked
		var tracked_commission := progress.commission_book.tracked
		if progress.tracked_herb_point().is_finite():
			activity = "溪畔凝露"
			objective = Data.Sect.herb_directions(_location()) if progress.spring_herb == Data.Sect.Herb.SEARCH else "回萝莉宗，向青蘅交药"
		elif not tracked_commission.is_empty():
			activity = Data.Commissions.JOBS[tracked_commission].title
			var facts := progress.commission_facts()
			var target := progress.commission_book.current(tracked_commission, facts)
			objective = "委托完成 · 按 L 领取报酬" if target.is_empty() else str(target.label)
			if not target.is_empty() and target.goal > 1:
				objective += "  %d / %d" % [progress.commission_book.count(tracked_commission, target, facts), target.goal]
		elif not tracked_chapter.is_empty():
			activity = Data.Chapters.CHAPTERS[tracked_chapter].title
			var step := progress.chapter_book.current()
			objective = "本章完成 · 按 L 结卷" if step.is_empty() else str(step.label)
			if quest_interactions.hearing():
				objective = "到温澄身后的旧钟旁辨认两岸钟声"
			elif quest_interactions.beacon(step):
				objective = quest_interactions.Scenery.LAMP_LABELS[progress.chapter_book.step_count("echo_02")]
			if not step.is_empty() and Data.Chapters.goal(step) > 1:
				objective += "  %d / %d" % [progress.chapter_book.step_count(tracked_chapter), Data.Chapters.goal(step)]
		elif not progress.station_book.bounty_station.is_empty():
			activity = "驿站巡猎"
			objective = _bounty_hint()
		elif not progress.station_book.delivery_target.is_empty():
			activity = "驿路传书"
			objective = _delivery_hint()
	if ferry_side != 0:
		activity = "回钟夜航"
		var shore := "北岸" if ferry_side > 0 else "南岸"
		objective = "驶向%s · %.1f 秒" % [shore, maxf(0, Journey.FERRY_SECONDS - ferry_elapsed)]
	if progress.huawu_stage in range(Way.Stage.CART,Way.Stage.OPEN) and ((progress.huawu_tracked and not in_trial) or frontier_journey.on_route()):
		activity = "花溪修桥"
		objective = Way.DIRECTIONS[progress.huawu_stage]
	var destination := _destination()
	if not in_trial and ferry_side==0 and progress.revival.tracked:
		var step := progress.revival.next_step()
		if destination==step.point:
			activity="中兴萝莉宗"
			objective=step.text
	if destination != Vector2.INF and not in_trial and ferry_side == 0 and road_event.phase not in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		objective += "  ·  %d 米" % roundi(_location().distance_to(destination))
	journal.player_map = outside_realm if in_trial else _location()
	journal.surface_reader = landscape.atlas_levels
	journal.player_elevation = landscape.road_height_at(outside_realm.x,outside_realm.y) if in_trial else player.position.y
	journal.target_map = destination
	journal.realm_wishes_locked = in_trial
	journal.station_target_map = _station_destination()
	_update_waypoint_navigation()
	journal.city_origin = _city_origin()
	journal.road_activity = _road_activity()
	var area := _area()
	journal.set_realm_map({"title": area, "player": _location(), "facing": character.rotation.y, "exit": _return_site(),
		"guardian": _realm_chart_point(realm_guardian), "reward": _realm_chart_point(oath_chest)} if in_trial else {})
	if frontier_journey.water.inside():
		activity=Data.Frontier.Waterworks.TITLE
		objective="图纸已取，可从原门离开" if progress.water_stage>=Data.Frontier.Waterworks.Stage.PLAN else ("沿白色水位线取图纸" if progress.archive_open else "打开泄水口 · 检修木道或碎岩兽")
	if not in_trial and progress.opening.tracked and destination==progress.opening.next_step().point:
		activity="重开山门"
		objective=progress.opening.next_step().text
	if revival.defending:
		activity = "北界兽潮" if revival.incursion else "北界试阵 · "+str(revival.Book.WAVES[revival.round_index])
		objective = revival.status()
	var interaction := _prompt()
	_caption_has_action = interaction.begins_with(OS.get_keycode_string(Data.INTERACT_KEY) + "  ")
	journal.update_readings(character_data.get("name", "旅人"), area, objective, interaction, health, qi, cooldowns, activity)
	_update_live_map(area, destination)
	journal.boss_hud.update_boss(_boss_hud_state())
	journal.update_oath_status(_oath_status())
	journal.update_loadout(medicine_cooldown, oath_id == "sealed")
	_sync_protection_view()

static func _realm_chart_point(node: Node3D) -> Vector2:
	return Vector2(node.position.x, node.position.z) if is_instance_valid(node) else Vector2.INF

func _update_live_map(area: String, destination: Vector2) -> void:
	journal.minimap.visible = not in_trial
	if in_trial:
		return
	var peers: Array[Vector2] = []
	if is_instance_valid(party):
		for remote: PartyAvatar in party.remotes.values():
			if is_instance_valid(remote) and remote.is_visible_in_tree():
				peers.append(Vector2(remote.global_position.x, remote.global_position.z))
	var waypoint := progress.marker_position()
	if not waypoint.is_finite() or ferry_side != 0 or progress.tracked_herb_point().is_finite():
		waypoint = destination
	journal.minimap.set_region(area)
	journal.minimap.update_travel(_location(), character.rotation.y, waypoint, peers)

func _boss_hud_state() -> Dictionary:
	if not in_trial or (active_realm not in Data.REALM_REWARD_ORDER and not active_realm.begins_with(Data.Frontier.PREFIX)) or not is_instance_valid(realm_guardian):
		return {}
	var state := realm_guardian.boss_status()
	if state.is_empty():
		return state
	if frost_mechanics != null:
		if frost_mechanics.windup_left > 0.0:
			state["cast"] = "寒魄扑击"
			state["cast_left"] = frost_mechanics.windup_left
			state["cast_total"] = FrostMechanics.LUNGES[frost_mechanics.phase - 1].windup
		elif frost_mechanics.exposed > 0.0:
			state["detail"] = "破柱失衡 · %.1f 秒内承伤提高 50%%" % frost_mechanics.exposed
	elif bell_mechanics != null:
		if bell_mechanics.bell_warning > 0.0:
			state["cast"] = "钟牢"
			state["cast_left"] = bell_mechanics.bell_warning
			state["cast_total"] = BellMechanics.WARNING_TIME
		elif bell_mechanics.bell_left > 0.0:
			state["detail"] = "钟牢未解 · %d 秒" % ceili(bell_mechanics.bell_left)
	return state

func _sync_protection_view() -> void:
	if health <= 0.0 or ferry_side != 0 or party.travel_pending:
		_show_protection(0.0, 0.0, 0.0)
		return
	var row: Dictionary
	if coop_trial:
		row = _coop_local
	elif wild.attached and _may_fight_wild():
		row = wild.frame.get("actor", {})
		if int(row.get("combat_pose_scope", -1)) != party.teleport_revision():
			row = {}
	else:
		_show_protection(ward_health, ward_left, spells.guard_left)
		return
	_show_protection(float(row.get("ward_health", 0.0)), float(row.get("ward_left", 0.0)),
		float(row.get("guard_left", 0.0)))

func _show_protection(points: float, seconds: float, guard_seconds: float) -> void:
	protection_view.sync(points, seconds, guard_seconds)
	journal.set_protection(points, seconds, guard_seconds)

func _capture_protection() -> Dictionary:
	var state := spells.protection_state()
	state["ward_health"] = ward_health
	state["ward_left"] = ward_left
	return state

func _restore_protection(state: Dictionary) -> void:
	ward_health = float(state.get("ward_health", 0.0))
	ward_left = float(state.get("ward_left", 0.0))
	spells.restore_protection(state)

func _clear_protection() -> void:
	ward_health = 0.0
	ward_left = 0.0
	spells.clear_protection()
	if is_instance_valid(protection_view) and is_instance_valid(journal):
		_show_protection(0.0, 0.0, 0.0)

func _commit() -> void:
	revival.sync()
	frontier_journey.sync()
	landscape.sync_progress(progress.stage, progress.gathered)
	landscape.sync_pine(progress)
	_refresh_hud()
	journal.refresh_quest_rewards()
	journal.refresh_page()
	_sync_party_identity()
	party.sync_proficiency(progress.rank_index(), progress.skill_levels)
	if _quick_switch_request == 0:
		if coop_trial:
			coop.update_loadout(_combat_build())
		elif is_instance_valid(wild) and _online_practice_anchor.is_empty() and not wild.practice_pending:
			wild.update_loadout()
	_save_journey()

func _interact() -> void:
	var opening_action := opening.action()
	if not opening_action.is_empty():
		opening.show(opening_action)
		return
	var sect_action := revival.action()
	if not sect_action.is_empty():
		revival.show(sect_action)
		return
	if frontier_journey.sailing:
		return
	var local_action := frontier_journey.action()
	if not local_action.is_empty():
		frontier_journey.use(local_action)
		return
	if frontier_journey.water.inside(): return
	var frontier := _frontier_here()
	if not party.travel_pending and not _frontier_action(frontier).is_empty():
		match int(frontier.kind):
			0:
				health = _effective_max_health()
				qi = 100
				_commit()
				var hint := "村东两盏六角庭灯之间贴着修桥告示，西侧染缸旁种着绯蓼。" if frontier.id==Way.VILLAGE else "东侧山道通往兽群出没的林地。"
				journal.show_dialogue(frontier.title, "已在村驿歇脚，气血与灵力恢复。"+hint)
			1:
				journal.open_page("shop")
			_:
				_replace_trial(frontier.id)
		return
	if ferry_side != 0 or _swimming or party.travel_pending or wild.practice_pending:
		return
	if in_trial:
		if _bell_held():
			if coop_trial:
				coop.interact("bell")
				return
			var notice := bell_mechanics.inside_press()
			if not notice.is_empty():
				journal.notify(notice)
			_refresh_hud()
			return
		var pine_action := _pine_interaction()
		if coop_trial:
			if _near_coop_bell():
				coop.interact("bell_strike")
			elif not pine_action.is_empty():
				coop.interact(pine_action)
			elif _near_trial_chest():
				_claim_trial_chest()
			elif _near(_return_site(), 2.25):
				_load_map_transition("返回青岚岛", _leave_trial)
			return
		if pine_action == "cache":
			_pay_pine_cache()
			_commit()
			journal.notify("押运箱已开启，追回 %d 枚灵石" % PINE_CACHE_STONES)
		elif not pine_action.is_empty():
			_start_pine_route(pine_action)
		elif _near_trial_chest():
			_claim_trial_chest()
		elif _near(_return_site(), 2.25):
			_load_map_transition("返回青岚岛", _leave_trial)
		return
	if quest_interactions.hearing() and quest_interactions.at(quest_interactions.Scenery.BELL,2.0):
		quest_interactions.open_bell()
		return
	if not quest_interactions.hearth_prompt().is_empty():
		quest_interactions.hearth_dialogue()
		return
	if _can_pick_spring_herb():
		progress.spring_herb = Data.Sect.Herb.GATHERED
		sounds.play_cue("discover")
		_commit()
		journal.notify("已采得凝露穗 · 返回萝莉宗交给青蘅")
		return
	if _near(Data.Sect.PHARMACIST):
		_talk_to_pharmacist()
		return
	if _near(Data.Sect.RECEPTION):
		_welcome_disciple()
		return
	if _near(Data.Sect.TAILOR):
		_talk_to_tailor()
		return
	var stele := _near_yunling_stele()
	if not stele.is_empty():
		_read_yunling_stele(stele)
		return
	var city_id := _city_origin()
	if not city_id.is_empty():
		jump_buffer = 0.0
		journal.open_city_travel(city_id)
		return
	var practice_id := _city_practice_origin()
	if not practice_id.is_empty():
		_enter_city_practice(practice_id)
		return
	if not _chapter_interaction().is_empty():
		_interact_chapter()
		return
	if not _wolf_action().is_empty():
		_interact_wolf()
		return
	var realm_gate := _near_realm_gate()
	if not realm_gate.is_empty():
		_open_realm_gate(realm_gate)
		return
	var road_action := road_event.action(_location())
	if not road_action.is_empty():
		_interact_road(road_action)
		return
	var shore := Journey.ferry_side(_location())
	if shore != 0:
		_board_ferry(shore)
		return
	if _near(Data.GUIDE):
		_talk_to_guide()
		return
	if _near(Data.GATE):
		_load_map_transition(_realm_loading_title("trial"), _enter_trial)
		return
	var actor := landscape.nearest_actor(_location())
	if not actor.is_empty():
		_talk_to_region(actor)
		return
	var herb := _nearest_herb()
	if herb < 0:
		return
	progress.gathered.append(herb)
	sounds.play_cue("discover")
	progress.adjust("dew", 1)
	progress.xp += 3
	if progress.stage == Data.Quest.DEWDROPS and progress.gathered.size() == Data.HERBS.size():
		progress.stage = Data.Quest.REPORT
	journal.notify("采得青露草  %d / 3" % progress.gathered.size())
	_commit()

func _talk_to_region(site: String) -> void:
	if Data.Waypoints.SITES.has(site):
		_talk_to_waypoint(site)
		return
	if site == "pine_scout":
		journal.show_dialogue("探路人 · 林雁回", "北牢关着符师顾燧，南侧货车装的是松岫镇的药材。靠近其中一处按 F 选一路，再对付狼王。想试封药或护灯，可以从挑战页选。", [
			{"label": "进入松岫劫营", "action": _choose_realm.bind(Data.PINE_CAMP, "")},
			{"label": "松岫劫营祈愿", "action": _open_realm_gate.bind(Data.PINE_CAMP)},
			{"label": "查看秘境挑战", "action": journal.open_page.bind("challenges")},
		])
		return
	if site == "pine_master":
		var projected := landscape.pine_master_is_projection()
		var speaker := "顾燧 · 传讯" if projected else "符师 · 顾燧"
		var message := "我还困在劫营北牢，这道符能把我的话送回镇上。" if projected else "我已回到松岫镇，多谢你打开北牢。"
		message += "狼王的火印会锁住起手时你站的位置。等预警出现，在灵狼身边用回风罡打断。我可以借你一张替命符，在本次练习中挡一次火印。"
		journal.show_dialogue(speaker, message, [
			{"label": "带替命符演练", "action": _use_service.bind(site, "pine_demo")},
			{"label": "带替命符实战对练", "action": _use_service.bind(site, "pine_practice")},
		])
		return
	var region: Dictionary = Data.Regions.SITES[site]
	var station_visited := progress.station_book.visit(site)
	if site not in progress.regions_seen:
		progress.regions_seen.append(site)
		var previous_rank := progress.max_health()
		progress.xp += 12
		health += progress.max_health() - previous_rank
		_commit()
	elif station_visited:
		_commit()
	var actions: Array[Dictionary] = []
	var description := Services.describe(progress, site)
	var options := Services.actions(progress, site)
	match site:
		"archive":
			description = "请拓下这面古碑的题记。首次拓印可得修为，拓本留在背包中。"
		"tea":
			description = "山茶刚沏好。歇一歇可以回满气血、灵力和体力。"
			options.append({"label": "休息整顿", "id": "rest"})
		"steppe":
			description = "练功场有三座木靶。六十秒内全破即可留下用时记录。"
			options.append({"label": "进入练功场", "id": "practice"})
	for option in options:
		actions.append({"label": option.label, "action": _use_service.bind(site, option.id)})
	if site == "forge":
		actions.append({"label":"翻阅《暖炉引息》抄本","action":quest_interactions.borrow_primer})
		if not quest_interactions.furnace_art().is_empty():
			actions.append({"label":"学徒的试炉场","action":quest_interactions.hearth_dialogue})
	if Data.TEACHERS.has(site):
		actions.append({"label": "请教术法", "action": _show_lessons.bind(site)})
	_add_route_choices(site, actions)
	journal.show_dialogue(region.actor, description, actions)

func _talk_to_waypoint(id: String) -> void:
	landscape.prepare_waypoint(id)
	if progress.station_book.visit(id):
		_commit()
	var site: Dictionary = Data.Waypoints.SITES[id]
	var message: String = site.description
	var actions: Array[Dictionary] = []
	if id == "way_start":
		message += "\n西侧木桥旁有药车和拖痕。到南北岸的灯下都能乘船。"
		actions.append({"label": "前往南岸渡口", "action": _go_to_journey_landmark.bind(Journey.FERRY_SOUTH)})
		actions.append({"label": "前往西桥药车", "action": _go_to_journey_landmark.bind(Journey.ROAD_START + Vector2(0, 1.38))})
		actions.append({"label": "听灯船的来历", "action": _hear_ferry_story})
	match site.activity:
		"rest":
			actions.append({"label": "休息整顿", "action": _waypoint_activity.bind(id)})
		"gather":
			if id in progress.waypoint_claims:
				message += "\n此地的见闻已经登记在任务页。"
			else:
				actions.append({"label": "采集篁叶", "action": _waypoint_activity.bind(id)})
	_add_route_choices(id, actions)
	journal.show_dialogue("%s · %s" % [site.role, site.actor], message, actions)

func _toggle_chapter(id: String) -> void:
	var tracked := progress.chapter_book.tracked
	_track_chapter("" if tracked == id else id)

func _track_chapter(id: String) -> bool:
	if id == progress.chapter_book.tracked:
		return true
	if not progress.chapter_book.select(id):
		return false
	if not id.is_empty():
		progress.herb_tracked = false
		progress.commission_book.select("")
	var known_clear := _credit_chapter_clear()
	_commit()
	if known_clear:
		journal.notify("已根据秘境通关记录推进章目")
	return true

func _travel_to_chapter(id: String) -> void:
	if _wait_for_travel() or not _track_chapter(id):
		return
	var step := progress.chapter_book.current()
	if step.is_empty():
		return
	if quest_interactions.hearing() and not in_trial:
		_go_to_journey_landmark(quest_interactions.Scenery.BELL+Vector2(.45,0))
	elif step.event == "hunt":
		if not _defer_until_online_practice_exit(_travel_to_chapter.bind(id)):
			_arrive_at_camp(_chapter_hunt_camp(step))
	else:
		_travel(step.site)

func _claim_chapter(id: String) -> void:
	var chapter := progress.chapter_book.claim(id)
	if chapter.is_empty():
		return
	_add_travel_reward(chapter.stones, chapter.xp)
	var message := "已结卷，获得 %d 枚灵石与 %d 点修为" % [chapter.stones, chapter.xp]
	progress.adjust(Data.Equipment.ORE, Data.CHAPTER_ORE)
	message += " · 淬灵矿 ×%d" % Data.CHAPTER_ORE
	var manual := Data.Chapters.manual_for_chapter(id)
	if not manual.is_empty():
		progress.adjust(manual, 1)
		message += " · %s已入背包" % Data.ITEMS[manual][0]
	_commit()
	journal.notify(message)

func _credit_chapter_clear() -> bool:
	var step := progress.chapter_book.current()
	if step.is_empty() or step.event != "clear" or not progress.realm_clears.has(step.site):
		return false
	return not progress.chapter_book.record("clear", step.site).is_empty()

func _chapter_point(step: Dictionary) -> Vector2:
	var point: Vector2 = Data.site(step.site).point
	if quest_interactions.hearing():
		return quest_interactions.Scenery.BELL
	match step.event:
		"seal":
			return point + CHAPTER_SEAL_OFFSETS[progress.chapter_book.step_count(progress.chapter_book.tracked)]
		"hunt":
			return Data.Stations.CAMPS[_chapter_hunt_camp(step)].point + CAMP_APPROACH
	return point

func _chapter_hunt_camp(step: Dictionary) -> String:
	return Data.Stations.nearest_camp(Data.site(step.site).point)

func _sync_chapter_view() -> void:
	var step := progress.chapter_book.current()
	var id := progress.chapter_book.tracked
	var key := ""
	if not step.is_empty() and step.event != "clear" and not in_trial and ferry_side == 0:
		key = "%s_%d_%d" % [id, progress.chapter_book.step_index(id), progress.chapter_book.step_count(id)]
	if not key.is_empty():
		if quest_interactions.hearing():
			key += "_bell"
		elif quest_interactions.beacon(step):
			key += "_%d" % progress.lamp_turn
	if key == chapter_view_key:
		return
	_remove_view(chapter_view)
	chapter_view = null
	chapter_view_key = key
	if key.is_empty():
		return
	if quest_interactions.hearing():
		chapter_view = quest_interactions.Scenery.bell(landscape)
		return
	var point := _chapter_point(step)
	if quest_interactions.beacon(step):
		chapter_view = quest_interactions.Scenery.lamps(landscape,point,progress.chapter_book.step_count(id),progress.lamp_turn)
		return
	if step.event == "visit":
		point += Vector2(1.28, 0.38)
	var ground := Vector3(point.x, landscape.road_height_at(point.x, point.y), point.y)
	match step.event:
		"visit":
			chapter_view = ChapterView.build_visit_hint(landscape, ground, "章目交谈")
		"seal":
			chapter_view = ChapterView.build_seal(landscape, ground, step.get("prop", "旧印"), progress.chapter_book.step_count(id), Data.Chapters.goal(step))
		"hunt":
			chapter_view = ChapterView.build_hunt(landscape, ground, step.get("prop", "章目营地"))

func _chapter_interaction() -> String:
	var step := progress.chapter_book.current()
	if step.is_empty() or step.event not in ["seal", "hunt"]:
		return ""
	var point := _chapter_point(step)
	if not _near(point, 1.82) or absf(player.position.y - landscape.road_height_at(point.x, point.y)) >= 1.25:
		return ""
	if quest_interactions.beacon(step):
		return quest_interactions.Scenery.LAMP_LABELS[progress.chapter_book.step_count("echo_02")]
	if step.event == "seal":
		return "查看" + str(step.get("prop", "旧印"))
	return "查看章目巡猎"

func _interact_chapter() -> void:
	var step := progress.chapter_book.current()
	if quest_interactions.beacon(step):
		quest_interactions.interact_lamp()
		return
	if step.event == "seal":
		_record_chapter_event("seal", step.site)
		return
	var count := progress.chapter_book.step_count(progress.chapter_book.tracked)
	journal.notify("章目巡猎 · 击退此营地守卫 %d / %d" % [count, Data.Chapters.goal(step)])

func _add_chapter_visit(id: String, actions: Array[Dictionary]) -> void:
	if progress.chapter_book.matches("visit", id):
		var step := progress.chapter_book.current()
		var action := quest_interactions.hear_testimony if id == "way_start" and progress.chapter_book.tracked == "echo_01" else _record_chapter_event.bind("visit", id)
		actions.push_front({"label": step.label, "action": action})

func _record_chapter_event(event: String, id: String) -> void:
	var result := progress.chapter_book.record(event, id)
	if result.is_empty():
		return
	var known_clear := _credit_chapter_clear()
	_commit()
	if event == "visit":
		journal.show_dialogue(Data.Chapters.TITLE, result.reveal)
	elif known_clear:
		journal.notify("线索已登记，已有秘境通关记录 · 按 L 查阅")
	else:
		journal.notify("章目已推进 · 按 L 查阅" if result.advanced else "线索已登记，继续寻找")

func _accept_commission(id: String) -> void:
	if not progress.commission_book.accept(id):
		return
	if progress.commission_book.tracked.is_empty() and progress.chapter_book.tracked.is_empty() and not progress.herb_tracked:
		progress.commission_book.select(id)
	_commit()
	journal.notify("已接取《%s》" % Data.Commissions.JOBS[id].title)

func _set_commission_tracking(id: String) -> bool:
	if not progress.commission_book.select(id):
		return false
	if not id.is_empty():
		progress.herb_tracked = false
		progress.chapter_book.select("")
	return true

func _toggle_commission_tracking(id: String) -> void:
	var tracked := progress.commission_book.tracked
	if _set_commission_tracking("" if id == tracked else id):
		_commit()

func _travel_to_commission(id: String) -> void:
	if _wait_for_travel():
		return
	var facts := progress.commission_facts()
	if progress.commission_book.status(id, facts) != "active":
		return
	if _defer_until_online_practice_exit(_travel_to_commission.bind(id)):
		return
	var target := progress.commission_book.current(id, facts)
	if not _set_commission_tracking(id):
		return
	_commit()
	if target.has("point"):
		var point: Vector2 = target.point
		_clear_realm()
		_go_to_journey_landmark(point + Vector2(0, 1.45))
		return
	var site := progress.commission_site(target)
	if Data.Stations.CAMPS.has(site):
		_travel_station_contract(site)
	elif not site.is_empty():
		_travel(site)

func _claim_commission(id: String) -> void:
	var job := progress.commission_book.claim(id, progress.commission_facts())
	if job.is_empty():
		return
	_add_travel_reward(job.stones, job.xp)
	var message := "委托已结算，获得 %d 枚灵石与 %d 点修为" % [job.stones, job.xp]
	progress.adjust(Data.Equipment.ORE, Data.COMMISSION_ORE)
	message += " · 淬灵矿 ×%d" % Data.COMMISSION_ORE
	var manual := Data.Commissions.manual_for_job(id)
	if not manual.is_empty():
		progress.adjust(manual, 1)
		message += " · %s已入背包" % Data.ITEMS[manual][0]
	_commit()
	journal.notify(message)

func _wolf_near(point: Vector2, radius := WOLF_CLUE_RADIUS) -> bool:
	return _near(point, radius) and absf(player.position.y - landscape.road_height_at(point.x, point.y)) < 1.25

func _near_wolf_medicine() -> bool:
	return is_instance_valid(wolf_medicine_rack) and wolf_medicine_rack.visible \
		and _wolf_near(Data.Commissions.MEDICINE_POINT)

func _wolf_action() -> String:
	var target := progress.commission_book.wolf_target()
	if not target.is_empty() and target.event == "wolf_trail" and _wolf_near(target.point):
		return target.prompt
	if _near_wolf_medicine():
		return "查看晒药架"
	if _wolf_near(Data.Commissions.HUNTER_POINT):
		return "与桑砚秋交谈"
	if _wolf_near(Data.Commissions.DEN_POINT):
		return "霁雪冰窟入口"
	return ""

func _interact_wolf() -> void:
	var book := progress.commission_book
	var target := book.wolf_target()
	if not target.is_empty() and target.event == "wolf_trail" and _wolf_near(target.point):
		if target.id == "hunter":
			book.accept(CommissionBook.WOLF_ID)
			_set_commission_tracking(CommissionBook.WOLF_ID)
		_reveal_wolf_clue(target)
		return
	if _near_wolf_medicine():
		journal.notify("桑砚秋　「找回的药材已经送到药铺。架上是今天刚晒的一批。」")
		return
	if _wolf_near(Data.Commissions.HUNTER_POINT):
		var message := "药箱已找回。打开任务日志可以结算这份委托。"
		if not target.is_empty():
			message = target.label
		elif book.status(CommissionBook.WOLF_ID, {}) == "claimed":
			message = Data.Commissions.JOBS[CommissionBook.WOLF_ID].ending
		journal.show_dialogue("猎户 · " + Data.Commissions.HUNTER_NAME, message)
	elif _wolf_near(Data.Commissions.DEN_POINT):
		_open_realm_gate("frost")

func _listen_for_wolf() -> bool:
	if road_event.phase in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		return false
	var target := progress.commission_book.wolf_target()
	if target.get("id", "") != "howl" or not _wolf_near(target.point, WOLF_HOWL_RADIUS):
		return false
	return _reveal_wolf_clue(target)

func _reveal_wolf_clue(target: Dictionary) -> bool:
	if not progress.commission_book.record_wolf("wolf_trail", target.id):
		return false
	_commit()
	var actions: Array[Dictionary] = []
	if target.id == "howl":
		WolfView.play_howl(self)
		actions.append({"label": "进入霁雪冰窟", "action": _choose_realm.bind("frost", "")})
		actions.append({"label": "霁雪冰窟祈愿", "action": _open_realm_gate.bind("frost")})
	else:
		sounds.play_cue("discover")
	journal.show_dialogue(Data.Commissions.JOBS[CommissionBook.WOLF_ID].title, target.reveal, actions)
	return true

func _sync_wolf_view() -> void:
	_sync_wolf_medicine()
	var target := progress.commission_book.wolf_target()
	var key := str(target.get("id", ""))
	if in_trial or ferry_side != 0 or key not in ["wheel", "prints"]:
		key = ""
	if key == wolf_clue_key:
		return
	_remove_view(wolf_clue_view)
	wolf_clue_view = null
	wolf_clue_key = key
	if key.is_empty():
		return
	var point: Vector2 = target.point
	var title := "冻裂的车轮" if key == "wheel" else "覆霜爪印"
	wolf_clue_view = WolfView.build(landscape, Vector3(point.x, landscape.road_height_at(point.x, point.y), point.y), key, title)
	if key == "prints":
		var direction := point.direction_to(Data.Commissions.DEN_POINT)
		wolf_clue_view.rotation.y = atan2(direction.x, direction.y)

func _sync_wolf_medicine() -> void:
	var on_ground := not in_trial and ferry_side == 0
	if is_instance_valid(wolf_medicine_rack):
		wolf_medicine_rack.visible = on_ground
	elif on_ground and progress.commission_book.status(CommissionBook.WOLF_ID, {}) in ["ready", "claimed"]:
		var point := Data.Commissions.MEDICINE_POINT
		var ground := Vector3(point.x, landscape.road_height_at(point.x, point.y), point.y)
		wolf_medicine_rack = WolfView.build_medicine_rack(landscape, ground)

func _register_nearby_station() -> void:
	for site: String in Data.Stations.STATIONS:
		if site in progress.station_book.visited:
			continue
		var point: Vector2 = Data.site(site).point
		if _near(point) and absf(player.position.y - landscape.road_height_at(point.x, point.y)) < 1.5:
			progress.station_book.visit(site)
			_commit()
			return

func _add_station_choices(site: String, actions: Array[Dictionary]) -> void:
	if site in Data.Stations.RUBBINGS:
		if site in progress.field_rubbings:
			actions.append({"label": "重读题记", "action": _show_field_rubbing.bind(site)})
		else:
			var title := "拓印古碑" if site == "archive" else "拓印题记"
			actions.append({"label": title, "action": _record_field_rubbing.bind(site)})
	if site not in Data.Stations.STATIONS:
		return
	var order := progress.station_book
	if order.delivery_target.is_empty():
		actions.append({"label": "接取驿路传书", "action": _station_action.bind(site, "accept_delivery")})
	elif site == order.delivery_target:
		actions.append({"label": "送达驿路传书", "action": _station_action.bind(site, "deliver")})
	else:
		actions.append({"label": "询问驿信去向", "action": journal.notify.bind(_delivery_hint())})
	if order.bounty_station.is_empty():
		actions.append({"label": "揭下巡猎悬赏", "action": _station_action.bind(site, "accept_bounty")})
	elif site == order.bounty_station and order.bounty_kills == StationBook.CAMP_SIZE:
		actions.append({"label": "结算驿站巡猎", "action": _station_action.bind(site, "claim_bounty")})
	else:
		actions.append({"label": "查看巡猎进度", "action": journal.notify.bind(_bounty_hint())})

func _station_action(site: String, action: String) -> void:
	var order := progress.station_book
	var message := ""
	var stones := 0
	var xp := 0
	match action:
		"accept_delivery":
			if not order.start_delivery(site):
				return
			message = "已接驿信 · " + _delivery_hint()
		"deliver":
			stones = order.deliver(site)
			if stones == 0:
				return
			xp = StationBook.DELIVERY_XP
			message = "驿信送达，获得 %d 枚灵石与 %d 点修为" % [stones, xp]
		"accept_bounty":
			if not order.start_bounty(site):
				return
			station_patrols.start_order(_location())
			message = "已揭巡猎悬赏 · " + _bounty_hint()
		"claim_bounty":
			if not order.claim_bounty(site):
				return
			xp = StationBook.BOUNTY_XP
			stones = StationBook.BOUNTY_STONES
			message = "巡猎已结算，获得 %d 枚灵石与 %d 点修为" % [stones, xp]
		_:
			return
	journal.close_page()
	_add_travel_reward(stones, xp)
	if action in ["deliver", "claim_bounty"]:
		progress.adjust(Data.Equipment.ORE, Data.STATION_ORE)
		message += " · 淬灵矿 ×%d" % Data.STATION_ORE
	_commit()
	journal.notify(message)

func _delivery_hint() -> String:
	var target := Data.site(progress.station_book.delivery_target)
	return "到%s送达驿信" % target.title if not target.is_empty() else ""

func _bounty_hint() -> String:
	var order := progress.station_book
	if order.bounty_station.is_empty():
		return ""
	if order.bounty_kills == StationBook.CAMP_SIZE:
		return "回%s结算巡猎" % Data.site(order.bounty_station).title
	return "%s · %d / %d" % [Data.Stations.CAMPS[order.bounty_camp].title, order.bounty_kills, StationBook.CAMP_SIZE]

func _station_destination() -> Vector2:
	var order := progress.station_book
	var target := order.bounty_target()
	if Data.Stations.CAMPS.has(target):
		return Data.Stations.CAMPS[target].point
	var site := Data.site(target if not target.is_empty() else order.delivery_target)
	return site.get("point", Vector2.INF)

func _travel_station_contract(id: String) -> void:
	if id in Data.Stations.STATIONS or id in Data.Stations.RUBBINGS:
		_travel(id)
		return
	if id != progress.station_book.bounty_target() or not Data.Stations.CAMPS.has(id):
		return
	if _wait_for_travel() or _defer_until_online_practice_exit(_travel_station_contract.bind(id)):
		return
	_load_map_transition("前往%s" % Data.Stations.CAMPS[id].title, _arrive_at_camp.bind(id))

func _arrive_at_camp(id: String) -> void:
	journal.close_page()
	_clear_realm()
	var camp: Dictionary = Data.Stations.CAMPS[id]
	var point: Vector2 = camp.point
	_ground_teleport(point + CAMP_APPROACH, 0.0)
	_refresh_hud()
	journal.notify("已到%s附近" % camp.title)

func _record_field_rubbing(id: String) -> void:
	if id not in Data.Stations.RUBBINGS or id in progress.field_rubbings:
		return
	progress.field_rubbings.append(id)
	if Data.Waypoints.SITES.has(id) and Data.Waypoints.SITES[id].activity == "rubbing" and id not in progress.waypoint_claims:
		progress.waypoint_claims.append(id)
	progress.adjust("rubbing" if id == "archive" else "route_rubbing", 1)
	sounds.play_cue("discover")
	_add_travel_reward(StationBook.RUBBING_STONES, StationBook.RUBBING_XP)
	_commit()
	_show_field_rubbing(id, true)

func _show_field_rubbing(id: String, newly_recorded := false) -> void:
	var note := Data.Stations.rubbing_note(id)
	if note.is_empty() or id not in progress.field_rubbings:
		return
	if newly_recorded:
		note += "\n\n山河志已收录，获得 %d 枚灵石与 %d 点修为。" % [StationBook.RUBBING_STONES, StationBook.RUBBING_XP]
	var return_action := {"label": "返回交谈", "action": _talk_to_region.bind(id)}
	if Data.Yunling.SITES.has(id):
		return_action = {"label": "返回山碑", "action": _read_yunling_stele.bind(id)}
	journal.show_dialogue("%s · 题记" % Data.site(id).title, note, [
		return_action,
	])

func _add_travel_reward(stones: int, xp: int) -> void:
	var previous_max := progress.max_health()
	progress.spirit_stones += stones
	progress.xp += xp
	health += progress.max_health() - previous_max

func _add_route_choices(id: String, actions: Array[Dictionary]) -> void:
	_add_chapter_visit(id, actions)
	_add_station_choices(id, actions)
	if Data.Cities.SITES.has(id):
		actions.append({"label": "前往本城传送阵", "action": _travel_city.bind("", id)})
	var destinations := Data.waypoint_links(id)
	if destinations.is_empty():
		return
	var sites := Data.atlas_sites()
	for destination in destinations:
		actions.append({"label": "前往%s" % sites[destination].title, "action": _travel.bind(destination)})

func _waypoint_activity(id: String) -> void:
	var site: Dictionary = Data.Waypoints.SITES[id]
	if site.activity == "rest":
		_restore_vitals()
		_refresh_hud()
		journal.notify("气血、灵力和体力已经恢复")
		return
	if site.activity != "gather" or id in progress.waypoint_claims:
		return
	progress.waypoint_claims.append(id)
	progress.adjust("sage", 2)
	_commit()
	_talk_to_waypoint(id)
	journal.notify("采得 2 份篁叶，可用于青篁村炼药")

func _restore_vitals() -> void:
	health = progress.max_health()
	recovery_left = 0.0
	qi = 100.0
	medicine_cooldown = 0.0
	wild.renew()

func _use_service(site: String, action: String) -> void:
	if (action in ["buy_pill", "sell_stone"] or action.begins_with("buy:")) and not _can_trade_in_world():
		journal.notify("回到地面后可交易")
		return
	if action == "browse_stock":
		journal.open_shop(site)
		return
	if action == "practice" and site == "steppe":
		_travel("practice")
		return
	if action == "pine_demo" and site in ["pine_town", "pine_master"]:
		_enter_city_practice("pine_town", true, site == "pine_master")
		return
	if action == "pine_practice" and site in ["pine_town", "pine_master"]:
		if _defer_until_online_practice_exit(_use_service.bind(site, action)):
			return
		journal.close_page()
		_replace_trial(Data.PINE_PRACTICE)
		pine_ward = site == "pine_master"
		_refresh_hud()
		return
	var previous_rank := progress.max_health()
	var message := ""
	if action == "rest" and site == "tea":
		_restore_vitals()
		message = "气血、灵力和体力已经恢复"
	else:
		var stocked_pills := progress.count("pill")
		message = Services.perform(progress, site, action, _at_pine_merchant())
		if progress.count("pill") > stocked_pills:
			_restock_party_medicine("pill")
	health += progress.max_health() - previous_rank
	_commit()
	_talk_to_region(site)
	journal.notify(message)

func _purchase(site: String, id: String, quantity := 1) -> void:
	if not _can_trade_in_world():
		journal.notify("回到地面后可交易")
		return
	var previous_stock := progress.count(id)
	var message := Services.purchase(progress, site, id, _at_pine_merchant(), quantity)
	if progress.count(id) > previous_stock:
		if Data.Equipment.CONSUMABLES.has(id):
			_restock_party_medicine(id)
		elif Data.Equipment.WEAPONS.has(id) and not _weapon_preparation_locked():
			var slot := progress.weapon_slots.find("")
			if slot >= 0 and progress.assign_weapon(id, slot):
				message = "买到%s，已放入 %s 法器栏。" % [Data.Equipment.weapon(id).name, OS.get_keycode_string(Data.WEAPON_KEYS[slot])]
		sounds.play_cue("mark")
		_commit()
	journal.notify(message)

func _can_trade_in_world() -> bool:
	return not in_trial and ferry_side == 0 and (not is_instance_valid(coop) or coop.pending == 0) \
		and (not is_instance_valid(party) or (not party.travel_pending and party.mode != "connecting")) \
		and (not is_instance_valid(wild) or not (wild.practice_active or wild.practice_pending))

func _at_pine_merchant() -> bool:
	if in_trial or ferry_side != 0:
		return false
	var point := _location()
	return Services.near_pine_merchant(point) \
		and absf(player.position.y - landscape.road_height_at(point.x, point.y)) <= 1.20

func _sell_weapon(site: String, id: String) -> void:
	if site != "forge" or not _can_trade_in_world():
		journal.notify("回到地面后可在赤砂坊出售法器")
		return
	if not _pending_weapon_sale.is_empty():
		journal.notify("法器交易正在结算")
		return
	if _wait_for_weapon_switch():
		return
	if id == Data.Equipment.STARTER_WEAPON:
		journal.notify("青纹法剑不可出售")
		return
	if progress.count(id) <= 0 or Data.Equipment.sell_price(id) <= 0:
		journal.notify("背包里没有可出售的这件法器")
		return
	if id == progress.held_weapon():
		journal.notify("请先换持或卸下手中的法器")
		return
	if id in progress.weapon_slots:
		if _weapon_preparation_locked():
			journal.notify("脱战后可出售随身法器")
			return
		if progress.count(id) == 1 and _uses_wild_combat():
			_pending_weapon_sale = id
			if wild.prepare_weapon_sale(id):
				_refresh_hud()
				return
			_pending_weapon_sale = ""
			journal.notify("同游房间尚未确认法器栏")
			return
	_finish_weapon_sale(id)

func _settle_weapon_sale(id: String, accepted: bool) -> void:
	if id != _pending_weapon_sale:
		return
	_pending_weapon_sale = ""
	if not accepted or not _can_trade_in_world():
		_refresh_hud()
		journal.notify("法器交易未成立，已保留原物品")
		return
	_finish_weapon_sale(id)

func _finish_weapon_sale(id: String) -> void:
	var refund := progress.sell_weapon(id)
	if refund <= 0:
		_refresh_hud()
		return
	sounds.play_cue("mark")
	_commit()
	journal.notify("售出%s，获得 %d 枚灵石。" % [Data.Equipment.weapon(id).name, refund])

func _restock_party_medicine(id: String) -> void:
	if coop_trial:
		coop.restock_medicine(id)
	elif _uses_wild_combat():
		wild.restock_medicine(id)

func _visit_sect_teacher(id: String) -> void:
	var points := {"skill": Data.GUIDE, "welcome": Data.Sect.RECEPTION, "outfit": Data.Sect.TAILOR, "pharmacist": Data.Sect.PHARMACIST}
	if not points.has(id) or _wait_for_travel() or _defer_until_online_practice_exit(_visit_sect_teacher.bind(id)):
		return
	journal.close_page()
	var site := {"title": Data.Sect.TITLE, "point": points[id]}
	_load_map_transition("返回萝莉宗", _arrive_at_atlas_site.bind(id, site))

func _on_welcome_page(page: String) -> void:
	if not progress.guide_active() or progress.welcome != Data.Sect.Welcome.VISITING:
		return
	if page == "map" and not progress.visited_map:
		progress.visited_map = true
	elif page == "bag" and not progress.visited_bag:
		progress.visited_bag = true
	else:
		return
	_refresh_hud()
	_save_journey()

func _welcome_disciple() -> void:
	var words := "你是萝莉宗第108代弟子。西边旧院的宗谱碑记着这一代的心愿：中兴宗门。庭中可以安心熟悉操作。北门的许照传授术法，织衣阁的绮罗会教你装扮。西边石桩围着的是营建坪，顺着古银杏旁的小径下去，就能看见映泉潭的荷花。往东南过凌云锁链桥，可以登松涛峰。"
	var actions: Array[Dictionary] = []
	if progress.guide_active():
		if progress.welcome == Data.Sect.Welcome.ARRIVAL:
			progress.welcome = Data.Sect.Welcome.VISITING
			_commit()
		elif progress.visited_map and progress.visited_bag:
			progress.welcome = Data.Sect.Welcome.RETURNED
			_commit()
			words = "舆图和背包都熟悉了，你已正式拜入萝莉宗。接下来可自行选修术法或去织衣阁试衣。"
		if not progress.guide_complete():
			words += "\n\n" + progress.guide_objective()
			actions.append({"label":"跳过新手指引", "action":_toggle_guide})
	elif progress.guide_skipped:
		actions.append({"label":"继续新手指引", "action":_toggle_guide})
	if not progress.revival.sworn:
		actions.append({"label":"立愿中兴宗门", "action":revival.swear_at_host})
	journal.show_dialogue("接引弟子 · 桃枝", words, actions)

func _can_pick_spring_herb() -> bool:
	return not in_trial and not progress.herb_paused and progress.spring_herb == Data.Sect.Herb.SEARCH \
		and is_instance_valid(landscape.spring_herb) and player.global_position.distance_to(landscape.spring_herb.global_position) <= 2.65

func _talk_to_pharmacist() -> void:
	var actions: Array[Dictionary] = []
	var words: String = Data.Sect.HERB_HINTS[progress.spring_herb]
	if progress.herb_paused:
		words = "上次的采药委托还给你留着。"+words
		actions.append({"label":"继续委托","action":_pause_spring_herb})
	elif progress.spring_herb == Data.Sect.Herb.OFFER:
		words = "瀑口的湿石边长着凝露穗，银白的花尖很好认。替我带一株回来，我给你三块淬炼材料。"
		actions.append({"label":"接取并追踪","action":_advance_herb_at_pharmacist.bind(true)})
		actions.append({"label":"接下采药委托","action":_advance_herb_at_pharmacist})
	elif progress.spring_herb == Data.Sect.Herb.GATHERED:
		actions.append({"label":"交付凝露穗","action":_advance_herb_at_pharmacist})
	elif progress.spring_herb == Data.Sect.Herb.COMPLETE:
		words += "\n那三枝银穗我倒挂在药案边了。晒干后磨进敷膝的药，给每天背篓下山的弟子用。"
		var ore := progress.count(Data.Equipment.ORE)
		var weapon := progress.herb_reward_weapon()
		if weapon.is_empty():
			words += "\n淬灵矿已存入背包（现有 %d 块）。向许照修习传法任务、取得泉铭铜剑后即可强化。" % ore
			actions.append({"label":"去找许照","action":_visit_sect_teacher.bind("skill")})
		else:
			var level := int(progress.weapon_upgrades.get(weapon,0))
			var cost := Data.Equipment.upgrade_cost(level)
			words += "\n%s +%d" % [Data.Equipment.weapon(weapon).name,level]
			if cost == 0:
				words += " 已满级，余下 %d 块淬灵矿可用于其他武器。" % ore
			else:
				words += " → +%d　淬灵矿 %d / %d" % [level+1,ore,cost]
				words += "，还差 %d 块。" % (cost-ore) if ore < cost else "，可立即强化。"
				actions.append({"label":"查看强化","action":journal.open_weapon_forge.bind(weapon)})
	if not progress.herb_paused and progress.spring_herb in [Data.Sect.Herb.SEARCH,Data.Sect.Herb.GATHERED]:
		actions.append({"label":"取消追踪" if progress.herb_tracked else "追踪此任务","action":_toggle_herb_tracking})
	if not progress.herb_paused and progress.spring_herb != Data.Sect.Herb.COMPLETE:
		actions.append({"label":"暂缓委托","action":_pause_spring_herb})
	journal.show_dialogue("药师 · 青蘅",words,actions)

func _toggle_herb_tracking() -> void:
	if progress.herb_paused or progress.spring_herb not in [Data.Sect.Herb.SEARCH,Data.Sect.Herb.GATHERED]:
		return
	_set_herb_tracking(not progress.herb_tracked)
	_commit()
	if journal.active_page == "dialogue":
		_talk_to_pharmacist()

func _set_herb_tracking(enabled: bool) -> void:
	progress.herb_tracked = enabled
	if enabled:
		progress.chapter_book.select("")
		progress.commission_book.select("")

func _advance_herb_at_pharmacist(track := false) -> void:
	if in_trial or not _near(Data.Sect.PHARMACIST) or progress.herb_paused:
		return
	if progress.spring_herb == Data.Sect.Herb.OFFER:
		progress.spring_herb = Data.Sect.Herb.SEARCH
		_set_herb_tracking(track)
	elif progress.spring_herb == Data.Sect.Herb.GATHERED:
		progress.spring_herb = Data.Sect.Herb.COMPLETE
		progress.herb_tracked = false
		progress.adjust(Data.Equipment.ORE,Data.Sect.HERB_ORE_REWARD)
		journal.notify("%s × %d" % [Data.ITEMS[Data.Equipment.ORE][0],Data.Sect.HERB_ORE_REWARD])
	else:
		return
	_commit()
	_talk_to_pharmacist()

func _pause_spring_herb() -> void:
	if progress.spring_herb == Data.Sect.Herb.COMPLETE:
		return
	progress.herb_paused = not progress.herb_paused
	_commit()
	if journal.active_page == "dialogue":
		_talk_to_pharmacist()

func _talk_to_tailor() -> void:
	var words := progress.tailoring_objective()
	var actions: Array[Dictionary] = []
	match progress.tailoring:
		Data.Sect.Tailoring.OFFER:
			words = "挑一件你已有的装扮试穿给我看，我便把宗门的绯樱门佩交给你。"
			actions.append({"label":"接下试衣任务", "action":_accept_tailoring})
		Data.Sect.Tailoring.ACCEPTED:
			actions.append({"label":"打开衣橱", "action":journal.open_page.bind("wardrobe")})
		Data.Sect.Tailoring.FITTED:
			actions.append({"label":"领取绯樱门佩", "action":_claim_tailoring})
	actions.append({"label":"试穿采药腰囊","action":quest_interactions.pouch_preview.bind(Data.Sect.POUCHES[0])})
	journal.show_dialogue("织衣师 · 绮罗", words, actions)

func _accept_tailoring() -> void:
	if progress.tailoring != Data.Sect.Tailoring.OFFER:
		return
	progress.tailoring = Data.Sect.Tailoring.ACCEPTED
	_commit()
	_talk_to_tailor()

func _claim_tailoring() -> void:
	if progress.tailoring != Data.Sect.Tailoring.FITTED:
		return
	progress.tailoring = Data.Sect.Tailoring.REWARDED
	progress.adjust(Data.Sect.SASH, 1)
	_commit()
	_talk_to_tailor()
	journal.notify("已收下绯樱门佩 · 衣橱 Y")

func _toggle_guide() -> void:
	if progress.guide_complete():
		return
	progress.guide_skipped = not progress.guide_skipped
	_commit()
	if journal.active_page == "dialogue":
		journal.close_page()
	journal.notify("已跳过新手指引，可在 L 任务页继续" if progress.guide_skipped else "已继续山门指引")

func _forge_weapon(id: String) -> void:
	var was_complete := progress.skill_task_complete()
	if practice != null or _practice_borrowed_tide or not progress.forge_weapon(id):
		return
	sounds.play_cue("mark")
	_commit()
	var message := "%s已强化至 +%d" % [Data.Equipment.weapon(id).name, progress.weapon_upgrades[id]]
	if progress.skill_task_complete() and not was_complete:
		message += " · 传法任务已完成"
	journal.notify(message)

func _talk_to_guide() -> void:
	if progress.station_book.visit("home"):
		_commit()
	var words := "山门随时欢迎你。想继续先前的指引，告诉我就好。"
	match progress.stage:
		Data.Quest.ARRIVAL:
			if progress.gathered.size() == Data.HERBS.size():
				words = "你已经带齐青露草了。泉眼三日未响，这些草露能照出地脉流向。再与我谈谈，将灵草交给我。"
				progress.stage = Data.Quest.REPORT
			else:
				words = "山下的泉眼三日未响，昨夜倒从石阶里传出一声叹息。\n\n到东面的药雾坡采三株青露草。草尖积的露能照出地脉流向，取回来给我。"
				progress.stage = Data.Quest.DEWDROPS
			_commit()
		Data.Quest.DEWDROPS:
			words = "循山门往东去，雾里三处石座各生一株青露草。打开舆图就能看到下一处。"
		Data.Quest.REPORT:
			progress.adjust("dew", -3)
			progress.adjust("manual", 1)
			if progress.realm_clears.has("trial"):
				words = "露珠映出你赶走的石灵，山腹终于安静了。你在采药前后已完成试炼，再来聊聊阵眼中的灵砂。"
				progress.stage = Data.Quest.RETURN
			else:
				words = "露珠全朝山腹滚落，守泉的石灵被断流惊醒了。照脉门一直敞开，随时可去平息阵眼。\n\n这本《叠岚印》送你参悟。再教你一道水系术法，去照脉门前按 K 装配。"
				progress.stage = Data.Quest.TRIAL
			var new_lesson := progress.learn(Data.GUIDE_HERB_ART)
			progress.adjust(Data.Equipment.ORE, Data.GUIDE_HERB_ORE)
			words += "\n\n%s%s　淬灵矿 ×%d" % ["习得" if new_lesson else "已掌握", Data.SKILLS[Data.GUIDE_HERB_ART].name, Data.GUIDE_HERB_ORE]
			_commit()
		Data.Quest.RETURN:
			words = "石阶又听见水声了。灵砂里还存着石灵守泉时的余温，你留着它。\n\n你护住了山下的泉脉。这柄青纹法剑是山门的谢礼，从背包装备，便能借一寸水势增幅术法。"
			progress.stage = Data.Quest.COMPLETE
			progress.xp += 34
			progress.spirit_stones += 35
			var new_lesson := progress.learn(Data.GUIDE_REALM_ART)
			progress.adjust(Data.Equipment.ORE, Data.GUIDE_REALM_ORE)
			words += "\n\n%s%s，获得淬灵矿 ×%d。按 B 选中青纹法剑，用两块矿石试试第一次强化。" % ["习得" if new_lesson else "已掌握", Data.SKILLS[Data.GUIDE_REALM_ART].name, Data.GUIDE_REALM_ORE]
			progress.adjust("blade", 1)
			progress.adjust("pill", 2)
			health = progress.max_health()
			wild.renew()
			_commit()
		Data.Quest.COMPLETE:
			words = "青岚的水已经回到自己的路上。照脉门仍为你敞开，可以再战石灵，也可在舆图查访别处。"
		Data.Quest.TRIAL:
			words = "去西北的照脉门。石灵脚下泛起橙光时便是它要发力了，及时退出光圈。"
	var actions: Array[Dictionary] = [
		{"label": "前往山门传送阵", "action": _travel_city.bind("", "home")},
	]
	actions.append({"label": "请教术法", "action": _show_lessons.bind("home")})
	_add_chapter_visit("home", actions)
	_add_station_choices("home", actions)
	journal.show_dialogue("守山人 · 许照", words, actions)

func _show_lessons(site: String, page := 0) -> void:
	var available: Array[String] = []
	# Offer the local mentor's weapon first, then general techniques.
	for family_only in [true, false]:
		for id: String in Data.SKILLS:
			if progress.learned(id) or Data.teacher_for(id) != site:
				continue
			if Data.Equipment.LESSON_WEAPONS.has(Data.SKILLS[id].get("family", "")) == family_only:
				available.append(id)
	var task := progress.commission_book.current(progress.commission_book.tracked, progress.commission_facts())
	if task.get("event") == "learn" and task.id in available:
		available.erase(task.id)
		available.push_front(task.id)
	var pages := maxi(1, ceili(available.size() / 4.0))
	page = clampi(page, 0, pages - 1)
	var choices: Array[Dictionary] = []
	for id: String in available.slice(page * 4, page * 4 + 4):
		choices.append({"label": Data.SKILLS[id].name, "action": _preview_lesson.bind(site, id, page)})
	if page > 0:
		choices.append({"label": "上一页", "action": _show_lessons.bind(site, page - 1)})
	if page + 1 < pages:
		choices.append({"label": "下一页", "action": _show_lessons.bind(site, page + 1)})
	var text := "我能教你的术法，你已全部掌握。" if available.is_empty() else "选一门术法，先听我讲解。  %d / %d" % [page + 1, pages]
	journal.show_dialogue(Data.TEACHERS[site], text, choices)

func _preview_lesson(site: String, id: String, page: int) -> void:
	var art: Dictionary = Data.SKILLS[id]
	var gear: String = Data.Equipment.LESSON_WEAPONS.get(art.get("family", ""), "")
	var words := "%s · %s\n%s" % [art.name, art.type, art.description]
	if not gear.is_empty() and progress.count(gear) == 0 and not _knows_weapon_school(art.family):
		words += "\n初学本门赠予%s，可在背包装备。" % Data.ITEMS[gear][0]
	journal.show_dialogue(Data.TEACHERS[site], words, [
		{"label": "学习" + str(art.name), "action": _learn_lesson.bind(site, id, page)},
		{"label": "再看其他术法", "action": _show_lessons.bind(site, page)},
	])

func _knows_weapon_school(family: String) -> bool:
	for id: String in Data.RANGED_ARTS:
		if Data.RANGED_ARTS[id].family == family and progress.learned(id):
			return true
	return false

func _learn_lesson(site: String, id: String, page: int) -> void:
	if in_trial or not Data.SKILLS.has(id) or Data.teacher_for(id) != site or not _near(Data.site(site).point, 3.5):
		return
	var family := str(Data.SKILLS[id].get("family", ""))
	var gift: String = Data.Equipment.LESSON_WEAPONS.get(family, "")
	var first := not gift.is_empty() and not _knows_weapon_school(family) and progress.count(gift) == 0
	if not _learn_art(id, gift if first else ""):
		return
	_show_lessons(site, page)

func _learn_art(id: String, gift := "") -> bool:
	var previous_max := progress.max_health()
	if not progress.learn(id):
		return false
	if not gift.is_empty():
		progress.adjust(gift, 1)
	health += progress.max_health() - previous_max
	_commit()
	var art: Dictionary = Data.SKILLS[id]
	_impact(player.position, 1.25, art.color)
	SpellVfx.flight(current_map, player.position + Vector3.UP * 0.15, player.position + Vector3.UP * 1.85, 0.15, art.color, "orb")
	var usage := "持对应法器时生效" if art.get("stat") == "mastery" else "被动已生效" if art.effect == "passive" else "按 K 装配"
	journal.notify("习得%s · %s%s" % [art.name, usage, (" · 获得" + str(Data.ITEMS[gift][0])) if not gift.is_empty() else ""])
	return true

func _study() -> void:
	if practice != null:
		journal.notify("回实战后可参悟背包里的秘笈")
		return
	if progress.count("manual") == 0:
		return
	progress.adjust("manual", -1)
	var previous_rank := progress.max_health()
	progress.xp += 8
	health += progress.max_health() - previous_rank
	journal.notify("参悟山门口诀，获得 8 点修为")
	_commit()

func _assign(id: String, slot: int) -> void:
	if practice != null:
		if slot >= 0:
			_practice_assign_skill(slot, id)
		return
	if _wait_for_weapon_switch():
		return
	if progress.assign(id, slot):
		_commit()

func _change_skill_level(id: String, invest: bool) -> void:
	if practice != null:
		journal.notify("回实战后可调整已保存的精通")
		return
	if _pending_proficiency > 0 or _wait_for_weapon_switch() or not progress.learned(id):
		return
	if not invest and not _can_refund_proficiency():
		journal.notify("回到地面并脱战后可退回精通点")
		return
	if party.mode == "connecting":
		journal.notify("加入房间后可调整精通")
		return
	if party.mode in ["host", "guest"]:
		_proficiency_ticket += 1
		_pending_proficiency = _proficiency_ticket
		if not party.request_proficiency(_proficiency_ticket, id, progress.skill_level(id), invest):
			_proficiency_resolved(_proficiency_ticket, id, false, {})
		elif _pending_proficiency > 0:
			_refresh_hud()
		return
	var previous_max := progress.max_health()
	if progress.change_skill_level(id, invest):
		_finish_proficiency_change(id, previous_max)

func _can_refund_proficiency() -> bool:
	return not in_trial and health > 0.0 and recovery_left <= 0.0 and not _weapon_preparation_locked()

func _party_can_refund_proficiency(id: int) -> bool:
	if coop.has_assignment(id):
		return false
	if id == 1 and not _can_refund_proficiency():
		return false
	return wild.can_refund_proficiency(id)

func _apply_room_proficiency(id: int, levels: Dictionary) -> void:
	wild.apply_skill_proficiency(id, levels)
	coop.apply_skill_proficiency(id, levels)

func _proficiency_resolved(ticket: int, id: String, accepted: bool, levels: Dictionary) -> void:
	if ticket != _pending_proficiency or ticket <= 0:
		return
	_pending_proficiency = 0
	if not accepted:
		_refresh_hud()
		journal.notify("房主未确认精通调整，请查看等级、可用点数和战斗状态")
		return
	var previous_max := progress.max_health()
	var confirmed := Data.normal_skill_levels(levels, progress.rank_index())
	for known: String in progress.skill_levels:
		if known not in Data.STARTER_ARTS and not confirmed.has(known):
			confirmed[known] = 1
	progress.skill_levels = confirmed
	_finish_proficiency_change(id, previous_max)

func _finish_proficiency_change(id: String, previous_max: int) -> void:
	var maximum := progress.max_health()
	var ratio := float(maximum) / previous_max
	if practice != null:
		_practice_before.health *= ratio
	else:
		var actor: Dictionary = _coop_local if coop_trial else wild.frame.get("actor", {}) if wild.attached else {}
		# The newer ratio may already have arrived in a combat frame.
		if int(actor.get("max_health", previous_max)) != maximum:
			health = minf(health * ratio, maximum)
	_commit()
	sounds.play_cue("discover")
	journal.notify("%s · 精通 Lv.%d · 可用 %d 点" % [Data.SKILLS[id].name, progress.skill_level(id), progress.remaining_skill_points()])

func _choose_star_form(form: String) -> void:
	if practice != null:
		_practice_preview_star(form)
		return
	if progress.choose_star_form(form):
		_commit()
		journal.notify("星陨法阵已设为%s" % Data.FieldArts.FORMS[form].title)

func _effective_weapon() -> String:
	if practice != null:
		return practice.held_weapon()
	if active_realm == "practice" and _practice_borrowed_tide:
		return Data.FieldArts.PRACTICE_TIDE_WEAPON
	return progress.held_weapon()

func _tide_rune() -> String:
	var weapon_id := _effective_weapon()
	return _practice_rune_previews.get(weapon_id, progress.weapon_rune(weapon_id)) if active_realm == "practice" else progress.weapon_rune(weapon_id)

func _choose_weapon_rune(weapon_id: String, rune: String) -> void:
	if progress.set_weapon_rune(weapon_id, rune):
		_practice_rune_previews.erase(weapon_id)
		_commit()
		journal.notify("%s已刻入%s" % [Data.Equipment.weapon(weapon_id).name, Data.FieldArts.TIDE_RUNES[rune].title])

func _toggle_practice_tide() -> void:
	if active_realm != "practice":
		return
	if practice != null:
		_practice_borrow_weapon(practice.active_weapon_slot, Data.FieldArts.PRACTICE_TIDE_WEAPON)
		return
	_practice_borrowed_tide = not _practice_borrowed_tide
	_update_held_prop()
	_refresh_hud()
	journal.refresh_page(false)

func _preview_practice_rune(rune: String) -> void:
	var weapon_id := _effective_weapon()
	if active_realm != "practice" or not Data.Equipment.accepts_tide_rune(weapon_id) or not Data.FieldArts.TIDE_RUNES.has(rune):
		return
	_practice_rune_previews[weapon_id] = rune
	if journal.active_page == "practice" and practice != null and health > 0.0 and not enemies.is_empty():
		var art: Dictionary = Data.SKILLS.tide_echo
		var target := _closest_enemy(float(art.reach))
		var aim: Vector3 = enemies[0].position if target == null else target.position
		if "tide_echo" not in practice.slots:
			practice.assign_skill(Data.SKILL_KEYS.find(KEY_1), "tide_echo")
		spells.clear_tide_preview()
		cooldowns.erase("tide_echo")
		journal.close_page()
		_cast_art("tide_echo", art, aim)
		return
	_refresh_hud()
	journal.refresh_page(false)

func _confirm_practice_rune() -> void:
	if active_realm == "practice":
		_choose_weapon_rune(_effective_weapon(), _tide_rune())

func _practice_state() -> Dictionary:
	if active_realm != "practice" and not fire_drill:
		return {"active": false}
	var sandbox := practice != null
	var held := _effective_weapon()
	return {
		"active": true, "mode": "sandbox" if sandbox else "timed",
		"weapon_slots": practice.weapon_slots if sandbox else progress.weapon_slots,
		"slots": practice.slots if sandbox else progress.slots,
		"active_weapon_slot": practice.active_weapon_slot if sandbox else progress.active_weapon_slot,
		"held": held, "health_cap": _effective_max_health(),
		"spell_damage_scale": _spell_damage_scale(), "tide_rune": _tide_rune(),
		"saved_tide_rune": progress.weapon_rune(held), "tide_rune_owned": progress.count(held) > 0,
		"passive_health": practice.passive_bonus("health") if sandbox else progress.passive_bonus("health"),
		"passive_mastery": Data.passive_bonus("mastery", practice.skill_levels if sandbox else progress.skill_levels, held),
		"skill_levels": practice.skill_levels if sandbox else {},
		"star_form": practice.star_form if sandbox else progress.star_form, "saved_star_form": progress.star_form,
		"can_confirm_star": sandbox and practice.star_form != progress.star_form,
		"stats": _practice_stats if sandbox else {},
		"practice_location": _practice_city_title(), "fire_available": practice_city == "pine_town",
		"fire_active": fire_drill, "fire_interrupts": fire_interrupts, "fire_phase": _fire_practice_phase(),
		"fire_time": realm_guardian.windup if fire_drill and is_instance_valid(realm_guardian) else 0.0,
	}

func _practice_city_title() -> String:
	return "" if practice_city.is_empty() else "%s · 试法台" % Data.site(practice_city).title

func _enter_city_practice(city: String, drill := false, talisman := false) -> void:
	if not Data.Cities.SITES.has(city) or (drill and city != "pine_town") or _wait_for_travel():
		return
	if wild.practice_pending:
		return
	if not in_trial and party.mode in ["host", "guest"]:
		_online_practice_entry = {"city": city, "drill": drill, "talisman": talisman, "view": yaw}
		if not wild.request_practice(city, drill):
			_online_practice_entry.clear()
			journal.notify("请在城内试法台旁站稳并脱战后再试")
			return
		journal.close_page()
		journal.notify("等候房主确认试法台")
		return
	var return_point := outside_realm if in_trial else _trial_origin()
	var return_facing := _outside_facing if in_trial else yaw
	var protected_state: Dictionary = {}
	if practice != null:
		protected_state = _practice_before.protection
	elif not coop_trial and not wild.attached:
		protected_state = _capture_protection()
	var title := "火印演练" if drill else "试法台"
	_load_map_transition("进入%s" % title,
		_start_city_practice.bind(city, drill, talisman, return_point, return_facing, protected_state))

func _start_city_practice(city: String, drill: bool, talisman: bool, return_point: Vector2,
		return_facing: float, protected_state: Dictionary) -> void:
	journal.close_page()
	_clear_realm()
	practice_city = city
	fire_drill = drill
	_fire_loan = talisman
	_start_practice_sandbox(protected_state)
	_enter_trial(Data.PINE_PRACTICE if drill else "practice", return_point, "", false, return_facing)

func _online_practice_entered(anchor: Dictionary) -> void:
	_load_map_transition("进入同游试法台", _apply_online_practice_entry.bind(anchor))

func _apply_online_practice_entry(anchor: Dictionary) -> void:
	if _online_practice_entry.is_empty() or anchor.get("city") != _online_practice_entry.city:
		_clear_online_practice_transition()
		wild.request_practice_exit.call_deferred()
		return
	var entry := _online_practice_entry
	_online_practice_entry = {}
	_online_practice_anchor = anchor
	var row: Dictionary = anchor.get("actor", {})
	_apply_practice_return_vitals(row)
	var point: Vector3 = anchor.point
	_start_city_practice(entry.city, entry.drill, entry.talisman, Vector2(point.x, point.z), entry.view,
		_practice_return_protection(row))
	if _after_online_practice.is_valid():
		_defer_until_online_practice_exit.call_deferred()

func _defer_until_online_practice_exit(after := Callable()) -> bool:
	if _online_practice_anchor.is_empty() and _online_practice_entry.is_empty():
		return false
	if after.is_valid() and not _after_online_practice.is_valid():
		_after_online_practice = after
	if not _online_practice_anchor.is_empty() and not wild.practice_pending:
		if wild.request_practice_exit():
			journal.notify("等候房主确认离开试法台")
		else:
			_after_online_practice = Callable()
			journal.notify("暂时无法离开试法台，请再试一次")
	return true

func _online_practice_exited(anchor: Dictionary) -> void:
	if _online_practice_anchor.is_empty():
		return
	var after := _after_online_practice
	_resume_online_practice(anchor)
	_clear_online_practice_transition()
	_save_journey()
	if after.is_valid():
		after.call_deferred()
	else:
		journal.notify("已离开试法台，返回出发处")

func _online_practice_denied(message: String) -> void:
	var after := _after_online_practice
	_after_online_practice = Callable()
	_online_practice_entry.clear()
	journal.notify(message)
	if _online_practice_anchor.is_empty() and after.is_valid():
		after.call_deferred()
	_refresh_hud()

func _resume_online_practice(anchor: Dictionary) -> void:
	if journal.active_page != "party":
		journal.close_page()
	var facing := _outside_facing
	_clear_realm()
	_teleport(anchor.point, facing)
	character.rotation.y = float(anchor.facing)
	var row: Dictionary = anchor.get("actor", {})
	_wild_actor_tag = wild.local_tag
	_wild_retreat_revision = int(row.get("retreat_revision", 0))
	_wild_dash_id = int(row.get("dash_id", 0))
	_wild_notice = int(row.get("notice_id", _wild_notice))
	_apply_practice_return_vitals(row)
	var protection := _practice_return_protection(row)
	_restore_protection(protection)
	_remember_journey_ground(true)
	station_patrols.refresh(_location())
	_refresh_hud()

func _apply_practice_return_vitals(row: Dictionary) -> void:
	if row.is_empty():
		return
	health = float(row.health)
	qi = float(row.qi)
	cooldowns = row.cooldowns.duplicate()
	basic_cooldown = float(row.basic_cooldown)
	medicine_cooldown = float(row.medicine_cooldown)
	jump_cooldown = float(row.get("jump_cooldown", 0.0))
	weapon_combat_left = float(row.get("combat_left", 0.0))
	recovery_left = float(row.get("recovery_left", 0.0))

func _practice_return_protection(row: Dictionary) -> Dictionary:
	return {"ward_health": float(row.get("ward_health", 0.0)), "ward_left": float(row.get("ward_left", 0.0)),
		"guard_left": float(row.get("guard_left", 0.0)), "guard_scale": float(row.get("guard_scale", Data.SKILLS.guard.damage_scale))}

func _clear_online_practice_transition() -> void:
	_online_practice_entry.clear()
	_online_practice_anchor = {}
	_after_online_practice = Callable()

func _set_practice_mode(mode: String) -> void:
	if wild.practice_pending:
		return
	if fire_drill and mode == "sandbox":
		_enter_city_practice(practice_city)
		return
	if not practice_city.is_empty() and mode == "timed":
		return
	if active_realm != "practice" or mode not in ["timed", "sandbox"] or (mode == "sandbox") == (practice != null):
		return
	var protected_state: Dictionary = {}
	if mode == "sandbox":
		_start_practice_sandbox(_capture_protection())
	else:
		protected_state = _practice_before.protection
		_stop_practice_sandbox()
	_restart_practice_round()
	if not protected_state.is_empty():
		_restore_protection(protected_state)
		_sync_protection_view()

func _start_practice_sandbox(protected_state: Dictionary) -> void:
	_practice_before = {"health": health, "qi": qi,
		"cooldowns": cooldowns, "basic": basic_cooldown, "medicine": medicine_cooldown,
		"jump": jump_cooldown, "recovery_left": recovery_left, "protection": protected_state, "spells": spells}
	practice = Practice.new()
	practice.record_changed.connect(_update_practice_statistics)
	practice.setup(progress.star_form, progress.skill_levels)

func _stop_practice_sandbox() -> void:
	if practice == null:
		return
	spells.clear()
	practice = null
	_practice_stats = {}
	spells = _practice_before.spells
	health = float(_practice_before.health)
	qi = float(_practice_before.qi)
	cooldowns = _practice_before.cooldowns
	basic_cooldown = float(_practice_before.basic)
	medicine_cooldown = float(_practice_before.medicine)
	jump_cooldown = float(_practice_before.jump)
	recovery_left = float(_practice_before.recovery_left)
	_practice_before = {}

func _restart_practice_round() -> void:
	spells.clear()
	for target in enemies:
		_remove_view(target)
	enemies.clear()
	practice_elapsed = 0.0
	if practice != null:
		spells = SpellRuntime.new()
		spells.health_cap_override = practice.max_health()
		health = practice.max_health()
		qi = 100.0
		cooldowns = {}
		basic_cooldown = 0.0
		medicine_cooldown = 0.0
		jump_cooldown = 0.0
		recovery_left = 0.0
		practice.reset_stats()
	_teleport(Data.TRIAL_ENTRY, 0.0)
	if fire_drill:
		_spawn_fire_practice()
	else:
		_spawn_practice_targets()
	_refresh_practice_loadout()

func _spawn_practice_targets() -> void:
	for offset: Vector3 in PRACTICE_TARGETS:
		_spawn_foe({"offset": offset, "guardian": false, "display_name": "试法木靶" if practice != null else "练功木靶",
			"health": 90, "behavior": "practice", "encounter": "practice_sandbox" if practice != null else ""})

func _spawn_fire_practice() -> void:
	fire_interrupts = 0
	_fire_was_interrupted = false
	pine_ward = _fire_loan
	practice.assign_skill(Data.SKILL_KEYS.find(KEY_Q), "gust")
	var stand := Data.TRIAL_ENTRY - Data.TRIAL + FIRE_PRACTICE_OFFSET
	stand.y = 0.0
	var trainer := _spawn_foe({"offset": stand,
		"guardian": true, "display_name": "火印灵狼", "health": 90, "behavior": "pine_fire",
		"encounter": "fire_drill", "appearance_seed": "pine_fire_instructor",
		"species": "wolf"})
	trainer.rite_left = 0.75
	trainer.rite_started.connect(func(): _fire_was_interrupted = false)
	trainer.rite_interrupted.connect(_on_fire_interrupted)
	for index in range(1, PRACTICE_TARGETS.size()):
		_spawn_foe({"offset": PRACTICE_TARGETS[index], "guardian": false, "display_name": "试法木靶",
			"health": 90, "behavior": "practice", "encounter": "practice_sandbox"})

func _on_fire_interrupted() -> void:
	fire_interrupts += 1
	_fire_was_interrupted = true
	journal.notify("成功打断火印。实战中也可在首领蓄势时用带打断效果的术法。")

func _fire_practice_phase() -> String:
	if not fire_drill or not is_instance_valid(realm_guardian):
		return "waiting"
	if realm_guardian.rite_afterglow > 0.0:
		return "impact"
	if realm_guardian.rite_phase > 0:
		return "windup"
	return "interrupted" if _fire_was_interrupted else "waiting"

func _fire_practice_objective() -> String:
	if health <= 0.0:
		return "练习中倒下 · U 重演或 F 离开"
	var hint := "靠近灵狼，等火印预警出现" if not pine_ward else "替命符可挡一次火印，等预警出现"
	match _fire_practice_phase():
		"windup":
			hint = "火印蓄势 %.1f 秒 · 用 Q 回风罡打断" % realm_guardian.windup
		"impact":
			hint = "火印已落地 · 等下一次蓄势"
		"interrupted":
			hint = "打断成功 · 本轮 %d 次" % fire_interrupts
	return hint + "   U 演练设置"

func _update_practice_statistics() -> void:
	if practice != null:
		_practice_stats = practice.snapshot()

func _refresh_practice_loadout() -> void:
	_update_held_prop()
	_refresh_hud()
	if journal.active_page in ["skills", "bag"]:
		journal.refresh_page()

func _practice_borrow_weapon(slot: int, id: String) -> void:
	if practice != null and practice.borrow(slot, id):
		_refresh_practice_loadout()

func _practice_assign_skill(slot: int, id: String) -> void:
	if practice != null and practice.assign_skill(slot, id):
		_refresh_hud()
		if journal.active_page == "skills":
			journal.refresh_page()

func _leave_practice_panel() -> void:
	if active_realm != "practice" and not fire_drill:
		return
	journal.close_page()
	if _defer_until_online_practice_exit():
		return
	_load_map_transition("返回青岚岛", _finish_leaving_practice)

func _finish_leaving_practice() -> void:
	_leave_trial(_outside_facing)
	_save_journey()
	journal.notify("已离开试法台，返回出发处")

func _practice_action(action: String) -> void:
	if wild.practice_pending:
		return
	if action == "fire" and practice_city == "pine_town" and practice != null:
		if fire_drill:
			journal.close_page()
			_restart_practice_round()
		else:
			_enter_city_practice(practice_city, true)
		return
	if active_realm != "practice" and not fire_drill:
		return
	if action == "round":
		_restart_practice_round()
	elif practice != null:
		match action:
			"cooldowns":
				cooldowns.clear()
				basic_cooldown = 0.0
				medicine_cooldown = 0.0
				jump_cooldown = 0.0
				jump_buffer = 0.0
				_refresh_hud()
			"counter":
				if health > 0.0 and not enemies.is_empty():
					_enemy_strike(player.position, 0.05, PRACTICE_COUNTER_DAMAGE, enemies[0])

func _practice_preview_star(form: String) -> void:
	if practice == null or health <= 0.0 or enemies.is_empty() or not Data.FieldArts.FORMS.has(form):
		return
	practice.choose_star_form(form)
	var talisman := -1
	for index in practice.weapon_slots.size():
		if Data.Equipment.weapon(practice.weapon_slots[index]).family == "talisman":
			talisman = index
			break
	if talisman >= 0:
		practice.select_weapon(talisman)
	else:
		practice.borrow(1, Data.Equipment.STARTER_WEAPON)
	practice.assign_skill(Data.SKILL_KEYS.find(KEY_R), "starfall")
	spells.clear_starfall()
	cooldowns.erase("starfall")
	journal.close_page()
	_cast_art("starfall", Data.SKILLS.starfall, enemies[0].position)
	_refresh_practice_loadout()

func _practice_confirm_star() -> void:
	if practice != null and progress.choose_star_form(practice.star_form):
		_commit()
		journal.notify("星陨法阵已设为%s" % Data.FieldArts.FORMS[progress.star_form].title)

func _effective_max_health() -> int:
	return progress.max_health() if practice == null else practice.max_health()

func _effective_skill_slots() -> Array[String]:
	return progress.slots if practice == null else practice.slots

func _use_item(id: String) -> void:
	if wild.practice_pending:
		return
	if progress.count(id) <= 0:
		journal.notify("背包里没有该物品")
		return
	if Data.READING_MANUALS.has(id):
		if practice != null:
			journal.notify("回实战后可研读秘笈")
			return
		var skill: String = Data.READING_MANUALS[id].skill
		_learn_art(skill)
		journal.open_skill_art(skill)
		return
	if id == "manual":
		_study()
		return
	if Data.Wardrobe.ITEMS.has(id):
		var outfit := progress.wardrobe_outfit()
		var slot: String = Data.Wardrobe.ITEMS[id].slot
		var action := "已穿戴"
		if outfit.get(slot, "") == id:
			outfit.erase(slot)
			action = "已卸下"
		else:
			outfit[slot] = id
		_apply_wardrobe(outfit, action + str(Data.Wardrobe.ITEMS[id].title))
		return
	if Data.Equipment.WEAPONS.has(id):
		if practice != null:
			var slot := practice.weapon_slots.find(id)
			_practice_borrow_weapon(practice.active_weapon_slot if slot < 0 else slot, id)
			return
		if _weapon_preparation_locked():
			journal.notify("脱战并离开秘境后可调整法器栏")
			return
		if progress.held_weapon() == id and not _practice_borrowed_tide:
			progress.activate_weapon_slot(-1)
			_update_held_prop()
			_commit()
			journal.notify("已卸下%s" % Data.ITEMS[id][0])
			return
		var index := progress.weapon_slots.find(id)
		if index >= 0:
			_select_weapon(index)
			return
		index = progress.weapon_slots.find("")
		if index < 0:
			index = maxi(0, progress.active_weapon_slot)
		if progress.assign_weapon(id, index):
			_select_weapon(index)
		return
	var medicine := Data.Equipment.medicine(id)
	if medicine.is_empty():
		return
	if oath_id == "sealed":
		journal.notify("封药挑战中，丹药停用")
		return
	if medicine_cooldown > 0:
		journal.notify("丹药尚在冷却")
		return
	if health >= _effective_max_health():
		journal.notify("气血已满")
		return
	if coop_trial:
		coop.use_medicine(id)
		return
	if _uses_wild_combat():
		wild.use_medicine(id)
		return
	var previous_health := health
	health = minf(_effective_max_health(), previous_health + float(medicine.heal))
	_combat_feedback("heal", player.global_position, roundi(health - previous_health))
	medicine_cooldown = float(medicine.cooldown)
	sounds.play_cue("springwell")
	journal.notify("服用%s，气血恢复" % medicine.name)
	if practice == null:
		progress.adjust(id, -1)
		_commit()
	else:
		_refresh_hud()

func _assign_loadout(category: String, id: String, slot: int) -> void:
	if practice != null:
		if category == "weapon" and not id.is_empty():
			_practice_borrow_weapon(slot, id)
		else:
			journal.notify("在试法台调整借用法器，回实战后可修改旅途快捷栏")
		return
	if category == "weapon":
		if _wait_for_weapon_switch():
			return
		if _weapon_preparation_locked():
			journal.notify("脱战并离开秘境后可调整法器栏")
		elif id.is_empty() and slot == progress.active_weapon_slot and slot >= 0:
			journal.notify("请先换持或卸下手中的法器")
		elif progress.assign_weapon(id, slot):
			_update_held_prop()
			_commit()
	elif category == "medicine" and progress.assign_medicine(id, slot):
		_commit()

func _select_weapon(slot: int) -> void:
	if wild.practice_pending:
		return
	if practice != null:
		if practice.select_weapon(slot):
			_refresh_practice_loadout()
		return
	if ferry_side != 0 or party.travel_pending or party.mode == "connecting":
		return
	if not _pending_weapon_sale.is_empty():
		journal.notify("法器交易正在结算")
		return
	if slot < -1 or slot >= progress.weapon_slots.size():
		return
	if _quick_switch_request > 0:
		if slot >= 0:
			_buffer_quick_input("weapon", slot)
		return
	var weapon := "" if slot == -1 else progress.weapon_slots[slot]
	if slot >= 0 and (weapon.is_empty() or progress.count(weapon) == 0):
		journal.notify("法器栏为空，按 B 装配")
		return
	if not coop_trial:
		_uses_wild_combat()
	var scope := _combat_scope()
	if slot >= 0 and scope != 0 and weapon != progress.held_weapon():
		var build := _combat_build(weapon)
		var request := coop.request_weapon_switch(build) if scope > 0 else wild.request_weapon_switch(build)
		if request <= 0:
			journal.notify("换持未完成，请检查法器栏")
			return
		_quick_switch_request = request
		_quick_switch_scope = scope
		_quick_switch_slot = slot
		_quick_switch_weapon = weapon
		journal.notify("正在换持%s" % Data.Equipment.weapon(weapon).name)
		return
	_equip_weapon_slot(slot)

func _equip_weapon_slot(slot: int) -> bool:
	if not progress.activate_weapon_slot(slot):
		return false
	_practice_borrowed_tide = false
	_update_held_prop()
	_commit()
	journal.notify("已装备%s" % Data.Equipment.weapon(progress.held_weapon()).name)
	return true

func _wait_for_weapon_switch() -> bool:
	if _quick_switch_request <= 0:
		return false
	journal.notify("等房主确认换持后再调整配装")
	return true

func _buffer_quick_input(kind: String, slot := -1, target := Vector3.INF) -> void:
	if journal.active_page.is_empty() and _quick_inputs.size() < QUICK_INPUT_LIMIT:
		_quick_inputs.append({"kind": kind, "slot": slot, "target": target,
			"scope": _quick_switch_scope, "time": Time.get_ticks_msec()})

func _clear_quick_switch() -> void:
	_quick_switch_request = 0
	_quick_switch_scope = 0
	_quick_switch_slot = -1
	_quick_switch_weapon = ""
	_quick_inputs.clear()

func _weapon_switch_resolved(request: int, accepted: bool, from_coop: bool) -> void:
	if _quick_switch_request <= 0 or request != _quick_switch_request or from_coop != (_quick_switch_scope > 0):
		return
	var scope := _quick_switch_scope
	var slot := _quick_switch_slot
	var weapon := _quick_switch_weapon
	_quick_switch_request = 0
	if scope != _combat_scope():
		_clear_quick_switch()
		return
	if not accepted or progress.weapon_slots[slot] != weapon or not _equip_weapon_slot(slot):
		var authority: Dictionary = coop.confirmed_weapon_preparation() if from_coop else wild.confirmed_weapon_preparation()
		_clear_quick_switch()
		if not authority.is_empty() and (authority.prepared != progress.weapon_slots or authority.weapon != progress.held_weapon()):
			progress.restore_weapon_preparation(authority.prepared, authority.weapon)
			_update_held_prop()
		if accepted or not authority.is_empty():
			_commit()
		journal.notify("换持未完成，请检查法器栏")
		return
	_drain_quick_inputs()

func _drain_quick_inputs() -> void:
	while _quick_switch_request == 0 and not _quick_inputs.is_empty():
		var input: Dictionary = _quick_inputs.pop_front()
		if input.scope != _combat_scope() or not journal.active_page.is_empty() \
				or ferry_side != 0 or party.travel_pending or Time.get_ticks_msec() - int(input.time) > QUICK_INPUT_LIFETIME_MS:
			_quick_inputs.clear()
			return
		match input.kind:
			"weapon":
				_select_weapon(input.slot)
			"basic":
				_basic_attack()
			"cast":
				_cast_slot(input.slot, input.target, true)

func _use_medicine_slot(slot: int) -> void:
	if ferry_side != 0 or party.travel_pending:
		return
	var medicine := progress.medicine_slots[slot]
	if medicine.is_empty():
		journal.notify("丹药栏为空，按 B 装配")
	else:
		_use_item(medicine)

func _movement_in_combat() -> bool:
	if practice != null:
		return false
	if weapon_combat_left > 0.0:
		return true
	if not in_trial and is_instance_valid(wild) and wild.attached:
		return bool(wild.frame.get("actor", {}).get("weapon_preparation_locked", false))
	return _near_engaged_enemy()

func _weapon_preparation_locked() -> bool:
	if not _pending_weapon_sale.is_empty() or _quick_switch_request > 0:
		return true
	if active_realm == "practice":
		return false
	if in_trial or ferry_side != 0 or (is_instance_valid(party) and party.travel_pending):
		return true
	if weapon_combat_left > 0.0:
		return true
	if is_instance_valid(wild) and wild.attached:
		var actor: Dictionary = wild.frame.get("actor", {})
		return bool(actor.get("weapon_preparation_locked", false))
	return _near_engaged_enemy()

func _near_engaged_enemy() -> bool:
	for foe: Enemy in _combat_enemies():
		if foe.health <= 0 or foe.behavior == "practice" or not _near(Vector2(foe.position.x, foe.position.z), Data.WeaponArts.ENGAGEMENT_RADIUS):
			continue
		if foe.encounter == "station":
			if foe.patrol_engaged:
				return true
		elif foe.windup > 0.0 or foe.recovery > 0.0 or (in_trial and _near(Vector2(foe.position.x, foe.position.z), 4.0)):
			return true
	return false

func _restore_wild_preparation(prepared: Array, held: String) -> void:
	progress.restore_weapon_preparation(prepared, held)
	_update_held_prop()
	_commit()
	journal.notify("已进入战斗，保持原有法器栏")

func _update_held_prop() -> void:
	_remove_view(held_prop)
	var weapon := Data.Equipment.weapon(_effective_weapon())
	held_prop = WeaponView.equip(character, weapon)

func _sync_wardrobe() -> void:
	wardrobe_view.present(progress.wardrobe_outfit(), progress.wardrobe_muted)
	wish_outfit_views = wardrobe_view.views.duplicate()
	mantle_view = null
	if not progress.equipped_mantle.is_empty():
		mantle_view = wish_outfit_views.get("back")
		wish_outfit_views.erase("back")

func _apply_wardrobe(outfit: Dictionary, feedback := "已应用外观") -> void:
	var trying_on := progress.tailoring == Data.Sect.Tailoring.ACCEPTED
	if not progress.wear_outfit(outfit):
		return
	if trying_on and progress.tailoring == Data.Sect.Tailoring.FITTED:
		feedback = "试穿完成，回织衣阁找绮罗领取绯樱门佩"
	_sync_wardrobe()
	_commit()
	journal.notify(feedback)

func _save_wardrobe(index: int, caption: String, outfit: Dictionary) -> void:
	if not progress.save_outfit(index, caption, outfit):
		return
	_commit()
	journal.notify("已保存方案「%s」" % progress.wardrobe_presets[index].name)

func _set_wardrobe_effect(id: String, enabled: bool) -> void:
	if not progress.set_wardrobe_effect(id, enabled):
		return
	_sync_wardrobe()
	_commit()
	if enabled and id == "star_bells":
		WardrobeEffects.play_chime(self)

func _return_site() -> Vector2:
	return Vector2(Data.TRIAL_EXIT.x, Data.TRIAL_EXIT.z)

var _frontier_camp := ""
var _frontier_respawn := {}

func _refresh_frontier_camp() -> void:
	var site := _frontier_here()
	var key := ""
	var anchor := Vector2.ZERO
	if not site.is_empty():
		for i in site.camps.size():
			var camp: Vector2 = site.camps[i]
			var camp_key := "%s/%d" % [site.id, i]
			if camp.distance_squared_to(_location()) <= (60 * 60 if _frontier_camp == camp_key else 48 * 48):
				key = camp_key
				anchor = camp
				break
	if key != _frontier_camp:
		for foe: Enemy in enemies.duplicate():
			if foe.encounter == "frontier":
				enemies.erase(foe)
				_remove_view(foe)
		_frontier_camp = key
	if key.is_empty():
		return
	var now := Time.get_ticks_msec()
	for i in (3 if int(site.level) >= 4 else 2):
		var slot := key + "/" + str(i)
		if int(_frontier_respawn.get(slot, 0)) > now:
			continue
		var found := false
		for foe: Enemy in enemies:
			if foe.appearance_seed == slot:
				found = true
				break
		if found:
			continue
		var point := anchor + Vector2(-3 + i * 3, 1 - i % 2 * 3)
		var type := posmod(int(site.id.trim_prefix(Data.Frontier.PREFIX)) + i, 4)
		var tier: int = site.level
		if i==0 and (site.id==Way.VILLAGE or (site.kind==3 and tier>=4)):
			type=0
		var entry := {"offset": Vector3.ZERO, "guardian": false, "appearance_seed": slot, "encounter": "frontier",
			"behavior": Data.Frontier.TIER_ART[tier], "species": Data.Frontier.SPECIES[type],
			"display_name": str(site.province) + str(Data.Frontier.CREATURES[type]), "health": 46 + 4 * tier}
		var foe := _spawn_foe(entry, _frontier_surface(point))
		foe.frontier_tier=tier
		foe.station_member=i
		if tier >= 2:
			foe.rite_kind = entry.behavior
			if foe.species=="wolf" and site.kind==3 and tier>=4 and foe.rite_kind!="thunder":
				foe.followup_rite="thunder"

func _frontier_surface(point: Vector2) -> Vector3:
	return Vector3(point.x, Data.Frontier.height(point), point.y)

func _frontier_here() -> Dictionary:
	if in_trial or not Data.Frontier.exterior(_location()):
		return {}
	return Data.Frontier.site(Data.Frontier.cell_at(_location()))

func _frontier_action(site: Dictionary) -> String:
	if site.is_empty() or not _near(site.point, 5.0):
		return ""
	return ["在村驿歇脚", "逛城镇集市", "进入独立秘境", "进入魔域深处"][site.kind]

func _travel(site_id: String) -> void:
	if _wait_for_travel():
		return
	var sites := Data.atlas_sites()
	var frontier := Data.Frontier.by_id(site_id)
	if not frontier.is_empty():
		sites = {site_id: frontier}
	if not sites.has(site_id):
		return
	if _defer_until_online_practice_exit(_travel.bind(site_id)):
		return
	journal.close_page()
	if site_id in Data.REALM_REWARD_ORDER or site_id == "practice":
		if in_trial and active_realm == site_id and oath_id.is_empty() and (site_id != "practice" or not enemies.is_empty()):
			return
		_replace_trial(site_id)
		return
	_load_map_transition("前往%s" % sites[site_id].title, _arrive_at_atlas_site.bind(site_id, sites[site_id]))

func _arrive_at_atlas_site(site_id: String, site: Dictionary) -> void:
	_clear_realm()
	var point: Vector2 = site.point
	var offset := 2.1 if site.has("actor") else 1.8
	if site_id==Way.CITY:
		frontier_journey.arrive_with_freight()
		_ground_teleport(point+frontier_journey.Streets.GATE+Vector2(-2,0),-PI*.5)
	else:
		_ground_teleport(point + Vector2(0, offset), site.get("arrival_yaw", 0.0))
	landscape.prepare_waypoint(site_id)
	sounds.play_cue("discover")
	_refresh_hud()
	journal.notify("已抵达%s" % site.title)

func _near_realm_gate() -> String:
	for id: String in Data.Wishes.TOKEN_NAMES:
		if id in ["frost", Data.PINE_CAMP]:
			continue
		var point: Vector2 = Data.site(id).point
		if _near(point, 1.85) and absf(player.position.y - landscape.road_height_at(point.x, point.y)) < 1.15:
			return id
	return ""

func _open_realm_gate(realm: String) -> void:
	if not Data.Wishes.TOKEN_NAMES.has(realm):
		return
	jump_buffer = 0.0
	journal.open_realm_wishes(realm)

func _set_realm_wish(realm: String, id: String) -> void:
	if in_trial or not progress.wish_book.select(realm, id, progress.items):
		return
	_commit()
	journal.notify("已取消祈愿" if id.is_empty() else "已祈愿%s" % Data.ITEMS[id][0])

func _redeem_realm_wish(realm: String) -> void:
	if in_trial:
		return
	var id := progress.wish_book.redeem(realm, progress.items)
	if id.is_empty():
		return
	progress.adjust(id, 1)
	_commit()
	journal.notify("印记换得%s" % Data.ITEMS[id][0])

func _choose_realm(realm_id: String, rule_id: String) -> void:
	if _wait_for_travel():
		return
	if realm_id not in Data.REALM_REWARD_ORDER or (not rule_id.is_empty() and not Data.OATHS.has(rule_id)):
		return
	journal.close_page()
	_replace_trial(realm_id, rule_id)

func _replace_trial(realm_id: String, rule_id := "") -> void:
	if _defer_until_online_practice_exit(_replace_trial.bind(realm_id, rule_id)):
		return
	var previous := outside_realm if in_trial else _trial_origin()
	var previous_facing := _outside_facing if in_trial else yaw
	if coop.available(realm_id):
		if coop.pending > 0:
			journal.notify("正在等待房主确认秘境")
			return
		_coop_return = previous
		_coop_return_facing = previous_facing
		coop.request(realm_id, rule_id, _combat_build())
		if coop.pending > 0:
			journal.notify("正在等待房主确认秘境")
		return
	_load_map_transition(_realm_loading_title(realm_id), _replace_local_trial.bind(realm_id, rule_id, previous, previous_facing))

func _replace_local_trial(realm_id: String, rule_id: String, previous: Vector2, previous_facing: float) -> void:
	_clear_realm(active_realm == "practice" and realm_id == "practice")
	_enter_trial(realm_id, previous, rule_id, false, previous_facing)

func _trial_origin() -> Vector2:
	_remember_journey_ground()
	return _journey_ground if _journey_ground.is_finite() else Data.GATE + Vector2(0, 2.3)

func _combat_build(weapon_override: Variant = null) -> Dictionary:
	var held: String = progress.held_weapon() if weapon_override == null else weapon_override
	var bar: Array = progress.slots
	if held != progress.held_weapon():
		bar = progress.weapon_art_loadouts.get(held, bar)
	var levels := {}
	for id: String in bar:
		if not id.is_empty():
			levels[id] = progress.skill_level(id)
	var medicines := {}
	for id: String in Data.Equipment.CONSUMABLES:
		medicines[id] = progress.count(id)
	return {"weapon": held, "prepared": progress.weapon_slots.duplicate(), "weapon_upgrades": progress.weapon_upgrades.duplicate(),
		"slots": bar.duplicate(), "levels": levels,
		"skill_levels": progress.skill_levels.duplicate(),
		"passive_levels": Data.passive_levels(progress.skill_levels),
		"max_health": progress.max_health(), "health": health, "mastery": progress.passive_bonus("mastery", held),
		"cultivation_rank": progress.rank_index(),
		"qi": qi, "cooldowns": cooldowns.duplicate(), "basic_cooldown": basic_cooldown, "combat_left": weapon_combat_left,
		"recovery_left": recovery_left, "jump_cooldown": jump_cooldown,
		"medicines": medicines, "medicine_cooldown": medicine_cooldown, "medicine_revision": party.medicine_revision,
		"road_rewarded": progress.road_rewarded, "star_form": progress.star_form, "tide_rune": progress.weapon_rune(held)}

func _on_wild_ground() -> bool:
	return not in_trial and ferry_side == 0 and not party.travel_pending and not Data.Frontier.exterior(_location())

func _may_fight_wild() -> bool:
	# A pending travel request leaves the current fight active until accepted.
	return not in_trial and ferry_side == 0 and enemies.is_empty() and not Data.Frontier.exterior(_location())

func _uses_wild_combat() -> bool:
	if Data.Frontier.exterior(_location()) and not in_trial:
		return false
	if not _online_practice_anchor.is_empty() or wild.practice_pending:
		return false
	wild.refresh_local()
	return wild.attached

func _sync_wild_frame(frame: Dictionary) -> void:
	if not _on_wild_ground() or frame.is_empty():
		return
	party.sync_ground_combat_poses(frame.get("combat_poses", {}))
	station_patrols.apply_shared(frame.enemies, frame.cleared)
	_sync_road_frame(frame.get("road", {}))
	_sync_network_spell_fields(frame.get("fields", []))
	for effect: Dictionary in frame.effects:
		if int(effect.id) > _wild_effect:
			_wild_effect = int(effect.id)
			_show_network_effect(effect)
	var row: Dictionary = frame.actor
	if row.is_empty() or not _may_fight_wild():
		return
	if _wild_actor_tag != wild.local_tag:
		_wild_actor_tag = wild.local_tag
		_wild_notice = 0
		_wild_dash_id = 0
		_wild_retreat_revision = 0
		spells.clear()
	health = float(row.health)
	qi = float(row.qi)
	cooldowns = row.cooldowns
	basic_cooldown = float(row.basic_cooldown)
	weapon_combat_left = float(row.get("combat_left", 0.0))
	medicine_cooldown = float(row.medicine_cooldown)
	recovery_left = float(row.get("recovery_left", 0.0))
	if int(row.get("combat_pose_scope", -1)) == party.teleport_revision():
		ward_health = float(row.get("ward_health", 0.0))
		ward_left = float(row.get("ward_left", 0.0))
	_sync_directional_jump(row, -wild.local_tag)
	_sync_combat_pose(row, -wild.local_tag)
	var notice_id := int(row.get("notice_id", 0))
	if notice_id > _wild_notice:
		_wild_notice = notice_id
		var detail := str(row.notice)
		if not detail.is_empty():
			journal.notify(detail)
	var dash_id := int(row.get("dash_id", 0))
	var directional_dash := _sync_directional_dash(row, -wild.local_tag)
	var retreat_revision := int(row.get("retreat_revision", 0))
	var dash_finished := int(row.get("dash_finished_revision", 0))
	var current_displacement := int(row.get("retreat_jump", -1)) == party.teleport_revision()
	if dash_id > _wild_dash_id:
		_wild_dash_id = dash_id
		if not directional_dash:
			if current_displacement and retreat_revision > _wild_retreat_revision and retreat_revision == dash_finished:
				_apply_spell_displacement(row.retreat_point)
			dash_left = float(row.dash_left)
			dash_direction = row.dash_direction
			dash_speed = float(row.dash_speed)
	if retreat_revision > _wild_retreat_revision:
		_wild_retreat_revision = retreat_revision
		if current_displacement and retreat_revision != int(row.get("jump_landing_revision", 0)) and retreat_revision != dash_finished:
			_apply_spell_displacement(row.retreat_point)
	if health <= 0.0:
		_reset_road()
		station_patrols.clear()
		_respawn_at_gate()
		wild.renew()
		journal.show_dialogue("一息尚存", "许照将你送回山门。已击退的巡猎目标仍有记录，调息后可回营地继续。")
	_refresh_hud()

func _enter_coop_trial(realm: String, rule: String) -> void:
	_load_map_transition(_realm_loading_title(realm), _mount_coop_trial.bind(realm, rule, coop.run_id))

func _mount_coop_trial(realm: String, rule: String, run: int) -> void:
	if coop.run_id != run:
		return
	journal.close_page()
	_clear_realm(false, true)
	_enter_trial(realm, _coop_return, rule, true, _coop_return_facing)
	if not coop.frame.is_empty():
		_sync_coop_trial(coop.frame)
	coop.update_loadout(_combat_build())
	journal.notify("已进入同游秘境 · %s" % Data.Realms.SITES[realm].title)

func _sync_room_runs() -> void:
	if is_instance_valid(coop):
		journal.set_realm_room_runs(coop.room_runs, coop.run_id)

func _sync_coop_trial(frame: Dictionary) -> void:
	if not coop_trial:
		return
	_coop_frame_number += 1
	var present_foes: Array[int] = []
	for row: Dictionary in frame.enemies:
		var id := int(row.id)
		var first := not _coop_foes.has(id)
		if first:
			_coop_foes[id] = _spawn_foe(row.entry, Data.TRIAL, true)
			_coop_foes[id].set_meta("pursuit_key", id)
		_coop_foes[id].apply_replica(row, first)
		present_foes.append(id)
	for id: int in _coop_foes.keys():
		if id not in present_foes:
			var foe := _coop_foes[id]
			if foe == realm_guardian:
				realm_guardian = null
			enemies.erase(foe)
			_remove_view(foe)
			_coop_foes.erase(id)
	var local_id := coop.multiplayer.get_unique_id()
	var present_peers: Array[int] = []
	for row: Dictionary in frame.participants:
		var peer_id := int(row.id)
		if peer_id == local_id:
			_coop_local = row
		elif party.members.has(peer_id):
			_sync_coop_teammate(peer_id, row)
			present_peers.append(peer_id)
	for peer_id: int in coop_teammates.keys():
		if peer_id not in present_peers:
			_remove_view(coop_teammates[peer_id])
			coop_teammates.erase(peer_id)
	if frost_mechanics != null:
		frost_mechanics.apply_replica(frame.get("frost", {}))
		frost_mechanics.clean = bool(_coop_local.get("frost_clean", true))
	if bell_mechanics != null:
		bell_mechanics.set_crack_visible(_bell_held())
		bell_mechanics.apply_replica(frame.get("bell", {}))
	if active_realm == Data.PINE_CAMP:
		_sync_coop_pine(frame)
	_sync_network_spell_fields(frame.get("fields", []))
	for effect: Dictionary in frame.get("effects", []):
		if int(effect.id) > _coop_effect_number:
			_coop_effect_number = int(effect.id)
			_show_network_effect(effect)
	if not _coop_local.is_empty():
		_sync_coop_player(_coop_local)
	if not coop_trial:
		return
	var chest_point: Variant = frame.get("chest_point", Vector3.INF)
	if chest_point is Vector3 and chest_point.is_finite() and not _coop_rewarded and not bool(_coop_local.get("claimed", false)):
		_show_trial_chest(chest_point, bool(frame.get("chest", false)))
	else:
		_hide_trial_chest()
	_refresh_hud()

func _show_network_effect(effect: Dictionary) -> void:
	if effect.has("feedback") or effect.has("sound"):
		var point: Variant = effect.get("point")
		if not point is Vector3 or player.position.distance_squared_to(point) > SHARED_EFFECT_RADIUS * SHARED_EFFECT_RADIUS:
			return
		if effect.has("feedback"):
			_combat_feedback(str(effect.feedback), point, int(effect.get("amount", 0)))
			return
		var sword := str(effect.get("sword_wave_weapon", ""))
		if not sword.is_empty():
			var facing := float(effect.get("sword_wave_facing", 0.0))
			SpellVfx.sword_wave(current_map, point, facing, Data.Equipment.weapon(sword))
		var key := str(effect.sound)
		if not effect.get("sound_is_art", false):
			sounds.play_cue(key)
		elif Data.SKILLS.has(key):
			sounds.play_art(Data.SKILLS[key])
	elif effect.has("projectile"):
		var design := ""
		var launch: Vector3 = effect.point
		if effect.has("weapon_id"):
			design = str(Data.Equipment.weapon(str(effect.weapon_id)).get("design", ""))
			var caster := int(effect.get("caster", 0))
			var friend: PartyAvatar = coop_teammates.get(caster) if coop_trial else party.remotes.get(caster)
			var holder: BoneAttachment3D = friend.weapon_view if is_instance_valid(friend) else null
			var api := coop.multiplayer if coop_trial else party.multiplayer
			var local_peer := api.get_unique_id() if api.has_multiplayer_peer() else 1
			if caster == local_peer:
				holder = held_prop
			launch = current_map.to_local(WeaponView.release_point(holder, design, current_map.to_global(launch)))
		SpellVfx.flight(current_map, launch, effect.finish, float(effect.width), effect.tint, str(effect.projectile), design)
	elif effect.get("trace", false):
		SpellRuntime.draw_trace(current_map, effect.point, effect.finish, float(effect.width), effect.tint)
	else:
		_impact(effect.point, float(effect.radius), effect.tint)

func _sync_network_spell_fields(rows: Array) -> void:
	var seen: Dictionary[String, bool] = {}
	for row: Dictionary in rows:
		var key := "%d:%d" % [int(row.owner), int(row.id)]
		seen[key] = true
		if _network_spell_fields.has(key):
			SpellRuntime.update_field_view(_network_spell_fields[key], row)
		else:
			_network_spell_fields[key] = SpellRuntime.create_field_view(current_map, row)
	for key: String in _network_spell_fields.keys():
		if not seen.has(key):
			_remove_view(_network_spell_fields[key])
			_network_spell_fields.erase(key)

func _clear_network_spell_fields() -> void:
	for field: Node3D in _network_spell_fields.values():
		_remove_view(field)
	_network_spell_fields.clear()

func _sync_coop_teammate(peer_id: int, row: Dictionary) -> void:
	var identity := party.members[peer_id]
	if not coop_teammates.has(peer_id):
		var teammate := PartyAvatar.new()
		coop_teammates[peer_id] = teammate
		current_map.add_child(teammate)
	var view := coop_teammates[peer_id]
	if view.get_meta("identity", {}) != identity:
		view.configure(identity.profile, identity.outfit, identity.weapon, identity.muted)
		view.set_meta("identity", identity)
	var jump_height := float(row.get("jump_height", 0.0))
	var jumping := float(row.get("jump_left", 0.0)) > 0.0 or jump_height > 0.08
	view.set_pose(row.point + Vector3.UP * jump_height, float(row.facing), _coop_frame_number, false, jumping,
		row.get("dash_authoritative", false) and float(row.get("dash_left", 0.0)) > 0.0)
	view.set_present(float(row.health) > 0.0)
	view.sync_combat_pose(row)
	view.sync_protection(row)

func _sync_coop_player(row: Dictionary) -> void:
	health = float(row.health)
	qi = float(row.qi)
	cooldowns = row.get("cooldowns", {})
	basic_cooldown = float(row.get("basic_cooldown", 0.0))
	medicine_cooldown = float(row.get("medicine_cooldown", 0.0))
	recovery_left = float(row.get("recovery_left", 0.0))
	_sync_directional_jump(row, coop.run_id)
	_sync_combat_pose(row, coop.run_id)
	var notice_id := int(row.get("notice_id", 0))
	if notice_id > _coop_notice_number:
		_coop_notice_number = notice_id
		journal.notify(str(row.notice))
	if oath_lit and not bool(row.get("lantern", oath_lit)):
		oath_lit = false
		OathView.extinguish_lantern(oath_view)
		journal.notify("灵灯熄灭，仍可挑战并领取普通奖励")
	var directional_dash := _sync_directional_dash(row, coop.run_id)
	var dash_now := not directional_dash and float(row.get("dash_left", 0.0)) > 0.0
	if not directional_dash and (dash_now or _coop_dash):
		player.position = row.point
		player.velocity = Vector3.ZERO
	_coop_dash = dash_now
	var retreat_revision := int(row.get("retreat_revision", 0))
	if retreat_revision > _coop_retreat_revision:
		_coop_retreat_revision = retreat_revision
		if retreat_revision != int(row.get("jump_landing_revision", 0)) and retreat_revision != int(row.get("dash_finished_revision", 0)):
			_apply_spell_displacement(row.retreat_point)

func _settle_coop_failure(resources: Dictionary) -> void:
	if not coop_trial:
		return
	cooldowns = resources.cooldowns
	medicine_cooldown = float(resources.medicine_cooldown)
	jump_cooldown = float(resources.jump_cooldown)
	_finish_failed_realm()

func _sync_combat_pose(row: Dictionary, scope: int) -> void:
	if scope < 0 and int(row.get("combat_pose_scope", -1)) != party.teleport_revision():
		return
	if _combat_pose_scope != scope:
		_combat_pose_scope = scope
		_network_combat_pose.reset()
		character.clear_combat_pose()
	_network_combat_pose.apply(character, row, character.rotation.y)

func _sync_coop_pine(frame: Dictionary) -> void:
	var route: String = frame.get("pine_route", "")
	if not route.is_empty() and pine_route != route:
		pine_route = route
		CampView.resolve_route(realm_decoration, route)
	var cargo := int(frame.get("pine_cargo", PineCargo.NONE))
	if cargo != pine_cargo:
		pine_cargo = cargo as PineCargo
		match pine_cargo:
			PineCargo.PURSUIT:
				CampView.set_cargo_state(realm_decoration, "pursuit")
			PineCargo.CAUGHT:
				CampView.set_cargo_state(realm_decoration, "caught")
			PineCargo.ESCAPED:
				CampView.set_cargo_state(realm_decoration, "escaped")
			PineCargo.CLAIMED:
				CampView.set_cargo_state(realm_decoration, "claimed")
	pine_ward = bool(_coop_local.get("pine_ward", false))

func _near_coop_bell() -> bool:
	if not coop_trial or bell_mechanics == null or not bell_mechanics.bell_marked:
		return false
	var offset := player.position - bell_mechanics.bell_center
	var radius := Vector2(offset.x, offset.z).length()
	return radius >= BellMechanics.BELL_RADIUS * 0.75 and radius <= BellMechanics.BELL_RADIUS + 1.24

func _enter_trial(realm_id := "trial", return_point := Vector2.INF, rule_id := "", shared := false, return_facing := INF) -> void:
	outside_realm = _trial_origin() if return_point == Vector2.INF else return_point
	_outside_facing = yaw if not is_finite(return_facing) else return_facing
	station_patrols.clear()
	_reset_road()
	spells.clear()
	_clear_network_spell_fields()
	in_trial = true
	coop_trial = shared
	active_realm = realm_id
	_load_realm_map(realm_id)
	sounds.set_cave(realm_id in ["frost",Data.Frontier.Waterworks.REALM])
	oath_id = rule_id
	oath_lit = rule_id == "lantern"
	if oath_lit:
		oath_view = OathView.mount_lantern(character.skeleton)
	distance = minf(distance, 4.4)
	pitch = maxf(pitch, 0.30)
	_teleport(Data.TRIAL_ENTRY, 0.0)
	if realm_id==Data.Frontier.Waterworks.REALM:
		frontier_journey.water.enter()
		_refresh_hud()
		return
	if realm_id in [Data.PINE_CAMP, Data.PINE_PRACTICE]:
		realm_decoration = CampView.build(current_map, Data.TRIAL)
		if realm_id == Data.PINE_PRACTICE:
			CampView.resolve_route(realm_decoration, "rescue")
			if fire_drill:
				_restart_practice_round()
				journal.notify("等火印预警出现，在灵狼附近按 Q 打断")
			else:
				_spawn_foe(Data.PINE_BOSS)
		elif not shared:
			journal.notify(Data.Realms.SITES[realm_id].summary)
		_refresh_hud()
		return
	var frontier := Data.Frontier.by_id(realm_id)
	var skin: String = frontier.get("skin", realm_id)
	var lineup := Data.Realms.lineup(skin)
	if realm_id == "practice":
		if practice != null:
			_restart_practice_round()
		else:
			practice_elapsed = 0
			_spawn_practice_targets()
			_refresh_hud()
		return
	elif lineup.is_empty():
		for offset: Vector3 in [Vector3(-3.4, 0, -0.9), Vector3(3.4, 0, -0.9), Vector3(0, 0, -3.7)]:
			lineup.append({"offset": offset, "guardian": is_zero_approx(offset.x)})
	else:
		realm_decoration = Data.Realms.decorate(current_map, skin, Data.TRIAL)
		var notice: String = Data.Realms.SITES[skin].summary
		match realm_id:
			"frost":
				notice = "避开蓝色扑击线，可引寒魄撞碎冰柱。"
			"bell":
				notice = "钟牢落下后，分两次按 F 内震脱困。"
		if not shared:
			journal.notify(notice)
	if realm_id == "frost":
		frost_mechanics = FrostMechanics.new()
		frost_mechanics.bind(current_map, Data.TRIAL)
	elif realm_id == "bell":
		bell_mechanics = BellMechanics.new()
		bell_mechanics.bind(current_map, Data.TRIAL)
		bell_mechanics.set_crack_visible(not shared)
	if not shared:
		for i in lineup.size():
			var entry: Dictionary = lineup[i]
			if not frontier.is_empty():
				var seed_id := realm_id.trim_prefix(Data.Frontier.PREFIX).to_int()
				var species_index := posmod(seed_id+i,Data.Frontier.SPECIES.size())
				entry["species"] = Data.Frontier.SPECIES[species_index]
				entry["display_name"] = str(frontier.province) + str(Data.Frontier.CREATURES[species_index]) + ("王" if entry.guardian else "")
				entry["appearance_seed"] = "%s/%d" % [realm_id,i]
				var offset: Vector3 = entry.offset
				offset.x *= -1.0 if seed_id % 2 == 0 else 1.0
				offset.z += (posmod(seed_id+i,3)-1)*0.6
				entry["offset"] = offset
			var foe := _spawn_foe(entry)
			if not frontier.is_empty() and int(frontier.kind)==3 and foe.guardian:
				foe.followup_rite=Way.extra_rite(skin)
			if not frontier.is_empty() and int(frontier.level) >= 3 and not foe.guardian:
				foe.rite_kind = skin
	_refresh_hud()

func _bell_held() -> bool:
	if coop_trial:
		return bool(_coop_local.get("held", false))
	return bell_mechanics != null and bell_mechanics.held()

func _hold_bell_player(delta: float) -> void:
	player.position = bell_mechanics.bell_center + Vector3.UP * 0.16
	player.velocity = Vector3.ZERO
	_jump_left = 0.0
	character.clear_combat_pose()
	_cancel_directional_dash()
	jump_buffer = 0.0
	windup_left = 0.0
	edge_grace = 0.0
	jump_held = false
	character.animate(delta)
	_update_camera(delta)

func _tick_realm_mechanics(delta: float, dodging: bool) -> void:
	if frost_mechanics != null:
		var valid := is_instance_valid(realm_guardian)
		var before := realm_guardian.position if valid else Vector3.ZERO
		var was_clean := frost_mechanics.clean
		var event := frost_mechanics.tick(delta, realm_guardian, player.position, dodging)
		if event.has("windup"):
			sounds.play_cue("wolf_gust")
		if valid and frost_mechanics.active:
			realm_guardian.animate_mechanic(delta, realm_guardian.position - before)
		if event.has("damage"):
			_apply_enemy_damage(int(event.damage), realm_guardian, true)
		elif event.has("lunge_contact"):
			recovery_left = Recovery.COMBAT_REST
		if not in_trial:
			return
		if was_clean and event.has("lunge_hit"):
			journal.notify("扑击命中，未达成踏雪无痕。仍可开匣领取通关奖励。")
		elif event.has("stagger"):
			sounds.play_cue("frost")
			journal.notify("冰柱碎裂，寒魄失衡 3.2 秒，承伤提高 50%")
	elif bell_mechanics != null:
		var was_held := bell_mechanics.held()
		var was_paused := bell_mechanics.guard_paused()
		var valid := is_instance_valid(realm_guardian)
		var note := bell_mechanics.tick(delta, player.position, valid)
		if valid and bell_mechanics.guard_paused():
			if not was_paused:
				realm_guardian.cancel_attack()
			realm_guardian.animate_mechanic(delta, Vector3.ZERO)
		if not was_held and bell_mechanics.held():
			_hold_bell_player(delta)
			player.reset_physics_interpolation()
		if not note.is_empty():
			sounds.play_cue("road_bell")
			journal.notify(note)

func _spawn_foe(entry: Dictionary, center := Data.TRIAL, replica := false) -> Enemy:
	var foe := Enemy.new()
	foe.configure_encounter(entry, center)
	foe.show_name_health = not (foe.guardian and in_trial and (active_realm in Data.REALM_REWARD_ORDER or active_realm.begins_with(Data.Frontier.PREFIX)))
	if foe.encounter == "station":
		if not replica:
			var home := StationPatrols.spawn_surface(foe.position, center, _station_patrol_surface)
			if not home.is_finite():
				foe.free()
				return null
			foe.position = home
		foe.setup_patrol_surface(_station_patrol_surface)
	if foe.encounter == "frontier":
		foe.setup_patrol_surface(_frontier_surface)
	current_map.add_child(foe)
	if not replica and practice == null and active_realm != "practice":
		var floor_level := Data.Frontier.floor_level(active_realm)
		if foe.encounter == "frontier":
			floor_level = _frontier_here().level
		foe.raise_level(maxi(floor_level, progress.rank_index()+1))
	if not replica:
		foe.struck.connect(_enemy_strike.bind(foe))
		foe.hazards_struck.connect(_enemy_hazards.bind(foe))
		foe.rite_struck.connect(_enemy_rite.bind(foe))
		foe.rite_started.connect(func(): sounds.play_cue(foe.rite_cue()))
		if foe.guardian and frost_mechanics != null:
			foe.interrupt_requested.connect(frost_mechanics.interrupt_windup)
	if in_trial and foe.guardian:
		realm_guardian = foe
	if foe.encounter != "station":
		enemies.append(foe)
	return foe

func _clear_realm(keep_practice_setup := false, keep_coop_run := false) -> void:
	_quick_inputs.clear()
	var had_sandbox := practice != null
	_stop_practice_sandbox()
	if in_trial:
		weapon_combat_left = 0.0
	if not keep_practice_setup:
		var had_loan := _practice_borrowed_tide
		_practice_borrowed_tide = false
		_practice_rune_previews.clear()
		if had_loan or had_sandbox:
			_update_held_prop()
	elif had_sandbox:
		_update_held_prop()
	if is_instance_valid(coop) and not keep_coop_run:
		coop.release()
	coop_trial = false
	for teammate: PartyAvatar in coop_teammates.values():
		_remove_view(teammate)
	coop_teammates.clear()
	_coop_foes.clear()
	_coop_local = {}
	_coop_effect_number = 0
	_coop_notice_number = 0
	_coop_rewarded = false
	_coop_dash = false
	_coop_retreat_revision = 0
	_cancel_ferry()
	_reset_road()
	station_patrols.clear()
	in_trial = false
	active_realm = ""
	practice_city = ""
	fire_drill = false
	fire_interrupts = 0
	_fire_loan = false
	_fire_was_interrupted = false
	sounds.set_cave(false)
	oath_id = ""
	oath_lit = false
	pine_route = ""
	pine_cargo = PineCargo.NONE
	pine_ward = false
	pine_courier = null
	realm_guardian = null
	if frost_mechanics != null:
		frost_mechanics.clear()
		frost_mechanics = null
	if bell_mechanics != null:
		bell_mechanics.clear()
		bell_mechanics = null
	_remove_view(oath_view)
	oath_view = null
	_hide_trial_chest()
	realm_chest_seed = -1
	spells.clear()
	_clear_protection()
	_clear_network_spell_fields()
	for foe in enemies:
		foe.queue_free()
	enemies.clear()
	_remove_view(realm_decoration)
	realm_decoration = null
	_unload_realm_map()
	journal.set_realm_map({})

func _remove_view(view: Node3D) -> void:
	if is_instance_valid(view):
		view.hide()
		view.queue_free()

func _oath_status() -> String:
	match oath_id:
		"sealed":
			return "封药 · 丹药停用"
		"lantern":
			return "护灯 · 灵灯完好" if oath_lit else "护灯 · 灵灯已熄灭"
	return ""

func _near_pine(offset: Vector3) -> bool:
	var spot := Data.TRIAL + offset
	return absf(player.position.y - spot.y) <= 1.4 and _near(Vector2(spot.x, spot.z), 1.9)

func _pine_interaction() -> String:
	if active_realm != Data.PINE_CAMP:
		return ""
	if pine_route.is_empty():
		if _near_pine(Data.PINE_CAPTIVE):
			return "rescue"
		if _near_pine(Data.PINE_WAGON):
			return "cargo"
	elif (pine_cargo == PineCargo.CAUGHT or (coop_trial and pine_cargo == PineCargo.CLAIMED)) and \
			not bool(_coop_local.get("cache_claimed", false)) and is_instance_valid(oath_chest) and _near_pine(Data.PINE_WAGON):
		return "cache"
	return ""

func _pine_status(objective: String) -> String:
	if pine_route.is_empty():
		return "北牢救符师，南侧货车追劫货。靠近后按 F 选择一路。"
	if pine_route == "rescue" and not enemies.is_empty():
		return "替命符可挡一次火印 · " + objective if pine_ward else "替命符已用 · " + objective
	match pine_cargo:
		PineCargo.PURSUIT:
			return "头目携货钥逃往东门，快追。"
		PineCargo.CAUGHT:
			return "已夺得货钥 · " + objective if not enemies.is_empty() else "货车旁可开押运箱，也可随营地宝匣一同领取。"
		PineCargo.ESCAPED:
			return "头目已逃 · " + objective
	return objective

func _start_pine_route(route: String) -> void:
	pine_route = route
	CampView.resolve_route(realm_decoration, route)
	_spawn_foe(Data.PINE_BOSS)
	if route == "rescue":
		pine_ward = true
		journal.notify("顾燧已脱困。替命符可挡一次狼王火印。")
	else:
		pine_cargo = PineCargo.PURSUIT
		pine_courier = _spawn_foe(Data.PINE_COURIER)
		journal.notify("驮钥角鹿带着货钥逃向东门，快截住它！")
	_refresh_hud()

func _escape_pine_courier() -> void:
	enemies.erase(pine_courier)
	_remove_view(pine_courier)
	pine_courier = null
	pine_cargo = PineCargo.ESCAPED
	CampView.set_cargo_state(realm_decoration, "escaped")
	journal.notify("驮钥角鹿已逃离东门，仍可挑战狼王。")
	if enemies.is_empty():
		_spawn_trial_chest()

func _pay_pine_cache() -> void:
	pine_cargo = PineCargo.CLAIMED
	progress.spirit_stones += PINE_CACHE_STONES
	CampView.set_cargo_state(realm_decoration, "claimed")

func _leave_trial(facing := PI) -> void:
	if _defer_until_online_practice_exit():
		return
	var protected_state: Dictionary = _practice_before.protection if practice != null else {}
	_clear_realm()
	_ground_teleport(outside_realm, facing)
	if not protected_state.is_empty():
		_restore_protection(protected_state)
	_refresh_hud()

func _ground_landing_point(site: Vector2, reference_y := INF) -> Vector3:
	return Vector3(site.x, landscape.road_height_at(site.x, site.y, reference_y) + 0.28, site.y)

func _ground_teleport(site: Vector2, facing: float, reference_y := INF) -> void:
	landscape.stream_frontier(site, true)
	_teleport(_ground_landing_point(site, reference_y), facing)
	if not in_trial and ferry_side == 0:
		_remember_journey_ground(true)
		station_patrols.refresh(site)

func _respawn_at_gate() -> void:
	_teleport(_spawn_position(), PI)
	_remember_journey_ground(true)
	health = progress.max_health()
	qi = 100.0
	recovery_left = 0.0

func _teleport(point: Vector3, facing: float) -> void:
	frontier_journey.end_ride()
	_stop_control_motion()
	_swimming = false
	_water_depth = 0.0
	_swim_boundary_notice = false
	player.floor_snap_length = _dry_floor_snap
	player.floor_max_angle = _dry_floor_angle
	_clear_protection()
	combat_feedback.clear()
	_quick_inputs.clear()
	_jump_left = 0.0
	character.clear_combat_pose()
	if is_instance_valid(party) and _online_practice_anchor.is_empty():
		party.mark_teleport()
	player.position = point
	if not in_trial and ferry_side == 0:
		_ground_region = Data.world_region_at(_location())
	player.velocity = Vector3.ZERO
	_cancel_directional_dash()
	_dodged_this_step = false
	player.reset_physics_interpolation()
	camera.position = point + Vector3(0, 2.4, 6.0).rotated(Vector3.UP, facing)
	character.rotation.y = facing + PI
	yaw = facing
	edge_grace = 0.0
	_update_camera(1.0)

func _enemy_hazards(zones: Array[Dictionary], damage: int, source: Enemy) -> void:
	if source.encounter == "station":
		if source in station_patrols.enemies and source.hits_hazards(zones, player.global_position):
			_apply_enemy_damage(damage, source, false)
		return
	var position_on_deck := Vector3(player.position.x, Data.TRIAL.y, player.position.z)
	if source.hits_hazards(zones, position_on_deck):
		_apply_enemy_damage(damage, source, false)

func _enemy_rite(zones: Array[Dictionary], damage: int, source: Enemy) -> void:
	var position_on_deck := player.position if source.encounter == "frontier" else Vector3(player.position.x, Data.TRIAL.y, player.position.z)
	if source in enemies and source.hits_hazards(zones, position_on_deck):
		_apply_enemy_damage(damage, source, true)

func _enemy_strike(origin: Vector3, radius: float, damage: int, source: Enemy = null) -> void:
	if absf(player.position.y - origin.y) > 0.80:
		return
	if _location().distance_to(Vector2(origin.x, origin.z)) > radius:
		return
	_apply_enemy_damage(damage, source, false)

func _apply_enemy_damage(damage: int, source: Enemy, boss_rite: bool) -> void:
	if health <= 0.0 or damage <= 0 or _in_sect():
		return
	if _dodged_this_step or dash_left > 0.0:
		recovery_left = Recovery.COMBAT_REST
		return
	if practice == null:
		weapon_combat_left = Data.WeaponArts.COMBAT_SECONDS
	if boss_rite and pine_ward and source != null and source.behavior == "pine_fire":
		pine_ward = false
		_combat_feedback("talisman", player.global_position)
		_impact(player.position, 1.4, Color("afefc7"))
		journal.notify("替命符燃尽，挡下这次狼王火印")
		_refresh_hud()
		return
	recovery_left = Recovery.COMBAT_REST
	if boss_rite and oath_lit:
		oath_lit = false
		OathView.extinguish_lantern(oath_view)
		_combat_feedback("lantern_out", player.global_position)
		journal.notify("灵灯熄灭，仍可挑战并领取普通奖励")
	if is_instance_valid(source):
		damage = Data.Frontier.hit_damage(damage, source.level, progress.rank_index() + 1)
	var applied := spells.guarded_damage(float(damage))
	var blocked := minf(ward_health, applied)
	var previous_health := health
	ward_health -= blocked
	health = maxf(0.0, previous_health - (applied - blocked))
	if blocked > 0.0:
		_combat_feedback("absorb", player.global_position, roundi(blocked))
		if ward_health <= 0.0:
			ward_left = 0.0
			_combat_feedback("shield_break", player.global_position)
	_combat_feedback("player_damage", player.global_position, roundi(previous_health - health))
	sounds.play_cue("guard" if blocked >= applied else "hurt")
	if health == 0:
		_jump_left = 0.0
		_cancel_directional_dash()
		character.clear_combat_pose()
		if practice != null:
			spells.clear()
			if fire_drill and is_instance_valid(realm_guardian):
				realm_guardian.cancel_attack()
			journal.notify("练习中倒下，按 U 重开一轮")
			_refresh_hud()
			return
		if in_trial:
			_finish_failed_realm()
			return
		spells.clear()
		_reset_road()
		station_patrols.clear()
		_respawn_at_gate()
		var recovery_text := "许照将你送回山门。西桥药车已退回起点，准备好了可以再试。"
		if source != null and source.encounter == "frontier":
			recovery_text = "护身玉将你送回山门。再出发前，可在天下舆图查看各地的镇守等级和妖兽术法。"
		elif source != null and source.encounter == "station":
			recovery_text = "许照将你送回山门。已击退的巡猎目标仍有记录，调息后可回营地继续。"
		journal.show_dialogue("一息尚存", recovery_text)
	else:
		_check_lotus()
		if blocked > 0 and (source in enemies or source in station_patrols.enemies):
			var counter_source := spells.counter_source
			var counter := spells.take_counter()
			if counter > 0:
				_impact(source.position, 0.82, Color("ffe3af"))
				_hit(source, counter, counter_source)
		_trigger_reactions()
	_refresh_hud()

func _closest_enemy(reach: float) -> Enemy:
	var closest: Enemy
	var distance := reach * reach
	for foe in _combat_enemies():
		var spot := Vector2(foe.position.x, foe.position.z)
		var squared := _location().distance_squared_to(spot)
		if squared <= distance:
			closest = foe
			distance = squared
	return closest

func _in_sect() -> bool:
	return not in_trial and is_instance_valid(player) and Data.Sect.contains(player.position)

func _combat_enemies() -> Array[Enemy]:
	if _in_sect():
		return []
	var local_foes: Array[Enemy]=enemies if station_patrols.enemies.is_empty() else enemies + station_patrols.enemies
	return local_foes if in_trial or frontier_journey.ridge.foes.is_empty() else local_foes+frontier_journey.ridge.foes

func _basic_attack() -> void:
	if frontier_journey.sailing or wild.practice_pending or _swimming:
		return
	if practice != null and health <= 0.0:
		return
	if _bell_held():
		journal.notify("钟牢中按 F 内震")
		return
	if _quick_switch_request > 0:
		_buffer_quick_input("basic")
		return
	if coop_trial:
		coop.attack(-1)
		return
	if _uses_wild_combat():
		wild.attack(-1)
		return
	if basic_cooldown > 0:
		return
	var weapon := Data.Equipment.weapon(_effective_weapon())
	_strike_basic(_closest_enemy(float(weapon.reach)), weapon)

func _strike_basic(target: Enemy, weapon: Dictionary) -> void:
	basic_cooldown = float(weapon.interval)
	var aim := target.position if target != null else Vector3.INF
	var origin := player.position
	var facing := _play_combat_pose(CombatPose.basic(str(weapon.family)), origin, aim)
	if weapon.family in Data.Equipment.LESSON_WEAPONS:
		var shot := Data.Equipment.ranged_shot(weapon, origin, aim, facing)
		var design := str(weapon.get("design", ""))
		var launch := current_map.to_local(WeaponView.release_point(held_prop, design, current_map.to_global(shot.start)))
		SpellVfx.flight(current_map, launch, shot.finish, shot.width, shot.tint, shot.style, design)
		sounds.play_cue(shot.cue)
	else:
		SpellVfx.sword_wave(current_map, origin, facing, weapon)
		sounds.play_cue("slash")
	if target == null:
		return
	recovery_left = Recovery.COMBAT_REST
	_impact(target.position, 0.8, Color("eeddb9"))
	var damage := roundi(float(weapon.damage) * _combat_damage_scale())
	if practice != null:
		_combat_feedback("enemy_damage", target.global_position, damage)
		practice.record_basic(_effective_weapon(), damage)
		_refresh_hud()
	else:
		weapon_combat_left = Data.WeaponArts.COMBAT_SECONDS
		_hit(target, damage)

func _combat_damage_scale() -> float:
	var bonus := (progress.passive_bonus("mastery", _effective_weapon()) if practice == null
		else practice.passive_bonus("mastery", _effective_weapon()))
	var rank_index := progress.rank_index() if practice == null else Data.RANKS.size() - 1
	var multiplier := progress.weapon_multiplier(_effective_weapon()) if practice == null and not _practice_borrowed_tide else 1.0
	return Data.combat_damage_scale(rank_index, bonus) * multiplier

func _spell_damage_scale() -> float:
	return float(Data.Equipment.weapon(_effective_weapon()).skill_scale) * _combat_damage_scale()

func _cast_hotbar_slot(index: int) -> void:
	if index not in range(Data.SKILL_KEYS.size()) or not journal.active_page.is_empty():
		return
	if _quick_switch_request > 0:
		_cast_slot(index)
		return
	var id := _effective_skill_slots()[index]
	if id.is_empty() or Data.SKILLS[id].has("trigger"):
		jump_buffer = 0.0
		if id.is_empty():
			journal.open_skill_slot(index)
		else:
			journal.open_page("skills")
		return
	_cast_slot(index)

func _cast_slot(index: int, target := Vector3.INF, aim_captured := false) -> void:
	if frontier_journey.sailing or ferry_side != 0 or party.travel_pending or wild.practice_pending:
		return
	if _swimming:
		journal.notify("游泳中，靠岸后可施术")
		return
	if practice != null and health <= 0.0:
		return
	if _bell_held():
		journal.notify("钟牢中按 F 内震")
		return
	if _quick_switch_request > 0:
		if target == Vector3.INF and not aim_captured:
			target = _camera_spell_target()
		_buffer_quick_input("cast", index, target)
		return
	var id := _effective_skill_slots()[index]
	if id.is_empty():
		journal.notify("此术法栏为空，按 K 装配")
		return
	var art: Dictionary = Data.SKILLS[id]
	if art.has("trigger"):
		journal.notify(art.description)
		return
	var jumping := _jump_left > 0.0 or wild.jump_pending or coop.jump_pending
	if (jumping and DirectionalJump.blocks_art(art)) \
			or (art.get("requires_ground", false) and _airborne_for_ground_art()):
		journal.notify("落地后可施展%s" % art.name)
		return
	var aimed: bool = art.effect in ["starfall", "tide_pool"] or art.get("aimed", false) or art.get("discharge_pool", false)
	if aimed:
		if target == Vector3.INF and not aim_captured:
			target = _camera_spell_target(art)
	elif aim_captured:
		target = Vector3.INF
	if id=="vine_pull":
		if cooldowns.get(id,0.0)>0: return
		if qi<float(art.cost):
			journal.notify("灵力不足")
			return
		if opening.cast_vine() or frontier_journey.water.cast_vine() or frontier_journey.ridge.cast_vine():
			qi-=float(art.cost)
			cooldowns[id]=float(art.cooldown)
			sounds.play_art(art)
			_refresh_hud()
		return
	if coop_trial:
		coop.cast_bound(index, target, _effective_weapon(), id)
		return
	# The three furnaces accept these learned arts as environmental targets.
	if id in ["hearth","hearth_draw"] and quest_interactions.can_practice_hearth():
		quest_interactions.cast_hearth(id)
		return
	if _uses_wild_combat():
		wild.cast_bound(index, target, _effective_weapon(), id)
		return
	_cast_art(id, art, target)

func _camera_spell_target(art: Dictionary = {}) -> Vector3:
	var viewport_rect := get_viewport().get_visible_rect()
	var aim := _ground_spell_aim_at(viewport_rect.get_center())
	var reach := float(art.get("reach", 0.0))
	if reach > 0.0 and art.has("damage") and art.get("type") != "遁诀":
		var ground_in_reach := aim.is_finite() and _location().distance_squared_to(Vector2(aim.x, aim.z)) <= reach * reach
		if not ground_in_reach:
			var target := _assisted_spell_target(reach)
			if target.is_finite():
				return target
	if aim.is_finite():
		return aim
	return player.position + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 24.0

func _assisted_spell_target(reach: float) -> Vector3:
	var origin := _location()
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var space := current_map.get_world_3d().direct_space_state
	var reach_squared := reach * reach
	var best_cost := INF
	var target := Vector3.INF
	for foe in _combat_enemies():
		if not is_instance_valid(foe) or foe.health <= 0 or not foe.is_visible_in_tree():
			continue
		var feet := foe.global_position
		var offset := Vector2(feet.x, feet.z) - origin
		var distance_squared := offset.length_squared()
		if distance_squared > reach_squared:
			continue
		var alignment := forward.dot(offset.normalized()) if distance_squared > 0.0001 else 1.0
		var cost := distance_squared + (1.0 - alignment) * reach_squared
		var body := feet + Vector3.UP * 0.75
		if alignment < SPELL_ASSIST_ALIGNMENT or cost >= best_cost or not camera.is_position_in_frustum(body):
			continue
		var probe := PhysicsRayQueryParameters3D.create(camera.global_position, body, 1, [player.get_rid()])
		if not space.intersect_ray(probe).is_empty():
			continue
		best_cost = cost
		target = feet
	return target

func _ground_spell_aim_at(pointer: Vector2) -> Vector3:
	var hit := _spell_hit_at(pointer)
	if hit.is_empty() or Vector3(hit.normal).y < 0.55:
		return Vector3.INF
	var point: Vector3 = hit.position
	var ground := _spell_surface(Vector2(point.x, point.z))
	if absf(ground.y - point.y) > 0.55 or not Vector2(ground.x, ground.z).is_equal_approx(Vector2(point.x, point.z)):
		return Vector3.INF
	if not in_trial and Data.WeaponArts.is_submerged(point):
		return Vector3.INF
	return point

func _spell_hit_at(pointer: Vector2) -> Dictionary:
	if not get_viewport().get_visible_rect().has_point(pointer):
		return {}
	var origin := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * camera.far, 1)
	query.exclude = [player.get_rid()]
	return current_map.get_world_3d().direct_space_state.intersect_ray(query)

func _spell_target(aim: Vector3, reach: float) -> Vector3:
	return _spell_surface(Data.FieldArts.aimed_point(player.position, character.rotation.y, aim, reach))

func _spell_surface(point: Vector2) -> Vector3:
	if in_trial:
		return Data.FieldArts.deck_surface(point, Data.TRIAL, Enemy.PLATFORM_BOUNDS)
	point = Data.Yunling.clamp_ground(point, Data.MAP_LIMIT)
	return Vector3(point.x, landscape.road_height_at(point.x, point.y, player.position.y + 1.0), point.y)

func _spell_pull(foe: Enemy, toward: Vector3, distance: float) -> Vector3:
	var result := Data.WeaponArts.pull_toward(foe.position, toward, distance, _pull_surface, _world_spell_sweep())
	return foe.position if not in_trial and Data.Sect.contains(result) else result

func _airborne_for_ground_art() -> bool:
	var clearance := player.position.y - _spell_surface(_location()).y
	return player.velocity.y > 0.5 or clearance > Data.WeaponArts.AIRBORNE_CLEARANCE \
		or (clearance > 0.10 and player.velocity.y < -0.5 and not player.is_on_floor())

func _spell_displace(direction: Vector2, distance: float) -> void:
	var origin := player.position
	var toward := origin + Vector3(direction.x, 0.0, direction.y) * distance
	var landing := Data.WeaponArts.pull_toward(origin, toward, distance, _displacement_surface, _world_spell_sweep())
	var displaced := not Vector2(landing.x, landing.z).is_equal_approx(_location())
	_apply_spell_displacement(landing + Vector3.UP * 0.10 if displaced else origin)

func _apply_spell_displacement(point: Vector3) -> void:
	_stop_control_motion()
	_jump_left = 0.0
	player.position = point
	player.velocity = Vector3.ZERO
	_cancel_directional_dash()
	player.reset_physics_interpolation()
	_update_camera(1.0)

func _displacement_surface(point: Vector2) -> Vector3:
	if in_trial and not Enemy.PLATFORM_BOUNDS.grow(-0.18).has_point(point - Vector2(Data.TRIAL.x, Data.TRIAL.z)):
		return Vector3.INF
	return _pull_surface(point)

func _pull_surface(point: Vector2) -> Vector3:
	var surface := _spell_surface(point)
	if frost_mechanics != null and frost_mechanics.blocks_walk(surface):
		return Vector3.INF
	if not in_trial and Data.WeaponArts.is_submerged(surface):
		return Vector3.INF
	return surface

func _check_lotus() -> void:
	if health > 0.0 and health < _effective_max_health() * 0.5 and "lotus" in _effective_skill_slots():
		_cast_art("lotus", Data.SKILLS.lotus, Vector3.INF, true)

func _trigger_reactions() -> void:
	var slots := _effective_skill_slots()
	if "counter" in slots:
		_cast_art("counter", Data.SKILLS.counter, Vector3.INF, true)
	for id in slots:
		if id.is_empty() or id == "counter":
			continue
		var art: Dictionary = Data.SKILLS[id]
		var trigger: String = art.get("trigger", "")
		if trigger == "hurt" or (trigger == "hurt_below_half" and health < _effective_max_health() * 0.5):
			_cast_art(id, art)

func _cast_art(id: String, art: Dictionary, target := Vector3.INF, automatic := false) -> void:
	if not automatic and _bell_held():
		return
	if cooldowns.get(id, 0.0) > 0:
		return
	var sandbox := practice != null
	var cost := 0.0 if automatic else float(art.cost)
	if not sandbox and not automatic and qi < cost:
		journal.notify("灵力不足")
		return
	if automatic:
		cooldowns[id] = float(art.cooldown)
	var level := practice.skill_level(id) if sandbox else progress.skill_level(id)
	var scale := Data.art_effect_scale(art, level, Data.Equipment.weapon(_effective_weapon()).family)
	if sandbox:
		_practice_cast_id = id
	var cast_origin := player.position
	var before_interrupts := fire_interrupts
	var accepted := spells.cast(self, art, scale, target, id if sandbox else "", practice.star_form if sandbox else null)
	if sandbox:
		_practice_cast_id = ""
		if accepted:
			practice.record_cast(id)
			for damage in _practice_cast_hits:
				practice.record_hit(id, damage)
		_practice_cast_hits.clear()
	if not accepted:
		return
	if not automatic:
		_play_combat_pose(CombatPose.art(art), cast_origin, target)
	if Recovery.offensive(art):
		recovery_left = Recovery.COMBAT_REST
	sounds.play_art(art)
	if fire_drill and id == "gust" and fire_interrupts == before_interrupts:
		if _location().distance_to(Vector2(realm_guardian.position.x, realm_guardian.position.z)) > float(art.radius):
			journal.notify("走到灵狼身边，再用回风罡打断")
		else:
			journal.notify("等火印预警出现，再按 Q 打断")
	if not sandbox:
		if int(art.get("damage", 0)) > 0:
			weapon_combat_left = Data.WeaponArts.COMBAT_SECONDS
		qi -= cost
	if not automatic:
		cooldowns[id] = FIRE_PRACTICE_RETRY if fire_drill and id == "gust" else float(art.cooldown)
	_refresh_hud()

func _play_combat_pose(kind: String, origin: Vector3, target: Vector3) -> float:
	var facing := character.rotation.y
	if kind.is_empty():
		return facing
	var aim := CombatPose.facing(origin, target, facing)
	var swing_facing := CombatPose.swing_facing(facing, aim)
	character.play_combat_pose(kind, -1.0, angle_difference(facing, swing_facing))
	return swing_facing

func _combat_feedback(kind: String, point: Vector3, amount := 0) -> void:
	combat_feedback.show_feedback(kind, point, amount)

func _hit(foe: Enemy, damage: int, source := "") -> void:
	if damage <= 0 or not is_instance_valid(foe) or _in_sect():
		return
	var station := foe.encounter == "station"
	if foe.encounter=="ridge":
		if foe not in frontier_journey.ridge.foes or in_trial: return
		recovery_left=Recovery.COMBAT_REST
		var old_hp:=foe.health
		var down:=foe.hit(damage)
		_combat_feedback("enemy_damage",foe.global_position,old_hp-foe.health)
		if down: frontier_journey.ridge.defeat(foe)
		return
	if foe not in (station_patrols.enemies if station else enemies):
		return
	recovery_left = Recovery.COMBAT_REST
	if practice != null:
		if foe in enemies:
			_combat_feedback("enemy_damage", foe.global_position, damage)
			var art_id := spells.hit_source if source.is_empty() else source
			if not _practice_cast_id.is_empty() and art_id == _practice_cast_id:
				_practice_cast_hits.append(damage)
			else:
				practice.record_hit(art_id, damage)
		return
	if foe == realm_guardian and frost_mechanics != null:
		damage = roundi(damage * frost_mechanics.damage_multiplier())
	var skill := spells.hit_source if source.is_empty() else source
	if foe.frontier_tier>0 and progress.rank_index()+1>foe.frontier_tier and foe.windup>0 and Data.SKILLS.has(skill) and skill not in Data.STARTER_ARTS:
		foe.interrupt_attack()
		damage=roundi(damage*1.35)
		_combat_feedback("interrupt",foe.global_position)
	var previous_health := foe.health
	var defeated := foe.hit(damage)
	_combat_feedback("enemy_damage", foe.global_position, previous_health - foe.health)
	if not defeated:
		return
	sounds.play_cue("foe")
	if station:
		station_patrols.defeat(foe)
		_settle_patrol_reward(foe.station_camp, foe.station_member)
		return
	var chest_drop := Vector3.INF
	if in_trial and foe == realm_guardian and Data.Wishes.TOKEN_NAMES.has(active_realm) and not is_instance_valid(oath_chest):
		chest_drop = Data.realm_chest_landing(foe.position, Enemy.PLATFORM_BOUNDS)
	enemies.erase(foe)
	foe.queue_free()
	if foe == realm_guardian:
		realm_guardian = null
		_tick_realm_mechanics(0.0, false)
	if foe.encounter=="archive":
		_refresh_hud()
		return
	if foe.encounter == "frontier":
		_frontier_respawn[foe.appearance_seed] = Time.get_ticks_msec() + 150000
		progress.defeated += 1
		_add_travel_reward(2 + foe.level, 3 + foe.level)
		_commit()
		return
	if foe.encounter == "road":
		if enemies.is_empty():
			journal.notify("妖狼已退，跟上药车" if road_event.phase == RoadEvent.Phase.ESCORT else "妖狼已退，靠近引妖符按 F 收掉")
		_refresh_hud()
		return
	if foe == pine_courier:
		pine_courier = null
		pine_cargo = PineCargo.CAUGHT
		CampView.set_cargo_state(realm_decoration, "caught")
		journal.notify("夺得货钥。清除余敌后可开启押运箱。")
	if active_realm == Data.PINE_PRACTICE:
		journal.notify("火印演练完成，可从归山阵离开")
		_refresh_hud()
		return
	if active_realm == "practice":
		if enemies.is_empty():
			var elapsed_ms := maxi(1, roundi(practice_elapsed * 1000.0))
			if progress.practice_best_ms == 0 or elapsed_ms < progress.practice_best_ms:
				progress.practice_best_ms = elapsed_ms
				journal.notify("刷新练功纪录：%.2f 秒" % (elapsed_ms / 1000.0))
			else:
				journal.notify("练功完成：%.2f 秒" % (elapsed_ms / 1000.0))
			_commit()
		return
	_grant_realm_defeat()
	if not enemies.is_empty():
		if chest_drop.is_finite():
			_show_trial_chest(chest_drop, false)
		_commit()
		return
	if oath_id.is_empty() and not Data.Wishes.TOKEN_NAMES.has(active_realm) and not progress.chapter_book.matches("clear", active_realm) \
		and not progress.commission_book.needs_realm_chest(active_realm, progress.commission_facts()):
		_settle_realm_clear()
	else:
		_spawn_trial_chest(chest_drop)
		_commit()

func _spawn_trial_chest(drop := Vector3.INF) -> void:
	if realm_chest_ready or not enemies.is_empty():
		return
	var wishes := Data.Wishes.TOKEN_NAMES.has(active_realm)
	var point := drop
	if is_instance_valid(oath_chest):
		point = oath_chest.position
	elif not point.is_finite():
		if wishes:
			return
		point = Data.OATH_CHEST
	realm_chest_seed = randi() if wishes else -1
	_show_trial_chest(point, true)

func _show_trial_chest(point: Vector3, ready: bool) -> void:
	var appeared := not is_instance_valid(oath_chest)
	if appeared:
		oath_chest = OathView.create_reward_chest(ready)
		oath_chest.position = point
		current_map.add_child(oath_chest)
	else:
		if oath_chest.position != point:
			oath_chest.position = point
		if realm_chest_ready == ready:
			return
		OathView.set_reward_chest_ready(oath_chest, ready)
	realm_chest_ready = ready
	var title := "营地宝匣" if active_realm == Data.PINE_CAMP else "试炼宝匣"
	if ready:
		var state := "已出现" if appeared else "封印已解除"
		journal.notify(title + state + "，靠近后按 F 开匣返程")
	else:
		journal.notify(title + "已落在首领倒下处，清除余敌后可开匣")

func _hide_trial_chest() -> void:
	_remove_view(oath_chest)
	oath_chest = null
	realm_chest_ready = false

func _near_trial_chest() -> bool:
	return is_instance_valid(oath_chest) and Data.in_realm_chest_reach(player.position, oath_chest.position)

func _can_claim_oath() -> bool:
	return realm_chest_ready and enemies.is_empty() and health > 0.0 and _near_trial_chest()

func _claim_trial_chest() -> void:
	if not _can_claim_oath():
		if _near_trial_chest() and not enemies.is_empty():
			journal.notify("宝匣封印尚在，击败剩余 %d 只敌人后可开启" % enemies.size())
		return
	if coop_trial:
		coop.claim_and_return()
		return
	_hide_trial_chest()
	var realm := active_realm
	var bonus := _settle_pine_route() if active_realm == Data.PINE_CAMP else ""
	bonus += _grant_wish_chest()
	if frost_mechanics != null and frost_mechanics.clean and progress.count(Data.FROST_TROPHY) == 0:
		progress.adjust(Data.FROST_TROPHY, 1)
		bonus += " · 获得披风「踏雪无痕」"
	if oath_id == "sealed" or oath_lit:
		var reward := progress.record_oath_clear(active_realm, oath_id)
		bonus += " · 完成%s挑战" % Data.OATHS[oath_id].title
		if not reward.is_empty():
			bonus += "，获得%s" % Data.MANTLES[reward][0]
	elif oath_id == "lantern":
		bonus += " · 灵灯已熄灭，领取普通奖励"
	_return_to_realm_origin()
	_settle_realm_clear(bonus + " · 已返回出发处", realm)

func _finish_failed_realm() -> void:
	var title: String = Data.site(active_realm).get("title", "秘境")
	health = progress.max_health()
	qi = 100.0
	recovery_left = 0.0
	basic_cooldown = 0.0
	_return_to_realm_origin()
	_save_journey()
	journal.notify("%s挑战未完成，已返回出发处" % title)

func _return_to_realm_origin() -> void:
	journal.close_page(false)
	_leave_trial(_outside_facing)

func _grant_wish_chest() -> String:
	var seed := realm_chest_seed
	realm_chest_seed = -1
	return _grant_realm_wish(active_realm, seed)

func _grant_realm_wish(realm: String, seed: int) -> String:
	var receipt := progress.wish_book.award(realm, seed, progress.items)
	if receipt.is_empty():
		return ""
	sounds.play_cue("relic" if str(Data.Equipment.weapon(receipt.item).get("quality", "")) == "epic" else "treasure")
	var title: String = Data.ITEMS[receipt.item][0]
	var mark: String = Data.Wishes.TOKEN_NAMES[realm]
	receipt["balance"] = progress.wish_book.balance(realm)
	if receipt.duplicate:
		progress.spirit_stones += int(receipt.stones)
	else:
		progress.adjust(receipt.item, 1)
	journal.show_chest_reward(realm, receipt, progress.held_weapon())
	return " · %s +1，重复%s折为 %d 灵石" % [mark, title, receipt.stones] if receipt.duplicate \
		else " · %s +1，获得%s" % [mark, title]

func _claim_coop_reward(receipt: Dictionary) -> void:
	var returning := coop_trial and bool(receipt.get("return_to_origin", false))
	if returning:
		_return_to_realm_origin()
	elif coop_trial and coop.run_id == int(receipt.serial):
		_coop_rewarded = true
		_hide_trial_chest()
	if not bool(receipt.get("award", true)):
		if returning:
			_save_journey()
			journal.notify("小队已通关，已返回出发处")
		return
	var realm: String = receipt.realm
	var rule: String = receipt.rule
	var bonus := _grant_realm_wish(realm, int(receipt.seed))
	if realm == "frost" and bool(receipt.get("frost_clean", false)) and progress.count(Data.FROST_TROPHY) == 0:
		progress.adjust(Data.FROST_TROPHY, 1)
		bonus += " · 获得披风「踏雪无痕」"
	if realm == Data.PINE_CAMP:
		bonus += _settle_coop_pine_reward(receipt)
	if rule == "sealed" or (rule == "lantern" and bool(receipt.get("lantern", false))):
		var reward := progress.record_oath_clear(realm, rule)
		bonus += " · 完成%s挑战" % Data.OATHS[rule].title
		if not reward.is_empty():
			bonus += "，获得%s" % Data.MANTLES[reward][0]
	elif rule == "lantern":
		bonus += " · 灵灯已熄灭，领取普通奖励"
	if returning:
		bonus += " · 已返回出发处"
	_settle_realm_clear(bonus, realm)

func _settle_coop_pine_reward(receipt: Dictionary) -> String:
	if receipt.get("pine_route", "") == "rescue" and (progress.pine_results & Data.PINE_RESCUED) == 0:
		progress.pine_results |= Data.PINE_RESCUED
		return " · 顾燧已回松岫镇试法台"
	var cargo := int(receipt.get("pine_cargo", PineCargo.NONE))
	var bonus := ""
	if cargo == PineCargo.CAUGHT:
		progress.spirit_stones += PINE_CACHE_STONES
		bonus = " · 押运箱追回 %d 枚灵石" % PINE_CACHE_STONES
	if cargo in [PineCargo.CAUGHT, PineCargo.CLAIMED] and (progress.pine_results & Data.PINE_CARGO) == 0:
		progress.pine_results |= Data.PINE_CARGO
		bonus += " · 松岫药铺到了新货"
	return bonus

func _settle_coop_cache() -> void:
	progress.spirit_stones += PINE_CACHE_STONES
	_commit()
	journal.notify("押运箱已开启，追回 %d 枚灵石" % PINE_CACHE_STONES)

func _grant_realm_defeat() -> void:
	progress.defeated += 1
	_add_travel_reward(Data.Realms.DEFEAT_STONES, Data.Realms.DEFEAT_XP)

func _settle_coop_defeat() -> void:
	_grant_realm_defeat()
	_commit()

func _settle_party_medicine(id: String) -> void:
	if progress.count(id) > 0:
		progress.adjust(id, -1)
		_commit()
		journal.notify("服用%s，气血恢复" % Data.Equipment.medicine(id).name)

func _receive_patrol_credit(camp: String, member: int, killed: bool) -> void:
	if Data.Stations.CAMPS.has(camp) and member in range(StationBook.CAMP_SIZE):
		_settle_patrol_reward(camp, member, not killed)

func _settle_patrol_reward(camp: String, member: int, assisted := false) -> void:
	var advanced := progress.station_book.record_defeat(camp, member)
	progress.station_book.foes_defeated += 1
	_add_travel_reward(StationBook.PATROL_FOE_STONES, StationBook.PATROL_FOE_XP)
	var step := progress.chapter_book.current()
	if step.get("event", "") == "hunt" and _chapter_hunt_camp(step) == camp:
		_record_chapter_event("hunt", step.site)
		return
	_commit()
	if advanced:
		journal.notify(_bounty_hint())
	elif assisted:
		journal.notify("巡猎助攻，获得 %d 枚灵石与 %d 点修为" % [StationBook.PATROL_FOE_STONES, StationBook.PATROL_FOE_XP])

func _settle_pine_route() -> String:
	if pine_route == "rescue" and (progress.pine_results & Data.PINE_RESCUED) == 0:
		progress.pine_results |= Data.PINE_RESCUED
		return " · 顾燧已回松岫镇试法台"
	var note := ""
	if pine_cargo == PineCargo.CAUGHT:
		_pay_pine_cache()
		note = " · 押运箱追回 %d 枚灵石" % PINE_CACHE_STONES
	if pine_cargo == PineCargo.CLAIMED and (progress.pine_results & Data.PINE_CARGO) == 0:
		progress.pine_results |= Data.PINE_CARGO
		note += " · 松岫药铺到了新货"
	return note

func _settle_realm_clear(bonus := "", cleared_realm := "") -> void:
	var realm := active_realm if cleared_realm.is_empty() else cleared_realm
	if frontier_journey.cleared(realm):
		bonus += " · 找回花溪桥钉，回东溪修桥"
	if progress.commission_book.record_wolf("clear", realm):
		bonus += " · 找回药箱，按 L 结算《寒辙寻车》"
	if not progress.chapter_book.record("clear", realm).is_empty():
		bonus += " · 章目已更新"
	var clears := int(progress.realm_clears.get(realm, 0))
	progress.realm_clears[realm] = clears + 1
	cosmetic_earned.emit("square_ink")
	var payout: Dictionary = Data.Realms.CLEAR_REWARDS.get(realm, {
		"stones": 0 if clears == 0 else 8, "xp": 24 if clears == 0 else 0,
	})
	var frontier := Data.Frontier.by_id(realm)
	if not frontier.is_empty():
		var tier: int = frontier.level
		payout = {"stones": tier * 5 + (10 if clears == 0 else 0), "xp": tier * 6 + (18 if clears == 0 else 0)}
	var loot := PackedStringArray()
	_add_travel_reward(payout.stones, payout.xp)
	if payout.stones > 0:
		loot.append("%d 枚灵石" % payout.stones)
	if payout.xp > 0:
		loot.append("%d 点修为" % payout.xp)
	var reward := ""
	if clears == 0:
		progress.adjust("stone", 1)
		loot.append("照脉灵砂")
		var weapon := Data.first_clear_weapon(realm)
		if not weapon.is_empty():
			reward += _grant_weapon(weapon)
		if progress.realm_clears.size() >= 5:
			reward += _grant_weapon("pine_ember")
	elif clears == 1:
		reward = _grant_weapon("cliff_guard")
	var result := "首通秘境" if clears == 0 else "试炼再胜"
	journal.notify("%s，获得%s%s%s" % [result, "、".join(loot), reward, bonus])
	if realm == "trial" and progress.stage == Data.Quest.TRIAL:
		progress.stage = Data.Quest.RETURN
	_commit()

func _grant_weapon(id: String) -> String:
	if progress.count(id) > 0:
		return ""
	progress.adjust(id, 1)
	return "、%s" % Data.Equipment.weapon(id).name

func _impact(point: Vector3, radius: float, tint: Color) -> void:
	SpellVfx.impact(current_map, point, radius, tint)
