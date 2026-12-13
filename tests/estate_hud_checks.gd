extends SceneTree

const Hud := preload("res://games/princess/princess_hud.gd")
const Store := Hud.Inventory

func _initialize() -> void:
	verify.call_deferred()

func verify() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	hud.build("晴岚")
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var store := Store.new()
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
		assert(hud._skill_slots.size()==5 and hud.combat_row.visible)
		assert(hud.area.size.x>=hud.area.get_theme_font("font").get_string_size(hud.area.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x)
		assert(not hud.combat_row.get_rect().intersects(hud.tips_card.get_rect()))
		assert(not hud.combat_row.get_rect().intersects(hud.quick_menu.get_rect()))
		assert(is_equal_approx(hud.quick_menu.size.y,hud.tips_card.size.y))
	hud.free()
	print("ESTATE_HUD_OK progress, key remap, shortcut layout and 5 skill slots")
	quit()
