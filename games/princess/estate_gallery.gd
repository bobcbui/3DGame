extends HBoxContainer

const Inventory:=preload("res://scripts/space_inventory.gd")
const Props:=preload("res://games/princess/space_construction.gd")
signal submitted(action: String,item: String,details: Dictionary,degrees: float)
var options: Array=[]
var list:=OptionButton.new()
var title:=LineEdit.new()
var turn:=HSlider.new()
var origin:=Label.new()
var view:=SubViewport.new()
var pedestal:=Node3D.new()
var specimen: Node3D
var current: Dictionary
var stand_id: String
var can_edit: bool
var save_button: Button

func build(hud,bag: Inventory,row: Dictionary,id: String,editable: bool) -> void:
	current=row
	stand_id=id
	can_edit=editable
	add_theme_constant_override("separation",18)
	var frame:=SubViewportContainer.new()
	frame.custom_minimum_size=Vector2(175,175)
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	view.size=Vector2i(175,175)
	view.own_world_3d=true
	frame.add_child(view)
	view.add_child(pedestal)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("263c3c")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f7e7d3")
	env.ambient_light_energy=.85
	var cam:=Camera3D.new()
	cam.environment=env
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.5
	view.add_child(cam)
	cam.position=Vector3(1.15,1.05,2.8)
	cam.look_at(Vector3.UP*.42)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-45,-35,0)
	sun.light_energy=1.3
	view.add_child(sun)
	var controls:=VBoxContainer.new()
	controls.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation",8)
	add_child(controls)
	if not row.is_empty(): options.append({"id":id,"item":row.item,"piece":row.get("piece",{}),"on_stand":true})
	if can_edit:
		for item: String in Inventory.Specimens.ITEMS:
			for piece: Dictionary in bag.pieces(item):
				options.append({"id":str(piece.id),"item":item,"piece":piece,"on_stand":false})
	for entry: Dictionary in options:
		var pattern:=int(entry.piece.get("pattern",0))
		var caption: String=str(entry.piece.get("plaque",""))
		list.add_item(("展台 · " if entry.on_stand else "背包 · ")+Inventory.ITEMS[entry.item].title+" · "+Inventory.Specimens.PATTERNS[pattern]+(" · "+caption if not caption.is_empty() else ""))
		list.set_item_tooltip(list.item_count-1,Inventory.Specimens.describe(entry.piece))
	if options.is_empty():
		controls.add_child(hud._paragraph("展台空置。沿风铃草原的蹄印寻找角鹿，可获得第一件标本。",15))
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		return
	list.fit_to_longest_item=false
	list.clip_text=true
	controls.add_child(list)
	origin.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(origin)
	title.placeholder_text="为标本写下铭牌"
	title.max_length=48
	title.editable=can_edit
	controls.add_child(title)
	var heading= hud._paragraph("展示朝向",13)
	controls.add_child(heading)
	turn.min_value=-180
	turn.max_value=180
	turn.step=5
	turn.value_changed.connect(func(deg: float):
		pedestal.rotation.y=deg_to_rad(deg)
		heading.text="展示朝向  %d°" % roundi(deg)
		view.render_target_update_mode=SubViewport.UPDATE_ONCE)
	controls.add_child(turn)
	if can_edit:
		save_button=hud._shortcut("陈列标本","","bookmark",_save,true)
		controls.add_child(save_button)
		if not row.is_empty():
			controls.add_child(hud._shortcut("取回展品","","backpack",func(): submitted.emit("remove",stand_id,{"expected":current.get("revision","")},0)))
	list.item_selected.connect(_select)
	_select(0)

func _select(index: int) -> void:
	var entry: Dictionary=options[index]
	title.text=str(current.get("plaque","")) if entry.on_stand else str(entry.piece.get("plaque",""))
	origin.text="产地与同行者\n"+Inventory.Specimens.describe(entry.piece)
	turn.value=round(rad_to_deg(float(current.get("yaw",0) if entry.on_stand else entry.piece.get("yaw",0))))
	if save_button:
		var caption:=save_button.find_child("Caption",true,false) as Label
		caption.text="保存铭牌与朝向" if entry.on_stand else ("更换展品" if not stand_id.is_empty() else "陈列标本")
	if is_instance_valid(specimen):
		pedestal.remove_child(specimen)
		specimen.queue_free()
	specimen=Props.PROPS[entry.item].asset.instantiate()
	pedestal.add_child(specimen)
	Props.style_specimen(specimen,int(entry.piece.get("pattern",0)))
	view.render_target_update_mode=SubViewport.UPDATE_ONCE

func _save() -> void:
	var entry: Dictionary=options[list.selected]
	var details:={"plaque": Inventory.Specimens.inscription(title.text)}
	if entry.on_stand:
		details.expected=current.get("revision","")
		submitted.emit("move",stand_id,details,turn.value)
	else:
		details.piece=entry.piece
		if not stand_id.is_empty():
			details.replace=stand_id
			details.expected=current.get("revision","")
		submitted.emit("place",entry.item,details,turn.value)
