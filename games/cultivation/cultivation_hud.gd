extends "res://scripts/interface.gd"

signal item_requested(item: String)
signal study_requested
signal slot_requested(skill: String, slot: int)
signal proficiency_requested(skill: String, invest: bool)
signal star_form_requested(form: String)
signal cast_requested(slot: int)
signal jump_requested
signal interaction_requested
signal weapon_requested(slot: int)
signal medicine_requested(slot: int)
signal travel_requested(site_id: String)
signal city_travel_requested(origin_id: String, destination_id: String)
signal city_marker_requested(site_id: String)
signal point_marker_requested(point: Vector2)
signal marker_clear_requested
signal city_recall_requested
signal chapter_track_requested(chapter_id: String)
signal chapter_travel_requested(chapter_id: String)
signal chapter_claim_requested(chapter_id: String)
signal commission_accept_requested(id: String)
signal commission_track_requested(id: String)
signal commission_travel_requested(id: String)
signal commission_claim_requested(id: String)
signal station_travel_requested(site_id: String)
signal realm_rule_requested(realm_id: String, rule_id: String)
signal realm_wish_requested(realm_id: String, item_id: String)
signal realm_redeem_requested(realm_id: String)
signal wardrobe_apply_requested(outfit: Dictionary)
signal wardrobe_save_requested(index: int, caption: String, outfit: Dictionary)
signal wardrobe_effect_requested(id: String, enabled: bool)
signal party_host_requested(port: int)
signal party_join_requested(address: String)
signal party_leave_requested
signal loadout_requested(category: String, item: String, slot: int)
signal purchase_requested(site: String, item: String)
signal sale_requested(site: String, id: String)
signal tide_rune_requested(weapon_id: String, rune: String)
signal practice_borrow_requested
signal practice_rune_requested(rune: String)
signal practice_rune_confirm_requested
signal practice_mode_requested(mode: String)
signal practice_weapon_requested(slot: int, id: String)
signal practice_skill_requested(slot: int, id: String)
signal practice_reset_requested(action: String)
signal practice_star_requested(form: String)
signal practice_star_confirm_requested
signal practice_exit_requested
signal setting_requested(option: String, value: Variant)
signal sound_preview_requested

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Map := preload("res://games/cultivation/cultivation_map.gd")
const RealmChart := preload("res://games/cultivation/cultivation_realm_chart.gd")
const Services := preload("res://games/cultivation/cultivation_services.gd")
const Help := preload("res://games/cultivation/cultivation_help.gd")
const ArtPreview := preload("res://games/cultivation/cultivation_art_preview.gd")
const SkillSchools := preload("res://games/cultivation/cultivation_skill_schools.gd")
const WardrobePanel := preload("res://games/cultivation/cultivation_wardrobe_panel.gd")
const PartyPanel := preload("res://games/cultivation/cultivation_party_panel.gd")
const PracticePanel := preload("res://games/cultivation/cultivation_practice_panel.gd")
const PracticeReadout := preload("res://games/cultivation/cultivation_practice_readout.gd")
const SettingsPanel := preload("res://games/cultivation/cultivation_settings_panel.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")
const HotbarSlot := preload("res://games/cultivation/cultivation_hud_slot.gd")
const ChestRewardPanel := preload("res://games/cultivation/cultivation_chest_reward_panel.gd")
const PropModels := preload("res://games/cultivation/cultivation_prop_models.gd")
const PropPreview := preload("res://games/cultivation/cultivation_prop_preview.gd")
const WeaponView := preload("res://games/cultivation/cultivation_weapon_view.gd")
const Minimap := preload("res://games/cultivation/cultivation_minimap.gd")
const AtlasDetails := preload("res://games/cultivation/cultivation_atlas_details.gd")
const BossHud := preload("res://games/cultivation/cultivation_boss_hud.gd")
const PAPER := UiStyle.PAPER
const SAGE := UiStyle.MUTED
const GOLD := UiStyle.GOLD
const SIDE_MENU_WIDTH := 240.0
const SIDE_MENU_GAP := 6
const SIDE_BUTTON_HEIGHT := 36
const PAGES := { "map": "地图 M", "quest": "任务 L", "bag": "背包 B", "skills": "术法 K" }
const WAYPOINT_ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
const BAG_FILTERS := {"all": "全部", "weapon": "法器", "manual": "秘笈", "supply": "补给", "token": "信物"}
const BAG_MARK_PREFIX := "RealmMark_"
const SHOP_TABS := {
	Services.ALL_STOCK: "全部货品", "forge": "赤砂坊 · 法器", "marsh": "芦灯驿 · 丹药", "pine_town": "松岫镇 · 药铺",
}
const WEAPON_COMPARISON_STATS := [
	["damage", "普攻伤害", "%.0f"], ["reach", "攻击距离", "%.2f 米"],
	["interval", "攻击间隔", "%.2f 秒"], ["skill_scale", "术法倍率", "%.2f×"],
]
const COMMISSION_STATES := {"available": "可接取", "active": "进行中", "ready": "待领取", "claimed": "已领取"}

var progress: Progress
var active_page := ""
var player_map := Vector2.ZERO
var _realm_map_state: Dictionary = {}
var _realm_chart: RealmChart
var _map_show_overworld := false
var target_map := Vector2.INF
var station_target_map := Vector2.INF
var tracked_site := Vector2.INF
var _atlas_point := Vector2.INF
var _atlas_detail_mode := false
var _atlas_detail_site := ""
var _atlas_detail_choices: Array[String] = []
var _atlas_chart: Map
var _atlas_details: AtlasDetails
var city_origin := ""
var city_travel_origin := ""
var _city_travel_pending := false
var selected_city := ""
var selected_chapter := ""
var selected_commission := ""
var wish_realm := ""
var realm_wishes_locked := false
var _realm_room_runs: Dictionary = {}
var _realm_room_run := 0
var wardrobe_profile: Dictionary = {}
var wardrobe_panel: WardrobePanel
var weapon_preparation_locked := false:
	set(value):
		if weapon_preparation_locked == value:
			return
		weapon_preparation_locked = value
		if active_page in ["bag", "shop"]:
			refresh_page()
var proficiency_pending := false
var proficiency_refund_allowed := true
var in_rune_practice := false
var practice_rune_weapon := ""
var practice_rune := ""
var practice_weapon_borrowed := false
var practice_state: Dictionary = {}
var practice_panel: PracticePanel
var practice_quick: Button
var party_state: Dictionary = {}
var party_panel: PartyPanel
var party_from_settings := false
var party_count_label: Label
var settings_values: Dictionary = {}
var settings_display_available := true
var settings_panel: SettingsPanel
var title_label: Label
var nickname_label: Label
var rank_button: Button
var rank_details: VBoxContainer
var rank_meter: ProgressBar
var rank_progress_label: Label
var rank_bonuses_label: Label
var rank_next_label: Label
var rank_practice_hint: Label
var _shown_rank_xp := -1
var objective_label: Label
var activity_title: Label
var oath_status: Label
var road_status: Label
var waypoint_navigation: Button
var road_activity := "":
	set(value):
		if road_activity == value:
			return
		road_activity = value
		if is_instance_valid(road_status):
			road_status.text = value
			road_status.visible = not value.is_empty()
var interaction_label: Label
var notice_label: Label
var notice_timer: Timer
var health_meter: ProgressBar
var qi_meter: ProgressBar
var notice_card: PanelContainer
var notice_stack: VBoxContainer
var chest_reward: ChestRewardPanel
var hotkeys: Array[Button] = []
var weapon_keys: Array[Button] = []
var medicine_keys: Array[Button] = []
var health_value: Label
var qi_value: Label
var protection_status: HBoxContainer
var ward_status: Label
var guard_status: Label
var medicine_status: Label
var location_card: PanelContainer
var tracker_card: PanelContainer
var minimap: Minimap
var practice_readout: PracticeReadout
var boss_hud: BossHud
var _tracker_stack: VBoxContainer
var combat_card: PanelContainer
var field_menu: VBoxContainer
var controls_hint: PanelContainer
var quick_menu: VBoxContainer
var _quest_quick: Button
var _quest_ready_badge: PanelContainer
var _quest_ready_count: Label
var _ready_chapters: Array[String] = []
var _ready_commissions: Array[String] = []
var _settled_chapters := 0
var _settled_commissions := 0
var jump_button: Button
var jump_status: Label
var interaction_button: Button
var _interaction_keycap: Control
var dimmer: ColorRect
var page_panel: PanelContainer
var page_title: Label
var page_tabs: HFlowContainer
var modal_extent := Vector2(868, 592)
var page_content: VBoxContainer
var scroll: ScrollContainer
var exit_action: Callable
var help_search: LineEdit
var atlas_tools: HBoxContainer
var atlas_search: LineEdit
var atlas_list_button: Button
var atlas_inspect_button: Button
var show_atlas_list := false
var show_field_rubbings := false
var skill_tools: VBoxContainer
var skill_search: LineEdit
var skill_filter: OptionButton
var skill_school_button: Button
var _show_skill_schools := false
var _skill_school_family := ""
var skill_points: Label
var skill_loadout: Label
var skill_passive_summary: Label
var skill_selection_status: Label
var skill_shortcuts: Array[Button] = []
var skill_select_buttons: Dictionary[String, Button] = {}
var skill_selected := ""
var skill_slot_destination := -1
var loadout_label: Label
var inventory_health := 100.0
var inventory_medicine_cooldown := 0.0
var inventory_medicine_sealed := false
var bag_filter := "all"
var selected_bag_item := ""
var bag_items_scroll: ScrollContainer
var bag_detail_content: VBoxContainer
var bag_medicine_preview: Label
var shop_site := Services.ALL_STOCK
var shop_item := ""
var shop_owned := false
var shop_catalog_scroll: ScrollContainer
var shop_near_pine := false:
	set(value):
		if shop_near_pine == value:
			return
		shop_near_pine = value
		if active_page == "shop" and not shop_owned and shop_site in [Services.ALL_STOCK, "pine_town"]:
			refresh_page()
var shop_ground_access := true:
	set(value):
		if shop_ground_access == value:
			return
		shop_ground_access = value
		if active_page == "shop":
			refresh_page()
var shop_sale_pending := false:
	set(value):
		if shop_sale_pending == value:
			return
		shop_sale_pending = value
		if active_page == "shop":
			refresh_page()

func setup(nickname: String, exit: Callable) -> void:
	exit_action = exit
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_theme()
	UiStyle.apply_theme(theme)
	_build_hud_shade()
	_build_left(nickname)
	_build_tracker()
	_build_status()
	_build_quick_menu()
	quick_menu.minimum_size_changed.connect(_layout_gameplay, CONNECT_DEFERRED)
	_tracker_stack.minimum_size_changed.connect(_layout_gameplay, CONNECT_DEFERRED)
	combat_card.minimum_size_changed.connect(_layout_gameplay, CONNECT_DEFERRED)
	field_menu.minimum_size_changed.connect(_layout_gameplay, CONNECT_DEFERRED)
	_build_overlay()
	move_child(notice_stack, -1)
	dimmer.visibility_changed.connect(_layout_top_center)
	dimmer.visibility_changed.connect(_sync_practice_readout)
	resized.connect(_layout_gameplay)
	_layout_gameplay()

func button(text: String, kind: String = "", action: Callable = Callable(), filled: bool = false) -> Button:
	var control := super.button(text, kind, action, filled)
	UiStyle.button_skin(control, filled)
	control.custom_minimum_size.y = 34
	return control

func _build_left(nickname: String) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	location_card = _hud_card(column, Vector2(17, 9))
	location_card.name = "LocationCard"
	_mount_at(location_card, Control.PRESET_TOP_LEFT, Vector2.ZERO)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	heading.add_child(_glyph("map", GOLD, 23))
	title_label = label("青岚山门", 25, UiStyle.HUD_LIGHT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(title_label)
	var sprig := Control.new()
	sprig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprig.custom_minimum_size = Vector2(53, 21)
	sprig.size_flags_vertical = Control.SIZE_SHRINK_END
	sprig.draw.connect(func(): _draw_location_sprig(sprig))
	heading.add_child(sprig)
	column.add_child(heading)
	nickname_label = label(nickname, 17, PAPER)
	nickname_label.tooltip_text = nickname
	nickname_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(nickname_label)
	_build_rank_progress(column)
	column.add_child(_hairline())
	var party_row := HBoxContainer.new()
	party_row.add_theme_constant_override("separation", 5)
	column.add_child(party_row)
	var party := _shortcut("同游", "P", "party", open_page.bind("party"))
	party.name = "PartyButton"
	party.custom_minimum_size.x = 93
	party.tooltip_text = "联机房间 · P"
	party_row.add_child(party)
	var settings := _shortcut("设置", "Esc", "settings", open_page.bind("settings"))
	settings.name = "CultivationSettingsButton"
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_row.add_child(settings)
	party_count_label = label("", 13, GOLD)
	party_count_label.name = "PartyWorldStatus"
	party_count_label.hide()
	column.add_child(party_count_label)

func _draw_location_sprig(canvas: Control) -> void:
	var gold := UiStyle.HUD_FRAME
	canvas.draw_polyline(PackedVector2Array([Vector2(2, 18), Vector2(22, 17), Vector2(38, 13), Vector2(50, 6)]), gold, 1.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(25, 16), Vector2(32, 8), Vector2(42, 6), Vector2(35, 13)]), gold)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(38, 13), Vector2(45, 10), Vector2(52, 11), Vector2(47, 14)]), gold)

func _build_rank_progress(parent: VBoxContainer) -> void:
	rank_button = button("", "", _toggle_rank_details)
	rank_button.name = "CultivationRankButton"
	rank_button.toggle_mode = true
	rank_button.custom_minimum_size.y = 23
	rank_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	rank_button.add_theme_font_size_override("font_size", 14)
	UiStyle.hud_button_skin(rank_button, false, Vector2(8, 1), 6)
	parent.add_child(rank_button)
	rank_meter = _meter(UiStyle.JADE, 4)
	rank_meter.name = "RankExperienceMeter"
	parent.add_child(rank_meter)
	rank_details = VBoxContainer.new()
	rank_details.name = "CultivationRankDetails"
	rank_details.add_theme_constant_override("separation", 3)
	rank_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rank_progress_label = _paragraph("", 13, UiStyle.JADE)
	rank_progress_label.name = "RankProgress"
	rank_details.add_child(rank_progress_label)
	rank_bonuses_label = _paragraph("", 13, PAPER)
	rank_bonuses_label.name = "RankBonuses"
	rank_details.add_child(rank_bonuses_label)
	rank_next_label = _paragraph("", 12, SAGE)
	rank_next_label.name = "RankNext"
	rank_details.add_child(rank_next_label)
	var practice_rank: Dictionary = Data.RANKS.back()
	rank_practice_hint = _paragraph("试法按%s计伤害（+%d%%）" % [practice_rank.title, practice_rank.damage], 12, GOLD)
	rank_practice_hint.name = "RankPracticeHint"
	rank_details.add_child(rank_practice_hint)
	parent.add_child(rank_details)
	rank_details.hide()
	_sync_rank_progress()

func _toggle_rank_details() -> void:
	rank_details.visible = not rank_details.visible
	rank_button.set_pressed_no_signal(rank_details.visible)
	_layout_gameplay()
	_sync_rank_progress()

func _sync_rank_progress() -> void:
	rank_practice_hint.visible = _in_practice_sandbox()
	if _shown_rank_xp == progress.xp:
		return
	_shown_rank_xp = progress.xp
	var summary := progress.rank_summary()
	rank_button.text = summary.title
	rank_progress_label.text = "修为已圆满" if summary.capped else "本阶修为 %d / %d" % [summary.current, summary.required]
	rank_button.tooltip_text = "查看境界加成 · " + rank_progress_label.text
	rank_meter.max_value = maxf(1.0, float(summary.required))
	rank_meter.value = rank_meter.max_value if summary.capped else float(summary.current)
	rank_bonuses_label.text = "气血上限 +%d · 伤害 +%d%%" % [summary.health_bonus, summary.damage_bonus]
	rank_next_label.text = "已至最高境界" if summary.capped else "再得 %d 修为晋入%s" % [summary.remaining, summary.next_title]

func _build_tracker() -> void:
	_tracker_stack = VBoxContainer.new()
	_tracker_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracker_stack.add_theme_constant_override("separation", 9)
	_mount_at(_tracker_stack, Control.PRESET_TOP_RIGHT, Vector2.ZERO)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	tracker_card = _card(column, Color("173229dc"))
	tracker_card.name = "QuestTracker"
	minimap = Minimap.new()
	minimap.name = "LiveMinimap"
	minimap.map_requested.connect(open_page.bind("map"))
	_tracker_stack.add_child(minimap)
	_tracker_stack.add_child(tracker_card)
	practice_readout = PracticeReadout.new()
	practice_readout.name = "PracticeLiveReadout"
	practice_readout.size_flags_horizontal = Control.SIZE_SHRINK_END
	_tracker_stack.add_child(practice_readout)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	heading.add_child(_glyph("journal", GOLD, 17))
	activity_title = label("青岚山记", 16, UiStyle.HUD_LIGHT)
	activity_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	activity_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(activity_title)
	column.add_child(heading)
	objective_label = _paragraph("", 14, PAPER)
	objective_label.add_theme_constant_override("line_spacing", 2)
	column.add_child(objective_label)
	oath_status = _paragraph("", 13, UiStyle.JADE)
	oath_status.name = "OathStatus"
	oath_status.hide()
	column.add_child(oath_status)
	road_status = _paragraph(road_activity, 14, GOLD)
	road_status.name = "RoadEventStatus"
	road_status.visible = not road_activity.is_empty()
	column.add_child(road_status)
	waypoint_navigation = button("", "", open_page.bind("map"))
	waypoint_navigation.name = "RouteWaypointButton"
	waypoint_navigation.alignment = HORIZONTAL_ALIGNMENT_LEFT
	waypoint_navigation.custom_minimum_size.y = 27
	waypoint_navigation.add_theme_font_size_override("font_size", 13)
	waypoint_navigation.tooltip_text = "箭头相对当前视角，点击查看舆图"
	waypoint_navigation.hide()
	column.add_child(waypoint_navigation)

func _build_hud_shade() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.43, 1.0])
	gradient.colors = PackedColorArray([Color("14281e00"), Color("14281e3b"), Color("0c2118ab")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2.DOWN
	texture.width = 4
	texture.height = 256
	var shade := TextureRect.new()
	shade.name = "HudShade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = texture
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -226.0

func _build_field_menu() -> void:
	field_menu = VBoxContainer.new()
	field_menu.name = "IslandFieldMenu"
	field_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field_menu.add_theme_constant_override("separation", SIDE_MENU_GAP)
	_mount_at(field_menu, Control.PRESET_BOTTOM_LEFT, Vector2.ZERO)
	var tips := VBoxContainer.new()
	tips.alignment = BoxContainer.ALIGNMENT_CENTER
	tips.add_theme_constant_override("separation", 2)
	tips.add_child(label("游戏提示", 15, UiStyle.HUD_LIGHT))
	var controls := label("按住 Alt 显示鼠标\nWASD 移动 · 空格跳跃\n左键普攻 · Shift 疾跑", 12, PAPER)
	controls.add_theme_constant_override("line_spacing", 1)
	tips.add_child(controls)
	controls_hint = _hud_card(tips, Vector2(14, 5))
	controls_hint.name = "GameplayTips"
	controls_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field_menu.add_child(controls_hint)
	var actions := HBoxContainer.new()
	actions.name = "IslandFieldActions"
	actions.add_theme_constant_override("separation", SIDE_MENU_GAP)
	var shop := _shortcut("商店", "H", "bag", open_page.bind("shop"))
	shop.name = "ShopQuickButton"
	shop.custom_minimum_size.y = SIDE_BUTTON_HEIGHT
	shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(shop)
	var challenges := _shortcut("秘境", "G", "skills", open_page.bind("challenges"))
	challenges.name = "RealmChallengesButton"
	challenges.tooltip_text = "秘境挑战 · G"
	challenges.custom_minimum_size.y = SIDE_BUTTON_HEIGHT
	challenges.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(challenges)
	field_menu.add_child(actions)

func _build_status() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	var gauges := HBoxContainer.new()
	gauges.add_theme_constant_override("separation", 18)
	column.add_child(margin(gauges, 6, 0, 6, 0))
	health_value = _combat_label("", 15, PAPER)
	health_meter = _resource(gauges, "气血", health_value, Color("ffa597"))
	health_meter.name = "HealthMeter"
	qi_value = _combat_label("", 15, UiStyle.JADE)
	qi_meter = _resource(gauges, "灵力", qi_value, Color("a1e0c7"))
	qi_meter.name = "QiMeter"

	protection_status = HBoxContainer.new()
	protection_status.name = "ProtectionStatus"
	protection_status.add_theme_constant_override("separation", 14)
	protection_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ward_status = _combat_label("", 13, UiStyle.HUD_LIGHT)
	ward_status.name = "WardStatus"
	protection_status.add_child(ward_status)
	guard_status = _combat_label("", 13, UiStyle.JADE)
	guard_status.name = "GuardStatus"
	guard_status.tooltip_text = "归元护体 · 所受伤害降低 75%"
	protection_status.add_child(guard_status)
	ward_status.hide()
	guard_status.hide()
	protection_status.hide()
	column.add_child(protection_status)

	var hotbar := HBoxContainer.new()
	hotbar.name = "SkillHotbar"
	hotbar.add_theme_constant_override("separation", 8)
	column.add_child(hotbar)
	for index in Data.SKILL_KEYS.size():
		var chip := HotbarSlot.new()
		chip.name = "CombatSkill" + Data.slot_label(index)
		chip.setup(Data.slot_label(index), cast_requested.emit.bind(index))
		hotbar.add_child(chip)
		hotkeys.append(chip)

	var loadout := HBoxContainer.new()
	loadout.add_theme_constant_override("separation", 7)
	loadout.add_child(_glyph("weapon", UiStyle.HUD_LIGHT, 22))
	loadout_label = _combat_label("", 15, PAPER)
	loadout_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	loadout_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout.add_child(loadout_label)
	_add_loadout_keys(loadout, Data.WEAPON_KEYS, weapon_keys, weapon_requested.emit, "CombatWeapon")
	loadout.add_child(_vertical_rule())
	loadout.add_child(_glyph("medicine", UiStyle.JADE, 19))
	_add_loadout_keys(loadout, Data.MEDICINE_KEYS, medicine_keys, medicine_requested.emit, "CombatMedicine")
	medicine_status = _combat_label("", 14, PAPER)
	medicine_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	medicine_status.custom_minimum_size.x = 36
	loadout.add_child(medicine_status)
	loadout.add_child(_vertical_rule())
	_build_jump_button(loadout)
	column.add_child(margin(loadout, 4, 0, 4, 0))

	combat_card = PanelContainer.new()
	combat_card.name = "CombatHud"
	combat_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	combat_card.add_child(column)
	_mount_at(combat_card, Control.PRESET_CENTER_BOTTOM, Vector2.ZERO)
	_build_field_menu()

	interaction_button = button("", "", interaction_requested.emit)
	interaction_button.name = "InteractionPrompt"
	interaction_button.focus_mode = Control.FOCUS_NONE
	UiStyle.hud_button_skin(interaction_button)
	interaction_button.custom_minimum_size.y = 41
	var prompt := HBoxContainer.new()
	prompt.add_theme_constant_override("separation", 9)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_keycap = _keycap(OS.get_keycode_string(Data.INTERACT_KEY), true)
	prompt.add_child(_interaction_keycap)
	interaction_label = label("", 16, PAPER)
	interaction_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	interaction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.add_child(interaction_label)
	var prompt_margin := margin(prompt, 9, 4, 9, 4)
	prompt_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_button.add_child(prompt_margin)
	prompt_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mount_at(interaction_button, Control.PRESET_CENTER_BOTTOM, Vector2.ZERO)
	interaction_button.hide()

	boss_hud = BossHud.new()
	boss_hud.name = "BossStatus"
	_mount_at(boss_hud, Control.PRESET_CENTER_TOP, Vector2.ZERO)
	boss_hud.visibility_changed.connect(_layout_top_center, CONNECT_DEFERRED)
	boss_hud.minimum_size_changed.connect(_layout_top_center, CONNECT_DEFERRED)

	notice_stack = VBoxContainer.new()
	notice_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_stack.add_theme_constant_override("separation", 7)
	_mount_at(notice_stack, Control.PRESET_CENTER_TOP, Vector2(-245, 30), Vector2(490, 0))
	chest_reward = ChestRewardPanel.new()
	chest_reward.name = "ChestRewardCard"
	notice_stack.add_child(chest_reward)
	notice_label = _paragraph("", 15, PAPER)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_card = _card(notice_label)
	notice_stack.add_child(notice_card)
	notice_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_card.hide()
	notice_timer = Timer.new()
	notice_timer.one_shot = true
	notice_timer.timeout.connect(notice_card.hide)
	add_child(notice_timer)

func _build_jump_button(parent: HBoxContainer) -> void:
	jump_button = button("", "", jump_requested.emit)
	jump_button.name = "JumpButton"
	jump_button.focus_mode = Control.FOCUS_NONE
	jump_button.custom_minimum_size = Vector2(120, 26)
	UiStyle.hud_button_skin(jump_button, false, Vector2(6, 3), 6)
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	content.add_child(_glyph("dash", UiStyle.JADE, 14))
	jump_status = label("", 12, UiStyle.JADE)
	jump_status.name = "JumpStatus"
	jump_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jump_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(jump_status)
	content.add_child(_keycap("Alt", false))
	var inset := margin(content, 6, 2, 6, 2)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jump_button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(jump_button)
	set_jump_state(0.0, true)

func set_jump_state(cooldown: float, available: bool) -> void:
	var cooling := cooldown > 0.0
	var disabled := cooling or not available
	var caption := "疾跃 %.1f 秒" % (ceilf(cooldown * 10.0) * 0.1) if cooling else "疾跃"
	if jump_status.text == caption and jump_button.disabled == disabled:
		return
	jump_status.text = caption
	if jump_button.disabled != disabled:
		jump_button.disabled = disabled
		jump_status.add_theme_color_override("font_color", SAGE if disabled else UiStyle.JADE)
	if cooling:
		jump_button.tooltip_text = caption
	else:
		jump_button.tooltip_text = "当前无法疾跃" if disabled else "按住 Alt 点击 · 朝镜头方向疾跃"

func _combat_label(caption: String, points: int, tint: Color) -> Label:
	var control := label(caption, points, tint)
	control.add_theme_color_override("font_outline_color", Color("0c211ac8"))
	control.add_theme_constant_override("outline_size", 4)
	return control

func _resource(parent: HBoxContainer, caption: String, numbers: Label, tint: Color) -> ProgressBar:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	var title := _combat_label(caption, 15, PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(numbers)
	column.add_child(line)
	var bar := _meter(tint, 8)
	column.add_child(bar)
	return bar

func _meter(tint: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size.y = height
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	var radius := roundi(height * 0.5)
	bar.add_theme_stylebox_override("background", UiStyle.surface(Color("0f241ce6"), Color("cfbe865b"), radius, Vector2.ZERO))
	bar.add_theme_stylebox_override("fill", UiStyle.surface(tint, Color.TRANSPARENT, radius, Vector2.ZERO))
	return bar

func update_readings(nickname: String, area: String, objective: String, prompt: String, hp: float, qi: float, cooldowns: Dictionary, activity := "青岚山记") -> void:
	inventory_health = hp
	title_label.text = area
	activity_title.text = activity
	nickname_label.text = nickname
	nickname_label.tooltip_text = nickname
	_sync_rank_progress()
	objective_label.text = objective
	var prefix := OS.get_keycode_string(Data.INTERACT_KEY) + "  "
	var actionable := prompt.begins_with(prefix)
	var action := prompt.trim_prefix(prefix)
	if interaction_label.text != action or _interaction_keycap.visible != actionable:
		interaction_label.text = action
		_interaction_keycap.visible = actionable
		interaction_button.mouse_filter = Control.MOUSE_FILTER_STOP if actionable else Control.MOUSE_FILTER_IGNORE
		interaction_button.tooltip_text = prompt if actionable else ""
		interaction_button.visible = not action.is_empty()
		_layout_gameplay()
	health_meter.max_value = _display_health_cap()
	health_meter.value = hp
	qi_meter.value = qi
	health_value.text = "%d / %d" % [ceili(hp), int(health_meter.max_value)]
	qi_value.text = "%d / 100" % ceili(qi)
	var shown_slots := _display_skill_slots()
	for i in hotkeys.size():
		var id: String = shown_slots[i]
		(hotkeys[i] as HotbarSlot).update_art(id, Data.SKILLS.get(id, {}), float(cooldowns.get(id, 0)), qi)

func set_protection(ward_health: float, ward_left: float, guard_left: float) -> void:
	var shielded := is_finite(ward_health) and ward_health > 0.0 and is_finite(ward_left) and ward_left > 0.0
	var guarded := is_finite(guard_left) and guard_left > 0.0
	ward_status.text = "护盾 %d 点 · %.1f 秒" % [ceili(ward_health), ceilf(ward_left * 10.0) / 10.0] if shielded else ""
	guard_status.text = "归元护体 %.1f 秒" % (ceilf(guard_left * 10.0) / 10.0) if guarded else ""
	ward_status.visible = shielded
	guard_status.visible = guarded
	var protection_visible := shielded or guarded
	if protection_status.visible != protection_visible:
		protection_status.visible = protection_visible
		_layout_gameplay.call_deferred()

func update_loadout(medicine_cooldown: float, sealed := false) -> void:
	inventory_medicine_cooldown = medicine_cooldown
	inventory_medicine_sealed = sealed
	_sync_bag_medicine_preview()
	var sandbox := _in_practice_sandbox()
	var held := str(practice_state.get("held", "")) if sandbox else progress.held_weapon()
	if practice_weapon_borrowed and not sandbox:
		held = practice_rune_weapon
	loadout_label.text = str(Data.Equipment.weapon(held).name) + (" · 试用" if sandbox or practice_weapon_borrowed else "")
	loadout_label.tooltip_text = loadout_label.text
	var prepared: Array = practice_state.get("weapon_slots", progress.weapon_slots) if sandbox else progress.weapon_slots
	var active_slot := int(practice_state.get("active_weapon_slot", -1)) if sandbox else progress.active_weapon_slot
	for index in weapon_keys.size():
		var weapon_id: String = prepared[index]
		var key := weapon_keys[index]
		key.disabled = weapon_id.is_empty()
		key.set_pressed_no_signal(index == active_slot and (sandbox or not practice_weapon_borrowed))
		key.tooltip_text = "空法器栏 · 按 B 配置" if key.disabled else str(Data.Equipment.weapon(weapon_id).name)
	var usable := not sealed and medicine_cooldown <= 0.0
	for index in medicine_keys.size():
		var medicine := progress.medicine_slots[index]
		var stock := progress.count(medicine)
		var key := medicine_keys[index]
		key.disabled = not usable or medicine.is_empty() or stock <= 0
		key.tooltip_text = "空丹药栏 · 按 B 配置" if medicine.is_empty() else "%s ×%d" % [Data.ITEMS[medicine][0], stock]
	medicine_status.text = "封药" if sealed else ("%.1fs" % medicine_cooldown if medicine_cooldown > 0.0 else "丹药")

func _build_quick_menu() -> void:
	quick_menu = VBoxContainer.new()
	quick_menu.name = "CultivationQuickMenu"
	quick_menu.add_theme_constant_override("separation", SIDE_MENU_GAP)
	_mount_at(quick_menu, Control.PRESET_BOTTOM_RIGHT, Vector2.ZERO)
	practice_quick = _shortcut("练功设置", "U", "skills", open_page.bind("practice"), true)
	practice_quick.name = "PracticePanelButton"
	practice_quick.hide()
	_mount_at(practice_quick, Control.PRESET_BOTTOM_RIGHT, Vector2.ZERO)
	var shortcuts := GridContainer.new()
	shortcuts.name = "IslandShortcutGrid"
	shortcuts.columns = 2
	shortcuts.add_theme_constant_override("h_separation", SIDE_MENU_GAP)
	shortcuts.add_theme_constant_override("v_separation", SIDE_MENU_GAP)
	shortcuts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quick_menu.add_child(shortcuts)
	for entry: Array in [
		["地图", "M", "map", "MapQuickButton"],
		["任务", "L", "quest", "QuestQuickButton"],
		["背包", "B", "bag", "BagQuickButton"],
		["术法", "K", "skills", "SkillsQuickButton"],
	]:
		var shortcut := _shortcut(entry[0], entry[1], entry[2], open_page.bind(entry[2]), false, entry[2] == "quest")
		shortcut.name = entry[3]
		shortcut.custom_minimum_size.y = SIDE_BUTTON_HEIGHT
		shortcut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shortcut.size_flags_vertical = Control.SIZE_EXPAND_FILL
		shortcuts.add_child(shortcut)
	var help_button := _shortcut("游戏帮助", "F1", "help", open_page.bind("help"), true)
	help_button.name = "HelpButton"
	help_button.custom_minimum_size.y = SIDE_BUTTON_HEIGHT
	help_button.tooltip_text = "搜索萝莉岛操作与玩法 · F1"
	quick_menu.add_child(help_button)

func _shortcut(caption: String, key: String, glyph: String, action: Callable, filled := false, quest_badge := false) -> Button:
	var control := button("", "", action, filled)
	UiStyle.hud_button_skin(control, filled)
	control.tooltip_text = "%s · %s" % [caption, key]
	control.custom_minimum_size.y = 38 if filled else 34
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	var tint := UiStyle.INK if filled else PAPER
	if not glyph.is_empty():
		content.add_child(_glyph(glyph, tint, 18))
	var points := 15 if filled else 14
	var title := label(caption, points, tint)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.custom_minimum_size.x = ceilf(get_theme_default_font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x)
	content.add_child(title)
	content.add_child(_keycap(key, filled))
	if quest_badge:
		_quest_quick = control
		_add_quest_badge(content)
	var inset := margin(content, 6, 2, 6, 2)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.custom_minimum_size.x = inset.get_combined_minimum_size().x
	inset.minimum_size_changed.connect(func(): control.custom_minimum_size.x = inset.get_combined_minimum_size().x)
	return control

func _add_quest_badge(content: HBoxContainer) -> void:
	_quest_ready_badge = PanelContainer.new()
	_quest_ready_badge.name = "QuestReadyBadge"
	_quest_ready_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_ready_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_quest_ready_badge.custom_minimum_size = Vector2(20, 18)
	_quest_ready_badge.add_theme_stylebox_override("panel", UiStyle.surface(Color("7f4238"), Color("bf8067"), 7, Vector2(3, 0)))
	_quest_ready_badge.hide()
	content.add_child(_quest_ready_badge)
	_quest_ready_count = label("0", 11, UiStyle.PAPER)
	_quest_ready_count.name = "QuestReadyCount"
	_quest_ready_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_ready_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quest_ready_badge.add_child(_quest_ready_count)

func refresh_quest_rewards() -> void:
	if progress == null or not is_instance_valid(_quest_ready_badge):
		return
	_ready_chapters.clear()
	_ready_commissions.clear()
	_settled_chapters = 0
	_settled_commissions = 0
	for id: String in Data.Chapters.CHAPTERS:
		if progress.chapter_book.is_claimed(id):
			_settled_chapters += 1
		elif progress.chapter_book.current(id).is_empty():
			_ready_chapters.append(id)
	var facts := progress.commission_facts()
	for id: String in Data.Commissions.JOBS:
		match progress.commission_book.status(id, facts):
			"claimed": _settled_commissions += 1
			"ready": _ready_commissions.append(id)
	var ready := _ready_chapters.size() + _ready_commissions.size()
	_quest_ready_count.text = str(ready)
	_quest_quick.tooltip_text = "任务 · L" if ready == 0 else "任务 · L · %d 项待领取" % ready
	_quest_ready_badge.visible = ready > 0

func _keycap(key: String, highlighted: bool) -> Control:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := Color("27372c") if highlighted else Color("14271ff0")
	var border := Color("b99b6e") if highlighted else Color("a9956c")
	chip.add_theme_stylebox_override("panel", UiStyle.surface(fill, border, 5, Vector2(5, 1)))
	var caption := label(key, 12, PAPER)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(caption)
	return chip

func _add_loadout_keys(parent: HBoxContainer, keys: Array, controls: Array[Button], action: Callable, prefix: String) -> void:
	for index in keys.size():
		var key := OS.get_keycode_string(keys[index])
		var control := button(key, "", action.bind(index))
		control.name = prefix + key
		control.focus_mode = Control.FOCUS_NONE
		control.custom_minimum_size = Vector2(26, 25)
		control.add_theme_font_size_override("font_size", 14)
		control.toggle_mode = prefix == "CombatWeapon"
		UiStyle.hud_button_skin(control, false, Vector2(4, 1), 5)
		parent.add_child(control)
		controls.append(control)

func _glyph(id: String, tint: Color, extent: int) -> TextureRect:
	var glyph := TextureRect.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	glyph.custom_minimum_size = Vector2(extent, extent)
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.texture = preload("res://assets/terrace/icons/settings.svg") if id == "settings" else Glyphs.get_icon(id)
	glyph.modulate = tint
	return glyph

func _hairline() -> ColorRect:
	var line := ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color("dfc48e66")
	line.custom_minimum_size.y = 1
	return line

func _vertical_rule() -> ColorRect:
	var line := _hairline()
	line.custom_minimum_size.x = 1
	return line

func _layout_gameplay() -> void:
	var edge := 27.0 if size.x >= 1200.0 else 16.0
	var bottom := 45.0 if size.y >= 800.0 else 24.0
	var start_width := 234.0
	var side_width := maxf(SIDE_MENU_WIDTH, maxf(field_menu.get_combined_minimum_size().x, quick_menu.get_combined_minimum_size().x))
	practice_readout.custom_minimum_size.x = 212.0 if size.x >= 875.0 else 183.0
	side_width = maxf(side_width, _tracker_stack.get_combined_minimum_size().x)
	var minimum_combat_width := combat_card.get_combined_minimum_size().x
	var available := size.x - 2.0 * (side_width + edge + 14.0)
	var narrow := available < minimum_combat_width
	var combat_width := clampf(available, minimum_combat_width, 608.0)
	if narrow:
		combat_width = clampf(size.x - 2.0 * edge, minimum_combat_width, 608.0)
	var combat_height := combat_card.get_combined_minimum_size().y
	_place(location_card, Vector2(edge, edge), Vector2(start_width, 0))
	_place(_tracker_stack, Vector2(-edge - side_width, edge), Vector2(side_width, 0))
	minimap.custom_minimum_size.y = 126.0 if size.x < 875.0 else 166.0
	_place(combat_card, Vector2(-combat_width * 0.5, -bottom - combat_height), Vector2(combat_width, combat_height))
	controls_hint.visible = not narrow
	var side_bottom := bottom + (combat_height + 13.0 if narrow else 0.0)
	var field_height := field_menu.get_combined_minimum_size().y
	var side_height := maxf(field_height, quick_menu.get_combined_minimum_size().y)
	_place(quick_menu, Vector2(-edge - side_width, -side_bottom - side_height), Vector2(side_width, side_height))
	field_height = side_height if controls_hint.visible else field_height
	_place(field_menu, Vector2(edge, -side_bottom - field_height), Vector2(side_width, field_height))
	if practice_quick.visible:
		var practice_height := practice_quick.get_combined_minimum_size().y
		_place(practice_quick, Vector2(-edge - side_width, -side_bottom - side_height - SIDE_MENU_GAP - practice_height),
			Vector2(side_width, practice_height))
	var action_width := interaction_label.get_theme_font("font").get_string_size(
		interaction_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, interaction_label.get_theme_font_size("font_size")).x
	var prompt_width := clampf(action_width + 60.0, 144.0, minf(315.0, size.x - 2.0 * edge))
	_place(interaction_button, Vector2(-prompt_width * 0.5, -bottom - combat_height - 51), Vector2(prompt_width, 41))
	_layout_top_center()

func _layout_top_center() -> void:
	if not is_instance_valid(notice_stack) or not is_instance_valid(dimmer):
		return
	var edge := location_card.offset_left
	var available := size.x - 2.0 * (absf(_tracker_stack.offset_left) + 12.0)
	var top := 138.0 if size.x < 875.0 else edge
	var width := clampf(available, 232.0, 520.0)
	_place(boss_hud, Vector2(-width * 0.5, top), Vector2(width, 0))
	var notice_width := clampf(available, 232.0, 408.0)
	var notice_top := top
	if boss_hud.visible and not dimmer.visible:
		notice_top += boss_hud.get_combined_minimum_size().y + 7.0
	_place(notice_stack, Vector2(-notice_width * 0.5, notice_top), Vector2(notice_width, 0))

func update_oath_status(status: String) -> void:
	oath_status.text = status
	oath_status.visible = not status.is_empty()

func update_waypoint_navigation(caption: String, offset: Vector2) -> void:
	waypoint_navigation.visible = offset.is_finite()
	if not waypoint_navigation.visible:
		return
	var index := posmod(roundi(atan2(offset.x, -offset.y) / (PI * 0.25)), WAYPOINT_ARROWS.size())
	waypoint_navigation.text = "%s  %s · %d 米" % [WAYPOINT_ARROWS[index], caption, roundi(offset.length())]

func notify(message: String) -> void:
	notice_label.text = message
	notice_label.get_parent().show()
	notice_timer.start(2.8)

func show_chest_reward(realm: String, receipt: Dictionary, held_weapon: String) -> void:
	chest_reward.show_receipt(realm, receipt, held_weapon)

func _build_overlay() -> void:
	dimmer = ColorRect.new()
	dimmer.name = "ModalBackdrop"
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dimmer)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 12)
	page_panel = PanelContainer.new()
	page_panel.name = "ModalFrame"
	var panel_style := box(Color("111a1b"), 16, Color("324640"))
	panel_style.set_content_margin_all(0.0)
	panel_style.shadow_color = Color("0309089c")
	panel_style.shadow_size = 14
	panel_style.shadow_offset = Vector2(0, 7)
	page_panel.add_theme_stylebox_override("panel", panel_style)
	page_panel.add_child(margin(frame, 24, 18, 24, 20))
	dimmer.add_child(page_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	page_title = label("", 29, Color("f3ead6"))
	page_title.name = "ModalTitle"
	page_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(page_title)
	var close := button("关闭  Esc", "", close_page)
	close.name = "ModalCloseButton"
	close.custom_minimum_size = Vector2(88, 36)
	header.add_child(close)
	frame.add_child(header)
	page_tabs = HFlowContainer.new()
	page_tabs.name = "ModalTabs"
	page_tabs.add_theme_constant_override("h_separation", 6)
	page_tabs.add_theme_constant_override("v_separation", 6)
	for page: String in PAGES:
		var tab := button(PAGES[page], "", open_page.bind(page))
		tab.name = "JournalTab_" + page
		tab.set_meta("page", page)
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(82, 36)
		var active_style := box(Color("233831"), 8, Color("49695a"))
		active_style.content_margin_top = 5
		active_style.content_margin_bottom = 5
		tab.add_theme_stylebox_override("pressed", active_style)
		tab.add_theme_stylebox_override("hover_pressed", active_style)
		tab.add_theme_color_override("font_pressed_color", Color("9fd7bd"))
		tab.add_theme_color_override("font_hover_pressed_color", Color("9fd7bd"))
		page_tabs.add_child(tab)
	frame.add_child(page_tabs)
	var divider := HSeparator.new()
	var divider_style := StyleBoxLine.new()
	divider_style.color = Color("31443e")
	divider_style.thickness = 1
	divider.add_theme_stylebox_override("separator", divider_style)
	frame.add_child(divider)
	help_search = LineEdit.new()
	help_search.name = "HelpSearch"
	help_search.placeholder_text = "搜索操作、键位或玩法"
	help_search.clear_button_enabled = true
	help_search.max_length = 64
	help_search.custom_minimum_size.y = 43
	help_search.text_changed.connect(_show_help_results)
	help_search.hide()
	frame.add_child(help_search)
	_build_atlas_tools(frame)
	_build_skill_tools(frame)
	for field: LineEdit in [help_search, atlas_search, skill_search]:
		_style_modal_search(field)
	scroll = ScrollContainer.new()
	scroll.name = "ModalScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	page_content = VBoxContainer.new()
	page_content.add_theme_constant_override("separation", 14)
	page_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(page_content)
	dimmer.resized.connect(_refresh_modal_layout)
	page_panel.minimum_size_changed.connect(_refresh_modal_layout, CONNECT_DEFERRED)
	dimmer.hide()

func _style_modal_search(field: LineEdit) -> void:
	for state: String in ["normal", "focus"]:
		var border := Color("839d76") if state == "focus" else Color("3b524a")
		var style := box(Color("1a2725"), 8, border)
		style.content_margin_top = 7
		style.content_margin_bottom = 7
		field.add_theme_stylebox_override(state, style)
	field.add_theme_color_override("font_color", Color("f3ead6"))
	field.add_theme_color_override("font_placeholder_color", Color("a7b7a9"))
	field.add_theme_color_override("caret_color", Color("9fd7bd"))

func _refresh_modal_layout() -> void:
	if active_page.is_empty() or dimmer.size.x <= 1.0 or dimmer.size.y <= 1.0:
		return
	var gutter := Vector2(18, 16) if dimmer.size.x <= 960.0 else Vector2(28, 24)
	var available := (dimmer.size - gutter * 2.0).max(Vector2.ZERO)
	var extent := modal_extent.min(available)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if extent.x < modal_extent.x else ScrollContainer.SCROLL_MODE_DISABLED
	page_panel.size = extent
	var remaining := (dimmer.size - page_panel.size).max(Vector2.ZERO)
	page_panel.position = Vector2(remaining.x * 0.5, remaining.y * (0.72 if active_page == "dialogue" else 0.5)).floor()
	get_viewport().call_deferred(&"update_mouse_cursor_state")

func open_page(page: String, shop_entry := Services.ALL_STOCK) -> void:
	if page == "practice" and not bool(practice_state.get("active", false)):
		return
	if page == active_page:
		close_page()
		return
	_atlas_point = Vector2.INF
	if active_page == "skills":
		_clear_skill_selection()
	_discard_wardrobe()
	party_from_settings = page == "party" and active_page == "settings"
	active_page = page
	if page == "map":
		_map_show_overworld = false
	if page == "shop":
		_set_shop_catalog(shop_entry)
		if shop_entry == Services.ALL_STOCK:
			shop_item = progress.held_weapon()
			shop_catalog_scroll = null
	var is_help := page == "help"
	page_tabs.visible = not is_help and page != "settings"
	help_search.visible = is_help
	atlas_tools.visible = page == "map" and not _show_realm_map()
	skill_tools.visible = page == "skills"
	dimmer.color = Color(0.026, 0.044, 0.043, 0.79)
	dimmer.show()
	modal_extent = Vector2(1096, 700) if page in ["map", "city_travel", "chapters", "commissions"] else Vector2(868, 592)
	if page == "map":
		modal_extent = Vector2(760, 560) if _show_realm_map() else Vector2(1096, 756)
	elif page == "wardrobe":
		modal_extent = Vector2(1200, 780)
	elif page == "practice":
		modal_extent = _practice_panel_size()
	elif page == "settings":
		modal_extent = Vector2(740, 470)
	var active_tab := page
	match page:
		"city_travel", "challenges", "realm_wishes":
			active_tab = "map"
		"chapters", "commissions":
			active_tab = "quest"
		"shop", "wardrobe":
			active_tab = "bag"
	for tab: Button in page_tabs.get_children():
		tab.set_pressed_no_signal(tab.get_meta("page") == active_tab)
	var titles := {"map": "青岚舆图", "quest": "任务 · 青岚山记", "bag": "背包", "skills": "术法", "help": "游戏帮助", "shop": "行旅商店", "challenges": "秘境挑战", "city_travel": "九城传送", "chapters": Data.Chapters.TITLE, "commissions": "独立委托", "realm_wishes": "宝匣祈愿", "wardrobe": "衣橱", "party": "联机房间", "practice": _practice_title(), "settings": "萝莉岛设置"}
	page_title.text = titles[page]
	if page == "map" and _show_realm_map():
		page_title.text = str(_realm_map_state.title) + " · 地图"
	page_content.size_flags_vertical = Control.SIZE_FILL
	scroll.scroll_horizontal = 0
	if is_help:
		help_search.text = ""
		_show_help_results("")
		help_search.grab_focus()
	else:
		if page == "map":
			show_atlas_list = false
			_atlas_detail_mode = false
			_atlas_detail_site = ""
			_atlas_detail_choices.clear()
			atlas_search.text = ""
		refresh_page(false)
	_refresh_modal_layout()

func open_skill_slot(index: int) -> void:
	if index < 0 or index >= Data.SKILL_KEYS.size():
		return
	_show_skill_schools = false
	skill_selected = ""
	skill_slot_destination = index
	skill_search.text = ""
	skill_filter.select(0)
	if active_page == "skills":
		refresh_page(false)
	else:
		open_page("skills")
	skill_shortcuts[index].grab_focus()

func open_skill_art(id: String) -> void:
	if not Data.SKILLS.has(id):
		return
	_show_skill_schools = false
	skill_selected = id
	skill_slot_destination = -1
	skill_search.text = ""
	skill_filter.select(0)
	if active_page == "skills":
		refresh_page(false)
	else:
		open_page("skills")
	var card := page_content.get_node_or_null("Skill_" + id) as Control
	await get_tree().process_frame
	if active_page != "skills" or not is_instance_valid(card) or not card.is_visible_in_tree():
		return
	scroll.ensure_control_visible(card)
	await get_tree().process_frame
	if active_page != "skills" or not is_instance_valid(card) or skill_selected != id:
		return
	var selector := skill_select_buttons.get(id) as Button
	if selector == null:
		selector = card.find_child("Upgrade_" + id, true, false) as Button
	if selector != null and not selector.disabled:
		selector.grab_focus()

func prepare_skill_shortcut(index: int) -> bool:
	if active_page != "skills" or is_editing_skill_search() or skill_filter.get_popup().visible:
		return false
	var selected := progress.is_active_skill(skill_selected) if _show_skill_schools else skill_selected in skill_select_buttons
	if index < 0 or index >= Data.SKILL_KEYS.size() or not selected:
		return false
	_request_skill_assignment(skill_selected, index)
	return true

func open_shop(site: String) -> void:
	if site != "owned" and not SHOP_TABS.has(site):
		return
	if active_page != "shop":
		open_page("shop", site)
		return
	_set_shop_catalog(site)
	refresh_page(false)

func _set_shop_catalog(site: String) -> void:
	var owned := site == "owned"
	if shop_owned != owned or (not owned and shop_site != site):
		shop_item = progress.held_weapon() if site == Services.ALL_STOCK else ""
		shop_catalog_scroll = null
	shop_owned = owned
	if not owned:
		shop_site = site

func open_city_travel(origin_id := "") -> void:
	city_travel_origin = origin_id if Data.Cities.SITES.has(origin_id) else ""
	selected_city = "home" if city_travel_origin.is_empty() else city_travel_origin
	if active_page == "city_travel":
		refresh_page(false)
	else:
		open_page("city_travel")

func set_city_travel_pending(pending: bool) -> void:
	if _city_travel_pending == pending:
		return
	_city_travel_pending = pending
	if active_page == "city_travel":
		refresh_page(false)

func open_chapters() -> void:
	if Data.Chapters.CHAPTERS.has(progress.chapter_book.tracked):
		selected_chapter = progress.chapter_book.tracked
	open_page("chapters")

func open_commissions() -> void:
	if Data.Commissions.JOBS.has(progress.commission_book.tracked):
		selected_commission = progress.commission_book.tracked
	open_page("commissions")

func open_realm_wishes(realm: String) -> void:
	if not Data.Wishes.TOKEN_NAMES.has(realm):
		return
	wish_realm = realm
	if active_page == "realm_wishes":
		refresh_page(false)
	else:
		open_page("realm_wishes")

func show_dialogue(speaker: String, message: String, actions: Array[Dictionary] = []) -> void:
	if active_page == "skills":
		_clear_skill_selection()
	_discard_wardrobe()
	active_page = "dialogue"
	page_tabs.hide()
	help_search.hide()
	atlas_tools.hide()
	skill_tools.hide()
	dimmer.color = Color(0.026, 0.044, 0.043, 0.61)
	dimmer.show()
	modal_extent = Vector2(724, 272)
	page_title.text = speaker
	_clear_content()
	page_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var copy := _paragraph(message, 18, PAPER)
	copy.name = "DialogueText"
	copy.add_theme_constant_override("line_spacing", 8)
	page_content.add_child(copy)
	spacer(page_content, false)
	var choices := HFlowContainer.new()
	choices.name = "DialogueActions"
	choices.alignment = FlowContainer.ALIGNMENT_END
	choices.add_theme_constant_override("h_separation", 8)
	choices.add_theme_constant_override("v_separation", 8)
	page_content.add_child(choices)
	for choice in actions:
		var action: Callable = choice.action
		choices.add_child(button(choice.label, "", action))
	var continue_button := button("继续  " + OS.get_keycode_string(Data.INTERACT_KEY), "", close_page, true)
	continue_button.name = "DialogueContinueButton"
	choices.add_child(continue_button)
	scroll.scroll_horizontal = 0
	_refresh_modal_layout()

func close_page(return_to_settings := true) -> void:
	if return_to_settings and active_page == "party" and party_from_settings:
		open_page("settings")
		var party_link := page_content.find_child("SettingsPartyButton", true, false) as Button
		if party_link != null:
			party_link.grab_focus()
		return
	if active_page == "skills":
		_clear_skill_selection()
	_discard_wardrobe()
	_atlas_point = Vector2.INF
	active_page = ""
	party_from_settings = false
	help_search.hide()
	atlas_tools.hide()
	skill_tools.hide()
	dimmer.hide()
	get_viewport().call_deferred(&"update_mouse_cursor_state")

func is_editing_atlas_search() -> bool:
	return active_page == "map" and atlas_search.has_focus()

func is_editing_skill_search() -> bool:
	return active_page == "skills" and skill_search.has_focus()

func is_editing_wardrobe_name() -> bool:
	if active_page != "wardrobe" or not is_instance_valid(wardrobe_panel):
		return false
	var focused := get_viewport().gui_get_focus_owner()
	return focused is LineEdit and wardrobe_panel.is_ancestor_of(focused)

func is_editing_party_address() -> bool:
	return active_page == "party" and is_instance_valid(party_panel) and party_panel.is_typing()

func set_party_state(info: Dictionary) -> void:
	party_state = info.duplicate(true)
	if is_instance_valid(party_count_label):
		var mode: String = party_state.get("mode", "offline")
		party_count_label.visible = mode != "offline"
		if mode == "connecting":
			party_count_label.text = "正在连接房间"
		elif mode in ["host", "guest"]:
			var members: Array = party_state.get("members", [])
			party_count_label.text = "联机 · %d 人" % members.size()
	if is_instance_valid(party_panel):
		party_panel.set_state(party_state)

func set_settings_state(values: Dictionary, display_available: bool) -> void:
	settings_values = values.duplicate()
	settings_display_available = display_available
	if is_instance_valid(settings_panel):
		settings_panel.sync(settings_values, settings_display_available)

func _build_settings_page() -> void:
	settings_panel = SettingsPanel.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.option_requested.connect(setting_requested.emit)
	settings_panel.preview_requested.connect(sound_preview_requested.emit)
	settings_panel.help_requested.connect(open_page.bind("help"))
	settings_panel.party_requested.connect(open_page.bind("party"))
	if exit_action.is_valid():
		settings_panel.exit_requested.connect(exit_action)
	page_content.add_child(settings_panel)
	settings_panel.setup(settings_values, settings_display_available)

func set_practice_state(state: Dictionary) -> void:
	if practice_state == state:
		return
	var skill_page_changed: bool = active_page == "skills" and (practice_state.get("mode") != state.get("mode") \
		or practice_state.get("slots") != state.get("slots") or practice_state.get("held") != state.get("held") \
		or practice_state.get("passive_health") != state.get("passive_health") \
		or practice_state.get("passive_mastery") != state.get("passive_mastery") \
		or practice_state.get("skill_levels") != state.get("skill_levels") \
		or practice_state.get("spell_damage_scale") != state.get("spell_damage_scale") \
		or practice_state.get("star_form") != state.get("star_form") or practice_state.get("tide_rune") != state.get("tide_rune"))
	practice_state = state.duplicate(true)
	_sync_practice_readout()
	var available := bool(practice_state.get("active", false))
	if is_instance_valid(practice_quick) and practice_quick.visible != available:
		practice_quick.visible = available
		_layout_gameplay()
	if active_page == "practice":
		if not available:
			close_page()
		elif is_instance_valid(practice_panel):
			page_title.text = _practice_title()
			practice_panel.sync(practice_state)
			var extent := _practice_panel_size()
			if modal_extent != extent:
				modal_extent = extent
				_refresh_modal_layout()
	elif skill_page_changed:
		refresh_page()

func set_proficiency_state(pending: bool, refund_allowed: bool) -> void:
	if proficiency_pending == pending and proficiency_refund_allowed == refund_allowed:
		return
	proficiency_pending = pending
	proficiency_refund_allowed = refund_allowed
	if active_page == "skills":
		refresh_page()

func _sync_practice_readout() -> void:
	var combo: Dictionary = {}
	if _in_practice_sandbox() and not dimmer.visible:
		combo = practice_state.get("stats", {}).get("combo", {})
	practice_readout.show_combo(combo)

func _in_practice_sandbox() -> bool:
	return bool(practice_state.get("active", false)) and practice_state.get("mode", "timed") == "sandbox"

func _practice_title() -> String:
	var location := str(practice_state.get("practice_location", ""))
	return "风纛练功场" if location.is_empty() else location

func _practice_panel_size() -> Vector2:
	if bool(practice_state.get("fire_active", false)):
		return Vector2(760, 430)
	return Vector2(988, 644) if _in_practice_sandbox() else Vector2(708, 270)

func _display_skill_slots() -> Array:
	return practice_state.get("slots", progress.slots) if _in_practice_sandbox() else progress.slots

func _display_health_cap() -> int:
	return int(practice_state.get("health_cap", progress.max_health())) if _in_practice_sandbox() else progress.max_health()

func _build_practice_page() -> void:
	practice_panel = PracticePanel.new()
	practice_panel.name = "PracticePanel"
	practice_panel.mode_requested.connect(practice_mode_requested.emit)
	practice_panel.weapon_requested.connect(practice_weapon_requested.emit)
	practice_panel.skill_requested.connect(practice_skill_requested.emit)
	practice_panel.reset_requested.connect(practice_reset_requested.emit)
	practice_panel.star_requested.connect(practice_star_requested.emit)
	practice_panel.star_confirm_requested.connect(practice_star_confirm_requested.emit)
	practice_panel.rune_requested.connect(practice_rune_requested.emit)
	practice_panel.rune_confirm_requested.connect(practice_rune_confirm_requested.emit)
	practice_panel.resume_requested.connect(close_page)
	practice_panel.exit_requested.connect(practice_exit_requested.emit)
	page_content.add_child(practice_panel)
	practice_panel.setup(practice_state)

func refresh_page(keep_scroll := true) -> void:
	if active_page.is_empty() or active_page in ["dialogue", "help"]:
		return
	if active_page == "wardrobe" and is_instance_valid(wardrobe_panel):
		wardrobe_panel.sync()
		return
	if active_page == "party" and is_instance_valid(party_panel):
		party_panel.set_state(party_state)
		return
	if active_page == "practice" and is_instance_valid(practice_panel):
		practice_panel.sync(practice_state)
		return
	if active_page == "settings" and is_instance_valid(settings_panel):
		settings_panel.sync(settings_values, settings_display_available)
		return
	var saved_scroll := scroll.scroll_vertical if keep_scroll and active_page in ["bag", "skills", "challenges", "realm_wishes"] else 0
	var focused_name := ""
	if active_page in ["realm_wishes", "challenges", "skills", "bag"]:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null and page_content.is_ancestor_of(focused):
			focused_name = str(focused.name)
	_clear_content()
	match active_page:
		"map":
			if _show_realm_map():
				_build_realm_map_page()
			else:
				_build_atlas_page()
		"city_travel":
			_build_city_travel_page()
		"quest":
			_build_quest_page()
		"chapters":
			_build_chapters_page()
		"commissions":
			_build_commissions_page()
		"bag":
			_build_bag_page()
		"wardrobe":
			_build_wardrobe_page()
		"party":
			_build_party_page()
		"practice":
			_build_practice_page()
		"settings":
			_build_settings_page()
		"skills":
			_build_skills_page()
		"shop":
			_build_shop_page()
		"challenges":
			_build_challenge_page()
		"realm_wishes":
			_build_realm_wishes_page()
			_focus_realm_wishes(focused_name)
	if (active_page == "challenges" and not focused_name.is_empty()) \
			or focused_name.begins_with("StarForm_") or focused_name.begins_with("TideRune_") or focused_name.begins_with("SkillSchool") \
			or focused_name.begins_with("PracticeRune_") or focused_name in ["PracticeBorrowTide", "PracticeConfirmRune"]:
		var updated_button := page_content.find_child(focused_name, true, false) as Button
		if updated_button != null and not updated_button.disabled:
			updated_button.grab_focus()
	if saved_scroll > 0:
		scroll.set_deferred("scroll_vertical", saved_scroll)

func _build_atlas_tools(frame: VBoxContainer) -> void:
	atlas_tools = HBoxContainer.new()
	atlas_tools.add_theme_constant_override("separation", 9)
	atlas_tools.hide()
	frame.add_child(atlas_tools)
	atlas_search = LineEdit.new()
	atlas_search.name = "AtlasSearch"
	atlas_search.placeholder_text = "查找地点、地区、人物或类别"
	atlas_search.clear_button_enabled = true
	atlas_search.max_length = 64
	atlas_search.custom_minimum_size.y = 42
	atlas_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atlas_search.text_changed.connect(func(_query: String): refresh_page(false))
	atlas_search.text_submitted.connect(_submit_atlas_search)
	atlas_tools.add_child(atlas_search)
	atlas_list_button = button("地点列表", "", _toggle_atlas_list)
	atlas_list_button.name = "AtlasListButton"
	atlas_tools.add_child(atlas_list_button)
	atlas_inspect_button = button("地点详情", "", _toggle_atlas_detail)
	atlas_inspect_button.name = "AtlasInspectButton"
	atlas_inspect_button.toggle_mode = true
	atlas_tools.add_child(atlas_inspect_button)
	var city_travel := button("九城传送", "", func(): open_city_travel(city_origin))
	city_travel.name = "CityTravelButton"
	atlas_tools.add_child(city_travel)
	var challenges := button("挑战规则  G", "", open_page.bind("challenges"), true)
	challenges.name = "RealmRulesButton"
	atlas_tools.add_child(challenges)

func _toggle_atlas_list() -> void:
	show_atlas_list = not (show_atlas_list or not atlas_search.text.strip_edges().is_empty())
	atlas_search.text = ""
	refresh_page(false)

func _submit_atlas_search(query: String) -> void:
	var matches := Help.find_sites(query)
	if matches.size() == 1:
		if _atlas_detail_mode:
			_inspect_atlas_site(matches[0])
		else:
			travel_requested.emit(matches[0])

func _toggle_atlas_detail() -> void:
	_atlas_detail_mode = atlas_inspect_button.button_pressed
	refresh_page(false)

func set_realm_map(state: Dictionary) -> void:
	if state == _realm_map_state:
		return
	var changed_map: bool = state.get("title", "") != _realm_map_state.get("title", "")
	_realm_map_state = state
	if active_page == "map" and changed_map:
		_select_atlas_scope(false)
	elif is_instance_valid(_realm_chart):
		_realm_chart.present(state)

func _show_realm_map() -> bool:
	return not _realm_map_state.is_empty() and not _map_show_overworld

func _select_atlas_scope(overworld: bool) -> void:
	_map_show_overworld = overworld
	atlas_tools.visible = not _show_realm_map()
	page_title.text = str(_realm_map_state.title) + " · 地图" if _show_realm_map() else "青岚舆图"
	modal_extent = Vector2(760, 560) if _show_realm_map() else Vector2(1096, 756)
	refresh_page(false)
	_refresh_modal_layout()

func _build_realm_map_page() -> void:
	_atlas_chart = null
	_atlas_details = null
	_realm_chart = RealmChart.new()
	_realm_chart.name = "RealmChart"
	page_content.add_child(_realm_chart)
	_realm_chart.present(_realm_map_state)
	var overworld := button("青岚舆图", "", _select_atlas_scope.bind(true))
	overworld.name = "RealmOverworldButton"
	page_content.add_child(overworld)

func _build_atlas_page() -> void:
	_realm_chart = null
	var query := atlas_search.text.strip_edges()
	var is_listing := show_atlas_list or not query.is_empty()
	atlas_list_button.text = "返回舆图" if is_listing else "地点列表"
	atlas_inspect_button.set_pressed_no_signal(_atlas_detail_mode)
	var chart := Map.new()
	chart.name = "AtlasChart"
	chart.player = player_map
	chart.destination = target_map
	chart.station_target = station_target_map
	chart.tracked_site = tracked_site
	chart.free_marker = progress.travel_marker_point.is_finite()
	chart.preview_point = _atlas_point
	chart.detail_mode = _atlas_detail_mode
	chart.detail_site = _atlas_detail_site if _atlas_detail_mode else ""
	chart.site_selected.connect(travel_requested.emit)
	chart.detail_selected.connect(_inspect_atlas_site)
	chart.site_marked.connect(_mark_atlas_site)
	chart.point_marked.connect(_mark_atlas_point)
	chart.marker_cleared.connect(_clear_atlas_marker)
	chart.custom_minimum_size.y = 455
	chart.visible = not is_listing
	_atlas_chart = chart
	_atlas_details = null
	var content := page_content
	if _atlas_detail_mode:
		var columns := HBoxContainer.new()
		columns.add_theme_constant_override("separation", 13)
		page_content.add_child(columns)
		content = VBoxContainer.new()
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_theme_constant_override("separation", 9)
		columns.add_child(content)
		_atlas_details = AtlasDetails.new()
		_atlas_details.name = "AtlasDetails"
		_atlas_details.site_requested.connect(_inspect_related_atlas_site)
		_atlas_details.travel_requested.connect(travel_requested.emit)
		_atlas_details.site_marker_requested.connect(_mark_atlas_site)
		_atlas_details.point_marker_requested.connect(_mark_atlas_point)
		_atlas_details.marker_clear_requested.connect(_clear_atlas_marker)
		columns.add_child(_card(_atlas_details, Color("233838")))
		chart.point_selected.connect(_inspect_atlas_point)
	content.add_child(chart)
	_sync_atlas_detail()
	if is_listing:
		_add_atlas_results(query, chart.sites, content)
		return
	if _atlas_detail_mode:
		_add_atlas_legend()
		return
	var marker_tools := HBoxContainer.new()
	marker_tools.add_theme_constant_override("separation", 9)
	var selection := label("", 14, SAGE)
	selection.name = "AtlasPointSelection"
	selection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marker_tools.add_child(selection)
	var set_marker := button("设为路标", "", func(): _mark_atlas_point(_atlas_point), true)
	set_marker.name = "AtlasMarkPoint"
	marker_tools.add_child(set_marker)
	var clear_marker := button("清除路标", "", _clear_atlas_marker)
	clear_marker.name = "ClearTravelMarker"
	clear_marker.disabled = not tracked_site.is_finite()
	marker_tools.add_child(clear_marker)
	chart.point_selected.connect(func(point: Vector2):
		_atlas_point = point
		_update_atlas_point_controls(selection, set_marker)
	)
	_update_atlas_point_controls(selection, set_marker)
	page_content.add_child(marker_tools)
	_add_atlas_legend()

func _add_atlas_legend() -> void:
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 14)
	legend.add_child(label("● 地面地点", 14, Map.GROUND_COLOR))
	legend.add_child(label("◉ 主城", 14, Map.CITY_COLOR))
	legend.add_child(label("◆ 秘境", 14, Map.REALM_COLOR))
	legend.add_child(label("■ 练功场", 14, Map.PRACTICE_COLOR))
	legend.add_child(label("⊙ 路标", 14, Map.TRACKED_COLOR))
	if station_target_map != Vector2.INF:
		legend.add_child(label("◇ 驿站委托", 14, Map.STATION_ORDER_COLOR))
	spacer(legend)
	var action := "左键看详情 · 右键设标" if _atlas_detail_mode else "左键点地点可直达"
	legend.add_child(label("青点当前位置 · 金环任务目标 · " + action, 14, SAGE))
	page_content.add_child(legend)

func _inspect_atlas_site(id: String, choices: Array[String] = []) -> void:
	_atlas_detail_site = id
	_atlas_detail_choices = choices.duplicate()
	_atlas_point = Vector2.INF
	_sync_atlas_detail()

func _inspect_related_atlas_site(id: String) -> void:
	if id in _atlas_detail_choices:
		_inspect_atlas_site(id, _atlas_detail_choices)
	else:
		_inspect_atlas_site(id)

func _inspect_atlas_point(point: Vector2) -> void:
	_atlas_detail_site = ""
	_atlas_detail_choices.clear()
	_atlas_point = point
	_sync_atlas_detail()

func _sync_atlas_detail() -> void:
	if not _atlas_detail_mode or not is_instance_valid(_atlas_details):
		return
	_atlas_chart.detail_site = _atlas_detail_site
	_atlas_chart.preview_point = _atlas_point
	_atlas_chart.queue_redraw()
	_atlas_details.present(_atlas_detail_site, _atlas_point, player_map, _atlas_detail_choices,
		progress.travel_marker, progress.travel_marker_point)

func _update_atlas_point_controls(selection: Label, set_marker: Button) -> void:
	set_marker.disabled = not _atlas_point.is_finite()
	selection.text = "左键选空地，右键直接设标" if set_marker.disabled else \
		"已选位置  %d，%d" % [roundi(_atlas_point.x), roundi(_atlas_point.y)]

func _mark_atlas_site(id: String) -> void:
	if not _atlas_detail_mode:
		_atlas_point = Vector2.INF
	city_marker_requested.emit(id)

func _mark_atlas_point(point: Vector2) -> void:
	if not point.is_finite():
		return
	if not _atlas_detail_mode:
		_atlas_point = Vector2.INF
	point_marker_requested.emit(point)

func _clear_atlas_marker() -> void:
	if not _atlas_detail_mode:
		_atlas_point = Vector2.INF
	marker_clear_requested.emit()

func _add_atlas_results(query: String, sites: Dictionary, content: VBoxContainer) -> void:
	var results := Help.find_sites(query)
	if results.is_empty():
		content.add_child(_paragraph("未找到地点。试试人物名、渡口或秘境。", 16))
		return
	var action_label := "选择地点查看详情" if _atlas_detail_mode else "点击直达"
	content.add_child(label("%d 个地点 · %s" % [results.size(), action_label], 15, GOLD))
	var choices := GridContainer.new()
	choices.columns = 2 if _atlas_detail_mode else 3
	choices.add_theme_constant_override("h_separation", 9)
	choices.add_theme_constant_override("v_separation", 9)
	content.add_child(choices)
	for id in results:
		var site: Dictionary = sites[id]
		var row := VBoxContainer.new()
		var person_hint := Help.atlas_person_hint(id, query)
		var select := _inspect_atlas_site.bind(id) if _atlas_detail_mode else travel_requested.emit.bind(id)
		var landmark := button(site.title, "", select, true)
		landmark.name = "AtlasDestination_" + id
		landmark.tooltip_text = site.get("description", site.title) if person_hint.is_empty() else person_hint
		row.add_child(landmark)
		var meta := label(Help.site_details(id, site) if person_hint.is_empty() else person_hint, 13, SAGE)
		meta.name = "AtlasHint_" + id
		meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(meta)
		var mark_caption := "取消路标" if progress.travel_marker == id else "设为路标"
		var mark := button(mark_caption, "", city_marker_requested.emit.bind(id))
		mark.name = "AtlasTrack_" + id
		row.add_child(mark)
		var card := _card(row, Color("233838"))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(card)

func _build_city_travel_page() -> void:
	var sites := Data.atlas_sites()
	var city: Dictionary = Data.Cities.SITES[selected_city]
	var title: String = sites[selected_city].title
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	page_content.add_child(row)

	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 12)
	row.add_child(choices)
	var origin := "可从舆图直达九座主城的阵台。" if city_travel_origin.is_empty() else "从%s出发 · 免费" % sites[city_travel_origin].title
	choices.add_child(_paragraph(origin, 16, GOLD))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 9)
	choices.add_child(grid)
	for id: String in Data.Cities.SITES:
		var caption: String = sites[id].title + ("\n当前阵台" if id == city_travel_origin else "\n" + Data.Cities.SITES[id].region)
		var choice := button(caption, "", _select_city.bind(id), id == selected_city)
		choice.name = "CityDestination_" + id
		choice.disabled = _city_travel_pending
		choice.custom_minimum_size = Vector2(119, 67)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if id != selected_city:
			var border := Color("70998a") if id == city_travel_origin else Color("3c5554")
			choice.add_theme_stylebox_override("normal", box(Color("233839"), 8, border))
		grid.add_child(choice)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 9)
	choices.add_child(actions)
	var confirm_caption := "前往阵台" if city_travel_origin.is_empty() else "传送至" + title
	if selected_city == city_travel_origin:
		confirm_caption = "已在此阵台"
	if _city_travel_pending:
		confirm_caption = "等待房主确认"
	var confirm := button(confirm_caption, "", city_travel_requested.emit.bind(city_travel_origin, selected_city), true)
	confirm.name = "CityTravelConfirm"
	confirm.disabled = _city_travel_pending or selected_city == city_travel_origin
	actions.add_child(confirm)
	var recall := button("回最近主城  T", "", city_recall_requested.emit)
	recall.name = "CityRecallButton"
	recall.disabled = _city_travel_pending
	actions.add_child(recall)

	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 420
	info.add_theme_constant_override("separation", 10)
	row.add_child(_card(info, Color("233838")))
	var heading := HBoxContainer.new()
	info.add_child(heading)
	heading.add_child(label(title, 22, city.tint))
	spacer(heading)
	heading.add_child(label(city.region, 14, SAGE))
	info.add_child(_paragraph(city.summary, 15, PAPER))
	for feature: String in city.features:
		info.add_child(_paragraph(feature, 14))
	_add_city_places(info, "附近地点", Data.city_surroundings(selected_city), sites)
	_add_city_places(info, "相连驿路", Data.waypoint_links(selected_city), sites)

func _select_city(id: String) -> void:
	if selected_city != id:
		selected_city = id
		refresh_page(false)

func _add_city_places(info: VBoxContainer, heading: String, places: Array[String], sites: Dictionary) -> void:
	if places.is_empty():
		return
	info.add_child(label(heading, 16, GOLD))
	var origin: Vector2 = sites[selected_city].point
	for id: String in places:
		var site: Dictionary = sites[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		info.add_child(row)
		var go := button(site.title, "", travel_requested.emit.bind(id))
		go.name = "CityTravelTo_" + id
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.alignment = HORIZONTAL_ALIGNMENT_LEFT
		go.tooltip_text = "前往" + site.title
		row.add_child(go)
		row.add_child(label("%d 米" % roundi(origin.distance_to(site.point)), 13, SAGE))
		var caption := "取消路标" if progress.travel_marker == id else "设为路标"
		var mark := button(caption, "", city_marker_requested.emit.bind(id))
		mark.name = "CityTrack_" + id
		row.add_child(mark)

func _build_challenge_page() -> void:
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override("separation", 10)
	page_content.add_child(rules)
	for rule: Dictionary in Data.OATHS.values():
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 5)
		details.add_child(label(rule.title, 17, GOLD))
		details.add_child(_paragraph(rule.description, 14, PAPER))
		var reward: String = rule.reward_description
		if progress.count(rule.reward) > 0:
			reward = "已获得 · %s" % Data.ITEMS[rule.reward][0]
		details.add_child(_paragraph(reward, 13))
		var card := _card(details, Color("233838"))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rules.add_child(card)
	page_content.add_child(_paragraph("三种模式开局开放。秘境总通关包含各模式的结算。", 14))

	var sites := Data.atlas_sites()
	var realms: Array = Data.REALM_REWARD_ORDER.duplicate()
	realms.erase(Data.PINE_CAMP)
	realms.push_front(Data.PINE_CAMP)
	for realm_id: String in realms:
		var realm := VBoxContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		realm.add_child(row)
		var is_camp := realm_id == Data.PINE_CAMP
		var title := label(sites[realm_id].title, 16, GOLD if is_camp else PAPER)
		title.custom_minimum_size.x = 135
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var total := int(progress.realm_clears.get(realm_id, 0))
		var normal_caption := "常规 · 未通关" if total == 0 else "常规 · 总通关 %d" % total
		_add_realm_mode(row, realm_id, "", normal_caption, "进入常规试炼。")
		for rule_id: String in Data.OATHS:
			var rule: Dictionary = Data.OATHS[rule_id]
			var wins := progress.oath_wins(realm_id, rule_id)
			var caption := "%s · 未完成" % rule.title if wins == 0 else "%s · %d 次" % [rule.title, wins]
			_add_realm_mode(row, realm_id, rule_id, caption, rule.description)
		if Data.Wishes.TOKEN_NAMES.has(realm_id):
			var wish := button("宝匣祈愿", "", open_realm_wishes.bind(realm_id))
			wish.name = "RealmWish_" + realm_id
			row.add_child(wish)
			_add_realm_room_status(realm, realm_id)
			var payout := label(_realm_clear_reward_text(realm_id), 13, GOLD)
			payout.name = "RealmClearReward_" + realm_id
			realm.add_child(payout)
		if is_camp:
			realm.add_child(_paragraph("入营后可营救顾燧或追截劫货，每次选择一路。两条路线开局开放。", 14))
		elif realm_id in ["frost", "bell"]:
			var tip := _paragraph(sites[realm_id].summary, 14)
			tip.name = "RealmTip_" + realm_id
			realm.add_child(tip)
		page_content.add_child(_card(realm, Color("2e3b36") if is_camp else Color("233838")))

func set_realm_room_runs(runs: Dictionary, current_run: int) -> void:
	if _realm_room_runs == runs and _realm_room_run == current_run:
		return
	_realm_room_runs = runs
	_realm_room_run = current_run
	if active_page in ["challenges", "realm_wishes"]:
		refresh_page()

func _add_realm_room_status(parent: Container, realm_id: String) -> void:
	var run: Dictionary = _realm_room_runs.get(realm_id, {})
	if run.is_empty():
		return
	var state := "你在本轮" if int(run.serial) == _realm_room_run else ("首领已倒下，停止加入" if run.closed else "可加入")
	var status := _paragraph("同游 · %s · %d 人 · %s" % [Data.realm_rule_title(run.rule), run.members, state], 14, UiStyle.JADE)
	status.name = "RealmRoomRun_" + realm_id
	parent.add_child(status)

func _add_realm_mode(row: HBoxContainer, realm_id: String, rule_id: String, caption: String, hint: String) -> void:
	var start_trial := button(caption, "", realm_rule_requested.emit.bind(realm_id, rule_id))
	var mode_name := "normal" if rule_id.is_empty() else rule_id
	start_trial.name = "RealmMode_%s_%s" % [realm_id, mode_name]
	start_trial.custom_minimum_size.x = 137
	start_trial.tooltip_text = hint
	var run: Dictionary = _realm_room_runs.get(realm_id, {})
	if not run.is_empty():
		var corresponding: bool = rule_id == run.rule
		var current := int(run.serial) == _realm_room_run
		start_trial.disabled = current or run.closed or not corresponding
		if current:
			start_trial.tooltip_text = "你已在本轮，离场后可重新选择"
		elif run.closed:
			start_trial.tooltip_text = "等队友离场后可开启新一轮"
		elif not corresponding:
			start_trial.tooltip_text = "队友正在进行%s" % Data.realm_rule_title(run.rule)
		else:
			start_trial.text = "加入%s" % Data.realm_rule_title(rule_id)
			start_trial.tooltip_text = "%s。%s" % [caption, hint]
	var border := Color("526b64")
	if rule_id == "sealed":
		border = Color("84694e")
	elif rule_id == "lantern":
		border = Color("648778")
	var style := box(Color("192d2d"), 7, border)
	style.set_content_margin_all(6)
	start_trial.add_theme_stylebox_override("normal", style)
	row.add_child(start_trial)

func _realm_clear_reward_text(realm_id: String) -> String:
	var payout: Dictionary = Data.Realms.CLEAR_REWARDS[realm_id]
	return "每次通关 · %d 枚灵石 · %d 点修为" % [payout.stones, payout.xp]

func _build_realm_wishes_page() -> void:
	page_title.text = "%s · 宝匣祈愿" % Data.site(wish_realm).title
	var target := progress.wish_book.target(wish_realm)
	var balance := progress.wish_book.balance(wish_realm)
	var token: String = Data.Wishes.TOKEN_NAMES[wish_realm]
	var relic: String = Data.ITEMS[Data.Wishes.RELIC][0]
	var header := HBoxContainer.new()
	header.add_child(label("%s ×%d" % [token, balance], 18, GOLD))
	spacer(header)
	var back := button("返回挑战", "", open_page.bind("challenges"))
	back.name = "WishBackButton"
	header.add_child(back)
	page_content.add_child(header)
	page_content.add_child(label(_realm_clear_reward_text(wish_realm), 14, GOLD))
	page_content.add_child(_paragraph("每次开匣获得 1 枚本境印记。%s固定占 20%%。未设祈愿时，本境奖励均分其余 80%%。设定后，目标占 60%%，其他本境奖励共占 20%%。" % relic, 15))
	for id: String in Data.Wishes.choices(wish_realm):
		_add_wish_option(id, target)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 9)
	page_content.add_child(actions)
	var cost: int = Data.Wishes.cost(target) if not target.is_empty() else 0
	var available := not target.is_empty() and progress.count(target) == 0
	var enough := balance >= cost
	var can_redeem := available and enough and not realm_wishes_locked
	if available:
		var progress_text := "印记已齐" if enough else "还差 %d 枚" % (cost - balance)
		actions.add_child(label("%d / %d 枚 · %s" % [balance, cost, progress_text], 15, GOLD))
	spacer(actions)
	var cancel := button("取消祈愿", "", realm_wish_requested.emit.bind(wish_realm, ""))
	cancel.name = "WishCancelButton"
	cancel.disabled = target.is_empty() or realm_wishes_locked
	actions.add_child(cancel)
	var redeem := button("兑换所祈奖励", "", realm_redeem_requested.emit.bind(wish_realm), can_redeem)
	redeem.name = "WishRedeemButton"
	redeem.disabled = not can_redeem
	actions.add_child(redeem)
	if realm_wishes_locked:
		page_content.add_child(_paragraph("返回地面后可调整祈愿。", 14, PAPER))
	_add_realm_room_status(page_content, wish_realm)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 8)
	page_content.add_child(modes)
	_add_realm_mode(modes, wish_realm, "", "进入常规", "进入常规试炼。")
	for rule_id: String in Data.OATHS:
		var rule: Dictionary = Data.OATHS[rule_id]
		_add_realm_mode(modes, wish_realm, rule_id, "进入%s" % rule.title, rule.description)
	var focus_outline := box(Color.TRANSPARENT, 9, GOLD)
	focus_outline.set_border_width_all(2)
	focus_outline.set_expand_margin_all(2)
	for action: Button in page_content.find_children("*", "Button", true, false):
		action.add_theme_stylebox_override("focus", focus_outline)
		action.add_theme_color_override("font_focus_color", action.get_theme_color("font_color"))

func _add_wish_option(id: String, target: String) -> void:
	var item: Array = Data.ITEMS[id]
	var owned := progress.count(id) > 0
	var selected := id == target
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 4)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(label("%s · %d 枚可兑换" % [item[0], Data.Wishes.cost(id)], 17, GOLD if selected else PAPER))
	details.add_child(_paragraph(item[2], 14))
	row.add_child(details)
	var action := "设为祈愿"
	if owned:
		action = "已拥有"
	elif selected:
		action = "当前祈愿"
	var pick := button(action, "", realm_wish_requested.emit.bind(wish_realm, id), not owned and not selected)
	pick.name = "WishTarget_" + id
	pick.disabled = owned or selected or realm_wishes_locked
	pick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pick)
	page_content.add_child(_card(row, Color("2d4540") if selected else Color("233838")))

func _focus_realm_wishes(previous: String) -> void:
	var candidates := PackedStringArray([previous, "WishRedeemButton", "WishCancelButton"])
	for id: String in Data.Wishes.choices(wish_realm):
		candidates.append("WishTarget_" + id)
	candidates.append("RealmMode_%s_normal" % wish_realm)
	candidates.append("WishBackButton")
	for id in candidates:
		if id.is_empty():
			continue
		var action := page_content.find_child(id, true, false) as Button
		if action != null and not action.disabled:
			action.grab_focus()
			return

func _show_help_results(query: String) -> void:
	_clear_content()
	var results := Help.search(query)
	if results.is_empty():
		page_content.add_child(_paragraph("没有找到相关条目，试试「地图」「交互」或「技能」。", 16))
		return
	scroll.remove_child(page_content)
	for topic in results:
		_entry("%s  ·  %s" % [topic.title, topic.keys], topic.description)
	scroll.add_child(page_content)

func _build_quest_page() -> void:
	_add_ready_quest_rewards()
	var chapter_summary := HBoxContainer.new()
	chapter_summary.add_theme_constant_override("separation", 10)
	var chapters := button("《%s》" % Data.Chapters.TITLE, "", open_chapters, true)
	chapters.name = "ChaptersButton"
	chapters.tooltip_text = "查看九章主线"
	chapter_summary.add_child(chapters)
	chapter_summary.add_child(label("已结卷 %d / %d" % [_settled_chapters, Data.Chapters.CHAPTERS.size()], 15, SAGE))
	spacer(chapter_summary)
	var commissions := button("独立委托", "", open_commissions, true)
	commissions.name = "CommissionsButton"
	chapter_summary.add_child(commissions)
	chapter_summary.add_child(label("已领取 %d / %d" % [_settled_commissions, Data.Commissions.JOBS.size()], 15, SAGE))
	page_content.add_child(_card(chapter_summary, Color("233838")))
	_add_station_journal()
	_add_field_rubbings_journal()
	page_content.add_child(_paragraph("青岚山脚的山泉连日失色。许照守着山门，请入山旅人循着水声找到地脉异常的源头。", 17))
	var entries := ["问山门", "采青露", "交灵草", "平石灵", "归山复命"]
	var objective: String = Data.OBJECTIVES[progress.stage]
	if progress.stage == Data.Quest.DEWDROPS:
		objective = objective % progress.gathered.size()
	for i in entries.size():
		var done := i < progress.stage
		var text: String = entries[i]
		if i == progress.stage:
			text = "%s · %s" % [text, objective]
		elif done:
			text += " · 已完成"
		page_content.add_child(_card(_paragraph(text, 15, GOLD if i == progress.stage else SAGE)))
	if progress.bounty_start >= 0:
		var count := clampi(progress.defeated - progress.bounty_start, 0, 3)
		page_content.add_child(_card(_paragraph("霜阶关剿敌悬赏 · %d / 3 · 回霜阶关结算" % count, 15, GOLD)))
	if progress.count("letter") > 0:
		page_content.add_child(_card(_paragraph("镜汀渡私信 · 前往芦灯驿，与岑一灯交谈", 15, GOLD)))
	var rescue := "顾燧已回松岫镇" if (progress.pine_results & Data.PINE_RESCUED) != 0 else "尚待营救"
	var cargo := "松岫镇药铺已上新" if (progress.pine_results & Data.PINE_CARGO) != 0 else "尚待截回"
	var camp_record := _entry("松岫劫营", "营救顾燧 · %s\n追截劫货 · %s" % [rescue, cargo])
	camp_record.get_parent().name = "PineCampaignProgress"
	_add_river_journal()
	var herbs := PackedStringArray()
	for id: String in progress.waypoint_claims:
		var site: Dictionary = Data.Waypoints.SITES[id]
		if site.activity == "gather":
			herbs.append(site.title + "药材")
	if not herbs.is_empty():
		var journey := _entry("行旅见闻", "、".join(herbs))
		journey.get_parent().name = "WaypointJournal"

func _add_ready_quest_rewards() -> void:
	var ready := _ready_chapters.size() + _ready_commissions.size()
	if ready == 0:
		return
	var pending_rewards := VBoxContainer.new()
	pending_rewards.add_theme_constant_override("separation", 8)
	var heading := label("待领取 %d" % ready, 17, GOLD)
	heading.name = "QuestRewardsTitle"
	pending_rewards.add_child(heading)
	var links := HFlowContainer.new()
	links.add_theme_constant_override("h_separation", 8)
	links.add_theme_constant_override("v_separation", 6)
	pending_rewards.add_child(links)
	for id: String in _ready_chapters:
		var link := button("结卷 · %s" % Data.Chapters.CHAPTERS[id].title, "", _open_ready_reward.bind("chapters", id))
		link.name = "QuestReadyChapter_" + id
		links.add_child(link)
	for id: String in _ready_commissions:
		var link := button("委托 · %s" % Data.Commissions.JOBS[id].title, "", _open_ready_reward.bind("commissions", id))
		link.name = "QuestReadyCommission_" + id
		links.add_child(link)
	var card := _card(pending_rewards, Color("292f27"))
	card.name = "QuestRewardsCard"
	page_content.add_child(card)

func _open_ready_reward(page: String, id: String) -> void:
	if page == "chapters":
		selected_chapter = id
	else:
		selected_commission = id
	open_page(page)

func _add_station_journal() -> void:
	var book := progress.station_book
	var entry := VBoxContainer.new()
	entry.add_theme_constant_override("separation", 6)
	entry.add_child(label("驿站委托 · 送信 %d 次 · 结算悬赏 %d 次" % [book.deliveries, book.bounties], 17, PAPER))
	var card := _card(entry, Color("233838"))
	card.name = "StationContractsJournal"
	page_content.add_child(card)
	var delivering := not book.delivery_target.is_empty()
	var hunting := not book.bounty_station.is_empty()
	if not delivering and not hunting:
		var directory := button("查看驿站", "", _show_stations)
		directory.name = "StationDirectoryButton"
		_add_station_objective(entry, "与任一驿站的当地人物交谈，可接取驿路传书或揭下巡猎悬赏。", directory)
	if delivering:
		var origin: String = Data.site(book.delivery_origin).title
		var target: String = Data.site(book.delivery_target).title
		var travel := button("前往收信驿站", "", station_travel_requested.emit.bind(book.delivery_target), true)
		travel.name = "StationDeliveryTravelButton" if hunting else "StationContractTravelButton"
		_add_station_objective(entry, "驿路传书 · %s → %s · 到站按 F 交信 · 无时限" % [origin, target], travel)
	if hunting:
		var destination := book.bounty_target()
		var returning := destination == book.bounty_station
		var objective := "驿站巡猎 · "
		if returning:
			objective += "已击退 2 / 2 · 回%s结算" % Data.site(destination).title
		else:
			objective += "%s · 已击退 %d / 2" % [Data.Stations.CAMPS[destination].title, book.bounty_kills]
		var caption := "返回发榜驿站" if returning else "前往巡猎营地附近"
		var travel := button(caption, "", station_travel_requested.emit.bind(destination), true)
		travel.name = "StationContractTravelButton"
		_add_station_objective(entry, objective, travel)

func _add_station_objective(entry: VBoxContainer, objective: String, action: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	entry.add_child(row)
	var note := _paragraph(objective, 15)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(note)
	row.add_child(action)

func _show_stations() -> void:
	open_page("map")
	atlas_search.text = "驿站"
	refresh_page(false)

func _add_field_rubbings_journal() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var card := _card(column, Color("233838"))
	card.name = "FieldRubbingsJournal"
	page_content.add_child(card)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	header.add_child(label("山河志 · 拓印 %d / %d" % [progress.field_rubbings.size(), Data.Stations.RUBBINGS.size()], 17, PAPER))
	spacer(header)
	var toggle := button("收起地点" if show_field_rubbings else "查看拓印地点", "", _toggle_field_rubbings, not show_field_rubbings)
	toggle.name = "FieldRubbingsToggleButton"
	header.add_child(toggle)
	if not show_field_rubbings:
		return
	column.add_child(_paragraph("点击地点可直达。与当地人物按 F 交谈可拓印，收录后可重读题记。", 14))
	var reader := VBoxContainer.new()
	reader.name = "FieldRubbingReader"
	reader.hide()
	column.add_child(reader)
	var choices := GridContainer.new()
	choices.columns = 3
	choices.add_theme_constant_override("h_separation", 8)
	choices.add_theme_constant_override("v_separation", 6)
	column.add_child(choices)
	for id: String in Data.Stations.RUBBINGS:
		var collected := id in progress.field_rubbings
		var status := "已收录" if collected else "待拓印"
		var row := VBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 3)
		choices.add_child(row)
		var travel := button("%s · %s" % [Data.site(id).title, status], "", travel_requested.emit.bind(id))
		travel.name = "RubbingDestination_" + id
		row.add_child(travel)
		if collected:
			var read := button("重读题记")
			read.name = "RubbingRead_" + id
			read.tooltip_text = "重读%s的题记" % Data.site(id).title
			read.custom_minimum_size.y = 29
			read.pressed.connect(_read_field_rubbing.bind(reader, id, read))
			row.add_child(read)

func _read_field_rubbing(reader: VBoxContainer, id: String, read: Button) -> void:
	_clear_field_rubbing_reader(reader)
	var record := VBoxContainer.new()
	record.add_theme_constant_override("separation", 7)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.add_child(label("%s · 题记" % Data.site(id).title, 17, GOLD))
	spacer(header)
	var close := button("收起题记", "", _close_field_rubbing.bind(reader, read))
	close.name = "RubbingClose_" + id
	header.add_child(close)
	record.add_child(header)
	var text := _paragraph(Data.Stations.rubbing_note(id), 16, PAPER)
	text.name = "RubbingNote_" + id
	record.add_child(text)
	reader.add_child(_card(record, Color("2b4038")))
	reader.show()
	close.grab_focus()
	_scroll_to_field_rubbing(reader)

func _close_field_rubbing(reader: VBoxContainer, read: Button) -> void:
	_clear_field_rubbing_reader(reader)
	reader.hide()
	read.grab_focus()
	_scroll_to_field_rubbing(read)

func _clear_field_rubbing_reader(reader: VBoxContainer) -> void:
	for child in reader.get_children():
		reader.remove_child(child)
		child.queue_free()

func _scroll_to_field_rubbing(control: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(control) and control.is_visible_in_tree():
		scroll.ensure_control_visible(control)

func _toggle_field_rubbings() -> void:
	show_field_rubbings = not show_field_rubbings
	refresh_page(false)

func _build_chapters_page() -> void:
	var chapters: Dictionary = Data.Chapters.CHAPTERS
	if not chapters.has(selected_chapter):
		selected_chapter = chapters.keys()[0]
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	page_content.add_child(layout)
	var choices := VBoxContainer.new()
	choices.custom_minimum_size.x = 252
	choices.add_theme_constant_override("separation", 8)
	layout.add_child(choices)
	for id: String in chapters:
		var chapter: Dictionary = chapters[id]
		var state := str(chapter.region)
		if progress.chapter_book.is_claimed(id):
			state = "已结卷"
		elif progress.chapter_book.step_index(id) >= chapter.steps.size():
			state = "待结卷"
		elif progress.chapter_book.tracked == id:
			state = "追踪中"
		var pick := button("%s  ·  %s" % [chapter.title, state], "", _select_chapter.bind(id), id == selected_chapter)
		pick.name = "ChapterSelect_" + id
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.custom_minimum_size.y = 43
		choices.add_child(pick)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 11)
	var card := _card(details, Color("233838"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(card)
	_show_chapter_details(details, chapters[selected_chapter], chapters.keys().find(selected_chapter) + 1)

func _select_chapter(id: String) -> void:
	if selected_chapter != id:
		selected_chapter = id
		refresh_page(false)

func _show_chapter_details(details: VBoxContainer, chapter: Dictionary, chapter_number: int) -> void:
	var index := progress.chapter_book.step_index(selected_chapter)
	var current: Dictionary = progress.chapter_book.current(selected_chapter)
	var claimed := progress.chapter_book.is_claimed(selected_chapter)
	var heading := HBoxContainer.new()
	details.add_child(heading)
	heading.add_child(label("第 %d 章 · %s" % [chapter_number, chapter.title], 23, GOLD))
	spacer(heading)
	heading.add_child(label("%s · %d / %d" % [chapter.region, index, chapter.steps.size()], 14, SAGE))
	details.add_child(_paragraph(chapter.summary, 16, PAPER))
	var reward_caption := "已领取" if claimed else "结卷奖励"
	details.add_child(label("%s · %d 灵石 · %d 修为" % [reward_caption, chapter.stones, chapter.xp], 15, GOLD))
	var manual := Data.Chapters.manual_for_chapter(selected_chapter)
	if not manual.is_empty():
		var reward_text := "秘笈已入背包 · %s" if claimed else "另赠 %s · 可从背包查看对应术法"
		var reward := _paragraph(reward_text % Data.ITEMS[manual][0], 14, UiStyle.JADE)
		reward.name = "ChapterManualReward"
		details.add_child(reward)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	details.add_child(actions)
	var tracking := progress.chapter_book.tracked == selected_chapter
	var track := button("取消追踪" if tracking else "追踪本章", "", chapter_track_requested.emit.bind(selected_chapter))
	track.name = "ChapterTrackButton"
	track.disabled = claimed
	actions.add_child(track)
	var travel_caption := "前往巡猎营地" if current.get("event", "") == "hunt" else "前往目标"
	var travel := button(travel_caption, "", chapter_travel_requested.emit.bind(selected_chapter), not current.is_empty())
	travel.name = "ChapterTravelButton"
	travel.disabled = current.is_empty()
	actions.add_child(travel)
	var claim := button("已结卷" if claimed else "领取章末奖励", "", chapter_claim_requested.emit.bind(selected_chapter), current.is_empty() and not claimed)
	claim.name = "ChapterClaimButton"
	claim.disabled = claimed or not current.is_empty()
	actions.add_child(claim)
	var sites := Data.atlas_sites()
	for i in chapter.steps.size():
		var step: Dictionary = chapter.steps[i]
		var goal: int = Data.Chapters.goal(step)
		var count := 0
		var tint := SAGE
		var state := "待完成"
		if i < index:
			count = goal
			tint = Color("a8d5bf")
			state = "已完成"
		elif i == index:
			count = progress.chapter_book.step_count(selected_chapter)
			tint = GOLD
			state = "当前目标"
		var line := VBoxContainer.new()
		line.name = "ChapterObjective_%d" % i
		line.add_theme_constant_override("separation", 3)
		var objective: String = step.label
		var site_name: String = sites[step.site].title
		if not objective.contains(site_name):
			objective = "%s · %s" % [site_name, objective]
		line.add_child(_paragraph("%s · %s · %d / %d" % [state, objective, count, goal], 15, tint))
		if i < index and not str(step.reveal).is_empty():
			line.add_child(_paragraph(step.reveal, 14))
		details.add_child(line)
	if claimed:
		details.add_child(_paragraph(chapter.ending, 16, PAPER))

func _build_commissions_page() -> void:
	var jobs: Dictionary = Data.Commissions.JOBS
	if not jobs.has(selected_commission):
		selected_commission = jobs.keys()[0]
	var facts := progress.commission_facts()
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	page_content.add_child(layout)
	var choices := VBoxContainer.new()
	choices.custom_minimum_size.x = 252
	choices.add_theme_constant_override("separation", 8)
	layout.add_child(choices)
	for id: String in jobs:
		var job: Dictionary = jobs[id]
		var status := progress.commission_book.status(id, facts)
		var caption: String = "追踪中" if progress.commission_book.tracked == id and status == "active" else COMMISSION_STATES[status]
		var choice := button("%s · %s" % [job.title, caption], "", _select_commission.bind(id), id == selected_commission)
		choice.name = "CommissionSelect_" + id
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size.y = 43
		choices.add_child(choice)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 11)
	var card := _card(details, Color("233838"))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(card)
	_show_commission_details(details, jobs[selected_commission], facts)

func _select_commission(id: String) -> void:
	if selected_commission != id:
		selected_commission = id
		refresh_page(false)

func _show_commission_details(details: VBoxContainer, job: Dictionary, facts: Dictionary) -> void:
	var status := progress.commission_book.status(selected_commission, facts)
	var heading := HBoxContainer.new()
	details.add_child(heading)
	heading.add_child(label(job.title, 23, GOLD))
	spacer(heading)
	heading.add_child(label("%s · %s" % [job.category, COMMISSION_STATES[status]], 14, SAGE))
	details.add_child(_paragraph(job.description, 16, PAPER))
	details.add_child(label("委托奖励 · %d 灵石 · %d 修为" % [job.stones, job.xp], 15, GOLD))
	var manual := Data.Commissions.manual_for_job(selected_commission)
	if not manual.is_empty():
		var reward_text := "秘笈已入背包 · %s" if status == "claimed" else "另赠 %s · 可从背包查看对应术法"
		var reward := _paragraph(reward_text % Data.ITEMS[manual][0], 14, UiStyle.JADE)
		reward.name = "CommissionManualReward"
		details.add_child(reward)
	_add_commission_actions(details, status)
	var current := progress.commission_book.current(selected_commission, facts)
	for index in job.targets.size():
		var target: Dictionary = job.targets[index]
		var row := VBoxContainer.new()
		row.name = "CommissionObjective_%d" % index
		row.add_theme_constant_override("separation", 3)
		var count := progress.commission_book.count(selected_commission, target, facts)
		var complete: bool = count >= target.goal
		var next := current == target
		var state := "待完成"
		var tint := SAGE
		if complete:
			state = "已完成"
			tint = Color("a8d5bf")
		elif next:
			state = "当前目标"
			tint = GOLD
		var objective: String = target.label
		var place: String = Data.site(target.get("site", "")).get("title", "")
		if not place.is_empty() and not objective.contains(place):
			objective = "%s · %s" % [place, objective]
		row.add_child(_paragraph("%s · %s · %d / %d" % [state, objective, count, target.goal], 15, tint))
		var reveal: String = target.get("reveal", "")
		if complete and not reveal.is_empty():
			row.add_child(_paragraph(reveal, 14))
		details.add_child(row)
	if status == "claimed" and not str(job.ending).is_empty():
		details.add_child(_paragraph(job.ending, 16, PAPER))

func _add_commission_actions(details: VBoxContainer, status: String) -> void:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.visible = status != "claimed"
	details.add_child(actions)
	var accept := button("接取委托", "", commission_accept_requested.emit.bind(selected_commission), true)
	accept.name = "CommissionAcceptButton"
	accept.disabled = status != "available"
	accept.visible = status == "available"
	actions.add_child(accept)
	var tracking := progress.commission_book.tracked == selected_commission
	var track := button("取消追踪" if tracking else "追踪委托", "", commission_track_requested.emit.bind(selected_commission))
	track.name = "CommissionTrackButton"
	track.disabled = status not in ["active", "ready"]
	track.visible = not track.disabled
	actions.add_child(track)
	var can_travel := status == "active" and progress.commission_destination(selected_commission).is_finite()
	var travel := button("前往目标", "", commission_travel_requested.emit.bind(selected_commission), can_travel)
	travel.name = "CommissionTravelButton"
	travel.disabled = not can_travel
	travel.visible = status == "active"
	actions.add_child(travel)
	var claim := button("领取奖励", "", commission_claim_requested.emit.bind(selected_commission), true)
	claim.name = "CommissionClaimButton"
	claim.disabled = status != "ready"
	claim.visible = status == "ready"
	actions.add_child(claim)

func _add_river_journal() -> void:
	var ferry_note := "已听温澄讲过船灯的来历。" if progress.ferry_story_heard else "可找渡人温澄了解船灯的来历。"
	var ferry_entry := _entry("回钟渡 · 灯船", "南北岸灯下均可按 F 乘船。%s" % ferry_note)
	ferry_entry.get_parent().name = "FerryJournal"
	var road_note := "开局可参加。到西桥药车旁按 F 护送，或从附近的拖痕查找引妖符。"
	if progress.road_rewarded:
		road_note = "已完成 · 已领取 %d 枚灵石和 %d 点修为。" % [Data.Journey.ROAD_STONES, Data.Journey.ROAD_XP]
	elif not road_activity.is_empty():
		road_note = road_activity
	var road_entry := _entry("西桥急铃", road_note)
	road_entry.get_parent().name = "RoadEventJournal"
	var go := button("前往回钟渡", "", travel_requested.emit.bind("way_start"), true)
	go.name = "JourneyStartButton"
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ferry_entry.add_child(go)

func _build_bag_page() -> void:
	var toolbar := VBoxContainer.new()
	toolbar.name = "BagToolbar"
	toolbar.add_theme_constant_override("separation", 9)
	page_content.add_child(toolbar)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(_inventory_value("灵石", progress.spirit_stones, GOLD))
	header.add_child(_inventory_value("修为", progress.xp, UiStyle.JADE))
	spacer(header)
	var wardrobe := button("衣橱 Y", "", open_page.bind("wardrobe"), true)
	wardrobe.name = "WardrobeButton"
	header.add_child(wardrobe)
	toolbar.add_child(header)
	var loadout := VBoxContainer.new()
	loadout.add_theme_constant_override("separation", 5)
	_describe_loadout(loadout, "法器", "weapon", progress.weapon_slots, Data.WEAPON_KEYS)
	_describe_loadout(loadout, "丹药", "medicine", progress.medicine_slots, Data.MEDICINE_KEYS)
	if weapon_preparation_locked:
		var hint := _paragraph("关闭背包后按 Z、X、C 切换已装入的法器。脱战并离开秘境后可调整法器栏。", 13, GOLD)
		hint.name = "WeaponPreparationHint"
		loadout.add_child(hint)
	var ready_slots := PanelContainer.new()
	ready_slots.name = "BagLoadout"
	ready_slots.add_theme_stylebox_override("panel", UiStyle.surface(UiStyle.SURFACE, Color("424f43"), 5, Vector2(9, 7)))
	ready_slots.add_child(loadout)
	toolbar.add_child(ready_slots)
	_build_bag_filters(toolbar)
	if in_rune_practice:
		_build_rune_practice()

	var items: Array[String] = []
	if bag_filter == "token":
		for realm: String in Data.Wishes.TOKEN_NAMES:
			items.append(BAG_MARK_PREFIX + realm)
	for id: String in Data.ITEMS:
		if progress.count(id) > 0 and (bag_filter == "all" or _bag_category(id) == bag_filter):
			items.append(id)
	if items.is_empty():
		selected_bag_item = ""
		bag_items_scroll = null
		bag_detail_content = null
		bag_medicine_preview = null
		page_content.add_child(label("背包为空" if bag_filter == "all" else "此分类暂无物品", 15, SAGE))
		return
	if selected_bag_item not in items:
		var held := progress.held_weapon()
		selected_bag_item = held if held in items else items[0]

	var body := HBoxContainer.new()
	body.name = "BagBody"
	body.add_theme_constant_override("separation", 12)
	page_content.add_child(body)
	var previous_scroll := bag_items_scroll.scroll_vertical if is_instance_valid(bag_items_scroll) else 0
	bag_items_scroll = ScrollContainer.new()
	bag_items_scroll.name = "BagItemsScroll"
	bag_items_scroll.custom_minimum_size.y = 248
	bag_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_items_scroll.follow_focus = true
	bag_items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_items_scroll.size_flags_stretch_ratio = 1.2
	body.add_child(bag_items_scroll)
	var listing := VBoxContainer.new()
	listing.name = "BagInventoryList"
	listing.add_theme_constant_override("separation", 8)
	listing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_items_scroll.add_child(listing)
	bag_detail_content = VBoxContainer.new()
	bag_detail_content.name = "BagDetailContent"
	bag_detail_content.add_theme_constant_override("separation", 8)
	var detail := PanelContainer.new()
	detail.name = "BagDetails"
	detail.custom_minimum_size.x = 260
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	detail.add_theme_stylebox_override("panel", UiStyle.surface(Color("202e2a"), Color("657763"), 5, Vector2(12, 10)))
	detail.add_child(bag_detail_content)
	body.add_child(detail)
	var group := ButtonGroup.new()
	for id: String in items:
		_add_bag_item(listing, group, id)
	_render_bag_details()
	if previous_scroll > 0:
		bag_items_scroll.set_deferred("scroll_vertical", previous_scroll)

func _build_bag_filters(toolbar: VBoxContainer) -> void:
	var filters := HFlowContainer.new()
	filters.name = "BagCategories"
	filters.add_theme_constant_override("h_separation", 7)
	filters.add_theme_constant_override("v_separation", 5)
	var group := ButtonGroup.new()
	for id: String in BAG_FILTERS:
		var choice := button(BAG_FILTERS[id], "", _select_bag_filter.bind(id))
		choice.name = "BagFilter_" + id
		choice.custom_minimum_size = Vector2(62, 30)
		choice.toggle_mode = true
		choice.button_group = group
		choice.set_pressed_no_signal(id == bag_filter)
		filters.add_child(choice)
	toolbar.add_child(filters)

func _select_bag_filter(category: String) -> void:
	if bag_filter == category:
		return
	bag_filter = category
	if is_instance_valid(bag_items_scroll):
		bag_items_scroll.scroll_vertical = 0
	refresh_page(false)
	var selected := page_content.get_node("BagToolbar/BagCategories/BagFilter_" + category) as Button
	selected.grab_focus()

func _bag_category(id: String) -> String:
	if Data.Equipment.WEAPONS.has(id):
		return "weapon"
	var kind: String = Data.ITEMS[id][1]
	if kind == "秘笈":
		return "manual"
	if Data.Equipment.CONSUMABLES.has(id) or kind == "药材" or id == "dew":
		return "supply"
	return "token"

func _bag_item_glyph(id: String) -> String:
	if id.begins_with(BAG_MARK_PREFIX):
		return "passive"
	if Data.Equipment.WEAPONS.has(id):
		return "weapon"
	if Data.Equipment.CONSUMABLES.has(id):
		return "medicine"
	return "skills" if _bag_category(id) == "manual" else "bag"

func _bag_item_title(id: String, realm: String) -> String:
	return str(Data.ITEMS[id][0]) if realm.is_empty() else str(Data.Wishes.TOKEN_NAMES[realm])

func _bag_item_count(id: String, realm: String) -> int:
	return progress.count(id) if realm.is_empty() else progress.wish_book.balance(realm)

func _add_bag_item(listing: VBoxContainer, group: ButtonGroup, id: String) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	var realm := id.trim_prefix(BAG_MARK_PREFIX) if id.begins_with(BAG_MARK_PREFIX) else ""
	var title := _bag_item_title(id, realm)
	var choice := button("%s  ×%d" % [title, _bag_item_count(id, realm)], "", _select_bag_item.bind(id))
	choice.name = "BagItem_" + id
	choice.toggle_mode = true
	choice.button_group = group
	choice.set_pressed_no_signal(id == selected_bag_item)
	choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
	choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choice.custom_minimum_size.y = 30
	choice.icon = Glyphs.get_icon(_bag_item_glyph(id))
	choice.add_theme_constant_override("icon_max_width", 18)
	choice.add_theme_color_override("icon_normal_color", UiStyle.JADE if not realm.is_empty() or Data.Equipment.CONSUMABLES.has(id) else GOLD)
	choice.tooltip_text = title + " · 查看详情"
	column.add_child(choice)
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", UiStyle.surface(UiStyle.SURFACE, Color("394942"), 4, Vector2(7, 6)))
	tile.add_child(column)
	listing.add_child(tile)
	if not realm.is_empty():
		return

	var weapon: bool = Data.Equipment.WEAPONS.has(id)
	var medicine: bool = Data.Equipment.CONSUMABLES.has(id)
	var mantle: bool = Data.MANTLES.has(id)
	var cosmetic: bool = Data.WishCosmetics.ITEMS.has(id)
	if not weapon and not medicine and not mantle and not cosmetic and id != "manual":
		return
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 5)
	actions.add_theme_constant_override("v_separation", 5)
	column.add_child(actions)
	var action := "参悟"
	var prefix := "Use_"
	if weapon:
		action = "卸下" if progress.held_weapon() == id else "装备"
	elif medicine:
		action = "服用"
	elif cosmetic:
		var slot: String = Data.WishCosmetics.ITEMS[id].slot
		action = "卸下外观" if progress.wish_outfits.get(slot, "") == id else "穿戴外观"
		prefix = "Cosmetic_"
	elif mantle:
		action = "卸下披风" if progress.equipped_mantle == id else "穿戴披风"
		prefix = "Mantle_"
	var use := button(action, "", item_requested.emit.bind(id), true)
	use.name = prefix + id
	use.disabled = weapon and weapon_preparation_locked
	use.custom_minimum_size.y = 28
	actions.add_child(use)
	if weapon:
		_add_loadout_buttons(actions, id, "weapon", progress.weapon_slots, Data.WEAPON_KEYS)
		if Data.Equipment.accepts_tide_rune(id):
			_add_tide_rune_choices(column, "TideRune_" + id, progress.weapon_rune(id),
				func(rune: String): tide_rune_requested.emit(id, rune))
	elif medicine:
		_add_loadout_buttons(actions, id, "medicine", progress.medicine_slots, Data.MEDICINE_KEYS)

func _select_bag_item(id: String) -> void:
	if selected_bag_item == id:
		return
	selected_bag_item = id
	_render_bag_details()

func _render_bag_details() -> void:
	for node in bag_detail_content.get_children():
		bag_detail_content.remove_child(node)
		node.queue_free()
	bag_medicine_preview = null
	var id := selected_bag_item
	var realm := id.trim_prefix(BAG_MARK_PREFIX) if id.begins_with(BAG_MARK_PREFIX) else ""
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.add_child(_glyph(_bag_item_glyph(id), GOLD, 19))
	header.add_child(label(_bag_item_title(id, realm), 18, PAPER))
	spacer(header)
	header.add_child(label("×%d" % _bag_item_count(id, realm), 14, SAGE))
	bag_detail_content.add_child(header)
	if not realm.is_empty():
		_render_bag_mark(realm)
		return
	_add_item_model(bag_detail_content, "manual" if Data.READING_MANUALS.has(id) else id)
	if Data.READING_MANUALS.has(id):
		_render_bag_manual(id)
		return
	bag_detail_content.add_child(_paragraph(str(Data.ITEMS[id][2]), 14))
	if Data.Equipment.WEAPONS.has(id):
		bag_detail_content.add_child(_weapon_comparison(id))
	elif Data.Equipment.CONSUMABLES.has(id):
		bag_medicine_preview = _paragraph("", 14, UiStyle.JADE)
		bag_medicine_preview.name = "BagMedicinePreview"
		bag_detail_content.add_child(bag_medicine_preview)
		_sync_bag_medicine_preview()

func _add_item_model(parent: Control, id: String) -> void:
	var preview_id := "manual" if Data.READING_MANUALS.has(id) else id
	var model := PropModels.mesh(preview_id)
	var angle := 0.0
	if Data.Equipment.WEAPONS.has(id):
		var weapon := Data.Equipment.weapon(id)
		model = WeaponView.model(weapon.family, weapon.get("palette", []))
		angle = -1.04
	if model == null:
		return
	var preview := PropPreview.new()
	preview.show_item(id, model, angle)
	parent.add_child(preview)

func _render_bag_manual(id: String) -> void:
	var manual: Dictionary = Data.READING_MANUALS[id]
	var skill_id: String = manual.skill
	var art: Dictionary = Data.SKILLS[skill_id]
	var kind := "主动术法"
	if art.has("trigger"):
		kind = "自动术法"
	elif not progress.is_active_skill(skill_id):
		kind = "被动术法"
	var association := _paragraph("%s · %s" % [art.name, kind], 14, GOLD)
	association.name = "BagManualArt"
	bag_detail_content.add_child(association)
	var origin: String
	if manual.has("chapter"):
		origin = "章末赠礼 · %s" % Data.Chapters.CHAPTERS[manual.chapter].title
	else:
		origin = "委托赠礼 · %s" % Data.Commissions.JOBS[manual.job].title
	var source := _paragraph(origin, 13, UiStyle.JADE)
	source.name = "BagManualSource"
	bag_detail_content.add_child(source)
	var reading := _paragraph(manual.description, 15, PAPER)
	reading.name = "BagManualReading"
	reading.add_theme_constant_override("line_spacing", 4)
	bag_detail_content.add_child(reading)
	var read := button("翻阅秘笈 · 查看术法", "", open_skill_art.bind(skill_id), true)
	read.name = "ReadManual_" + id
	read.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bag_detail_content.add_child(read)

func _render_bag_mark(realm: String) -> void:
	var book := progress.wish_book
	var balance := book.balance(realm)
	var target := book.target(realm)
	var wish_name := "未设置" if target.is_empty() else str(Data.ITEMS[target][0])
	bag_detail_content.add_child(_paragraph("%s · 累计开匣 %d 次" % [Data.site(realm).title, book.opened(realm)], 14))
	bag_detail_content.add_child(_paragraph("当前祈愿 · %s" % wish_name, 15, UiStyle.JADE))
	bag_detail_content.add_child(_hairline())
	for id: String in Data.Wishes.choices(realm):
		var cost := Data.Wishes.cost(id)
		var status: String
		if progress.count(id) > 0:
			status = "已拥有"
		elif balance < cost:
			status = "还差 %d 枚" % (cost - balance)
		else:
			status = "印记已齐"
		var option := _paragraph("%s · %d 枚 · %s" % [Data.ITEMS[id][0], cost, status], 14, GOLD if id == target else PAPER)
		option.name = "BagMarkReward_" + id
		bag_detail_content.add_child(option)
	var wish := button("查看宝匣祈愿" if realm_wishes_locked else "前往宝匣祈愿", "", open_realm_wishes.bind(realm), true)
	wish.name = "BagRealmWish_" + realm
	bag_detail_content.add_child(wish)
	if realm_wishes_locked:
		bag_detail_content.add_child(_paragraph("返回地面后可调整祈愿或兑换。", 13))

func _sync_bag_medicine_preview() -> void:
	if active_page != "bag" or not is_instance_valid(bag_medicine_preview):
		return
	var medicine := Data.Equipment.medicine(selected_bag_item)
	if medicine.is_empty():
		return
	var maximum := _display_health_cap()
	var current := clampf(inventory_health, 0.0, maximum)
	var count := progress.count(selected_bag_item)
	var timer := ("共享冷却 %.1f 秒" % inventory_medicine_cooldown
		if inventory_medicine_cooldown > 0.0 else "共享冷却就绪")
	var status: String
	if inventory_medicine_sealed:
		status = "封药挑战中，当前不可服用"
	elif count <= 0:
		status = "此丹药已用完"
	elif inventory_medicine_cooldown > 0.0:
		status = "冷却结束后可服用"
	elif current >= maximum:
		status = "气血已满，无需服用"
	else:
		var after := minf(maximum, current + float(medicine.heal))
		status = "服用后 %s / %d · 回复 %s 点气血\n剩余 %d · 开始 %.1f 秒共享冷却" % [
			_bag_health_number(after), maximum, _bag_health_number(after - current), count - 1, medicine.cooldown]
	bag_medicine_preview.text = "当前气血 %s / %d · 持有 %d\n%s\n%s" % [_bag_health_number(current), maximum, count, timer, status]

func _bag_health_number(value: float) -> String:
	return String.num(value, 1).trim_suffix(".0")

func _inventory_value(caption: String, value: int, tint: Color) -> Control:
	var contents := HBoxContainer.new()
	contents.add_theme_constant_override("separation", 8)
	contents.add_child(label(caption, 13, SAGE))
	contents.add_child(label(str(value), 16, tint))
	var summary := PanelContainer.new()
	summary.add_theme_stylebox_override("panel", UiStyle.surface(UiStyle.SURFACE, Color("63705c"), 4, Vector2(11, 4)))
	summary.add_child(contents)
	return summary

func _build_rune_practice() -> void:
	var has_tide := not practice_rune_weapon.is_empty()
	var owns_weapon := has_tide and progress.count(practice_rune_weapon) > 0
	var detail := "装备一把潮剑，或免费借用回澜剑试用铭纹。"
	if has_tide:
		var weapon_name: String = Data.ITEMS[practice_rune_weapon][0]
		detail = "当前试用%s。离开练功场会清除未确认的试用。" % weapon_name
		detail += "确认后写入这把剑。" if owns_weapon else "拥有这把剑后可确认铭纹。"
	var column := _entry("潮剑铭纹试用", detail)
	column.get_parent().name = "PracticeTideRunes"
	_add_tide_rune_choices(column, "PracticeRune", practice_rune, practice_rune_requested.emit, has_tide)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	column.add_child(actions)
	var borrow := button("归还回澜剑" if practice_weapon_borrowed else "免费借用回澜剑", "", practice_borrow_requested.emit)
	borrow.name = "PracticeBorrowTide"
	actions.add_child(borrow)
	var confirm := button("确认铭纹", "", practice_rune_confirm_requested.emit, true)
	confirm.name = "PracticeConfirmRune"
	confirm.disabled = not owns_weapon or progress.weapon_rune(practice_rune_weapon) == practice_rune
	actions.add_child(confirm)

func _add_tide_rune_choices(column: VBoxContainer, prefix: String, current: String, request: Callable, enabled := true) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	column.add_child(row)
	var heading := label("铭纹", 14, GOLD)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(heading)
	var group := ButtonGroup.new()
	for id: String in ["", "returning", "stacked"]:
		var rune: Dictionary = Data.FieldArts.TIDE_RUNES[id]
		var selected := enabled and current == id
		var choice := button(rune.title, "", request.bind(id), selected)
		choice.name = "%s_%s" % [prefix, "standard" if id.is_empty() else id]
		choice.custom_minimum_size.x = 76
		choice.tooltip_text = rune.description
		choice.toggle_mode = true
		choice.button_group = group
		choice.disabled = not enabled
		row.add_child(choice)
		choice.set_pressed_no_signal(selected)

func _build_wardrobe_page() -> void:
	wardrobe_panel = WardrobePanel.new()
	wardrobe_panel.name = "WardrobePanel"
	wardrobe_panel.apply_requested.connect(wardrobe_apply_requested.emit)
	wardrobe_panel.save_requested.connect(wardrobe_save_requested.emit)
	wardrobe_panel.effect_requested.connect(wardrobe_effect_requested.emit)
	page_content.add_child(wardrobe_panel)
	wardrobe_panel.setup(progress, wardrobe_profile)

func _discard_wardrobe() -> void:
	if is_instance_valid(wardrobe_panel):
		page_content.remove_child(wardrobe_panel)
		wardrobe_panel.queue_free()
		wardrobe_panel = null

func _build_party_page() -> void:
	party_panel = PartyPanel.new()
	party_panel.name = "PartyPanel"
	party_panel.host_requested.connect(party_host_requested.emit)
	party_panel.join_requested.connect(party_join_requested.emit)
	party_panel.leave_requested.connect(party_leave_requested.emit)
	party_panel.copy_requested.connect(_copy_party_address)
	page_content.add_child(party_panel)
	party_panel.setup(party_state)

func _copy_party_address(address: String) -> void:
	DisplayServer.clipboard_set(address)
	notify("已复制房间地址")

func _describe_loadout(loadout: VBoxContainer, title: String, category: String, slots: Array[String], keys: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	var heading := label(title, 14, GOLD)
	heading.custom_minimum_size.x = 32
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(heading)
	loadout.add_child(row)
	for index in slots.size():
		var id := slots[index]
		var key := OS.get_keycode_string(keys[index])
		var equipped := category == "weapon" and index == progress.active_weapon_slot and not id.is_empty()
		var details := HBoxContainer.new()
		details.add_theme_constant_override("separation", 6)
		var keyboard := label(key, 13, GOLD)
		keyboard.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		details.add_child(keyboard)
		var name_text: String = "空" if id.is_empty() else Data.ITEMS[id][0]
		if category == "medicine" and not id.is_empty():
			name_text += " ×%d" % progress.count(id)
		var item := label(name_text, 13, UiStyle.JADE if equipped else SAGE if id.is_empty() else PAPER)
		item.tooltip_text = "当前持用 · " + name_text if equipped else name_text
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(item)
		var clear := button("×", "", loadout_requested.emit.bind(category, "", index))
		clear.name = "Clear_%s_%d" % [category, index]
		UiStyle.button_skin(clear, false, Vector2(6, 2))
		clear.add_theme_font_size_override("font_size", 14)
		clear.custom_minimum_size = Vector2(27, 25)
		clear.disabled = id.is_empty() or (category == "weapon" and (weapon_preparation_locked or equipped))
		clear.tooltip_text = "清空%s栏 %s" % [title, key]
		if equipped:
			clear.tooltip_text = "先换持或卸下当前法器"
		elif category == "weapon" and weapon_preparation_locked:
			clear.tooltip_text = "脱战并离开秘境后可调整法器栏"
		details.add_child(clear)
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var edge := Color("7b9472") if equipped else Color("3e5149")
		cell.add_theme_stylebox_override("panel", UiStyle.surface(Color("192521"), edge, 4, Vector2(7, 3)))
		cell.add_child(details)
		row.add_child(cell)

func _add_loadout_buttons(row: Container, id: String, category: String, loadout: Array[String], keys: Array) -> void:
	for index in loadout.size():
		var label_text := "装入 %s" % OS.get_keycode_string(keys[index])
		var assign := button(label_text, "", loadout_requested.emit.bind(category, id, index))
		assign.name = "Slot_%s_%d" % [id, index]
		assign.custom_minimum_size.y = 28
		assign.disabled = loadout[index] == id or (category == "weapon" and weapon_preparation_locked)
		row.add_child(assign)

func _build_shop_page() -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	page_content.add_child(row)
	for site: String in SHOP_TABS:
		var tab := button(SHOP_TABS[site], "", open_shop.bind(site), not shop_owned and site == shop_site)
		tab.name = "ShopTab_" + site
		row.add_child(tab)
	var owned_tab := button("持有法器 · 出售", "", open_shop.bind("owned"), shop_owned)
	owned_tab.name = "ShopTab_owned"
	row.add_child(owned_tab)
	var balance := label("灵石 %d" % progress.spirit_stones, 16, GOLD)
	balance.name = "ShopBalance"
	balance.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(balance)
	if not shop_ground_access:
		page_content.add_child(_paragraph("返回大地图后可交易。", 14, GOLD))
	elif shop_sale_pending:
		page_content.add_child(_paragraph("正在确认法器变更。", 14, GOLD))
	if not shop_owned and shop_site == "pine_town" and (progress.pine_results & Data.PINE_CARGO) != 0:
		page_content.add_child(_paragraph("截回的货物已送达，松露散和燧心露已上架。", 14, GOLD))
	var catalog := _shop_catalog()
	if catalog.is_empty():
		page_content.add_child(_paragraph("暂无持有法器。" if shop_owned else "暂无货品。", 16))
		return
	var select_default := shop_item not in catalog
	if select_default:
		shop_item = catalog[0]
	var layout := HFlowContainer.new()
	layout.add_theme_constant_override("h_separation", 12)
	layout.add_theme_constant_override("v_separation", 12)
	page_content.add_child(layout)
	var has_previous := is_instance_valid(shop_catalog_scroll)
	var offset := shop_catalog_scroll.scroll_vertical if has_previous else 0
	shop_catalog_scroll = ScrollContainer.new()
	shop_catalog_scroll.name = "ShopCatalog"
	shop_catalog_scroll.custom_minimum_size = Vector2(306, minf(catalog.size() * 59.0, 354.0))
	shop_catalog_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_catalog_scroll.follow_focus = true
	layout.add_child(shop_catalog_scroll)
	var shelf := VBoxContainer.new()
	shelf.add_theme_constant_override("separation", 6)
	var shelf_inset := margin(shelf, 0, 0, 4, 0)
	shelf_inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_catalog_scroll.add_child(shelf_inset)
	for id: String in catalog:
		_add_shop_listing(shelf, id, _shop_vendor(id))
	if offset > 0:
		shop_catalog_scroll.set_deferred("scroll_vertical", offset)
	layout.add_child(_shop_details(shop_item, _shop_vendor(shop_item)))
	if not has_previous or select_default:
		_show_selected_shop_offer(shop_catalog_scroll, shop_item)

func _shop_catalog() -> Array[String]:
	var catalog: Array[String] = []
	if not shop_owned:
		catalog = Services.stock(shop_site, progress, shop_near_pine)
	if shop_owned or shop_site == Services.ALL_STOCK:
		for id: String in Data.Equipment.WEAPONS:
			if progress.count(id) > 0 and id not in catalog:
				catalog.append(id)
	return catalog

func _shop_vendor(id: String) -> String:
	if shop_owned:
		return ""
	return Services.vendor_for(id, progress, shop_near_pine) if shop_site == Services.ALL_STOCK else shop_site

func _add_shop_listing(shelf: VBoxContainer, id: String, vendor: String) -> void:
	var is_weapon := Data.Equipment.WEAPONS.has(id)
	var status := "持有 %d 份" % progress.count(id)
	if is_weapon:
		var grade := Data.Equipment.quality(id)
		status = grade.name
		if progress.held_weapon() == id:
			status += " · 手持"
		elif progress.count(id) > 0 and not shop_owned:
			status += " · 已拥有"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	shelf.add_child(row)
	var pick := button("%s\n%s" % [Data.ITEMS[id][0], status], "", _select_shop_item.bind(id), id == shop_item)
	pick.name = "ShopSelect_" + id
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size.y = 48
	pick.icon = Glyphs.get_icon("weapon" if is_weapon else "medicine")
	pick.add_theme_constant_override("icon_max_width", 18)
	var icon_color := UiStyle.INK if id == shop_item else (GOLD if is_weapon else UiStyle.JADE)
	for state: String in ["normal", "hover", "focus", "pressed"]:
		pick.add_theme_color_override("icon_%s_color" % state, icon_color)
	row.add_child(pick)
	if not vendor.is_empty() and id != shop_item:
		var buy := _shop_buy_button(id, vendor, true)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(buy)

func _select_shop_item(id: String) -> void:
	if shop_item != id:
		shop_item = id
		refresh_page(false)
		var selected_button := page_content.find_child("ShopSelect_" + id, true, false) as Button
		if selected_button != null:
			selected_button.grab_focus()
		_show_selected_shop_offer(shop_catalog_scroll, id)
	_reveal_stacked_shop_detail.call_deferred()

func _show_selected_shop_offer(catalog: ScrollContainer, id: String) -> void:
	await get_tree().process_frame
	if active_page != "shop" or not is_instance_valid(catalog) or catalog != shop_catalog_scroll or shop_item != id:
		return
	var offer := catalog.find_child("ShopSelect_" + id, true, false) as Control
	if is_instance_valid(offer):
		catalog.ensure_control_visible(offer)

func _reveal_stacked_shop_detail() -> void:
	if active_page != "shop" or not is_instance_valid(shop_catalog_scroll):
		return
	var details := page_content.find_child("ShopSelectedDetails", true, false) as Control
	if details != null and details.global_position.y > shop_catalog_scroll.global_position.y + 1.0:
		scroll.scroll_vertical += roundi(details.global_position.y - scroll.global_position.y)

func _shop_buy_button(id: String, vendor: String, compact := false) -> Button:
	var owned := Data.Equipment.WEAPONS.has(id) and progress.count(id) > 0
	var price := Data.Equipment.price(id)
	var caption := ("购买 %d" if compact else "购买 · %d 灵石") % price
	var buy := button("已拥有" if owned else caption, "", purchase_requested.emit.bind(vendor, id), not compact)
	buy.name = "Buy_" + id
	buy.disabled = owned or not shop_ground_access or progress.spirit_stones < price
	if not shop_ground_access:
		buy.tooltip_text = "返回大地图后可购买"
	elif not owned and progress.spirit_stones < price:
		buy.tooltip_text = "还差 %d 灵石" % (price - progress.spirit_stones)
	return buy

func _shop_details(id: String, vendor: String) -> Control:
	var item: Array = Data.ITEMS[id]
	var is_weapon := Data.Equipment.WEAPONS.has(id)
	var owned := is_weapon and progress.count(id) > 0
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(_glyph("weapon" if is_weapon else "medicine", GOLD, 23))
	title.add_child(label(item[0], 21, PAPER))
	content.add_child(title)
	_add_item_model(content, id)
	content.add_child(_paragraph(item[2], 14))
	if is_weapon:
		content.add_child(_weapon_comparison(id))
	else:
		var medicine := Data.Equipment.medicine(id)
		var supply := _paragraph("供应 · %s" % SHOP_TABS[vendor], 14, UiStyle.JADE)
		supply.name = "ShopVendor_" + id
		content.add_child(supply)
		content.add_child(_paragraph("背包 %d 份 · 丹药共用冷却 %.0f 秒" % [progress.count(id), medicine.cooldown], 14, PAPER))
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 6)
	if not vendor.is_empty():
		if not owned:
			var remainder := progress.spirit_stones - Data.Equipment.price(id)
			var note := "购买后剩余 %d 灵石" % remainder if remainder >= 0 else "还差 %d 灵石" % -remainder
			content.add_child(_paragraph(note, 14, UiStyle.JADE if remainder >= 0 else Color("e9aa8f")))
		actions.add_child(_shop_buy_button(id, vendor))
	if owned:
		var held := progress.held_weapon() == id
		var equip := button("已手持" if held else "装备", "", item_requested.emit.bind(id))
		equip.name = "ShopEquip_" + id
		equip.disabled = held or not shop_ground_access or weapon_preparation_locked or shop_sale_pending
		if weapon_preparation_locked and not held:
			equip.tooltip_text = "脱战并离开秘境后可装备"
		actions.add_child(equip)
		if shop_owned or shop_site == Services.ALL_STOCK:
			var sale_note := _shop_sale_note(id)
			var sell_caption := "初始法器" if id == Data.Equipment.STARTER_WEAPON else "售出 · %d 灵石" % Data.Equipment.sell_price(id)
			var sell := button(sell_caption, "", sale_requested.emit.bind("forge", id), true)
			sell.name = "Sell_" + id
			sell.disabled = not sale_note.is_empty()
			if not sale_note.is_empty():
				sell.tooltip_text = sale_note
				content.add_child(_paragraph(sale_note, 14, GOLD))
			actions.add_child(sell)
	content.add_child(actions)
	var panel := _card(content, UiStyle.SURFACE)
	panel.name = "ShopSelectedDetails"
	panel.custom_minimum_size.x = 365
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return panel

func _shop_sale_note(id: String) -> String:
	if id == Data.Equipment.STARTER_WEAPON:
		return "初始法器会保留。"
	if progress.held_weapon() == id:
		return "换持其他法器后可售出。"
	if not shop_ground_access:
		return "返回大地图后可售出。"
	if shop_sale_pending:
		return "法器变更确认后可售出。"
	if weapon_preparation_locked and id in progress.weapon_slots:
		return "脱战后可卸下随身栏中的法器并售出。"
	return ""

func _weapon_comparison(id: String) -> Control:
	var selected := Data.Equipment.weapon(id)
	var held := practice_rune_weapon if practice_weapon_borrowed else progress.held_weapon()
	var current := Data.Equipment.weapon(held)
	var family: String = selected.family
	var grade := Data.Equipment.quality(id)
	var section := VBoxContainer.new()
	section.name = "WeaponComparison_" + id
	section.add_theme_constant_override("separation", 7)
	section.add_child(_paragraph("%s · %s" % [grade.name, Data.Equipment.FAMILY_NAMES[family]], 15, grade.color))
	var source := Data.Equipment.weapon_source(id)
	if not source.is_empty():
		section.add_child(_paragraph(source, 14))
	var comparison := GridContainer.new()
	comparison.columns = 4
	comparison.add_theme_constant_override("h_separation", 9)
	comparison.add_theme_constant_override("v_separation", 4)
	section.add_child(comparison)
	for heading: String in ["属性", str(current.name), "所选法器", "变化"]:
		var header := label(heading, 13, GOLD)
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		comparison.add_child(header)
	for spec: Array in WEAPON_COMPARISON_STATS:
		var stat: String = spec[0]
		var format: String = spec[2]
		var held_value := float(current[stat])
		var selected_value := float(selected[stat])
		var delta := selected_value - held_value
		var unchanged := is_zero_approx(delta)
		var favorable := delta < 0.0 if stat == "interval" else delta > 0.0
		comparison.add_child(label(spec[1], 14, SAGE))
		var held_cell := label(format % held_value, 14, SAGE)
		held_cell.name = "WeaponCurrent_" + stat
		comparison.add_child(held_cell)
		var chosen_cell := label(format % selected_value, 14, PAPER)
		chosen_cell.name = "WeaponSelected_" + stat
		comparison.add_child(chosen_cell)
		var change := "持平" if unchanged else ("+" if delta > 0.0 else "−") + (format % absf(delta))
		var tint := SAGE if unchanged else (UiStyle.JADE if favorable else Color("e9aa8f"))
		var delta_cell := label(change, 14, tint)
		delta_cell.name = "WeaponDelta_" + stat
		comparison.add_child(delta_cell)
	var names := PackedStringArray()
	for art_id: String in Data.Equipment.signature_arts(family):
		names.append(Data.SKILLS[art_id].name)
	if not names.is_empty():
		section.add_child(_paragraph("同系术法 · " + "、".join(names), 14, UiStyle.JADE))
	return section

func _equipment_description(id: String, entry: Array) -> String:
	if not Data.Equipment.WEAPONS.has(id):
		return "%s · %s" % [entry[1], entry[2]]
	var stats := Data.Equipment.weapon(id)
	var family: String = Data.Equipment.FAMILY_NAMES[stats.family]
	return "%s · 普攻 %d · 距离 %.2f 米 · 间隔 %.2f 秒 · 术法 ×%.2f\n%s" % [
		family, stats.damage, stats.reach, stats.interval, stats.skill_scale, entry[2]
	]

func _build_skill_tools(frame: VBoxContainer) -> void:
	skill_tools = VBoxContainer.new()
	skill_tools.add_theme_constant_override("separation", 8)
	skill_tools.hide()
	frame.add_child(skill_tools)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 10)
	skill_tools.add_child(toolbar)
	skill_search = LineEdit.new()
	skill_search.name = "SkillSearch"
	skill_search.placeholder_text = "搜索名称、效果或法器流派"
	skill_search.clear_button_enabled = true
	skill_search.max_length = 64
	skill_search.custom_minimum_size.y = 40
	skill_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_search.text_changed.connect(_show_skill_results)
	toolbar.add_child(skill_search)
	skill_filter = OptionButton.new()
	skill_filter.name = "SkillFilter"
	skill_filter.tooltip_text = "按术法类别筛选"
	skill_filter.custom_minimum_size.x = 112
	skill_filter.add_item("全部术法")
	skill_filter.set_item_metadata(0, "")
	var categories := PackedStringArray()
	for art: Dictionary in Data.SKILLS.values():
		for category in Help.art_types(art):
			if category not in categories:
				categories.append(category)
	for category in categories:
		skill_filter.add_item(category)
		skill_filter.set_item_metadata(skill_filter.item_count - 1, category)
	skill_filter.item_selected.connect(_show_skill_results)
	toolbar.add_child(skill_filter)
	skill_school_button = button("五系术法谱", "", _toggle_skill_schools)
	skill_school_button.name = "SkillSchoolsButton"
	toolbar.add_child(skill_school_button)
	skill_points = label("", 15, GOLD)
	skill_points.name = "SkillPoints"
	skill_points.custom_minimum_size.x = 112
	skill_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toolbar.add_child(skill_points)
	skill_loadout = _paragraph("", 14, GOLD)
	skill_loadout.name = "SkillLoadout"
	skill_tools.add_child(skill_loadout)
	skill_passive_summary = _paragraph("", 13, UiStyle.JADE)
	skill_passive_summary.name = "SkillPassiveSummary"
	skill_tools.add_child(skill_passive_summary)
	var shortcuts := HFlowContainer.new()
	shortcuts.add_theme_constant_override("h_separation", 6)
	skill_tools.add_child(shortcuts)
	for index in Data.SKILL_KEYS.size():
		var shortcut := button(Data.slot_label(index), "", _choose_skill_slot.bind(index))
		shortcut.name = "SkillShortcut_%d" % index
		shortcut.custom_minimum_size.x = 58
		shortcut.toggle_mode = true
		shortcut.gui_input.connect(_skill_shortcut_input.bind(index, shortcut))
		shortcuts.add_child(shortcut)
		skill_shortcuts.append(shortcut)
	skill_selection_status = _paragraph("", 14)
	skill_selection_status.name = "SkillSelectionStatus"
	skill_tools.add_child(skill_selection_status)

func _clear_skill_selection() -> void:
	skill_selected = ""
	skill_slot_destination = -1
	skill_select_buttons.clear()
	_show_skill_schools = false
	_skill_school_family = ""

func _choose_skill_slot(index: int) -> void:
	if prepare_skill_shortcut(index):
		return
	skill_slot_destination = index
	refresh_page()

func _skill_shortcut_input(event: InputEvent, index: int, shortcut: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		shortcut.accept_event()
		if not str(_display_skill_slots()[index]).is_empty():
			slot_requested.emit("", index)

func _select_skill(id: String) -> void:
	skill_selected = id
	_sync_skill_preparation(_display_skill_slots())

func _request_preselected_skill(id: String) -> void:
	if skill_slot_destination >= 0:
		_request_skill_assignment(id, skill_slot_destination)

func _request_skill_assignment(id: String, index: int) -> void:
	skill_selected = id
	skill_slot_destination = -1
	if _display_skill_slots()[index] == id:
		refresh_page()
		return
	slot_requested.emit(id, index)

func _sync_skill_preparation(shown_slots: Array) -> void:
	for index in skill_shortcuts.size():
		var shortcut := skill_shortcuts[index]
		var id: String = shown_slots[index]
		shortcut.text = Data.slot_label(index) + (" · 空" if id.is_empty() else "")
		var caption := "空槽" if id.is_empty() else str(Data.SKILLS[id].name)
		shortcut.tooltip_text = "%s · %s\n左键选槽、装入或互换\n右键卸下" % [Data.slot_label(index), caption]
		shortcut.set_pressed_no_signal(index == skill_slot_destination)
	for id: String in skill_select_buttons:
		var select := skill_select_buttons[id]
		var chosen := id == skill_selected
		select.text = "已选中" if chosen else "选中"
		select.set_pressed_no_signal(chosen)
	if skill_slot_destination >= 0:
		var selected_note := "已选" + str(Data.SKILLS[skill_selected].name) if progress.is_active_skill(skill_selected) else "从术法卡装入"
		skill_selection_status.text = "预选 %s · %s" % [Data.slot_label(skill_slot_destination), selected_note]
	elif not skill_selected.is_empty():
		var advice := "按快捷键装入或互换" if progress.is_active_skill(skill_selected) else "符合条件时自动生效"
		skill_selection_status.text = "已选%s · %s" % [Data.SKILLS[skill_selected].name, advice]
	else:
		skill_selection_status.text = "选中术法后按快捷键装入 · 已装术法可互换 · 右键卸下"

func _show_skill_results(_value: Variant) -> void:
	if active_page == "skills":
		refresh_page(false)

func _toggle_skill_schools() -> void:
	_show_skill_schools = not _show_skill_schools
	skill_selected = ""
	refresh_page(false)

func _select_skill_school(family: String) -> void:
	if _skill_school_family != family:
		_skill_school_family = family
		skill_selected = ""
	refresh_page(false)

func _show_school_art(id: String) -> void:
	skill_selected = id
	refresh_page(false)

func _build_skills_page() -> void:
	skill_search.visible = not _show_skill_schools
	skill_filter.visible = not _show_skill_schools
	skill_school_button.text = "返回术法列表" if _show_skill_schools else "五系术法谱"
	modal_extent = Vector2(1072, 666) if _show_skill_schools else Vector2(868, 592)
	page_title.text = "五系术法谱" if _show_skill_schools else "术法"
	_refresh_modal_layout()
	skill_select_buttons.clear()
	var sandbox := _in_practice_sandbox()
	var shown_slots := _display_skill_slots()
	var equipped := PackedStringArray()
	for i in shown_slots.size():
		var id: String = shown_slots[i]
		equipped.append("%s  %s" % [Data.slot_label(i), "空" if id.is_empty() else Data.SKILLS[id].name])
	var preview_context := _skill_preview_context()
	var held: String = preview_context.weapon
	var caption := "徒手" if held.is_empty() else str(Data.ITEMS[held][0])
	var shortcut_heading := "当前术法栏" if practice_weapon_borrowed else caption + "的术法栏"
	if sandbox:
		shortcut_heading = caption + "的试用术法栏"
	skill_loadout.text = "%s · %s" % [shortcut_heading, "  ·  ".join(equipped)]
	var health_bonus := progress.passive_bonus("health")
	var mastery_bonus := progress.passive_bonus("mastery", held)
	if bool(practice_state.get("active", false)):
		health_bonus = float(practice_state.get("passive_health", health_bonus))
		mastery_bonus = float(practice_state.get("passive_mastery", mastery_bonus))
	skill_passive_summary.text = "常驻被动 · 气血上限 +%d · 法器专精 +%s%%" % [
		roundi(health_bonus), String.num(mastery_bonus, 3).trim_suffix(".0")]
	var points := progress.remaining_skill_points()
	skill_points.text = "本次试用" if sandbox else "可用精通点 %d" % points
	if _show_skill_schools:
		_build_skill_school(points, shown_slots, preview_context)
	else:
		_build_skill_list(points, shown_slots, preview_context)
	_sync_skill_preparation(shown_slots)

func _build_skill_list(points: int, shown_slots: Array, preview_context: Dictionary) -> void:
	var category: String = skill_filter.get_selected_metadata()
	var results := Help.find_arts(skill_search.text, category)
	if skill_slot_destination >= 0:
		results = results.filter(progress.is_active_skill)
	if skill_selected not in results:
		skill_selected = ""
	if results.is_empty():
		page_content.add_child(_paragraph("没有符合条件的术法。", 16))
		return
	scroll.remove_child(page_content)
	for id in results:
		_add_art_card(id, points, shown_slots, preview_context)
	scroll.add_child(page_content)

func _build_skill_school(points: int, shown_slots: Array, preview_context: Dictionary) -> void:
	var held_family: String = Data.Equipment.weapon(preview_context.weapon).family
	if _skill_school_family.is_empty():
		_skill_school_family = held_family if not held_family.is_empty() else "talisman"
	var arts := SkillSchools.arts_for(_skill_school_family)
	if skill_selected not in arts:
		skill_selected = arts[0]
	var levels: Dictionary = practice_state.get("skill_levels", {}) if _in_practice_sandbox() else progress.skill_levels
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	page_content.add_child(row)
	var school := SkillSchools.new()
	school.name = "SkillSchool"
	school.custom_minimum_size.x = 382.0
	school.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(school)
	school.family_selected.connect(_select_skill_school)
	school.art_selected.connect(_show_school_art)
	school.show_school(_skill_school_family, held_family, arts, skill_selected, levels)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.x = 365.0
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio = 1.35
	row.add_child(detail)
	_add_art_card(skill_selected, points, shown_slots, preview_context, detail)

func _skill_preview_context() -> Dictionary:
	var held := progress.held_weapon()
	var damage_scale := progress.spell_damage_scale()
	var star_form := progress.star_form
	var tide_rune := progress.weapon_rune(held)
	if bool(practice_state.get("active", false)):
		held = str(practice_state.get("held", held))
		damage_scale = float(practice_state.get("spell_damage_scale", damage_scale))
		star_form = str(practice_state.get("star_form", star_form))
		tide_rune = str(practice_state.get("tide_rune", practice_rune))
	return {"weapon": held, "damage_scale": damage_scale, "star_form": star_form, "tide_rune": tide_rune}

func _skill_growth(id: String, level: int, sandbox: bool, context: Dictionary) -> Label:
	var at_cap := level >= Data.MAX_SKILL_LEVEL
	var heading := "试用精通" if sandbox else "精通"
	var details := PackedStringArray(["%s %d / %d%s" % [heading, level, Data.MAX_SKILL_LEVEL, "（已满）" if at_cap else ""]])
	var fixed_details := PackedStringArray()
	var next_values: Dictionary[String, String] = {}
	if not at_cap:
		for row: Dictionary in ArtPreview.rows(id, level + 1, context):
			next_values[row.label] = row.value
	var grows := false
	for row: Dictionary in ArtPreview.rows(id, level, context):
		var value: String = row.value
		if value.ends_with(ArtPreview.FIXED):
			fixed_details.append("%s %s" % [row.label, value.trim_suffix(ArtPreview.FIXED)])
			continue
		var next: String = next_values.get(row.label, value)
		var change := next != value
		grows = grows or change
		details.append("%s %s" % [row.get("display_label", row.label), value + " → " + next if change else value])
	if not at_cap and not grows:
		details.append("下一级数值不变")
	var growth_text := " · ".join(details)
	if not fixed_details.is_empty():
		growth_text += "\n固定项 · " + " · ".join(fixed_details)
	var growth := _paragraph(growth_text, 13, GOLD)
	growth.name = "SkillGrowth_" + id
	return growth

func _add_art_card(id: String, points: int, shown_slots: Array, preview_context: Dictionary, parent: VBoxContainer = null) -> void:
	var art: Dictionary = Data.SKILLS[id]
	var sandbox := _in_practice_sandbox()
	var level := int(practice_state.get("skill_levels", {}).get(id, 1)) if sandbox else progress.skill_level(id)
	var column := _entry(art.name, Help.art_summary(art, false), id, art.get("color", UiStyle.JADE), parent)
	column.get_parent().name = "Skill_" + id
	column.add_child(_skill_growth(id, level, sandbox, preview_context))
	if id == "starfall" and not sandbox:
		_add_star_forms(column)
	var can_slot := progress.is_active_skill(id)
	if sandbox and not can_slot:
		return
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 5)
	column.add_child(actions)
	if id == "starfall" and sandbox:
		actions.add_child(button("试演形态 U", "", open_page.bind("practice")))
	if can_slot:
		var source_slot := shown_slots.find(id)
		if not _show_skill_schools:
			var selector := button("选中", "", _select_skill.bind(id))
			selector.name = "SkillSelect_" + id
			selector.toggle_mode = true
			selector.tooltip_text = "选中%s后，按对应快捷键装入或互换" % art.name
			actions.add_child(selector)
			skill_select_buttons[id] = selector
		if skill_slot_destination >= 0:
			var occupied := not str(shown_slots[skill_slot_destination]).is_empty()
			var exchanging := source_slot >= 0 and source_slot != skill_slot_destination and occupied
			var quick := button("与预选键互换" if exchanging else "装入预选键", "", _request_preselected_skill.bind(id), true)
			quick.name = "SkillQuickEquip_" + id
			quick.tooltip_text = ("与 %s 栏互换" if exchanging else "装入 %s") % Data.slot_label(skill_slot_destination)
			quick.disabled = source_slot == skill_slot_destination
			actions.add_child(quick)
		for i in shown_slots.size():
			var exchanging := source_slot >= 0 and source_slot != i and not str(shown_slots[i]).is_empty()
			var caption := ("互换 %s" if exchanging else "装入 %s") % Data.slot_label(i)
			var choice := button(caption, "", _request_skill_assignment.bind(id, i))
			choice.name = "Slot_%s_%d" % [id, i]
			choice.disabled = source_slot == i
			actions.add_child(choice)
	if sandbox:
		return
	var capped := level >= Data.MAX_SKILL_LEVEL
	var upgrade := button("已达上限" if capped else "提升 · %d 点" % level, "", proficiency_requested.emit.bind(id, true))
	upgrade.name = "Upgrade_" + id
	upgrade.disabled = proficiency_pending or capped or points < level
	actions.add_child(upgrade)
	var refund := button("退点" if level == 1 else "退回 %d 点" % (level - 1), "", proficiency_requested.emit.bind(id, false))
	refund.name = "Refund_" + id
	refund.disabled = proficiency_pending or not proficiency_refund_allowed or level == 1
	actions.add_child(refund)
	if proficiency_pending:
		upgrade.tooltip_text = "正在等待房主确认"
		refund.tooltip_text = upgrade.tooltip_text
	elif level > 1 and not proficiency_refund_allowed:
		refund.tooltip_text = "回到地面并脱战后可退点"

func _add_star_forms(column: VBoxContainer) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	column.add_child(row)
	var heading := label("形态", 14, GOLD)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(heading)
	var group := ButtonGroup.new()
	for id: String in ["", "focus", "shower"]:
		var form: Dictionary = Data.FieldArts.FORMS[id]
		var selected := progress.star_form == id
		var choice := button(form.title, "", star_form_requested.emit.bind(id), selected)
		choice.name = "StarForm_" + ("standard" if id.is_empty() else id)
		choice.custom_minimum_size.x = 76
		choice.tooltip_text = "半径 %s 米 · 每轮伤害为原式的 %d%%" % [String.num(form.radius, 3), roundi(100.0 * form.multiplier)]
		choice.toggle_mode = true
		choice.button_group = group
		row.add_child(choice)
		choice.set_pressed_no_signal(selected)

func _entry(heading: String, detail: String, glyph_id := "", tint := GOLD, parent: VBoxContainer = null) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	var title := label(heading, 17, PAPER)
	if glyph_id.is_empty():
		column.add_child(title)
	else:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		row.add_child(_glyph(glyph_id, tint, 22))
		row.add_child(title)
		column.add_child(row)
	column.add_child(_paragraph(detail, 14))
	var panel := PanelContainer.new()
	var stroke := tint.lerp(Color("333d34"), 0.72) if not glyph_id.is_empty() else Color("424f43")
	panel.add_theme_stylebox_override("panel", UiStyle.surface(UiStyle.SURFACE, stroke, 5, Vector2(12, 9)))
	panel.add_child(column)
	(parent if parent != null else page_content).add_child(panel)
	return column

func _paragraph(text: String, points: int, tint := SAGE) -> Label:
	var paragraph := label(text, points, tint)
	paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return paragraph

func _clear_content() -> void:
	party_panel = null
	practice_panel = null
	settings_panel = null
	for child in page_content.get_children():
		page_content.remove_child(child)
		child.queue_free()
	scroll.scroll_vertical = 0

func _card(child: Control, tint := UiStyle.GLASS) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel(tint))
	panel.add_child(child)
	return panel

func _hud_card(child: Control, inset: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.hud_panel(inset))
	panel.draw.connect(func(): UiStyle.draw_hud_corners(panel, panel.size))
	panel.add_child(child)
	return panel

func _mount_at(control: Control, anchor: int, offset: Vector2, extent := Vector2.ZERO) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(anchor)
	_place(control, offset, extent)

func _place(control: Control, offset: Vector2, extent: Vector2) -> void:
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + extent.x
	control.offset_bottom = offset.y + extent.y
