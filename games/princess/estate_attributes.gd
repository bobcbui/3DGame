extends RefCounted
## The combat loadout belongs to the save, independently of the avatar wardrobe.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Gear:=Combat.Gear
const Armory:=preload("res://games/princess/estate_armory.gd")
const Style:=preload("res://games/princess/estate_ui_style.gd")
const SkillSlot:=preload("res://games/princess/estate_skill_slot.gd")
const Icons:=preload("res://games/princess/estate_gear_icons.gd")

static func render(hud,combat:Combat) -> void:
	var gear:=combat.gear
	var armory:Armory=hud.armory
	var store:=armory.inventory
	var id:String=Armory.IDS[combat.equipped]
	var weapon:Dictionary=Armory.BLADES[id]
	var rank:=armory.level(id)
	var stats:=gear.stats()
	var hit:=gear.damage(armory.pve_damage(id,Armory.boosted(weapon.damage,rank)))
	hud._page_title.text="角色属性"
	var identity:=HBoxContainer.new()
	identity.add_theme_constant_override("separation",18)
	var person:Label=hud.label(hud.hero_name,19,Style.PAPER)
	person.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	person.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	identity.add_child(person)
	identity.add_child(hud.label("Lv.%d　经验 %s"%[store.hunter_level(),store.experience_caption()],15,Style.HUD_LIGHT))
	identity.add_child(hud.label("战力 %d"%armory.power(id),17,Style.GOLD))
	hud._page_body.add_child(hud._card(identity,Vector2(12,9)))
	var grid:=GridContainer.new()
	grid.columns=4
	grid.name="CombatStats"
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",5)
	hud._page_body.add_child(grid)
	for pair:Array in [
		["气血","%d / 100"%maxi(0,hud.hero_health)],["耐力","%d / 100"%roundi(combat.endurance)],
		["普攻伤害",str(hit)],["攻击间隔","%.2f 秒"%weapon.interval],
		["攻击距离","%.1f 米"%weapon.reach],["耐力回复","%d / 秒"%stats.regen],
		["闪避消耗",str(int(stats.dodge_cost))],["武器等级","Lv.%d"%rank],
		["直接伤害","+%d%%"%stats.damage_pct],["装备减伤","%d%%"%stats.reduction_pct],
		["技能治疗","+%d%%"%stats.healing_pct],["武器精炼","+%d"%armory.refinement(id)]
	]:
		var row:=HBoxContainer.new()
		var caption:Label=hud.label(pair[0],14,Style.MUTED)
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var value:Label=hud.label(pair[1],15,Style.HUD_LIGHT)
		row.add_child(value)
		if pair[0]=="气血": hud.hero_health_value=value
		var tile:PanelContainer=hud._card(row,Vector2(9,6))
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(tile)
	var heading:HBoxContainer=hud._heading("战斗装备","guard",17)
	heading.add_child(hud.label("仅武器改变外观，其他装备只影响战斗数值。",13,Style.MUTED))
	hud._page_body.add_child(heading)
	var main:=_slot(hud,"武器",SkillSlot.icon_for(combat.equipped,0))
	var title:Label=hud.label("%s　·　%s"%[weapon.title,Armory.FINISHES[armory.finish(id)][0]],15,Style.PAPER)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	main.add_child(title)
	var open:Button=hud._shortcut("武器库","","weapon",hud.page_requested.emit.bind("armory"),true)
	open.name="OpenArmory"
	open.size_flags_horizontal=Control.SIZE_SHRINK_END
	open.custom_minimum_size.x=104
	main.add_child(open)
	for slot:String in Gear.SLOTS:
		var current:=gear.equipped(slot)
		var row:=_slot(hud,Gear.LABELS[slot],Icons.art(slot if current.is_empty() else current))
		var choice:OptionButton=hud._bar_selector(row,"Gear_"+slot)
		choice.fit_to_longest_item=false
		choice.add_item("未穿戴　·　选择"+Gear.LABELS[slot] if current.is_empty() else "卸下"+Gear.LABELS[slot])
		for item:String in Gear.OPTIONS[slot]:
			var entry:Dictionary=Gear.ITEMS[item]
			choice.add_item("%s　·　%s"%[entry.title,entry.tip])
		choice.select(Gear.OPTIONS[slot].find(current)+1)
		choice.item_selected.connect(func(i:int): hud.gear_assigned.emit(slot,"" if i==0 else Gear.OPTIONS[slot][i-1]))
	var pet:String="未出战" if hud.pet_id=="" else hud.PetPanel.Data.PETS[hud.pet_id].title
	var pets:Button=hud._shortcut("宠物　·　"+pet,"","party",hud.page_requested.emit.bind("pets"))
	pets.name="OpenPets"
	hud._page_body.add_child(pets)
	hud._page_body.add_child(hud._paragraph("普攻伤害含装备加成，按狩猎和副本中的普通目标计算。战力反映等级与武器成长。",13,Style.MUTED))

static func _slot(hud,title:String,art:Texture2D) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	var icon:=TextureRect.new()
	icon.texture=art
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2(38,38)
	row.add_child(icon)
	var caption:Label=hud.label(title,15,Style.HUD_LIGHT)
	caption.custom_minimum_size.x=54
	row.add_child(caption)
	hud._page_body.add_child(hud._card(row,Vector2(10,6)))
	return row
