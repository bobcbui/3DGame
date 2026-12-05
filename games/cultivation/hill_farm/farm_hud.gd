extends "res://scripts/interface.gd"

const Farm := preload("res://games/cultivation/hill_farm/farm_record.gd")
const Hill := preload("res://games/cultivation/hill_farm/hill_map.gd")
const Chart := preload("res://games/cultivation/hill_farm/farm_chart.gd")
const Style := preload("res://games/cultivation/cultivation_ui_style.gd")
const Glyphs := preload("res://games/cultivation/cultivation_ui_glyphs.gd")
const Slot := preload("res://games/cultivation/cultivation_hud_slot.gd")
const SIDE := 240
const GAP := 22
const SKILL_ICONS := {"pulse":"mountain_quake","mend":"heal","stars":"chain"}
const SKILL_COLORS := {"pulse":Color("f3c27f"),"mend":Color("99e4b5"),"stars":Color("c4b8ff")}
var game
var chart := Chart.new()
var wave_caption: Label
var wave_value: Label
var next_event: Label
var district: Label
var tier: Label
var objective: Label
var hp: ProgressBar
var hp_label: Label
var stores: Label
var hint: Label
var prompt_card: PanelContainer
var tips: PanelContainer
var slots := {}
var actions := VBoxContainer.new()
var belt := VBoxContainer.new()

func build(session: Control) -> void:
	game=session
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var ledger := _card("DefenseTracker",Vector2.ZERO,Vector4(GAP,20,324,20),Vector2(15,11))
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation",6)
	ledger.add_child(lines)
	var heading := HBoxContainer.new()
	lines.add_child(heading)
	heading.add_child(_glyph("map",Style.GOLD,22))
	district=label("",21,Style.PAPER)
	district.size_flags_horizontal=SIZE_EXPAND_FILL
	heading.add_child(district)
	tier=label("",14,Style.GOLD)
	heading.add_child(tier)
	lines.add_child(_rule())
	var task_row := HBoxContainer.new()
	task_row.add_child(_glyph("journal",Style.GOLD,17))
	task_row.add_child(label("当前任务",14,Style.GOLD))
	lines.add_child(task_row)
	objective=label("",16,Style.PAPER)
	objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(objective)
	lines.add_child(_rule())
	var events := HBoxContainer.new()
	lines.add_child(events)
	wave_caption=label("",15,Style.PAPER)
	wave_caption.size_flags_horizontal=SIZE_EXPAND_FILL
	events.add_child(wave_caption)
	wave_value=label("",20,Style.GOLD)
	events.add_child(wave_value)
	next_event=label("",14,Style.MUTED)
	lines.add_child(next_event)
	chart.game=game
	chart.name="FarmMinimap"
	add_child(chart)
	chart.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	chart.map_requested.connect(toggle_chart)
	_size_chart()
	_build_hotbar()
	_build_shortcuts()
	tips=_card("FieldTips",Vector2(0,1),Vector4(GAP,-100,GAP+SIDE,-20),Vector2(11,5))
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation",1)
	tips.add_child(notes)
	notes.add_child(label("操作提示",15,Style.GOLD))
	notes.add_child(label("按住 Alt 可点击界面",13,Style.PAPER))
	notes.add_child(label("左键普攻   ·   F 交互",13,Style.PAPER))
	resized.connect(_fit)
	_fit()

func _card(id: String, anchor: Vector2, offsets: Vector4, padding: Vector2) -> PanelContainer:
	var panel: PanelContainer=game._card(anchor,offsets,self)
	panel.name=id
	panel.add_theme_stylebox_override("panel",Style.hud_panel(padding))
	panel.draw.connect(func(): Style.draw_hud_corners(panel,panel.size))
	return panel

func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.color=Color("cfb78470")
	line.mouse_filter=MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y=1
	return line

func _glyph(id: String, tint: Color, extent: int) -> TextureRect:
	var view := TextureRect.new()
	view.texture=Glyphs.get_icon(id)
	view.modulate=tint
	view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size=Vector2(extent,extent)
	view.mouse_filter=MOUSE_FILTER_IGNORE
	return view

func _build_hotbar() -> void:
	belt.name="FarmSkillBar"
	belt.mouse_filter=MOUSE_FILTER_IGNORE
	belt.add_theme_constant_override("separation",4)
	add_child(belt)
	belt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	belt.offset_top=-137
	belt.offset_bottom=-20
	var readings := HBoxContainer.new()
	belt.add_child(readings)
	hp_label=_world_label(15)
	hp_label.size_flags_horizontal=SIZE_EXPAND_FILL
	readings.add_child(hp_label)
	stores=_world_label(14)
	readings.add_child(stores)
	hp=ProgressBar.new()
	hp.mouse_filter=MOUSE_FILTER_IGNORE
	hp.custom_minimum_size.y=7
	hp.show_percentage=false
	hp.add_theme_stylebox_override("background",Style.surface(Color("183528dd"),Style.GOLD,4,Vector2.ZERO))
	hp.add_theme_stylebox_override("fill",Style.surface(Color("9bdfb4"),Color.TRANSPARENT,4,Vector2.ZERO))
	belt.add_child(hp)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	belt.add_child(row)
	for id: String in ["build","pulse","mend","staff","bow","stars"]:
		var key: String
		match id:
			"build": key="Q"
			"staff": key="1"
			"bow": key="2"
			_: key=Farm.SKILLS[id].key
		var slot:=Slot.new()
		slot.name="Slot_"+id
		row.add_child(slot)
		slot.setup(key,_activate.bind(id))
		slot.custom_minimum_size.y=79
		slots[id]=slot
	prompt_card=_card("InteractionPrompt",Vector2(.5,1),Vector4(-245,-196,245,-154),Vector2(12,5))
	hint=label("",15,Style.PAPER)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt_card.add_child(hint)

func _world_label(points: int) -> Label:
	var text_label:=label("",points,Style.PAPER)
	text_label.add_theme_color_override("font_outline_color",Style.INK)
	text_label.add_theme_constant_override("outline_size",4)
	return text_label

func _build_shortcuts() -> void:
	add_child(actions)
	actions.name="FarmQuickMenu"
	actions.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	actions.offset_left=-GAP-SIDE
	actions.offset_right=-GAP
	actions.offset_top=-100
	actions.offset_bottom=-20
	actions.add_theme_constant_override("separation",5)
	var first:=HBoxContainer.new()
	first.add_theme_constant_override("separation",5)
	actions.add_child(first)
	first.add_child(_shortcut("宗门布防","K","skills",game._toggle_command))
	first.add_child(_shortcut("设置","Esc","",game._toggle_menu))
	var help:=_shortcut("游戏帮助","F1","help",game._toggle_help,true)
	help.name="HelpButton"
	actions.add_child(help)

func _shortcut(title: String, key: String, icon_id: String, action: Callable, bright:=false) -> Button:
	var entry:=button(title+"   "+key,"",action)
	entry.focus_mode=FOCUS_NONE
	entry.custom_minimum_size.y=36
	entry.size_flags_horizontal=SIZE_EXPAND_FILL
	entry.add_theme_font_size_override("font_size",15)
	Style.hud_button_skin(entry,bright,Vector2(5,2))
	if not icon_id.is_empty():
		entry.icon=Glyphs.get_icon(icon_id)
		entry.add_theme_constant_override("icon_max_width",17)
		entry.add_theme_constant_override("h_separation",4)
		var tint:=Style.INK if bright else Style.GOLD
		for state in ["normal","hover","pressed"]: entry.add_theme_color_override("icon_"+state+"_color",tint)
	return entry

func _activate(id: String) -> void:
	match id:
		"build": game.selected=1-game.selected
		"staff","bow": game.equip(id)
		_:
			if game.farm.skills.has(id): game.cast_skill(id)
			else: game._toggle_command()
	game._refresh()

func toggle_chart() -> void:
	chart.expanded=not chart.expanded
	_size_chart()

func _size_chart() -> void:
	var width:=356 if chart.expanded else SIDE
	chart.offset_left=-GAP-width
	chart.offset_right=-GAP
	chart.offset_top=20
	chart.offset_bottom=20+width-18
	chart.queue_redraw()

func _fit() -> void:
	if not tips: return
	var available:=size.x-2*(SIDE+GAP+12)
	var narrow:=available<385
	var width:=minf(size.x-2*GAP,576) if narrow else minf(available,576)
	belt.offset_left=-width*.5
	belt.offset_right=width*.5
	var bottom:=-150 if narrow else -20
	for dock: Control in [tips,actions]:
		dock.offset_top=bottom-80
		dock.offset_bottom=bottom
	prompt_card.offset_top=-280 if narrow else -188
	prompt_card.offset_bottom=prompt_card.offset_top+40

func refresh(prompt: String) -> void:
	var farm: Farm=game.farm
	var region: int=game.realm
	district.text="萝莉宗" if region<0 else Hill.SHRINE_NAMES[region]
	tier.text="宗门 %d 阶" % farm.tier
	var installed:=farm.pads.size()-farm.pads.count("")
	if region>=0:
		var supplies:=0
		for i in 3:
			if not (farm.supply_masks[region] & (1<<i)): supplies+=1
		objective.text=("采集%s，补充守山物资" % ("灵谷" if region==0 else "灵石")) if supplies else "补给已入库，回山布防"
	elif farm.core<=0: objective.text="回到宗门阵心，按 F 重整防线"
	elif farm.active: objective.text="拦截上山的怪物，守住阵心"
	elif farm.core<farm.core_capacity(): objective.text="用灵谷修复受损的阵心"
	elif installed==0: objective.text="前往营建坪，建造首座防御设施"
	elif installed==farm.pad_count() and farm.tier<=Farm.EXPANSIONS.size(): objective.text="扩建外山，增设营建坪"
	else: objective.text="准备抵御第 %d 波怪潮" % (farm.wave+1)
	next_event.text=_next_supply_event(farm) if region<0 and farm.core>0 else ""
	next_event.visible=not next_event.text.is_empty()
	hp.max_value=100 if region>=0 else farm.core_capacity()
	hp.value=game.hp if region>=0 else farm.core
	hp_label.text="%s   %d / %d" % ["体魄" if region>=0 else "阵心耐久",int(hp.value),int(hp.max_value)]
	stores.text="灵谷 %d    灵石 %d" % [farm.grain,farm.stones]
	if hint.text!=prompt:
		hint.text=prompt
		var text_width:=hint.get_theme_font("font").get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,hint.get_theme_font_size("font_size")).x
		var width:=clampf(text_width+36,130,minf(540,size.x-2*GAP))
		prompt_card.offset_left=-width*.5
		prompt_card.offset_right=width*.5
	prompt_card.visible=not prompt.is_empty()
	for id: String in slots:
		var slot: Slot=slots[id]
		if Farm.SKILLS.has(id):
			var skill: Dictionary=Farm.SKILLS[id]
			var known:=farm.skills.has(id)
			slot.update_art(SKILL_ICONS[id],{"name":skill.title,"color":SKILL_COLORS[id],"cooldown":skill.cooldown},float(farm.skills.get(id,0)),0,known)
			slot.set_badge("" if known else "未习")
			slot.tooltip_text=skill.desc if known else "%s · %d 灵石解锁" % [skill.title,skill.price]
		elif id=="build":
			var kind: String=game.KIT[game.selected]
			slot.update_art("farm_"+kind,{"name":game.KIT_TITLE[game.selected],"color":Style.GOLD},0,0)
			slot.tooltip_text="切换营建图样 · F 在营建坪建造"
		else:
			var equipped:=farm.weapon==id
			var caption: String="法杖" if id=="staff" else "弓箭"
			slot.update_art("farm_"+id,{"name":caption,"color":Color("91dacc") if id=="staff" else Style.GOLD},0,0)
			slot.set_badge("持用" if equipped else "")
			slot.tooltip_text="切换"+caption+" · 左键普攻"
	chart.queue_redraw()

func _next_supply_event(farm: Farm) -> String:
	var soonest:=INF
	var caption:=""
	for i in farm.plots.size():
		if farm.crop_stage(i)!=1: continue
		var remaining: float=Farm.GROW_TIME-farm.plots[i]
		if remaining<soonest:
			soonest=remaining
			caption="灵谷成熟"
	if farm.active:
		for i in farm.pad_count():
			if farm.pads[i]!="factory": continue
			var stationed:=0
			for soldier in game.combat.soldiers:
				if soldier.station==i: stationed+=1
			var remaining: float=game.combat.build_clock[i]
			if stationed<3 and remaining<soonest:
				soonest=remaining
				caption="守山小兵出营"
	return "" if caption.is_empty() else "%d 秒后%s" % [maxi(1,ceili(soonest)),caption]
