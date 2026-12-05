extends VBoxContainer
const Farm := preload("res://games/cultivation/hill_farm/farm_record.gd")
const GOLD := Color("ffe0a1")
const PAPER := Color("e2ebd7")
var game
var treasury: Label
var expansion_info: Label
var expand_button: Button
var study := {}

func build(session: Control) -> void:
	game=session
	add_theme_constant_override("separation",8)
	var header := HBoxContainer.new()
	add_child(header)
	var title: Label=game.label("宗门布防",26,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(game.button("关闭  K","",game._toggle_command))
	treasury=game.label("",16,PAPER)
	add_child(treasury)
	add_child(game.rule())
	expansion_info=game.label("",17,GOLD)
	add_child(expansion_info)
	expand_button=game.button("","",game.expand_sect)
	_style_action(expand_button)
	expand_button.name="ExpandSect"
	add_child(expand_button)
	add_child(game.rule())
	add_child(game.label("守山术法",20,GOLD))
	for id: String in Farm.SKILLS:
		var skill: Dictionary=Farm.SKILLS[id]
		var row := HBoxContainer.new()
		add_child(row)
		var info: Label=game.label("%s  %s  ·  %s" % [skill.key,skill.title,skill.desc],16,PAPER)
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var purchase: Button=game.button("","",game.learn_skill.bind(id))
		_style_action(purchase)
		purchase.name="Learn_"+id
		purchase.custom_minimum_size.x=112
		row.add_child(purchase)
		study[id]=purchase
	add_child(game.label("守住兽潮可获得灵石，粮圃与灵矿会随之补满。",14,PAPER))

func _style_action(action: Button) -> void:
	action.add_theme_stylebox_override("normal",game.box(Color("36594c"),7,Color("ad9669")))
	action.add_theme_stylebox_override("hover",game.box(Color("476f58"),7,GOLD))
	action.add_theme_stylebox_override("pressed",game.box(Color("344c44"),7,GOLD))
	action.add_theme_stylebox_override("disabled",game.box(Color("253e36"),7,Color("4f6356")))
	action.add_theme_color_override("font_color",GOLD)
	action.add_theme_color_override("font_disabled_color",Color("b9c7b9"))

func refresh() -> void:
	var farm: Farm=game.farm
	treasury.text="宗门 %d 阶      灵谷 %d      灵石 %d" % [farm.tier,farm.grain,farm.stones]
	expansion_info.text="营建坪 %d 处    ·    阵心耐久 %d / %d" % [farm.pad_count(),farm.core,farm.core_capacity()]
	if farm.tier<=Farm.EXPANSIONS.size():
		var cost: Vector2i=Farm.EXPANSIONS[farm.tier-1]
		expand_button.text="扩建至 %d 阶  ·  %d 灵谷 / %d 灵石    +2 营建坪，+60 耐久" % [farm.tier+1,cost.x,cost.y]
		expand_button.disabled=not farm.can_afford(cost) or farm.active or farm.core<=0 or game.realm>=0
		if game.realm>=0: expansion_info.text+="    回山可扩建"
		elif farm.active: expansion_info.text+="    守住本波后可扩建"
		elif farm.core<=0: expansion_info.text+="    请先重整阵心"
		elif not farm.can_afford(cost): expansion_info.text+="    扩建物资不足"
	else:
		expand_button.text="内山与外山防线已全部开放"
		expand_button.disabled=true
	for id: String in study:
		var owned := farm.skills.has(id)
		var price: int=Farm.SKILLS[id].price
		study[id].text="已习得" if owned else "解锁 · %d 灵石" % price
		study[id].disabled=owned or farm.stones<price or farm.core<=0
