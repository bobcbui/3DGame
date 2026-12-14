extends SceneTree

const Hud := preload("res://games/princess/princess_hud.gd")
const Store := Hud.Inventory
const SHORTCUTS := [
	["MapQuickButton","地图","M"], ["QuestQuickButton","手记","L"], ["BagQuickButton","背包","I"],
	["CraftQuickButton","合成","U"], ["SkillsQuickButton","技能","H"], ["AttributesQuickButton","属性","O"],
]

func _initialize() -> void:
	verify.call_deferred()

func check_quick_menu(hud: Hud) -> bool:
	var menu := hud.quick_menu
	var grid := menu.get_child(0) as GridContainer
	assert(grid and grid.name==&"QuickGrid" and grid.columns==3 and grid.get_child_count()==SHORTCUTS.size())
	assert(hud.get_global_rect().encloses(menu.get_global_rect()))
	var cells: Array[Rect2] = []
	for i in SHORTCUTS.size():
		var button := grid.get_child(i) as Button
		assert(button and button.name==SHORTCUTS[i][0] and button.is_visible_in_tree())
		var caption := button.find_child("Caption",true,false) as Label
		var keycap := button.find_child("Keycap",true,false) as Label
		assert(caption and caption.text==SHORTCUTS[i][1] and caption.is_visible_in_tree())
		assert(keycap and keycap.text==SHORTCUTS[i][2] and keycap.is_visible_in_tree())
		var rect := button.get_global_rect()
		assert(menu.get_global_rect().encloses(rect) and rect.has_area())
		assert(rect.encloses(caption.get_global_rect()) and rect.encloses(keycap.get_global_rect()))
		assert(not caption.get_global_rect().intersects(keycap.get_global_rect()))
		if i%3:
			assert(rect.position.y==cells[i-1].position.y and rect.position.x>=cells[i-1].end.x)
		if i>=3:
			assert(rect.position.x==cells[i-3].position.x and rect.position.y>=cells[i-3].end.y)
		cells.append(rect)
	for id in ["PetQuickButton","HelpButton","CreationModeButton"]:
		var extra := menu.find_child(id,true,false) as Button
		assert(extra and extra.is_visible_in_tree() and menu.get_global_rect().encloses(extra.get_global_rect()))
		for rect in cells: assert(not extra.get_global_rect().intersects(rect))
		cells.append(extra.get_global_rect())
	return true

func verify() -> void:
	var store := Store.new()
	var hud := Hud.new()
	hud.craft = Hud.Craft.new(store)
	root.add_child(hud)
	hud.build("晴岚")
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	store.data.settings["hunter_xp"] = 8
	hud.update_growth(store,100)
	assert(is_equal_approx(hud._experience.ratio,.5))
	store.data.settings["hunter_xp"] = Store.xp_for(Store.LEVEL_CAP)
	hud.update_growth(store,200)
	assert(is_equal_approx(hud._experience.ratio,1.) and "满级" in hud.growth.text)
	hud.update_prompt("F  推开城堡大门",false,KEY_V)
	assert(hud.hint.text=="推开城堡大门" and hud._prompt_key.text=="V")
	assert(hud._prompt_key.is_visible_in_tree() and hud._prompt_plate.visible)
	hud.update_prompt("松开左键释放",true)
	assert(not hud._prompt_key.is_visible_in_tree() and hud._prompt.disabled)
	hud.update_prompt("",false)
	assert(not hud._prompt_plate.visible)
	hud.area.text = "风铃草原  Lv.1–5"
	for resolution in [Vector2(1536,960),Vector2(1120,700),Vector2(960,600)]:
		hud.size = resolution
		hud._layout()
		for frame in 3: await process_frame
		assert(hud._slots.size()==9 and hud._hotbar.is_visible_in_tree())
		assert(check_quick_menu(hud))
		assert(hud.area.size.x>=hud.area.get_theme_font("font").get_string_size(hud.area.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)
		assert(not hud.combat_row.get_rect().intersects(hud.tips_card.get_rect()))
		assert(not hud.combat_row.get_rect().intersects(hud.quick_menu.get_rect()))
		assert(is_equal_approx(hud.quick_menu.size.y,hud.tips_card.size.y))
		hud.update_modules(true,2,16)
		for frame in 3: await process_frame
		assert(hud._modules.is_visible_in_tree() and not hud._hotbar.visible)
		assert(hud._modules.get_child_count()==7 and hud._modules.get_child(2).get_meta("active"))
		assert(not hud.combat_row.get_rect().intersects(hud.tips_card.get_rect()))
		assert(not hud.combat_row.get_rect().intersects(hud.quick_menu.get_rect()))
		hud.update_modules(false,2,16)
	assert(hud._slots[0].selected and hud._slots[0].item.is_empty())
	assert(hud._slots[6].amount == 8 and hud._slots[7].amount == 0)
	for id: String in Hud.Craft.NAMES:
		assert(Hud.HotbarSlot.art(id).get_size() == Vector2(64, 64))
	var journal := Hud.Journal.new()
	var combat := Hud.Combat.new()
	hud.slot_requested.connect(func(index: int): hud.update_hotbar(index, true))
	hud.slot_assigned.connect(func(index: int, item: String): assert(hud.craft.set_slot(index, item)))
	hud.recipe_requested.connect(func(id: String): assert(hud.craft.craft(id)))
	hud._slots[6].pressed.emit()
	assert(hud._slots[6].selected and not hud._slots[0].selected)
	hud.present("craft", "", "", journal, false, combat)
	assert(hud._page_panel.visible and hud._page_body.find_child("Craft_axe", true, false).disabled)
	var make := hud._page_body.find_child("Craft_plank", true, false) as Button
	assert(make and not make.disabled)
	make.pressed.emit()
	assert(hud.craft.count("wood") == 7 and hud.craft.count("plank") == 4)
	hud.present("bag", "", "", journal, false, combat)
	var strip := hud._page_body.get_node("BagHotbar")
	strip.get_child(5).pressed.emit()
	(hud._page_body.find_child("BagItem_plank", true, false) as Button).pressed.emit()
	hud.update_hotbar(5, true)
	assert(hud._slots[5].selected and hud._slots[5].item == "plank" and hud._slots[5].amount == 4)
	hud.update_hotbar(5, false)
	assert(not hud._hotbar.visible and hud._gear.visible)
	hud.update_combat(combat,false,true,100,false)
	assert(hud._endurance_meter.visible and "×2" in hud.weapon.text)
	combat.dodge_cost=45.
	for pair in [[44.98,0],[45.,1],[89.97,1],[90.,2]]:
		combat.endurance=pair[0]
		hud.update_combat(combat,false,true,100,false)
		assert(hud._dodge_cost==45. and hud.weapon.text.ends_with("×%d"%pair[1]))
		assert(is_equal_approx(hud._endurance_meter.value,pair[0]))
	assert(Hud.Combat.SKILL_KEYS==[KEY_E,KEY_R,KEY_T,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5])
	assert(Hud.Combat.BAR_ORDER==[0,11,12,1,2,3,4,10])
	assert(Hud.Combat.ITEM_KEYS==[KEY_X,KEY_C])
	assert(hud._skills.size()==8 and hud._quick_items.size()==2)
	var actions:Array[Button]=[]
	for i in hud._skills.size():
		var skill:=hud._skills[i]
		var label:String="ERT12345"[i]
		var entry:=combat.skill(Hud.Combat.BAR_ORDER[i])
		assert(skill.text.is_empty() and skill.key_label==label)
		assert(skill.art is Texture2D and skill.art.get_width()>0 and skill.art.get_height()>0)
		assert(skill.tooltip_text.begins_with("%s · %s"%[label,entry[0]]))
		actions.append(skill)
	for i in hud._quick_items.size():
		var item:=hud._quick_items[i]
		assert(item.art is Texture2D and item.key_label=="XC"[i])
		assert(item.tooltip_text.begins_with("XC"[i]+" · ") and item.item==hud.craft.quick_items()[i])
		assert(item.amount==hud.craft.count(item.item))
		actions.append(item)
	for resolution in [Vector2(1536,960),Vector2(1120,700),Vector2(960,600)]:
		hud.size=resolution
		hud._layout()
		for frame in 3: await process_frame
		assert(check_quick_menu(hud))
		assert(not hud.combat_row.get_rect().intersects(hud.tips_card.get_rect()))
		assert(not hud.combat_row.get_rect().intersects(hud.quick_menu.get_rect()))
		var right:=0.
		for action in actions:
			var rect:=action.get_global_rect()
			assert(action.is_visible_in_tree() and rect.position.x>=right and rect.end.x<=resolution.x)
			right=rect.end.x
	hud.update_hotbar(5,true)
	assert(not hud._endurance_meter.is_visible_in_tree())
	for action in actions:
		assert(not action.is_visible_in_tree())
	hud.free()
	print("ESTATE_HUD_OK progress, key remap, 9 item slots, recipes and bag assignment")
	quit()
