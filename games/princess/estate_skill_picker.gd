extends RefCounted
## Selection is local to the page. Only a pool card can request a saved change.
const Combat:=preload("res://games/princess/princess_combat.gd")
const Armory:=preload("res://games/princess/estate_armory.gd")
const SkillSlot:=preload("res://games/princess/estate_skill_slot.gd")
const Style:=preload("res://games/princess/estate_ui_style.gd")

static func render(hud,combat:Combat,selected:int,choose:Callable) -> void:
	var weapon:int=hud.browse_slot
	var bar:=HBoxContainer.new()
	bar.name="SkillKeys"
	bar.add_theme_constant_override("separation",6)
	hud._page_body.add_child(bar)
	for i in Combat.SKILL_KEYS.size():
		var slot:int=combat.bar_order[i]
		var key:=_key(i)
		var fixed:=slot==Combat.Skill.NORMAL
		var entry:=Combat.skill_for(weapon,slot)
		var title:String=entry[0]
		var action:=Callable() if fixed else choose.bind(i)
		var button:=_tile(hud,"SkillChoice"+key,action,i==selected,68)
		bar.add_child(button)
		var content:VBoxContainer=hud._column(1)
		content.alignment=BoxContainer.ALIGNMENT_CENTER
		var row:=_row(6)
		row.alignment=BoxContainer.ALIGNMENT_CENTER
		row.add_child(_badge(hud,key,Style.JADE if i==selected else Style.PAPER))
		row.add_child(_icon(weapon,slot,34))
		content.add_child(row)
		var caption:Label=hud.label(title+(" · 普攻" if fixed else ""),14,Style.JADE if i==selected else Style.PAPER)
		caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(caption)
		_inset(hud,button,content,3)
		button.tooltip_text="%s · %s · 冷却 %s 秒\n%s"%[key,title,_number(entry[1]),_detail(hud.armory,combat,weapon,slot)]
		button.tooltip_text+="\n固定普攻，可对空释放" if fixed else "\n点击选择此键位"

	var key_label:=_key(selected)
	var current:String=Combat.skill_for(weapon,combat.bar_order[selected])[0]
	var heading:HBoxContainer=hud._heading("正在配置　%s · %s"%[key_label,current],"skills",16)
	heading.add_child(hud.label("先选上方键位，再点技能装配。已装配的技能会互换位置。",13,Style.MUTED))
	hud._page_body.add_child(heading)
	var grid:=GridContainer.new()
	grid.name="SkillPool"
	grid.columns=3
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	hud._page_body.add_child(grid)
	# Keep the pool in a stable order while the two equipped positions change.
	for slot:int in Combat.BAR_ORDER+range(5,5+Combat.SUPPORT.size()):
		if slot!=Combat.Skill.NORMAL:
			grid.add_child(_candidate(hud,combat,weapon,selected,slot))
	hud._page_body.add_child(hud._paragraph("E 普攻，Q 切换武器。长按技能键或图标连放。范围技松开释放，按住半秒连放，右键取消。",13,Style.MUTED))

static func _candidate(hud,combat:Combat,weapon:int,selected:int,slot:int) -> Button:
	var entry:=Combat.skill_for(weapon,slot)
	var index:=combat.bar_order.find(slot)
	var current:=index==selected
	var key:=_key(selected)
	var button:=_tile(hud,"SkillPick"+str(slot),hud.skill_assigned.emit.bind(selected,slot),current,62)
	var row:=_row(8)
	row.add_child(_icon(weapon,slot,38))
	var info:VBoxContainer=hud._column(2)
	info.alignment=BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var header:=_row(6)
	header.add_child(hud.label(entry[0],15,Style.PAPER))
	var cooldown:="冷却 %s 秒"%_number(entry[1])
	var time:Label=hud.label(cooldown,12,Style.MUTED)
	time.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(time)
	var status:="装到 "+key
	if current: status="已装 "+key
	elif index>=0: status="互换 "+_key(index)
	var state:=_badge(hud,status,Style.JADE if current else (Style.GOLD if index>=0 else Style.ACCENT))
	state.name="SkillState"
	header.add_child(state)
	info.add_child(header)
	var detail:=_detail(hud.armory,combat,weapon,slot)
	var tint:=Style.JADE if slot>=5 and slot<10 else Style.MUTED
	info.add_child(hud.label(detail,13,tint))
	_inset(hud,button,row,8)
	button.tooltip_text="%s · %s\n%s"%[entry[0],cooldown,detail]
	if weapon==Combat.Weapon.STAFF and slot==Combat.BLOOM_SLOT:
		button.tooltip_text+="\n回复自身 %d 点气血，同时治疗 6 米内的队友"%combat.gear.healing(Combat.BLOOM_HEAL)
	elif slot>=10:
		button.tooltip_text+="\n"+Combat.EXTRA_TIPS[weapon][slot-10]
	elif weapon==Combat.Weapon.STAFF and slot==2:
		button.tooltip_text+="\n回复自身 %d 点气血"%combat.gear.healing(16)
	elif weapon==Combat.Weapon.SWORD and slot==3:
		button.tooltip_text+="\n减伤 65%，持续 2 秒"
	elif weapon==Combat.Weapon.BOW and slot==2:
		button.tooltip_text+="\n向后跃开并闪避攻击"
	if Combat.is_fire(weapon,slot): button.tooltip_text+="\n命中后灼烧 3 秒，每秒追加一次伤害"
	if current: button.tooltip_text+="\n已装配到 "+key
	elif index>=0: button.tooltip_text+="\n点击互换 %s 和 %s 的技能"%[_key(index),key]
	else: button.tooltip_text+="\n点击装配到 "+key
	return button

static func _detail(armory:Armory,combat:Combat,weapon:int,slot:int) -> String:
	if slot>=5 and slot<10:
		var tips:=["回复 %d 点气血"%combat.gear.healing(45),"提升移速 7 秒","减伤 65%，持续 4 秒","立即回满耐力","重置当前武器技能冷却"]
		return "辅助 · "+tips[slot-5]
	var id:String=Armory.IDS[weapon]
	var entry:=Combat.skill_for(weapon,slot)
	var power:=combat.gear.damage(armory.pve_damage(id,Armory.boosted(entry[3],armory.level(id))))
	var area:Array=Combat.AreaPreview.PATTERNS[weapon].get(slot,[])
	var mode:="普攻" if slot==Combat.Skill.NORMAL else "即时"
	if area:
		match area[0]:
			Combat.AreaPreview.Shape.SELF: mode="周身"
			Combat.AreaPreview.Shape.GROUND: mode="范围"
			Combat.AreaPreview.Shape.LINE: mode="直线"
			Combat.AreaPreview.Shape.FAN: mode="扇形"
	return "%s · 伤害 %d · %s 米"%[mode,power,_number(entry[2])]

static func _number(value:float) -> String:
	return String.num(value,2).trim_suffix(".0")

static func _key(index:int) -> String:
	return String.chr(Combat.SKILL_KEYS[index])

static func _tile(hud,id:String,action:Callable,current:bool,height:int) -> Button:
	var button:Button=hud.button("","",Callable() if current else action)
	button.name=id
	button.focus_mode=Control.FOCUS_NONE
	button.disabled=current or not action.is_valid()
	button.custom_minimum_size.y=height
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	Style.hud_button_skin(button)
	if current:
		var box:=Style.surface(Color("15414f"),Style.JADE,10,Vector2.ZERO)
		box.set_border_width_all(2)
		button.add_theme_stylebox_override("disabled",box)
	return button

static func _row(gap:int) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",gap)
	return row

static func _badge(hud,text:String,tint:Color) -> Label:
	var badge:Label=hud.label(text,13,tint)
	badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.custom_minimum_size.x=22
	badge.add_theme_stylebox_override("normal",Style.surface(Style.INK,Color.TRANSPARENT,6,Vector2(6,2)))
	return badge

static func _icon(weapon:int,slot:int,extent:int) -> TextureRect:
	var icon:=TextureRect.new()
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.texture=SkillSlot.icon_for(weapon,slot)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size=Vector2.ONE*extent
	return icon

static func _inset(hud,button:Button,child:Control,pad:int) -> void:
	var inset:MarginContainer=hud.margin(child,pad,4,pad,4)
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
