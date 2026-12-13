extends RefCounted
## The guide reads the actual roadside packs and dungeon lineups. No separate
## list of encounter coordinates or monster names to keep in sync.
const Herds := preload("res://games/princess/estate_herds.gd")
const Geo := Herds.Geo
const Beast := Herds.Wildling
const Fauna := Beast.Fauna
const Preview := preload("res://games/princess/estate_beast_view.gd")
const Trials := preload("res://games/princess/estate_dungeons.gd")
const Portraits := preload("res://games/princess/assets/fauna/portraits.webp")
const COLORS := [Color("abe3d2"),Color("d2c0ff"),Color("ffd78b")]
const LEGACY_ACTIONS := ["受惊逃逸","扑咬","近身撕咬","岩击","冲撞","扑咬","岩盾狂暴","连续飞扑","蛇吻","盘旋"]

static func panel(game, section := -1) -> void:
	var hud=game.hud
	if not is_instance_valid(hud._beast_view):
		hud._beast_view = Preview.new()
		hud._page_content.add_child(hud._beast_view)
		hud._page_content.move_child(hud._beast_view,0)
	var extent := Vector2(1060,704).min(hud.size-Vector2(50,48))
	hud._beast_view.custom_minimum_size.x = clampf(extent.x-630,250,402)
	hud._place(hud._page_panel,-extent*.5,extent)
	var body: VBoxContainer=hud._page_body
	var scroll:=body.get_parent() as ScrollContainer
	scroll.scroll_vertical=0
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	if section<0:
		var here: Vector3=game.map_position()
		section=maxi(0,Geo.biome(Vector2(here.x,here.z)))
	var counts: Dictionary=game.inventory.preference("beast_counts",{})
	var recorded:=0
	for kind in Fauna.SPECIES.size():
		if int(counts.get(str(kind),0))>0: recorded+=1
	hud._page_title.text="猎场图鉴　·　已讨伐 %d / %d 种"%[recorded,Fauna.SPECIES.size()]
	var tabs:=HBoxContainer.new()
	tabs.add_theme_constant_override("separation",6)
	body.add_child(tabs)
	for i in Geo.NAMES.size()+1:
		var title: String=Geo.NAMES[i] if i<Geo.NAMES.size() else "满级副本"
		var tab: Button=hud._shortcut(title,"","",panel.bind(game,i),section==i)
		tab.name="Region%d"%i
		tabs.add_child(tab)
	var dungeon:=section==Geo.NAMES.size()
	var tip: String="Lv.20 开放　·　悬停预览，点击首领返回手记选择副本" if dungeon else Geo.region_title(section)+"　·　悬停预览，点击标记地点，室外按 M 查看"
	body.add_child(hud._paragraph(tip,13))
	var grid:=GridContainer.new()
	grid.columns=2 if extent.x>=820 else 1
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",6)
	body.add_child(grid)
	if dungeon:
		for run: Dictionary in Trials.RUNS:
			var chief: int=run.waves[-1][0]
			grid.add_child(_entry(hud,chief,counts,run.name,hud.page_requested.emit.bind("quest")))
		_preview(hud._beast_view,Trials.RUNS[0].waves[-1][0],counts)
		return
	var first := -1
	var locations: Dictionary=game.activities.herds.habitats.duplicate()
	locations[6]=Geo.CAMPS[3]
	for tier in [Fauna.Tier.BOSS,Fauna.Tier.ELITE,Fauna.Tier.COMMON]:
		for kind: int in locations:
			var point: Vector2=locations[kind]
			if Geo.biome(point)!=section or Fauna.tier(kind)!=tier: continue
			var subtitle: String=Fauna.TITLES[tier]
			if kind==6: subtitle+=" · 营地追踪"
			for row: Array in Herds.GUARDIANS.values():
				if row[1]==kind: subtitle+=" · Lv.%d"%row[2]
			if first<0 or Fauna.is_slime(kind): first = kind
			grid.add_child(_entry(hud,kind,counts,subtitle,_mark.bind(game,kind,point)))
	if first>=0: _preview(hud._beast_view,first,counts)

static func _move_label(kind: int) -> String:
	return LEGACY_ACTIONS[kind] if kind<Fauna.LEGACY_COUNT else Beast.MovePattern.NAMES[Fauna.SPECIES[kind][5]]

static func _preview(view: Preview,kind: int,counts: Dictionary) -> void:
	view.display(kind,_move_label(kind),int(counts.get(str(kind),0)),COLORS[Fauna.tier(kind)])

static func _entry(hud,kind: int,counts: Dictionary,subtitle: String,callback: Callable) -> Button:
	var row: Array=Fauna.SPECIES[kind]
	var move := _move_label(kind)
	var total:=int(counts.get(str(kind),0))
	var card: Button=hud.button("","",callback)
	hud.Style.hud_button_skin(card,false)
	card.name="Species%d"%kind
	var view: Preview = hud._beast_view
	card.mouse_entered.connect(view.hover.bind(_preview.bind(view,kind,counts)))
	card.mouse_exited.connect(view.cancel_hover)
	card.custom_minimum_size=Vector2(236,76)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.focus_mode=Control.FOCUS_NONE
	var contents:=HBoxContainer.new()
	contents.mouse_filter=Control.MOUSE_FILTER_IGNORE
	contents.add_theme_constant_override("separation",10)
	var inset: MarginContainer=hud.margin(contents,8,3,8,3)
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	card.add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon:=TextureRect.new()
	var tile:=AtlasTexture.new()
	tile.atlas=Portraits
	tile.region=Rect2(Fauna.portrait_rect(kind))
	tile.filter_clip=true
	icon.texture=tile
	icon.custom_minimum_size=Vector2(96,66)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	contents.add_child(icon)
	var column: VBoxContainer=hud._column(0)
	column.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	column.add_child(hud.label(row[0],16,hud.Style.PAPER))
	column.add_child(hud.label(subtitle,13,COLORS[Fauna.tier(kind)]))
	column.add_child(hud.label("%s　·　%d 次"%[move,total],13,Color("bed7d4")))
	contents.add_child(column)
	return card

static func _mark(game,kind: int,point: Vector2) -> void:
	game.hud._waypoints[0]=point
	game._show("")
	var tip: String="已标记 · "+Fauna.SPECIES[kind][0]
	if kind==6: tip+="　从群峰营地追踪足迹"
	elif game.indoors or game.underground: tip+="　回到室外查看"
	game._note(tip)
