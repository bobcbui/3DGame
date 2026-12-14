extends RefCounted
const Data:=preload("res://games/princess/estate_pet_data.gd")
const Fauna:=preload("res://games/princess/estate_fauna.gd")
const Style:=preload("res://games/princess/estate_ui_style.gd")
const Portraits:=preload("res://games/princess/assets/fauna/portraits.webp")
static var _paw:Texture2D

static func paw() -> Texture2D:
	if not _paw:
		var img:=Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="#99efde"><ellipse cx="8" cy="20" rx="5" ry="6"/><ellipse cx="18" cy="11" rx="5" ry="7"/><ellipse cx="30" cy="11" rx="5" ry="7"/><ellipse cx="40" cy="20" rx="5" ry="6"/><path d="M9 34Q10 30 18 23Q24 17 30 23Q38 30 39 34Q42 45 30 42Q24 39 18 42Q6 45 9 34Z"/></g></svg>')
		_paw=ImageTexture.create_from_image(img)
	return _paw

static func render(hud) -> void:
	var level:int=hud.armory.inventory.hunter_level()
	var active:String=hud.pet_id
	hud._page_title.text="出战宠物"
	var heading:HBoxContainer=hud._heading("与你同行　·　Lv.%d"%level,"party",16)
	heading.add_child(hud.label("未出战" if active=="" else Data.PETS[active].title+"　·　出战中",15,Style.GOLD))
	hud._page_body.add_child(heading)
	var choices:=HBoxContainer.new()
	choices.add_theme_constant_override("separation",12)
	hud._page_body.add_child(choices)
	for id:String in Data.PETS:
		var pet:Dictionary=Data.PETS[id]
		var current:=id==active
		var body:VBoxContainer=hud._column(5)
		var card:PanelContainer=hud._card(body,Vector2(14,10))
		card.name="PetCard_"+id
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if current:
			card.add_theme_stylebox_override("panel",Style.panel(Color("173043"),Style.JADE,Vector2(14,10)))
		choices.add_child(card)
		var portrait:=TextureRect.new()
		var tile:=AtlasTexture.new()
		tile.atlas=Portraits
		tile.region=Fauna.portrait_rect(pet.kind)
		tile.filter_clip=true
		portrait.texture=tile
		portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.custom_minimum_size.y=126
		body.add_child(portrait)
		var name_line:=HBoxContainer.new()
		var title:Label=hud.label(pet.title,19,pet.tint)
		title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		name_line.add_child(title)
		name_line.add_child(hud.label(pet.skill,15,Style.GOLD))
		body.add_child(name_line)
		body.add_child(hud.label(pet.caption,14,Style.MUTED))
		body.add_child(hud.label("伤害 %d　·　间隔 %s 秒　·　射程 %d 米"%[Data.damage(id,level),String.num(pet.interval,2),Data.RANGE],14,Style.PAPER))
		var button:Button=hud.button("收回" if current else ("出战" if active=="" else "切换出战"),"",hud.pet_requested.emit.bind("" if current else id))
		button.name="PetPick_"+id
		button.focus_mode=Control.FOCUS_NONE
		button.custom_minimum_size.y=36
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		Style.hud_button_skin(button,not current)
		body.add_child(button)
	var modes:=HBoxContainer.new()
	modes.add_theme_constant_override("separation",10)
	hud._page_body.add_child(modes)
	for enabled in [true,false]:
		var button:Button=hud._shortcut("自动协战" if enabled else "仅跟随","","skills" if enabled else "party",hud.pet_mode_requested.emit.bind(enabled),hud.pet_auto==enabled)
		button.name="PetAssist" if enabled else "PetFollow"
		modes.add_child(button)
	var rule:="仅跟随你移动，不会攻击。"
	if hud.pet_auto:
		rule="攻击近 %d 秒内你命中过或伤到你的敌人，优先攻击当前目标。"%Data.ENGAGE_TIME
	hud._page_body.add_child(hud._paragraph(rule+" 宠物等级随角色提升。",14,Style.PAPER))
	hud._page_body.add_child(hud._paragraph("野外和副本可出战。进入室内、骑乘或采集时宠物会暂时离开，结束后自动回来。",13,Style.MUTED))
