extends "res://scripts/interface.gd"

const Album := preload("res://scripts/lobby_album.gd")
const View := preload("res://games/cultivation/cultivation_frontier_view.gd")
const Houses := View.Houses
const Atlas := Houses.Atlas
const Streets := Houses.Streets
const Profile := preload("res://scripts/character_profile.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
var towns := OptionButton.new()
var query := LineEdit.new()
var seed_field := LineEdit.new()
var list := ItemList.new()
var summary: Label
var walk_button: Button
var frame := SubViewportContainer.new()
var viewport := SubViewport.new()
var scene: Node3D
var camera := Camera3D.new()
var walker: CharacterBody3D
var avatar: MorphAvatar
var shape := CapsuleShape3D.new()
var region: Dictionary
var records: Array = []
var profile: Dictionary
var foot_mode := false
var yaw := -.53
var pitch := .75
var radius := 67.0
var focus := Vector3(0,8,0)

func _ready() -> void:
	var page := VBoxContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation",9)
	add_child(page)
	var toolbar:=HFlowContainer.new()
	page.add_child(toolbar)
	query.placeholder_text="搜索村镇名或输入种子"
	query.custom_minimum_size.x=190
	toolbar.add_child(query)
	toolbar.add_child(towns)
	toolbar.add_child(label("种子",16,Album.TYPE))
	seed_field.custom_minimum_size.x=104
	for edit in [query,seed_field]:
		for state in ["normal","focus"]:
			edit.add_theme_stylebox_override(state,Album.paper(Album.MILK,Album.CHERRY if state=="focus" else Album.PAPER_EDGE,8,Vector2(9,6)))
		edit.add_theme_color_override("font_color",Album.INK)
		edit.add_theme_color_override("font_placeholder_color",Album.TYPE)
	Album.button_skin(towns,false,Vector2(9,6),9)
	toolbar.add_child(seed_field)
	toolbar.add_child(_button("生成预览",_apply))
	toolbar.add_child(_button("当前地图",_live_seed))
	walk_button=_button("切换角色视角",_toggle_view)
	toolbar.add_child(walk_button)
	var row:=HBoxContainer.new()
	page.add_child(row)
	row.size_flags_vertical=SIZE_EXPAND_FILL
	frame.stretch=true
	frame.focus_mode=FOCUS_ALL
	frame.size_flags_horizontal=SIZE_EXPAND_FILL
	row.add_child(frame)
	frame.add_child(viewport)
	viewport.own_world_3d=true
	viewport.gui_disable_input=true
	viewport.add_child(camera)
	var environment:=WorldEnvironment.new()
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("c0dce0")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("f6e9dc")
	environment.environment.ambient_light_energy=.70
	viewport.add_child(environment)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-35,0)
	sun.shadow_enabled=true
	viewport.add_child(sun)
	list.custom_minimum_size.x=302
	list.add_theme_stylebox_override("panel",Album.paper(Album.CARD,Album.PAPER_EDGE,9,Vector2(10,9)))
	list.add_theme_stylebox_override("selected",Album.paper(Album.PETAL,Album.SEAM,7))
	list.add_theme_color_override("font_color",Album.TYPE)
	list.add_theme_color_override("font_selected_color",Album.INK)
	list.add_theme_constant_override("v_separation",8)
	list.add_theme_font_size_override("font_size",15)
	row.add_child(list)
	summary=label("",15,Album.TYPE)
	page.add_child(summary)
	for y in 10:
		for x in 10:
			var site:=Atlas.site(Vector2i(x,y))
			if site.id=="home" or site.kind>1: continue
			towns.add_item(site.province+" · "+site.title)
			towns.set_item_metadata(towns.item_count-1,site.id)
			if site.id==Streets.Way.CITY: towns.select(towns.item_count-1)
	towns.item_selected.connect(func(_i): query.clear(); _live_seed())
	query.text_submitted.connect(func(_text): _apply())
	seed_field.text_submitted.connect(func(_text): _apply())
	list.item_selected.connect(_inspect_lot)
	frame.gui_input.connect(_camera_input)
	_live_seed()

func _button(words: String, pressed: Callable) -> Button:
	var b:=button(words,"",pressed)
	Album.button_skin(b,false,Vector2(11,7),9)
	return b

func _live_seed() -> void:
	query.clear()
	var site:=Atlas.by_id(towns.get_item_metadata(towns.selected))
	seed_field.text=str(Houses.map_seed(site))
	_generate(site,null)

func _apply() -> void:
	var text:=query.text.strip_edges()
	if text.is_valid_int():
		seed_field.text=text
	elif not text.is_empty():
		var found:=-1
		for i in towns.item_count:
			if towns.get_item_text(i).contains(text): found=i; break
		if found<0:
			summary.text="没有找到该村镇。"
			return
		if found!=towns.selected:
			var old_default := str(Houses.map_seed(Atlas.by_id(towns.get_item_metadata(towns.selected))))
			towns.select(found)
			if seed_field.text==old_default:
				seed_field.text=str(Houses.map_seed(Atlas.by_id(towns.get_item_metadata(found))))
	query.clear()
	if not seed_field.text.is_valid_int():
		summary.text="请输入整数种子。"
		return
	var site:=Atlas.by_id(towns.get_item_metadata(towns.selected))
	var number:=seed_field.text.to_int()
	_generate(site,null if number==Houses.map_seed(site) else number)

func _generate(site: Dictionary, custom_seed: Variant) -> void:
	if scene:
		viewport.remove_child(scene)
		scene.queue_free()
	region=site
	scene=View.new()
	viewport.add_child(scene)
	_ground()
	scene._build_site(scene,region.point,region,custom_seed,true)
	records=Houses.plots(region,custom_seed).duplicate()
	for room: Dictionary in Streets.rooms(region.id):
		var size:=Streets.SPAN
		records.append({"point":room.point,"walls":Rect2(Vector2(room.point)-size*.5,size),"yaw":room.yaw,"depth":size.y,"title":room.title,"use":room.use})
	_diagnose()
	walker=CharacterBody3D.new()
	shape.radius=.30
	shape.height=1.76
	var hit:=CollisionShape3D.new()
	hit.shape=shape
	hit.position.y=.88
	walker.add_child(hit)
	scene.add_child(walker)
	avatar=Avatar.spawn_in_world(walker,profile if not profile.is_empty() else Profile.defaults())
	var entry:=Streets.GATE-Vector2(2,0) if region.id==Streets.Way.CITY else Vector2(0,3)
	walker.position=Vector3(entry.x,Atlas.height(Vector2(region.point)+entry)+.25,entry.y)
	focus=Vector3(0,Atlas.height(region.point)+1,0)
	foot_mode=false
	walk_button.text="切换角色视角"
	avatar.visible=false
	yaw=-.53
	pitch=.75
	radius=67.0
	_update_view()

func _ground() -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-60,61,3):
		for x in range(-60,61,3):
			var p:=Vector2(region.point)+Vector2(x,z)
			var street:=1.0-smoothstep(1.7,4.2,Atlas.road_distance(p,region))
			surface.set_color(Color("91b57b").lerp(Color("c7ae89"),street))
			surface.add_vertex(Vector3(x,Atlas.height(p),z))
	for z in 40:
		for x in 40:
			var i:=z*41+x
			for k: int in [i,i+1,i+41,i+42,i+41,i+1]: surface.add_index(k)
	surface.generate_normals()
	var node:=MeshInstance3D.new()
	node.mesh=surface.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	node.material_override=mat
	scene.add_child(node)
	node.create_trimesh_collision()

func _diagnose() -> void:
	list.clear()
	var conflicts:=0
	for i in records.size():
		var r: Dictionary=records[i]
		var title:=str(r.title) if r.has("title") else str(Houses.Patterns.data[r.style].title)
		var depth:=float(r.depth) if r.has("depth") else Houses.dimensions(r.style,r.variant).y
		var f:=Vector2(sin(r.yaw),cos(r.yaw))
		var door: Vector2=r.point+f*(depth*.5+.3)
		var slope:=rad_to_deg(atan(absf(Atlas.height(door+f)-Atlas.height(door))))
		var eave: Rect2=r.walls.grow(.86)
		var gap:=INF
		for j in records.size():
			if i==j: continue
			var b: Rect2=records[j].walls.grow(.86)
			var sep: Vector2=(eave.get_center()-b.get_center()).abs()-(eave.size+b.size)*.5
			gap=minf(gap,sep.max(Vector2.ZERO).length() if sep.x>0 or sep.y>0 else maxf(sep.x,sep.y))
		var blocked:=false
		for p: Vector2 in Houses._reserves(region.id):
			if r.get("use","")=="dye" and p==Streets.Way.DYE or r.get("use","")=="ledger" and p==Streets.Way.LEDGER: continue
			if r.walls.grow(.30).has_point(p): blocked=true
		if blocked or gap<0: conflicts+=1
		list.add_item("%s\n门坡 %.1f°　檐距 %.1f m　%s" % [title,slope,gap,"占用任务点" if blocked else "任务点畅通"])
		if blocked or gap<0: list.set_item_custom_fg_color(i,Color("b44360"))
	summary.text="%s · %d 栋 · %d 处冲突　｜　选择建筑定位，拖动转向。角色视角中点画面后用 WASD 行走。" % [region.title,records.size(),conflicts]

func _inspect_lot(i: int) -> void:
	var r: Dictionary=records[i]
	var offset: Vector2=r.point-region.point
	focus=Vector3(offset.x,Atlas.height(r.point)+2.0,offset.y)
	var f:=Vector2(sin(r.yaw),cos(r.yaw))
	var at:=offset+f*8.6
	walker.position=Vector3(at.x,Atlas.height(Vector2(region.point)+at)+.25,at.y)
	walker.velocity=Vector3.ZERO
	yaw=r.yaw
	radius=23
	_update_view()

func _toggle_view() -> void:
	foot_mode=not foot_mode
	avatar.visible=foot_mode
	walk_button.text="切换鸟瞰" if foot_mode else "切换角色视角"
	pitch=.14 if foot_mode else .75
	if foot_mode:
		frame.grab_focus()
		if region.id==Streets.Way.CITY and list.get_selected_items().is_empty(): yaw=-PI*.5
	_update_view()

func _camera_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		frame.grab_focus()
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: radius=maxf(12,radius/1.14)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: radius=minf(105,radius*1.14)
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		yaw-=event.relative.x*.008
		pitch=clampf(pitch+event.relative.y*.005,-.22 if foot_mode else .18,1.35)
	_update_view()

func _physics_process(delta: float) -> void:
	if not foot_mode or not is_visible_in_tree(): return
	var axis:=Vector3.ZERO
	if frame.has_focus():
		axis=Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized().rotated(Vector3.UP,yaw)
	walker.velocity.x=axis.x*4.7
	walker.velocity.z=axis.z*4.7
	walker.velocity.y-=22*delta
	walker.move_and_slide()
	walker.position.x=clampf(walker.position.x,-57,57)
	walker.position.z=clampf(walker.position.z,-57,57)
	if axis.length_squared()>.1: avatar.rotation.y=atan2(axis.x,axis.z)
	avatar.animate(delta,axis.length()*4.7)
	_update_view()

func _update_view() -> void:
	if not is_instance_valid(walker): return
	var target:=walker.position+Vector3.UP*1.37 if foot_mode else focus
	var axis:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var distance:=3.15 if foot_mode else radius
	if foot_mode:
		var ray:=PhysicsRayQueryParameters3D.create(target,target+axis*distance,1,[walker.get_rid()])
		var hit:=walker.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): distance=maxf(.18,target.distance_to(hit.position)-.19)
	camera.position=target+axis*distance
	camera.look_at(target)
