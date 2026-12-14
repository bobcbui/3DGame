extends SceneTree
## Render the gameplay controls, including the real binding and overlay code.
const SkillSlot:=preload("res://games/princess/estate_skill_slot.gd")
const FoodSlot:=preload("res://games/princess/estate_quick_slot.gd")
const Combat:=SkillSlot.Combat
var combat:=Combat.new()
var seen:={}

func _initialize() -> void:
	run.call_deferred()

func row_for(panel:VBoxContainer,title:String) -> HBoxContainer:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	panel.add_child(row)
	var caption:=Label.new()
	caption.text=title
	caption.custom_minimum_size.x=88
	caption.add_theme_color_override("font_color",SkillSlot.Style.JADE)
	caption.add_theme_font_size_override("font_size",16)
	row.add_child(caption)
	return row

func run() -> void:
	root.content_scale_size=Vector2i(702,414)
	RenderingServer.set_default_clear_color(Color("10192e"))
	var panel:=VBoxContainer.new()
	panel.add_theme_constant_override("separation",12)
	root.add_child(panel)
	for weapon in Combat.LOADOUTS.size():
		combat.equipped=weapon
		var row:=row_for(panel,Combat.TITLES[weapon])
		for index in Combat.SKILL_KEYS.size():
			add_icon(row,Combat.BAR_ORDER[index],Combat.SKILL_KEYS[index])
	var utility:=row_for(panel,"辅助与补给")
	for i in Combat.SUPPORT.size():
		add_icon(utility,5+i,KEY_1+i)
	assert(seen.size()==29)
	var spacer:=Control.new()
	spacer.custom_minimum_size.x=64
	utility.add_child(spacer)
	for i in Combat.ITEM_KEYS.size():
		var food:=FoodSlot.new()
		food.setup(Combat.ITEM_KEYS[i])
		food.show_item(FoodSlot.Craft.QUICK_ITEMS[i],[8,12][i])
		utility.add_child(food)
	var timers:=row_for(panel,"连击与冷却")
	combat.automatic=true
	combat.equipped=Combat.Weapon.SWORD
	combat.blade_step=2
	for index in Combat.SKILL_KEYS.size():
		var slot:int=Combat.BAR_ORDER[index]
		combat.cooldowns[0][slot]=combat.skill(slot)[1]*.78
		add_icon(timers,slot,Combat.SKILL_KEYS[index],true)
	panel.size=Vector2(648,368)
	panel.position=(root.get_visible_rect().size-panel.size)*.5
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().is_empty():
		for frame in 5: await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		assert(img.save_png(OS.get_cmdline_user_args()[0].path_join("icons.png"))==OK)
	print("ESTATE_SKILL_ICONS_OK ",seen.size()," skills")
	quit()

func add_icon(row:HBoxContainer,slot:int,key:Key,reused:=false) -> void:
	var control:=SkillSlot.new()
	control.setup(key)
	row.add_child(control)
	control.show_skill(combat,slot)
	assert(control.art and control.art.get_size()==Vector2(64,64))
	assert(control.key_label==String.chr(key))
	assert(control.art==SkillSlot.icon_for(combat.equipped,slot))
	if not reused:
		assert(not seen.has(control.art))
		seen[control.art]=true
