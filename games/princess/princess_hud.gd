extends "res://scripts/interface.gd"

const Combat := preload("res://games/princess/princess_combat.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
var armory: Armory
const Dungeons := preload("res://games/princess/estate_dungeons.gd")
var dungeons: Dungeons
var active_slot := 0
var browse_slot := 0
var browse_id := "sword"
const Journal := preload("res://games/princess/princess_progress.gd")
const Map := preload("res://games/princess/princess_map.gd")
const Style := preload("res://games/princess/estate_ui_style.gd")
const Glyphs := preload("res://scripts/island_hud_glyphs.gd")
const HotbarSlot := preload("res://games/princess/estate_action_slot.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Room := preload("res://games/princess/space_room.gd")
const SIDE_WIDTH := 240.0
const GAP := 6
const Craft := preload("res://games/princess/estate_crafting.gd")
const GATHER_TIPS := "按住左键采集、砍树 · 右键放置\nF 拾取或交互 · N 切换模式\n滚轮或 1–9 选物品 · I 背包\n采集时按住 Alt 显示鼠标"
const WALK_TIPS := "WASD 移动 · 0/9 转向 · 8 自动跑\nE 普攻 · Tab 选敌 · V 闪避 · F 交互\nE R T · 1–5 技能 · X C 物品\nQ 换武器 · N 采集 · O 属性\n右键拖动转向 · 滚轮缩放"
const CASTLE_TIPS := "WASD 移动 · 鼠标转动视角\nF 交互 · J 城堡导览 · M 舆图\n按住 Alt 显示鼠标"
const PAGES := [
	["地图","M","map","map","MapQuickButton"], ["手记","L","quest","quest","QuestQuickButton"],
	["背包","I","bag","bag","BagQuickButton"], ["合成","U","craft","interact","CraftQuickButton"],
	["技能","H","skills","skills","SkillsQuickButton"], ["属性","O","attributes","guard","AttributesQuickButton"],
]
var hero_name:=""
var hero_health_value:Label
var hero_health:=100:
	set(value):
		hero_health=value
		if is_instance_valid(hero_health_value): hero_health_value.text="%d / 100"%maxi(0,value)
signal gear_assigned(slot:String,id:String)
signal pet_requested(id:String)
signal pet_mode_requested(enabled:bool)
const PetPanel:=preload("res://games/princess/estate_pet_panel.gd")
var pet_id:=""
var pet_auto:=true
var _pet_button:Button

signal close_requested
signal page_requested(page: String)
signal exit_requested
signal slot_requested(index: int)
signal module_requested(index: int)
signal slot_assigned(index: int, item: String)
signal recipe_requested(item: String)
signal weapon_requested(index: int)
signal interaction_requested
signal course_requested
var course_button: Button
var lens: Control
var tension_bar: ProgressBar
signal build_requested
signal placement_requested(item: String)
signal item_hovered(item: String)
signal mark_requested
signal map_teleport_requested(view_id: int, region_id: int)
signal gallery_route_requested
var marks_readout: Label
var junction_readout: Label
var build_feedback: Label
signal edit_requested(action: String)
signal supply_requested
signal host_requested
signal join_requested(endpoint: String)
signal leave_room_requested
signal room_permission_requested(id: String, value: bool)
signal commission_requested(id: String)
signal dungeon_requested(index: int)
signal armory_action(action: String,id: String,finish: String)
signal vehicle_requested(id: String)
signal outfit_requested(slot: String, id: String)
signal legacy_medicine_requested(id: String)

var area: Label
var task: Label
var hint: Label
var notice: Label
var weapon: Label
var target_name: Label
var mini: Map
var chart: Map
var dialogue: PanelContainer
var speaker: Label
var speech: Label
var overlay: ColorRect
var menu: PanelContainer
var map_panel: PanelContainer
var location_card: PanelContainer
var clock_label: Label
var growth: Label
var _experience: ProgressBar
var _clock_minute := -1
var tracker_card: PanelContainer
var tracker_stack: VBoxContainer
var quick_menu: VBoxContainer
var tips_card: PanelContainer
var controls_tip: Label
var on_castle_island := false
var _activities_caption: Label
var build_catalog: PanelContainer
var build_help: PanelContainer
var supply_count := 0
var shared_items := {}
var carried_outfits := {}
var active_outfit := {}
var legacy_medicines := {}
var activity_results: Array[String] = []
signal skill_requested(index: int)
signal skill_released
const SkillSlot := preload("res://games/princess/estate_skill_slot.gd")
var _skills: Array[SkillSlot] = []
var _blade_step:=0
const QuickSlot := preload("res://games/princess/estate_quick_slot.gd")
signal skill_assigned(index:int,slot:int)
signal bar_reset
signal quick_item_requested(index:int)
signal quick_item_assigned(index:int,id:String)
var _bar_order:=Combat.BAR_ORDER
var _quick_items:Array[QuickSlot]=[]
var room_panel: PanelContainer
var _room_address: LineEdit
var _room_summary: Label
var _room_body: VBoxContainer
var _room_host: Button
var _room_join: Button
var _room_leave: Button
var _room_copy: Button
var _build_items: Dictionary[String, Button] = {}
var combat_row: VBoxContainer
var _prompt_plate: PanelContainer
var _prompt: Button
var _prompt_key: Label
var _map_caption: Label
var _map_range: Label
var _map_heading: Label
var _yunlan_trip: Button
var _castle_trip: Button
var _map_detail: Label
var _map_scene_row: HBoxContainer
var _map_scene_region: OptionButton
var _map_scenes: OptionButton
var _map_scene_note: Label
var _map_mark_scene: Button
var _map_teleport: Button
var _map_catalog_below := false
var _health_value: Label
var _health_meter: ProgressBar
var _endurance_meter:ProgressBar
var _endurance_value:Label
var _dodge_cost:=Combat.DASH_COST
var _page_panel: PanelContainer
var _page_scroll: ScrollContainer
var _last_page := ""
var _page_content: HBoxContainer
var _beast_view: PanelContainer
var _page_title: Label
var _page_body: VBoxContainer
var craft: Craft
var _modules := HBoxContainer.new()
var _hotbar: HBoxContainer
var _slots: Array[HotbarSlot] = []
var _selected_slot := 0
var _gathering := true
var _item_label: Label
var _gear: HBoxContainer
var _weapon_buttons: Array[Button] = []
var _highlighted_slot := -1
var _waypoints: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF]

signal option_changed(key: String,value: Variant)
signal garage_action(action: String)
var estate_settings := {}
var binding_wait := ""
const BINDINGS := {"interact":[KEY_F,"交互"],"build":[KEY_F5,"创建模式"],"lan":[KEY_P,"好友同游"],"map":[KEY_M,"地图"],"home":[KEY_HOME,"营地返回"],"mark":[KEY_G,"队伍标记"],
	"forward":[KEY_W,"前进"],"back":[KEY_S,"后退"],"left":[KEY_A,"向左"],"right":[KEY_D,"向右"]}
func build(nickname: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build_theme()
	Style.apply_theme(theme)
	_build_shade()
	_build_location(nickname)
	_build_tracker()
	_build_quick_menu()
	_build_hotbar()
	_build_prompts()
	_build_tool_overlay()
	overlay = ColorRect.new()
	overlay.color = Color("060c20a8")
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.hide()
	_dialogue_box()
	_menu_box()
	_map_box()
	_journal_box()
	_room_box()
	resized.connect(_layout)
	_layout()

func _build_location(nickname: String) -> void:
	var column := _column(4)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	heading.add_child(_glyph("map", Style.HUD_LIGHT, 23))
	area = label("", 19, Style.PAPER)
	area.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	area.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(area)
	column.add_child(heading)
	var identity := HBoxContainer.new()
	var name_label := label(nickname, 16, Style.PAPER)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = nickname
	identity.add_child(name_label)
	clock_label = label("", 14, Style.HUD_LIGHT)
	clock_label.tooltip_text = "庄园当地时间"
	identity.add_child(clock_label)
	column.add_child(identity)
	growth = label("",14,Style.MUTED)
	growth.tooltip_text = "角色等级 · 当前经验 · 手持装备战力　按 L 查看委托与副本"
	column.add_child(growth)
	_experience = _meter(Style.JADE,4)
	_experience.name = "LevelProgress"
	column.add_child(_experience)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation",2)
	column.add_child(links)
	var activities := _shortcut("庄园活动","J","journal",page_requested.emit.bind("pastimes"))
	_activities_caption = activities.find_child("Caption", true, false) as Label
	links.add_child(activities)
	links.add_child(_shortcut("设置", "Esc", "settings", page_requested.emit.bind("menu")))
	location_card = _card(column, Vector2(14, 8))
	location_card.name = "LocationCard"
	_mount(location_card, PRESET_TOP_LEFT)

func update_growth(store: Inventory, power: int) -> void:
	var level := store.hunter_level()
	growth.text = "Lv.%d   ·   %s   ·   战力 %d" % [level,store.experience_caption(),power]
	if level == Inventory.LEVEL_CAP:
		_experience.ratio = 1.0
	else:
		var base := Inventory.xp_for(level)
		_experience.max_value = Inventory.xp_for(level+1)-base
		_experience.value = int(store.preference("hunter_xp",0))-base

func update_clock(hour: float) -> void:
	var minute := floori(hour * 60.0)
	if minute != _clock_minute:
		_clock_minute = minute
		clock_label.text = preload("res://games/princess/estate_clock.gd").caption(hour)

func _build_tracker() -> void:
	tracker_stack = _column(9)
	_mount(tracker_stack, PRESET_TOP_RIGHT)
	var tile := _column(0)
	mini = Map.new()
	mini.name = "LiveMinimap"
	mini.custom_minimum_size.y = 129.0
	tile.add_child(mini)
	var footer := HBoxContainer.new()
	footer.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 7)
	_map_caption = label("舆图", 14, Style.PAPER)
	_map_caption.size_flags_horizontal = SIZE_EXPAND_FILL
	_map_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_map_caption)
	_map_range = label("", 12, Style.HUD_LIGHT)
	_map_range.mouse_filter = MOUSE_FILTER_IGNORE
	footer.add_child(_map_range)
	footer.add_child(_keycap("M"))
	tile.add_child(margin(footer, 9, 4, 5, 2))
	var map_button := Button.new()
	map_button.name = "MiniMapButton"
	map_button.focus_mode = FOCUS_NONE
	map_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	map_button.tooltip_text = "打开舆图 · M"
	map_button.pressed.connect(page_requested.emit.bind("map"))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := Style.hud_panel(Vector2.ZERO)
		if state != "normal":
			style.border_color = Style.HUD_LIGHT
		map_button.add_theme_stylebox_override(state, style)
	map_button.custom_minimum_size.y = 166.0
	tracker_stack.add_child(map_button)
	var inset := margin(tile, 4, 4, 4, 4)
	map_button.add_child(inset)
	inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	var column := _column(5)
	column.add_child(_heading("庄园探索", "journal", 16))
	task = _paragraph("")
	column.add_child(task)
	junction_readout=_paragraph("",14,Style.HUD_LIGHT)
	column.add_child(junction_readout)
	junction_readout.hide()
	marks_readout=_paragraph("",12,Style.JADE)
	column.add_child(marks_readout)
	marks_readout.hide()
	tracker_card = PanelContainer.new()
	tracker_card.mouse_filter = MOUSE_FILTER_IGNORE
	tracker_card.add_theme_stylebox_override("panel", Style.hud_panel(Vector2(14,11)))
	tracker_card.add_child(column)
	tracker_card.name = "QuestTracker"
	tracker_stack.add_child(tracker_card)

func set_pet(id:String) -> void:
	pet_id=id
	var caption:=_pet_button.find_child("Caption",true,false) as Label
	caption.add_theme_color_override("font_color",Style.JADE if id!="" else Style.PAPER)
	var mode:="自动协战" if pet_auto else "仅跟随"
	_pet_button.tooltip_text="选择出战宠物" if id=="" else PetPanel.Data.PETS[id].title+" · "+mode

func _build_quick_menu() -> void:
	quick_menu = _column(GAP)
	quick_menu.name = "QuickMenu"
	_mount(quick_menu, PRESET_BOTTOM_RIGHT)
	var grid := GridContainer.new()
	grid.name="QuickGrid"
	grid.columns=3
	grid.add_theme_constant_override("h_separation",GAP)
	grid.add_theme_constant_override("v_separation",GAP)
	grid.size_flags_vertical=SIZE_EXPAND_FILL
	quick_menu.add_child(grid)
	for entry:Array in PAGES:
		var shortcut:=_shortcut(entry[0],entry[1],entry[3],page_requested.emit.bind(entry[2]),false,true)
		shortcut.name=entry[4]
		shortcut.custom_minimum_size.x=maxf(86.,shortcut.custom_minimum_size.x)
		shortcut.size_flags_vertical=SIZE_EXPAND_FILL
		grid.add_child(shortcut)
	var footer:=HBoxContainer.new()
	footer.add_theme_constant_override("separation",GAP)
	quick_menu.add_child(footer)
	_pet_button=_shortcut("宠物","","",page_requested.emit.bind("pets"))
	_pet_button.name="PetQuickButton"
	var contents:=_pet_button.find_child("Contents",true,false)
	var paw:=TextureRect.new()
	paw.texture=PetPanel.paw()
	paw.custom_minimum_size=Vector2(18,18)
	paw.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	paw.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	paw.mouse_filter=MOUSE_FILTER_IGNORE
	contents.add_child(paw)
	contents.move_child(paw,0)
	_pet_button.custom_minimum_size.x=86
	footer.add_child(_pet_button)
	var help:=_shortcut("帮助","-","help",page_requested.emit.bind("help"),false,true)
	help.name="HelpButton"
	footer.add_child(help)
	var tips := _column(3)
	tips.alignment = BoxContainer.ALIGNMENT_CENTER
	tips.add_child(_heading("游戏提示", "help", 16))
	controls_tip = label(GATHER_TIPS, 12, Style.PAPER)
	controls_tip.name = "GameplayControls"
	controls_tip.add_theme_constant_override("line_spacing", 1)
	tips.add_child(controls_tip)
	tips_card = _card(tips, Vector2(14, 6))
	tips_card.name = "GameplayTips"
	_mount(tips_card, PRESET_BOTTOM_LEFT)
	var build_button := _shortcut("创建", "F5", "settings", build_requested.emit, false, true)
	build_button.name = "CreationModeButton"
	footer.add_child(build_button)
	var catalog := _column(GAP)
	catalog.add_child(_heading("可摆放物品", "backpack", 15))
	for id: String in [Inventory.SETTEE, Inventory.DESK, Inventory.TROPHY, Inventory.SHED, Inventory.QUARTZ, Inventory.CRYSTAL, Inventory.LAMP, Inventory.PAVILION]:
		var button := _shortcut("%s  × 0" % Armory.display_name(id), "", "bookmark", placement_requested.emit.bind(id))
		button.name = "Place_" + id
		button.mouse_entered.connect(item_hovered.emit.bind(id))
		button.focus_entered.connect(item_hovered.emit.bind(id))
		catalog.add_child(button)
		_build_items[id] = button
	course_button=_shortcut("放下路线起点","","map",course_requested.emit)
	catalog.add_child(course_button)
	catalog.add_child(_paragraph("左键点选，放在角色前方", 12, Style.MUTED))
	build_catalog = _card(catalog, Vector2(14, 8))
	build_catalog.name = "BuildCatalog"
	_mount(build_catalog, PRESET_BOTTOM_LEFT)
	build_catalog.hide()
	var controls := _column(4)
	controls.add_child(_heading("创建模式", "settings", 15))
	controls.add_child(_paragraph("WASD 移动 · 按住右键转动镜头", 12))
	controls.add_child(_paragraph("G 网格吸附 · R 旋转 · F 选中或移动\nDelete 拆除 · 下次编辑或退出后返还原主", 12))
	build_feedback=_paragraph("悬停目录查看落点、占地与朝向",12)
	controls.add_child(build_feedback)
	controls.add_child(_shortcut("撤销上一步","Z","",edit_requested.emit.bind("undo")))
	controls.add_child(_shortcut("退出创建模式", "F5", "", build_requested.emit, true))
	build_help = _card(controls, Vector2(14, 8))
	build_help.name = "BuildControls"
	_mount(build_help, PRESET_BOTTOM_RIGHT)
	build_help.hide()

func _build_hotbar() -> void:
	combat_row = _column(7)
	combat_row.name = "PlayerStatus"
	_mount(combat_row, PRESET_CENTER_BOTTOM)
	var gauges := HBoxContainer.new()
	gauges.add_theme_constant_override("separation", 18)
	combat_row.add_child(margin(gauges, 6, 0, 6, 0))
	_health_value = _readout("", 15)
	_health_meter = _resource(gauges, "气血", _health_value, Color("ff8997"))
	_endurance_value=_readout("",15)
	_endurance_meter=_resource(gauges,"耐力",_endurance_value,Style.JADE)
	_endurance_meter.get_parent().size_flags_stretch_ratio=.61
	_endurance_meter.name="DodgeStamina"
	_endurance_meter.draw.connect(_draw_dodge_cost)
	_endurance_meter.get_parent().hide()
	_item_label = _readout("", 16)
	_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_item_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_item_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	gauges.add_child(_item_label)
	_hotbar = _slot_row(slot_requested.emit)
	_hotbar.name = "ItemHotbar"
	combat_row.add_child(_hotbar)
	for child: HotbarSlot in _hotbar.get_children():
		_slots.append(child)
	_gear = HBoxContainer.new()
	_gear.add_theme_constant_override("separation", 7)
	combat_row.add_child(_gear)
	_gear.add_child(_glyph("weapon", Style.HUD_LIGHT, 22))
	weapon = _readout("", 15)
	weapon.size_flags_horizontal = SIZE_EXPAND_FILL
	weapon.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_gear.add_child(weapon)
	var cycle:=_shortcut("切换","Q","",func(): weapon_requested.emit((active_slot+1)%Armory.SLOTS.size()),false,true)
	cycle.name="CycleWeapon"
	cycle.custom_minimum_size=Vector2(70,28)
	cycle.size_flags_horizontal=SIZE_SHRINK_END
	cycle.tooltip_text="Q · 循环切换剑、法杖和弓箭"
	_gear.add_child(cycle)
	for i in Armory.SLOTS.size():
		var key := _shortcut(Armory.LABELS[i],"F"+str(i+1),"weapon" if i==2 else "ember_shot",_request_weapon.bind(i))
		key.toggle_mode = true
		key.custom_minimum_size = Vector2(91, 28)
		key.size_flags_horizontal = SIZE_SHRINK_END
		_gear.add_child(key)
		_weapon_buttons.append(key)
	_gear.hide()
	var bar := HBoxContainer.new()
	bar.name = "SkillBar"
	bar.add_theme_constant_override("separation",3)
	combat_row.add_child(bar)
	for index in Combat.SKILL_KEYS.size():
		if Combat.SKILL_KEYS[index]==KEY_1: _bar_gap(bar)
		var action:=_skill_button(index)
		bar.add_child(action)
		_skills.append(action)
	_bar_gap(bar)
	for i in Combat.ITEM_KEYS.size():
		var item:=QuickSlot.new()
		item.setup(Combat.ITEM_KEYS[i])
		item.pressed.connect(quick_item_requested.emit.bind(i))
		bar.add_child(item)
		_quick_items.append(item)
	bar.hide()
	combat_row.add_child(_modules)
	_modules.hide()
	_modules.add_theme_constant_override("separation",4)
	var kit := preload("res://games/princess/estate_modules.gd")
	for i in kit.PARTS.size():
		var part := button("%d\n%s" % [i+1,["地板","墙体","花窗","门洞","屋顶","菜畦","鸡舍"][i]],"",module_requested.emit.bind(i))
		part.custom_minimum_size = Vector2(60,56)
		part.size_flags_horizontal = SIZE_EXPAND_FILL
		part.tooltip_text = "%s · 木板 × %d" % [kit.TITLES[i],kit.PRICE[i]]
		_modules.add_child(part)
	update_hotbar(0, true)

func _request_weapon(index:int) -> void:
	weapon_requested.emit(index)
	# A toggle flips before pressed. Reselecting the current weapon or
	# rejecting a switch leaves active_slot unchanged, so restore its state.
	_weapon_buttons[index].set_pressed_no_signal(active_slot==index)

func _bar_gap(bar:HBoxContainer) -> void:
	var gap:=Control.new()
	gap.custom_minimum_size.x=6
	gap.mouse_filter=MOUSE_FILTER_IGNORE
	bar.add_child(gap)

func _skill_button(index:int) -> SkillSlot:
	var action:=SkillSlot.new()
	action.setup(Combat.SKILL_KEYS[index])
	action.button_down.connect(func(): skill_requested.emit(_bar_order[index]))
	action.button_up.connect(skill_released.emit)
	return action

func _slot_row(callback: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	for i in Craft.DEFAULT_BAR.size():
		var slot := HotbarSlot.new()
		slot.setup(i, callback.bind(i))
		row.add_child(slot)
	return row

func _build_prompts() -> void:
	_prompt = _shortcut("", "F", "", interaction_requested.emit)
	_prompt.name = "InteractionPrompt"
	_prompt_plate = _card(_prompt,Vector2(6,1))
	_mount(_prompt_plate, PRESET_CENTER_BOTTOM)
	hint = _prompt.find_child("Caption", true, false) as Label
	_prompt_key = _prompt.find_child("Keycap", true, false) as Label
	_prompt_key.add_theme_color_override("font_color", Style.HUD_LIGHT)
	_prompt_plate.hide()
	_prompt.hide()
	notice = _readout("", 17)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mount(notice, PRESET_CENTER_TOP)
	_place(notice, Vector2(-290, 62), Vector2(580, 30))
	target_name = _readout("", 19)
	target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mount(target_name, PRESET_CENTER_TOP)
	target_name.grow_horizontal=Control.GROW_DIRECTION_BOTH
	_place(target_name, Vector2(-200, 24), Vector2(400, 35))

func _build_tool_overlay() -> void:
	lens=Control.new()
	lens.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(lens)
	lens.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	lens.draw.connect(func():
		var rect:=Rect2(lens.size*Vector2(.14,.14),lens.size*Vector2(.72,.70))
		for s:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
			var corner:=rect.position+s*rect.size
			var inward:=Vector2.ONE-2*s
			lens.draw_line(corner,corner+Vector2(inward.x*24,0),Color("fff0cbbe"),2,true)
			lens.draw_line(corner,corner+Vector2(0,inward.y*24),Color("fff0cbbe"),2,true))
	lens.hide()
	tension_bar=ProgressBar.new()
	tension_bar.show_percentage=false
	tension_bar.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(tension_bar)
	tension_bar.set_anchors_and_offsets_preset(PRESET_CENTER)
	tension_bar.offset_left=-92
	tension_bar.offset_right=92
	tension_bar.offset_top=75
	tension_bar.offset_bottom=86
	tension_bar.tooltip_text="鱼线张力"
	tension_bar.hide()

func update_tools(photographing: bool,stage: String,tension: float) -> void:
	lens.visible=photographing
	tension_bar.visible=stage=="reeling"
	if tension_bar.visible:
		tension_bar.value=tension*100
		tension_bar.modulate=Color("f5a17e") if tension>.67 else Color("9ae2ce")

func _build_shade() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, .43, 1.0])
	gradient.colors = PackedColorArray([Color("0c132c00"), Color("0f162e38"), Color("080e28b8")])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2.DOWN
	texture.width = 4
	texture.height = 256
	var shade := TextureRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = texture
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	shade.offset_top = -226

func _layout() -> void:
	var edge := 27.0 if size.x >= 1200.0 else 16.0
	var bottom := 38.0 if size.y >= 800.0 else 24.0
	var side_width := maxf(SIDE_WIDTH, quick_menu.get_combined_minimum_size().x)
	var tips_height := maxf(quick_menu.get_combined_minimum_size().y, tips_card.get_combined_minimum_size().y)
	var combat_min := combat_row.get_combined_minimum_size()
	var available := size.x - 2.0 * (edge + side_width + 14.0)
	var narrow := available < combat_min.x
	var combat_width := clampf(size.x - 2.0 * edge if narrow else available, combat_min.x, 540.0 if _gathering else 690.0)
	var side_bottom := bottom + (combat_min.y + 12.0 if narrow else 0.0)
	_place(location_card, Vector2(edge, edge), Vector2(side_width, location_card.get_combined_minimum_size().y))
	_place(tracker_stack, Vector2(-edge - side_width, edge), Vector2(side_width, tracker_stack.get_combined_minimum_size().y))
	_place(tips_card, Vector2(edge, -side_bottom - tips_height), Vector2(side_width, tips_height))
	_place(quick_menu, Vector2(-edge - side_width, -side_bottom - tips_height), Vector2(side_width, tips_height))
	var build_height := maxf(build_catalog.get_combined_minimum_size().y, build_help.get_combined_minimum_size().y)
	_place(build_catalog, Vector2(edge, -bottom - build_height), Vector2(side_width, build_height))
	_place(build_help, Vector2(-edge - side_width, -bottom - build_height), Vector2(side_width, build_height))
	_place(combat_row, Vector2(-combat_width*.5, -bottom - combat_min.y), Vector2(combat_width, combat_min.y))
	_place(_prompt_plate, Vector2(-140, -bottom - combat_min.y - 54), Vector2(280, 40))
	var chart_width := clampf(size.x - 2.0 * edge - 45.0, 435, 812)
	var chart_height := clampf(size.y - 2.0 * edge - 180.0, 280, 570)
	chart.custom_minimum_size = Vector2(chart_width - 28.0, chart_height - 180.0)
	_place(map_panel, Vector2(-chart_width*.5, -chart_height*.5), Vector2(chart_width, chart_height))
	_page_layout()

func _page_layout() -> void:
	if not _page_panel or _last_page == "bestiary": return
	var hero_page:=_last_page in ["attributes","skills","pets"]
	var width:=752. if hero_page else (704. if _last_page=="armory" else 612.)
	var height:=clampf(size.y-60.,436.,692. if hero_page else 618.) if hero_page or _last_page in ["bag","craft","armory"] else 436.
	var extent:=Vector2(width,height)
	_place(_page_panel, -extent * .5, extent)

func update_build(active: bool, inventory: Inventory) -> void:
	var layout_changed := active != build_catalog.visible
	tips_card.visible = not active
	quick_menu.visible = not active
	combat_row.visible = not active
	build_catalog.visible = active
	build_help.visible = active
	for id: String in _build_items:
		var count := inventory.count(id)
		(_build_items[id].find_child("Caption", true, false) as Label).text = "%s  × %d" % [Armory.display_name(id), count]
		_build_items[id].disabled = count <= 0
		_build_items[id].visible = count>0 or id not in Inventory.Specimens.ITEMS
	if layout_changed:
		_layout.call_deferred()

func update_play_controls(driving: bool, in_castle: bool, swimming:=false) -> void:
	var caption := GATHER_TIPS if _gathering else WALK_TIPS
	if swimming: caption="WASD 游泳 · 按住 Shift 加速\n松开方向键原地浮水\n靠近浅岸自动站起\n右键拖动转向 · 滚轮缩放"
	elif in_castle: caption = CASTLE_TIPS
	elif driving: caption = "W 前进 · S 倒车 · A/D 转向\n空格刹车 · F 下车 · 鼠标转向"
	if controls_tip.text == caption: return
	controls_tip.text = caption
	_activities_caption.text = "城堡导览" if in_castle else "庄园活动"
	_layout.call_deferred()

func _draw_dodge_cost() -> void:
	var meter:=_endurance_meter
	var mark:=_dodge_cost
	while mark<100.:
		var x:=roundf(meter.size.x*mark/100.)
		meter.draw_rect(Rect2(x-1.,0.,2.,meter.size.y),Color("081426"))
		mark+=_dodge_cost

func update_combat(combat: Combat, _reloading: bool, ready: bool, health: int, riding: bool, preview:=-1) -> void:
	_health_meter.value = health
	_health_value.text = "%d / 100" % maxi(0, health)
	_endurance_meter.get_parent().visible=not _gathering and not riding
	_endurance_meter.value=combat.endurance
	if _dodge_cost!=combat.dodge_cost:
		_dodge_cost=combat.dodge_cost
		_endurance_meter.queue_redraw()
	var dodges:=floori(combat.endurance/_dodge_cost)
	_endurance_value.text="%d / 100"%floori(combat.endurance)
	_endurance_meter.modulate=Color.WHITE if dodges>0 else Color("faab74")
	weapon.text = "骑乘 · 栗子" if riding else "%s · V 闪避 ×%d" % [Combat.TITLES[combat.equipped],dodges]
	target_name.text = combat.caption() if ready else ""
	if active_slot != _highlighted_slot:
		_highlighted_slot = active_slot
		for i in _weapon_buttons.size():
			var selected := i == active_slot
			_weapon_buttons[i].set_pressed_no_signal(selected)
			for child_name in ["Caption","Keycap"]:
				var child := _weapon_buttons[i].find_child(child_name,true,false) as Label
				child.add_theme_color_override("font_color", Style.HUD_LIGHT if selected else Style.PAPER)
	_bar_order=combat.bar_order
	_blade_step=combat.blade_step
	for i in _skills.size(): _skills[i].show_skill(combat,_bar_order[i],preview)

func update_modules(editing: bool,selected: int,stock: int) -> void:
	if not editing and not _modules.visible: return
	_modules.visible = editing
	_hotbar.visible = _gathering and not editing
	if not editing: return
	_item_label.text = "可用木板 × %d" % stock
	for i in _modules.get_child_count():
		var part := _modules.get_child(i) as Button
		if part.has_meta("active") and part.get_meta("active")==(i==selected): continue
		part.set_meta("active",i==selected)
		Style.hud_button_skin(part,i==selected)

func update_hotbar(selected: int, gathering: bool, swimming:=false) -> void:
	var show_skills:=not gathering and not swimming
	if gathering != _gathering or _gear.visible!=show_skills:
		_gathering = gathering
		_gear.visible = show_skills
		_endurance_meter.get_parent().visible=not gathering
		_skills[0].get_parent().visible = show_skills
		_hotbar.visible = gathering
		_item_label.visible = gathering
		_layout.call_deferred()
	_selected_slot = selected
	if not craft: return
	if not gathering:
		var items:=craft.quick_items()
		for i in _quick_items.size(): _quick_items[i].show_item(items[i],craft.count(items[i]))
		return
	var slots := craft.hotbar()
	for i in _slots.size():
		_slots[i].show_item(slots[i], craft.count(slots[i]), i == selected)
	var item: String = slots[selected]
	var caption: String = Craft.NAMES[item]
	if item == "bow":
		caption += "  ·  光矢 × %d" % craft.count("arrow")
	elif not item.is_empty():
		var count := _slots[selected].amount
		caption += "  × %d" % count if count > 0 else "  ·  暂无"
	_item_label.text = caption

func update_prompt(caption: String, charging: bool, interact_key := KEY_F) -> void:
	# Interaction providers include the original binding in their captions.
	# Show the active binding only once, separately from the localized action.
	hint.text = caption.trim_prefix("F ").strip_edges()
	_prompt_key.text = OS.get_keycode_string(interact_key)
	_prompt_plate.visible = not caption.is_empty()
	_prompt.visible = not caption.is_empty()
	_prompt.disabled = charging
	_prompt_key.visible = not charging

func update_map(position: Vector3, indoors: bool, yaw: float, upper := false, below := false) -> void:
	var was_on_island := not mini.underground and Map.World.Geo.on_yunlan(mini.at)
	mini.locate(position, indoors, yaw, upper, below)
	chart.locate(position, indoors, yaw, upper, below)
	var point := _waypoints[3 if below else (2 if upper else int(indoors))]
	mini.set_waypoint(point)
	chart.set_waypoint(point)
	_map_caption.text = "舆图 · " + area.text
	_map_heading.text = "地下洞网 · 出入口" if below else (("庄园地图 · 二楼" if upper else "庄园地图 · 一楼") if indoors else "大世界舆图")
	var on_island := not below and Map.World.Geo.on_yunlan(mini.at)
	_yunlan_trip.visible = not on_island
	_castle_trip.visible = on_island
	_map_scene_row.visible = not indoors
	_map_scene_note.visible = not indoors
	if _map_catalog_below!=below:
		_map_catalog_below = below
		_map_scene_region.disabled = below
		_map_scene_region.select(7 if below else 0)
		_fill_scene_options(6 if below else -1)
	if was_on_island != on_island and not below and not indoors:
		if on_island:
			_focus_gate(Map.Views.YUNLAN_ID)
		elif mini.at.distance_to(Map.World.GATE)<12.0:
			_focus_gate(Map.Views.CASTLE_ID)
	if point.is_finite():
		_map_range.text = "途标 %d 米" % roundi(mini.at.distance_to(point))
		_map_detail.text = _map_range.text + " · 右键清除"
	else:
		_map_range.text = ""
		_map_detail.text = "拖动查看 · 滚轮缩放 · 点选区域后传送 · 单击其他位置设途标"

func _dialogue_box() -> void:
	var stack := _column(10)
	speaker = label("", 22, Style.HUD_LIGHT)
	stack.add_child(speaker)
	speech = _paragraph("", 16)
	speech.custom_minimum_size = Vector2(468, 58)
	stack.add_child(speech)
	stack.add_child(_shortcut("继续", "F", "", close_requested.emit, true))
	dialogue = _modal(stack, PRESET_CENTER_BOTTOM)
	_place(dialogue, Vector2(-267, -296), Vector2(534, 160))

func _menu_box() -> void:
	var stack := _column(9)
	stack.add_child(_heading("我的空间", "settings", 24))
	stack.add_child(_shortcut("视角与操作设置", "", "settings", page_requested.emit.bind("options")))
	stack.add_child(_shortcut("继续游戏", "Esc", "", close_requested.emit, true))
	stack.add_child(_shortcut("查看庄园地图", "M", "map", page_requested.emit.bind("map")))
	stack.add_child(_shortcut("游戏帮助", "-", "help", page_requested.emit.bind("help")))
	stack.add_child(_shortcut("局域网同游", "P", "journal", page_requested.emit.bind("lan")))
	stack.add_child(_shortcut("返回大厅", "", "", exit_requested.emit))
	menu = _modal(stack, PRESET_CENTER)
	_place(menu, Vector2(-159, -116), Vector2(318, 232))

func _room_box() -> void:
	var stack := _column(12)
	stack.add_child(_heading("局域网同游", "journal", 24))
	_room_summary = _paragraph("创建房间或输入房主分享的地址", 15)
	_room_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_room_summary)
	_room_address = LineEdit.new()
	_room_address.name = "LanAddress"
	_room_address.placeholder_text = "房主地址  192.168.1.2:29762"
	_room_address.max_length = 240
	stack.add_child(_room_address)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	stack.add_child(row)
	_room_host = _shortcut("创建房间", "", "", host_requested.emit, true)
	_room_join = _shortcut("加入房间", "", "", func(): join_requested.emit(_room_address.text))
	_room_leave = _shortcut("离开房间", "", "", leave_room_requested.emit)
	_room_copy = _shortcut("复制地址", "", "", func(): DisplayServer.clipboard_set(_room_address.text))
	for control in [_room_host, _room_join, _room_leave, _room_copy]:
		row.add_child(control)
	_room_body = _column(GAP)
	stack.add_child(_room_body)
	stack.add_child(_shortcut("返回", "Esc", "", close_requested.emit))
	room_panel = _modal(stack, PRESET_CENTER)
	room_panel.name = "LanRoom"
	_place(room_panel, Vector2(-220, -185), Vector2(440, 310))

func update_room(room: Room) -> void:
	var local := room.mode == Room.Mode.SOLO
	var hosting := room.mode == Room.Mode.HOST
	_room_address.editable = local
	if not local:
		_room_address.text = room.address
	_room_host.visible = local
	_room_join.visible = local
	_room_leave.visible = not local
	_room_copy.visible = hosting
	_room_summary.text = ["创建房间或输入房主分享的地址", "将地址分享给同一局域网的好友",
		"正在连接房主并同步建筑…", "已加入房间 · 房主可以授予创建权限"][room.mode]
	for child in _room_body.get_children():
		_room_body.remove_child(child)
		child.queue_free()
	for id: String in room.members:
		var person: Dictionary = room.members[id]
		var row := HBoxContainer.new()
		var member := _paragraph(str(person.name) + (" · 房主" if id == room.host_id else ""), 15)
		member.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(member)
		if hosting and id != room.host_id:
			var button := _shortcut("收回权限" if person.build else "授权共建", "", "", room_permission_requested.emit.bind(id, not person.build))
			button.name = "BuildPermission_" + id
			button.size_flags_horizontal = SIZE_SHRINK_END
			row.add_child(button)
		elif id != room.host_id:
			row.add_child(_paragraph("可共建" if person.build else "同游", 13, Style.JADE))
		_room_body.add_child(row)

func _map_box() -> void:
	var stack := _column(8)
	var heading := HBoxContainer.new()
	_map_heading = label("", 24, Style.HUD_LIGHT)
	_map_heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(_map_heading)
	# A direct route also works from the residence's floor plan, which hides
	# the outdoor location selector.
	_yunlan_trip = _shortcut("传送至漂游岛","","",map_teleport_requested.emit.bind(Map.Views.YUNLAN_ID,-1))
	_castle_trip = _shortcut("返回湖畔城堡","","",map_teleport_requested.emit.bind(Map.Views.CASTLE_ID,-1))
	_castle_trip.hide()
	for trip: Button in [_yunlan_trip,_castle_trip]:
		trip.size_flags_horizontal = SIZE_SHRINK_END
		trip.custom_minimum_size.x = 142
		heading.add_child(trip)
	stack.add_child(heading)
	chart = Map.new()
	chart.overview = true
	chart.size_flags_vertical = SIZE_EXPAND_FILL
	chart.waypoint_changed.connect(func(point: Vector2):
		_waypoints[3 if chart.underground else (2 if chart.upper_floor else int(chart.inside))] = point
		chart.set_waypoint(point)
		mini.set_waypoint(point)
		update_map(Vector3(chart.at.x, 0, chart.at.y), chart.inside, chart.heading, chart.upper_floor,chart.underground))
	chart.scene_selected.connect(_select_scene.bind(false))
	chart.region_selected.connect(_choose_map_region)
	_map_scene_row = HBoxContainer.new()
	_map_scene_row.add_theme_constant_override("separation",8)
	_map_scene_region = OptionButton.new()
	_map_scene_region.add_theme_font_override("font",Map.FONT)
	# OptionButton assigns the current row number for an ID of -1, colliding
	# with the first real region (0). Use a distinct ID for the unfiltered row.
	_map_scene_region.add_item("全部区域",Map.Atlas.DATA.data.regions.size())
	for region: Dictionary in Map.Atlas.DATA.data.regions:
		_map_scene_region.add_item(region.short,int(region.id))
	_map_scene_region.item_selected.connect(func(index: int): _choose_map_region(-1 if index==0 else _map_scene_region.get_item_id(index)))
	_map_scene_row.add_child(_map_scene_region)
	_map_scenes = OptionButton.new()
	_map_scenes.add_theme_font_override("font",Map.FONT)
	_map_scenes.fit_to_longest_item = false
	_map_scenes.size_flags_horizontal = SIZE_EXPAND_FILL
	_map_scenes.item_selected.connect(func(index: int): _select_scene(_map_scenes.get_item_id(index),true))
	_map_scene_row.add_child(_map_scenes)
	_map_mark_scene = _shortcut("标记机位", "", "", _mark_scene)
	_map_mark_scene.size_flags_horizontal = SIZE_SHRINK_END
	_map_mark_scene.custom_minimum_size.x = 100
	_map_scene_row.add_child(_map_mark_scene)
	_map_teleport = _shortcut("传送", "", "", _request_map_teleport,true)
	_map_teleport.size_flags_horizontal = SIZE_SHRINK_END
	_map_teleport.custom_minimum_size.x = 82
	_map_teleport.tooltip_text = "前往所选区域的场景，并记住这个落点"
	_map_scene_row.add_child(_map_teleport)
	_map_scene_note = label("",13,Style.HUD_LIGHT)
	_map_scene_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(_map_scene_row)
	stack.add_child(_map_scene_note)
	_fill_scene_options(-1)
	stack.add_child(chart)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	_map_detail = label("", 13, Style.MUTED)
	_map_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	_map_detail.size_flags_vertical = SIZE_SHRINK_CENTER
	footer.add_child(_map_detail)
	footer.add_child(_shortcut("集合标记","G","",mark_requested.emit))
	var reset := _shortcut("复位", "", "", chart.reset_view)
	reset.size_flags_horizontal = SIZE_SHRINK_END
	reset.custom_minimum_size.x = 82
	footer.add_child(reset)
	var close := _shortcut("关闭舆图", "M", "", close_requested.emit, true)
	close.size_flags_horizontal = SIZE_SHRINK_END
	close.custom_minimum_size.x = 124
	footer.add_child(close)
	stack.add_child(footer)
	map_panel = _modal(stack, PRESET_CENTER)

func _fill_scene_options(region: int) -> void:
	chart.set_scene_region(region)
	_map_scenes.clear()
	_map_scenes.add_item("选择场景与机位",0)
	var first_id := 0
	for view: Dictionary in Map.Views.travel_entries().values():
		if region<0 or view.region==region:
			var caption: String = "%03d  %s" % [view.id,view.name] if Map.Views.entries().has(view.id) else view.name
			_map_scenes.add_item(caption,view.id)
			if first_id==0: first_id=int(view.id)
	var index := _map_scenes.get_item_index(first_id)
	_map_scenes.select(index if index>=0 else 0)
	_select_scene(first_id,false)

func _choose_map_region(region: int) -> void:
	var index := 0 if region<0 else _map_scene_region.get_item_index(region)
	if index>=0: _map_scene_region.select(index)
	_fill_scene_options(region)
	chart.focus_region(region)

func focus_map_region(region: int) -> void:
	_choose_map_region(region)
	if mini.underground or mini.inside: return
	if Map.World.Geo.on_yunlan(mini.at):
		_focus_gate(Map.Views.YUNLAN_ID)
	elif mini.at.distance_to(Map.World.GATE)<12.0:
		_focus_gate(Map.Views.CASTLE_ID)

func _focus_gate(id: int) -> void:
	var region := int(Map.Views.travel_entries()[id].region)
	if chart.view_region>=0 and chart.view_region!=region: _choose_map_region(region)
	_select_scene(id,true)

func _request_map_teleport() -> void:
	map_teleport_requested.emit(_map_scenes.get_selected_id(),chart.view_region)

func _select_scene(id: int,focus: bool) -> void:
	chart.select_scene_view(id,focus)
	_map_mark_scene.disabled = id==0
	_map_teleport.disabled = id==0
	var index := _map_scenes.get_item_index(id)
	if index>=0: _map_scenes.select(index)
	if id==0:
		_map_scene_note.text = "圆点为场景 · 箭头为拍摄机位 · 采用北 0°、东 90°"
		_map_scene_note.tooltip_text = ""
		return
	var view: Dictionary = Map.Views.travel_entries()[id]
	if not Map.Views.entries().has(id):
		_map_scene_note.text = view.note
		_map_scene_note.tooltip_text = view.note
		return
	var stand: Vector3 = view.stand
	var note := "站位 %.1f, %.1f, %.1f  ·  %s  ·  方位 %d° / 俯仰 %d°" % [stand.x,stand.y,stand.z,str(view.standing_on),roundi(view.yaw),roundi(view.pitch)]
	note += "  ·  途标指向洞口" if view.below and not chart.underground else "  ·  "+str(view.note)
	_map_scene_note.text = note
	_map_scene_note.tooltip_text = str(view.context)+"\n参考图："+str(view.source)+"\n视场角：%.1f°\n" % float(view.fov)+str(view.note)+"\n"+note

func _mark_scene() -> void:
	if chart.selected_view>0:
		var view: Dictionary = Map.Views.travel_entries()[chart.selected_view]
		chart.waypoint_changed.emit(Map.Views.view_point(view,chart.underground))

func _journal_box() -> void:
	var stack := _column(11)
	_page_title = label("", 24, Style.HUD_LIGHT)
	stack.add_child(_page_title)
	var tabs := GridContainer.new()
	tabs.name="PageGrid"
	tabs.columns=3
	tabs.add_theme_constant_override("h_separation",GAP)
	tabs.add_theme_constant_override("v_separation",GAP)
	for entry:Array in PAGES:
		var tab:=_shortcut(entry[0],entry[1],entry[3],page_requested.emit.bind(entry[2]))
		tab.custom_minimum_size.y=29
		tabs.add_child(tab)
	stack.add_child(tabs)
	var scroll := ScrollContainer.new()
	_page_scroll = scroll
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_page_content = HBoxContainer.new()
	_page_content.size_flags_vertical = SIZE_EXPAND_FILL
	_page_content.add_theme_constant_override("separation",18)
	stack.add_child(_page_content)
	_page_content.add_child(scroll)
	_page_body = _column(8)
	_page_body.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_page_body)
	stack.add_child(_shortcut("返回游戏", "Esc", "", close_requested.emit, true))
	_page_panel = _modal(stack, PRESET_CENTER)

func present(page: String, title: String, line: String, journal: Journal, indoors: bool, combat: Combat) -> void:
	if page != "bestiary" and is_instance_valid(_beast_view):
		_page_content.remove_child(_beast_view)
		_beast_view.queue_free()
		_beast_view = null
	if page != _last_page:
		if page in ["armory","skills"]:
			browse_slot=combat.equipped
			browse_id=armory.selection(browse_slot)
		_page_scroll.scroll_vertical = 0
		_last_page = page
		_page_layout()
	overlay.visible = not page.is_empty()
	dialogue.visible = page == "talk"
	menu.visible = page == "menu"
	map_panel.visible = page == "map"
	room_panel.visible = page == "lan"
	_page_panel.visible = page in ["quest", "bestiary", "bag", "armory", "skills", "attributes", "pets", "craft", "help", "garage", "options", "gallery"] or page in preload("res://games/princess/estate_outings.gd").PAGES or page in preload("res://games/princess/castle_courtyard.gd").SHOP_PAGES
	if dialogue.visible:
		speaker.text = title
		speech.text = line
	if _page_panel.visible:
		var tabs:=_page_title.get_parent().get_node("PageGrid")
		for i in PAGES.size():
			var caption:=tabs.get_child(i).find_child("Caption",true,false) as Label
			caption.add_theme_color_override("font_color",Style.JADE if PAGES[i][2]==page else Style.PAPER)
		refresh_page(page, journal, indoors, combat)

func refresh_page(page: String, journal: Journal, indoors: bool, combat: Combat) -> void:
	for child: Node in _page_body.get_children():
		_page_body.remove_child(child)
		child.queue_free()
	match page:
		"pets":
			PetPanel.render(self)
		"skills":
			_build_skills_page(combat)
		"attributes":
			preload("res://games/princess/estate_attributes.gd").render(self,combat)
		"armory":
			_build_armory_page(combat)
		"gallery":
			_page_title.text="装备收藏馆 · 标本展台"
		"garage":
			_page_title.text = "跑车收藏馆"
			for type: String in ["rose","touring","sprint"]:
				if type=="touring" and not shared_items.has(Inventory.TOURING): continue
				if type=="sprint" and not shared_items.has(Inventory.SPRINT): continue
				_page_body.add_child(_shortcut({"rose":"庄园卡丁车","touring":"潮汐港旅行车","sprint":"海岬竞速卡丁车"}[type],"","",garage_action.emit.bind(type)))
				var best: Dictionary=estate_settings.get("vehicle_laps",{}).get(type,{}).get("best",{})
				if not best.is_empty():
					var splits:=PackedStringArray()
					for ms in best.get("sectors",[]): splits.append("%.2f" % (int(ms)*.001))
					_page_body.add_child(_paragraph("个人最佳 %.2f 秒 · 分段 %s" % [int(best.time)*.001," / ".join(splits)],13))
			_page_body.add_child(_shortcut("上一圈影子车 · "+("开" if estate_settings.get("show_ghost",true) else "关"),"","",garage_action.emit.bind("ghost")))
			_page_body.add_child(_heading("车身喷漆","settings",16))
			for entry: Array in [["湖蓝","#539baa"],["蔷薇红","#ba665a"],["鼠尾草绿","#8bab86"],["象牙白","#ded5bd"]]:
				_page_body.add_child(_shortcut(entry[0],"","",garage_action.emit.bind(entry[1])))
			_page_body.add_child(_shortcut("取车出库","","horse",garage_action.emit.bind("drive"),true))
		"options":
			_page_title.text="视角与操作"
			for setting: Array in [["fov","镜头视野",52,92,1,68],["sensitivity","鼠标灵敏度",.35,2,.05,1],["shoulder","户外肩位偏移（左 − / 右 +）",-1.45,1.45,.05,.55]]:
				var caption := _paragraph("%s  %s" % [setting[1],str(estate_settings.get(setting[0],setting[5]))])
				_page_body.add_child(caption)
				var slider := HSlider.new()
				slider.min_value=setting[2]
				slider.max_value=setting[3]
				slider.step=setting[4]
				slider.value=float(estate_settings.get(setting[0],setting[5]))
				slider.value_changed.connect(func(v: float): caption.text="%s  %.2f" % [setting[1],v]; option_changed.emit(setting[0],v))
				_page_body.add_child(slider)
			_page_body.add_child(_shortcut("镜头震动 · "+("开" if estate_settings.get("shake",true) else "关"),"","",option_changed.emit.bind("shake",not estate_settings.get("shake",true))))
			for action: String in BINDINGS:
				var code := int(estate_settings.get("keys",{}).get(action,BINDINGS[action][0]))
				_page_body.add_child(_shortcut(BINDINGS[action][1],"按键…" if binding_wait==action else OS.get_keycode_string(code),"",option_changed.emit.bind("bind",action)))
		"quest":
			_page_title.text = "冒险委托与庄园手记"
			if dungeons and not dungeons.active():
				var guide:=_shortcut("猎场图鉴　·　查看野怪与出没地点","","journal",page_requested.emit.bind("bestiary"))
				guide.name="OpenBestiary"
				_page_body.add_child(guide)
			if dungeons: dungeons.panel(self)
			preload("res://games/princess/estate_quest_log.gd").render(self,armory.inventory,journal)
			_page_body.add_child(_heading(journal.task(indoors),"journal",16))
			for entry: Array in [[journal.ridden,"在马场骑乘栗子"],[journal.fed,"给栗子喂草料"],
					[journal.jumps>0,"骑马跃过障碍"],[journal.sword_hits>0,"在木桩练习剑术"],
					[journal.displayed,"在收藏馆陈列战利品"],[journal.camps.size()==4,"发现猎场营地 %d / 4" % journal.camps.size()]]:
				_page_body.add_child(_paragraph(("已完成 · " if entry[0] else "可探索 · ")+entry[1],14))
			_page_body.add_child(_shortcut("庄园活动与手记","J","journal",page_requested.emit.bind("pastimes")))
			for line: String in activity_results:
				_page_body.add_child(_paragraph(line, 14, Style.PAPER))
			if not journal.tracks.is_empty():
				_page_body.add_child(_heading("野外观察","journal",15))
				for region in journal.tracks:
					var stage:=clampi(int(journal.tracks[region]),0,3)
					_page_body.add_child(_paragraph("%s · %s" % [Map.World.Geo.NAMES[int(region)],Map.World.Trails.CLUES[int(region)][stage]],13))
			_page_body.add_child(_shortcut("导航到装备收藏馆","","map",gallery_route_requested.emit))
		"bag":
			_page_title.text = "旅行背包"
			if craft: _bag_items()
			_page_body.add_child(_heading("装备与补给", "bag", 16))
			_page_body.add_child(_shortcut("武器库 · 配装、升级与涂装","","weapon",page_requested.emit.bind("armory"),true))
			var kit := _shortcut("废墟急救包  × %d" % supply_count, "", "medicine", supply_requested.emit)
			kit.name = "UseSharedAidKit"
			kit.disabled = supply_count == 0
			_page_body.add_child(kit)
			if not on_castle_island:
				_page_body.add_child(_heading("车库 · 湖岸环道", "horse", 15))
				_page_body.add_child(_shortcut("庄园卡丁车", "", "", vehicle_requested.emit.bind("rose")))
				if shared_items.has(Inventory.TOURING):
					_page_body.add_child(_shortcut("潮汐港旅行车", "", "", vehicle_requested.emit.bind("touring")))
				if shared_items.has(Inventory.SPRINT):
					_page_body.add_child(_shortcut("海岬竞速卡丁车", "", "", vehicle_requested.emit.bind("sprint")))
			if not legacy_medicines.is_empty():
				_page_body.add_child(_heading("萝莉修仙传 · 共享补给", "medicine", 15))
				for id: String in legacy_medicines:
					var medicine: Dictionary = legacy_medicines[id]
					_page_body.add_child(_shortcut("%s  × %d" % [medicine.title, medicine.count], "", "medicine", legacy_medicine_requested.emit.bind(id)))
			if not carried_outfits.is_empty():
				_page_body.add_child(_heading("共享装扮", "backpack", 15))
				for slot: String in carried_outfits:
					for item: Array in carried_outfits[slot]:
						var wearing: bool = active_outfit.get(slot, "") == item[0]
						_page_body.add_child(_shortcut(str(item[1]) + (" · 已穿戴" if wearing else ""), "", "backpack",
							outfit_requested.emit.bind(slot, "" if wearing else String(item[0])), wearing))
		"craft":
			_page_title.text = "物品合成"
			if craft: _craft_items()
		"help":
			_page_title.text = "游戏帮助"
			for line: String in [
				"WASD 移动 · 鼠标转镜头 · 空格跳跃 · 按住 Shift 奔跑 · B 蹲起",
				"浅水可涉水，深水自动游泳。按住 Shift 加速，松开方向键原地浮水，靠近浅岸自动站起。",
				"按住左键采集、砍树，靠近掉落物按 F 拾取。选中建材后按右键放置。",
				"滚轮或 1–9 切换物品。I 打开背包，选中快捷栏格子后点击物品装入。",
				"矿坑内按 T 返回安全地点，室外按 F7 建房。",
				"U 合成木板、磨粉和烹饪。采集模式右键吃野果、面包或蛋派。",
				"F7 户外建房，滚轮或 1–7 选件，R 转向。右键建造，左键拆除。先铺地板，再建墙和屋顶。",
				"P 授权共建。房主在建房时按 F8 划拨四块木板，Shift + F8 收回余量。访客只能拆自己的构件。",
				"水果店出售麦种与母鸡，可卖木材换港币。菜畦按 F 播种和收割，鸡舍按 F 放养、喂麦和收蛋。",
				"N 切换采集。Tab / Shift+Tab 正反选敌，Esc 取消。持弓时点击场景只选敌或取消选择。",
				"范围技移动鼠标瞄准，松开释放，按住半秒连放，右键取消。红色表示受阻。",
				"E 朝鼠标位置普攻，优先命中该方向的敌人，无目标也可出招。",
				"长按 E R T、1–5 或技能图标连放，松开停止。H 更换技能。",
				"X、C 使用食物，按 I 设置两个战斗物品栏。生命和耐力全满时不消耗。",
				"Q 循环切换武器 · F1 剑 · F2 法杖 · F3 弓箭 · Z 收起或拔出 · H 技能 · O 属性",
				"V 或双击方向闪避 · 8 自动奔跑 · 0/9 转向 · 右键拖动转向 · 滚轮缩放",
				"红弧指向来袭方向。弧线变金时按 V 或双击方向，精准闪避可恢复 15 点耐力。",
				"从右下角宠物菜单选择伙伴。自动协战会攻击你交手的敌人，也可选择仅跟随。",
				"脱战 5 秒自动背起武器，下一次攻击时自动拔出。属性页的戒指、上衣、裤子只改变战斗数值。",
				"F11 选项 · K 马术 · F6 上下马或呼唤 · Home 营地返回 · P/Y 同游",
				"驾驶时 W 前进 · S 倒车 · A/D 转向 · 空格刹车 · F 下车",
				"武器库调整武器、等级与涂装。靶场靠近武器台按 F 试用，离场自动归还。",
				"F 交互或上下马 · 按住 Alt 显示鼠标",
				"M 舆图 · L 任务 · - 帮助 · F5 创建模式 · P 局域网同游",
				"J 庄园活动 · F4 取景拍摄 · F6 呼唤栗子 · F9 记录路线旗",
				"G 标记选中的猎物或视线中的目标 · 7 接受目标 · 在舆图点选后按 G 分享",
				"赛道分为三段，完成后在起点按 F10 再跑 · 车馆可切换影子车",
			]:
				_page_body.add_child(_paragraph(line, 15))

func _bar_selector(parent:Container,node_name:String) -> OptionButton:
	var choice:=OptionButton.new()
	choice.name=node_name
	choice.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	choice.size_flags_horizontal=SIZE_EXPAND_FILL
	choice.custom_minimum_size.y=36
	choice.add_theme_font_size_override("font_size",14)
	choice.get_popup().add_theme_font_size_override("font_size",15)
	Style.hud_button_skin(choice)
	parent.add_child(choice)
	return choice

func _bag_items() -> void:
	_page_body.add_child(_heading("战斗物品", "medicine", 16))
	var food:=HBoxContainer.new()
	food.add_theme_constant_override("separation",GAP)
	_page_body.add_child(food)
	var selected:=craft.quick_items()
	for i in Combat.ITEM_KEYS.size():
		var key:=String.chr(Combat.ITEM_KEYS[i])
		var choice:=_bar_selector(food,"QuickChoice"+key)
		for id:String in Craft.QUICK_ITEMS:
			choice.add_item("%s　%s × %d　生命 +%d"%[key,Craft.NAMES[id],craft.count(id),Craft.FOOD_HEAL[id]])
		choice.select(Craft.QUICK_ITEMS.find(selected[i]))
		choice.item_selected.connect(func(index:int): quick_item_assigned.emit(i,Craft.QUICK_ITEMS[index]))
	_page_body.add_child(_paragraph("每份还可恢复 30 耐力。选择另一格的食物可互换位置。",14,Style.MUTED))
	var title := _heading("采集快捷栏", "bag", 16)
	title.add_child(_shortcut("合成物品", "U", "", page_requested.emit.bind("craft")))
	_page_body.add_child(title)
	_page_body.add_child(_paragraph("先选一个格子，再点下方物品装入。选择徒手可清空该格。", 14, Style.MUTED))
	var slots := craft.hotbar()
	var strip := _slot_row(slot_requested.emit)
	strip.name = "BagHotbar"
	_page_body.add_child(strip)
	for i in slots.size():
		var slot := strip.get_child(i) as HotbarSlot
		slot.show_item(slots[i], craft.count(slots[i]), i == _selected_slot)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_page_body.add_child(grid)
	for id: String in Craft.NAMES:
		var total := craft.count(id)
		if total <= 0 and not id.is_empty(): continue
		var caption: String = Craft.NAMES[id]
		if not id.is_empty(): caption += "  × %d" % total
		var entry := button(caption, "", _assign_item.bind(id))
		entry.name = "BagItem_" + id
		entry.size_flags_horizontal = SIZE_EXPAND_FILL
		entry.custom_minimum_size = Vector2(154, 40)
		entry.icon = HotbarSlot.art(id)
		entry.add_theme_constant_override("icon_max_width", 26)
		Style.hud_button_skin(entry, slots[_selected_slot] == id)
		grid.add_child(entry)

func _assign_item(item: String) -> void:
	slot_assigned.emit(_selected_slot, item)

func _craft_items() -> void:
	_page_body.add_child(_paragraph("选中木镐挖矿或斧头砍树，按住左键采集，靠近后按 F 拾取。", 14))
	_page_body.add_child(_paragraph("材料显示持有量 / 所需量。合成后打开背包，即可装入快捷栏。", 14, Style.MUTED))
	for id: String in Craft.RECIPES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var icon_view := TextureRect.new()
		icon_view.custom_minimum_size = Vector2(36, 36)
		icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_view.texture = HotbarSlot.art(id)
		row.add_child(icon_view)
		var info := _column(3)
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(info)
		var amount := int(Craft.YIELDS.get(id, 1))
		var caption := "%s × %d　·　持有 %d" % [Craft.NAMES[id], amount, craft.count(id)]
		info.add_child(label(caption, 15, Style.PAPER))
		var ingredients := HBoxContainer.new()
		ingredients.add_theme_constant_override("separation", 14)
		info.add_child(ingredients)
		for material: String in Craft.RECIPES[id]:
			var have := craft.count(material)
			var need: int = Craft.RECIPES[id][material]
			var cost := "%s %d / %d" % [Craft.NAMES[material], have, need]
			ingredients.add_child(label(cost, 13, Style.JADE if have >= need else Color("ffab99")))
		var available := craft.can_craft(id)
		var make := button("合成" if available else "无法合成", "", recipe_requested.emit.bind(id))
		make.name = "Craft_" + id
		make.disabled = not available
		make.custom_minimum_size.x = 98
		Style.hud_button_skin(make, available)
		row.add_child(make)
		_page_body.add_child(_card(row, Vector2(12, 8)))

func _resource(parent: HBoxContainer, caption: String, readout: Label, fill: Color) -> ProgressBar:
	var stack := _column(3)
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(stack)
	var line := HBoxContainer.new()
	var title := _readout(caption, 15)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(readout)
	stack.add_child(line)
	var meter := _meter(fill,8)
	stack.add_child(meter)
	return meter

func _meter(fill: Color, height: int) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.custom_minimum_size.y = height
	meter.step = 0.0
	meter.show_percentage = false
	meter.mouse_filter = MOUSE_FILTER_IGNORE
	meter.add_theme_stylebox_override("background", Style.surface(Color("070f25dc"), Color("cad7ff40"), 4, Vector2.ZERO))
	meter.add_theme_stylebox_override("fill", Style.surface(fill, Color.TRANSPARENT, 4, Vector2.ZERO))
	return meter

func _column(gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	return column

func _paragraph(text: String, points := 14, tint := Style.PAPER) -> Label:
	var line := label(text, points, tint)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = MOUSE_FILTER_IGNORE
	return line

func _heading(title: String, icon_id: String, points: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.add_child(_glyph(icon_id, Style.HUD_LIGHT, points))
	var text := label(title, points, Style.HUD_LIGHT)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(text)
	return row

func _glyph(id: String, tint: Color, extent: int) -> TextureRect:
	var glyph := TextureRect.new()
	glyph.mouse_filter = MOUSE_FILTER_IGNORE
	glyph.custom_minimum_size = Vector2.ONE * extent
	glyph.size_flags_vertical = SIZE_SHRINK_CENTER
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.texture = preload("res://assets/terrace/icons/settings.svg") if id == "settings" else Glyphs.get_icon(id)
	glyph.modulate = tint
	return glyph

var _skill_choice:=Combat.SKILL_KEYS.find(KEY_R)

func _build_skills_page(combat:Combat) -> void:
	_page_title.text="技能"
	var tabs:=HBoxContainer.new()
	tabs.add_theme_constant_override("separation",GAP)
	_page_body.add_child(tabs)
	for i in Combat.TITLES.size():
		var title:String=Combat.TITLES[i]+(" · 已装备" if i==combat.equipped else "")
		var tab:=_shortcut(title,"","",_preview_skills.bind(i,combat),i==browse_slot)
		tab.name="SkillTab"+str(i)
		tabs.add_child(tab)
	var reset:=_shortcut("恢复默认","","",bar_reset.emit)
	reset.name="ResetSkills"
	reset.disabled=combat.bar_order==Combat.BAR_ORDER
	reset.size_flags_horizontal=SIZE_SHRINK_END
	reset.custom_minimum_size.x=100
	tabs.add_child(reset)
	preload("res://games/princess/estate_skill_picker.gd").render(self,combat,_skill_choice,_skill_loadout.bind(combat))

func _preview_skills(index:int,combat:Combat) -> void:
	browse_slot=index
	refresh_page("skills",null,false,combat)

func _skill_loadout(index:int,combat:Combat) -> void:
	_skill_choice=index
	refresh_page("skills",null,false,combat)

func _build_armory_page(combat:Combat) -> void:
	_page_title.text="庄园武器库"
	var tabs:=HBoxContainer.new()
	_page_body.add_child(tabs)
	for i in Armory.SLOTS.size():
		tabs.add_child(_shortcut(Armory.LABELS[i],"","",_browse_weapon.bind(i,armory.selection(i),combat),i==browse_slot))
	var list:=OptionButton.new()
	for id: String in Armory.SLOTS[browse_slot]:
		list.add_item(Armory.title(id)+(" · 已装备" if active_slot==browse_slot else ""))
	list.select(Armory.SLOTS[browse_slot].find(browse_id))
	list.item_selected.connect(func(index: int): _browse_weapon(browse_slot,Armory.SLOTS[browse_slot][index],combat))
	_page_body.add_child(list)
	var rank:=armory.level(browse_id)
	var stats: Dictionary=Armory.BLADES[browse_id]
	var damage:=combat.gear.damage(armory.pve_damage(browse_id,Armory.boosted(int(stats.damage),rank)))
	var reach:=float(stats.reach)
	var summary:="Lv.%d　伤害 %d　距离 %.1f 米　间隔 %.2f 秒"%[rank,damage,reach,stats.interval]
	_page_body.add_child(_paragraph(summary,14,Style.PAPER))
	_page_body.add_child(_shortcut("配置技能","H","skills",page_requested.emit.bind("skills"),false,true))
	var actions:=HBoxContainer.new()
	_page_body.add_child(actions)
	actions.add_child(_shortcut("装备"+Armory.title(browse_id),"","weapon",armory_action.emit.bind("equip",browse_id,"")))
	var upgrade:=_shortcut("已满级" if rank==Armory.MAX_LEVEL else "升级 · %d 训练点"%(rank*2),"","",armory_action.emit.bind("upgrade",browse_id,""))
	upgrade.disabled=rank>=Armory.MAX_LEVEL or armory.credits()<rank*2
	actions.add_child(upgrade)
	_page_body.add_child(_paragraph("训练点 %d　·　命中靶盘或近战木桩可获得训练点"%armory.credits(),13))
	var stars:=armory.refinement(browse_id)
	var cost:=armory.refine_cost(browse_id)
	var forge_title:="战力 %d　精炼 +%d　·　"%[armory.power(browse_id),stars]
	if armory.inventory.hunter_level()<Armory.Inventory.LEVEL_CAP:
		forge_title+="Lv.20 开放副本精炼"
	elif stars>=Armory.MAX_REFINEMENT:
		forge_title+="精炼已满"
	else:
		forge_title+="精炼一次　星晶 %d / %d"%[armory.crystals(),cost]
	var forge:=_shortcut(forge_title,"","weapon",armory_action.emit.bind("refine",browse_id,""))
	forge.disabled=armory.inventory.hunter_level()<Armory.Inventory.LEVEL_CAP or stars>=Armory.MAX_REFINEMENT or armory.crystals()<cost
	_page_body.add_child(forge)
	_page_body.add_child(_heading("武器涂装","weapon",15))
	for key: String in Armory.FINISHES:
		var item: Array=Armory.FINISHES[key]
		var owned:=armory.owns_finish(key)
		var active:=armory.finish(browse_id)==key
		var caption:=str(item[0])+(" · 使用中" if active else "")
		if not owned: caption+=" · "+Armory.Cosmetics.source(item[1])
		var skin:=_shortcut(caption,"","",armory_action.emit.bind("paint",browse_id,key),active)
		skin.disabled=not owned or active
		_page_body.add_child(skin)
	_page_body.add_child(_shortcut("返回背包","I","backpack",page_requested.emit.bind("bag")))

func _browse_weapon(slot: int,id: String,combat:Combat) -> void:
	browse_slot=slot
	browse_id=id
	refresh_page("armory",null,false,combat)


func _keycap(key: String, tint := Style.PAPER) -> Label:
	var text := label(key, 13, tint)
	text.name = "Keycap"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_theme_color_override("font_outline_color", Color.TRANSPARENT)
	text.add_theme_constant_override("outline_size", 0)
	return text

func _shortcut(caption: String, key: String, id: String, callback: Callable, filled := false, show_key_surface := false) -> Button:
	var control := button("", "", callback, filled)
	control.focus_mode = FOCUS_NONE
	control.custom_minimum_size.y = 36
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	if key.is_empty() or show_key_surface:
		Style.hud_button_skin(control, filled)
	else:
		Style.Base.clear_shortcut_surface(control)
	var content := HBoxContainer.new()
	content.name = "Contents"
	content.mouse_filter = MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	var tint := Style.PAPER if not key.is_empty() else Style.INK if filled else Style.PAPER
	if show_key_surface and filled:
		tint = Style.INK
	if not id.is_empty(): content.add_child(_glyph(id, tint if filled else Style.ACCENT, 17))
	var text := label(caption, 14, tint)
	text.name = "Caption"
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.custom_minimum_size.x = ceilf(get_theme_default_font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
	content.add_child(text)
	if not key.is_empty(): content.add_child(_keycap(key, tint if show_key_surface and filled else Style.MUTED))
	var inset := margin(content, 8, 3, 8, 3)
	inset.mouse_filter = MOUSE_FILTER_IGNORE
	control.add_child(inset)
	inset.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	control.custom_minimum_size.x = inset.get_combined_minimum_size().x
	return control

func _card(child: Control, inset: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Style.hud_panel(inset))
	card.add_child(child)
	return card

func _modal(child: Control, anchor: int) -> PanelContainer:
	var panel := _card(child, Vector2(14, 11))
	panel.mouse_filter = MOUSE_FILTER_STOP
	_mount(panel, anchor)
	panel.hide()
	return panel

func _readout(caption: String, points: int) -> Label:
	var text := label(caption, points, Style.PAPER)
	text.add_theme_color_override("font_outline_color", Style.INK)
	text.add_theme_constant_override("outline_size", 5)
	text.mouse_filter = MOUSE_FILTER_IGNORE
	return text

func _mount(control: Control, anchor: int) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(anchor)

func _place(control: Control, offset: Vector2, extent: Vector2) -> void:
	control.offset_left = offset.x
	control.offset_top = offset.y
	control.offset_right = offset.x + extent.x
	control.offset_bottom = offset.y + extent.y
