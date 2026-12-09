extends "res://games/princess/estate_activity.gd"

const TITLES:={"drink":"角鹿低头饮水","bask":"溪蛇在暖石上晒背","greet":"两只林狼在林间相遇"}
const TIPS:={"drink":"风铃草原 · 与饮水的角鹿保持五米以上距离","bask":"深林河谷 · 在河岸暖石旁安静观察","greet":"深林河谷 · 将相向而立的两只林狼都纳入取景框"}
const FRAME_SITE:=World.STUDY_PHOTO
var viewing:=false
var pending:=false
var selected:="drink"
var frame_surface: MeshInstance3D
var hanging: Dictionary={}
var now_subject:=""

func setup(session) -> void:
	super.setup(session)
	var frame:=prop(preload("res://games/princess/assets/outing_photo_frame.glb"),FRAME_SITE)
	frame.position.y+=1.78
	frame_surface=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(1.28,.72)
	frame_surface.mesh=plane
	frame_surface.position.z=.062
	frame.add_child(frame_surface)
	label_at("书房相框",FRAME_SITE,2.45,5)
	show_frame(game.inventory.preference("study_photo",{}))

func toggle() -> void:
	if viewing:
		viewing=false
		now_subject=""
		game._equip(game.combat.equipped)
		return
	if game.indoors or ride()!=0 or game.building or game.outings.fish.active(): return
	game._show("")
	viewing=true
	game._clear_weapon_input()
	game.weapon_hand.hide()
	game._update_camera(1)
	note("P 收起相机 · 对准观察对象，左键拍摄")

func in_frame(animal) -> bool:
	var body: Vector3=animal.global_position+Vector3.UP*.55
	var dist: float=game.camera.global_position.distance_to(body)
	if dist<4.6 or dist>43 or game.camera.is_position_behind(body): return false
	var viewport_size: Vector2=game.viewport.get_visible_rect().size
	var uv: Vector2=game.camera.unproject_position(body)/viewport_size
	if not Rect2(.14,.14,.72,.70).has_point(uv): return false
	var ray:=PhysicsRayQueryParameters3D.create(game.camera.global_position,body,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func subject() -> String:
	var found:=""
	var nearest:=INF
	var wolves:Array[Vector2]=[]
	var size:Vector2=game.viewport.get_visible_rect().size
	for animal in game._wildlings:
		if animal.observation.is_empty() or not in_frame(animal): continue
		var uv:Vector2=game.camera.unproject_position(animal.global_position+Vector3.UP*.55)/size
		if animal.observation=="greet":
			wolves.append(uv)
		elif uv.distance_to(Vector2(.5,.5))<nearest:
			nearest=uv.distance_to(Vector2(.5,.5))
			found=animal.observation
	if wolves.size()>=2 and ((wolves[0]+wolves[1])*.5).distance_to(Vector2(.5,.5))<nearest: return "greet"
	return found

func capture() -> void:
	if not viewing or pending: return
	var key:=subject()
	if key.is_empty():
		note("把正在饮水、晒背或相遇的动物放进框内")
		return
	if DisplayServer.get_name()=="headless":
		note("当前显示设备无法读取照片")
		return
	pending=true
	await RenderingServer.frame_post_draw
	pending=false
	if not is_instance_valid(game) or not viewing or subject()!=key: return
	var picture: Image=game.viewport.get_texture().get_image()
	if not picture or picture.is_empty():
		note("快门未取得画面，请重试")
		return
	# The 3D viewport excludes all HUD controls. Crop to the physical frame aspect ratio.
	var w:=picture.get_width()
	var h:=picture.get_height()
	var cw:=mini(w,roundi(h*16.0/9.0))
	var ch:=roundi(cw*9.0/16.0)
	picture=picture.get_region(Rect2i((w-cw)/2,(h-ch)/2,cw,ch))
	picture.resize(512,288,Image.INTERPOLATE_LANCZOS)
	var bytes:=picture.save_jpg_to_buffer(.78)
	if bytes.is_empty(): return
	var crew:=PackedStringArray()
	for id: String in game.room.positions:
		if id!=local_id() and game.player.position.distance_to(game.room.positions[id][0])<=80: crew.append(name_of(id))
	var zone:=World.Geo.biome(here())
	var row:={"subject":key,"time":Time.get_datetime_string_from_system(false,true),"region":World.Geo.NAMES[zone] if zone>=0 else "湖畔庄园",
		"at":coords(here()),"photographer":name_of(local_id()),"crew":Array(crew),"jpeg":Marshalls.raw_to_base64(bytes)}
	var album: Dictionary=game.inventory.preference("wildlife_album",{}).duplicate(true)
	album[key]=row
	if game.inventory.set_preference("wildlife_album",album):
		selected=key
		note("已收录「"+TITLES[key]+"」 · L 查看摄影手记")

func status() -> String:
	if not viewing: return ""
	now_subject=subject()
	return "取景 · "+(str(TITLES[now_subject])+" · 左键拍摄" if TITLES.has(now_subject) else "等待动物行为")

func texture(row: Dictionary) -> Texture2D:
	var encoded:=str(row.get("jpeg",""))
	if encoded.is_empty() or encoded.length()>190000: return null
	var photo:=Image.new()
	if photo.load_jpg_from_buffer(Marshalls.base64_to_raw(encoded))!=OK: return null
	return ImageTexture.create_from_image(photo)

func show_frame(row: Dictionary) -> void:
	hanging=row.duplicate(true)
	if not is_instance_valid(frame_surface): return
	var photo:=texture(row)
	frame_surface.visible=photo!=null
	if not photo: return
	var ink:=StandardMaterial3D.new()
	ink.albedo_texture=photo
	ink.roughness=.9
	frame_surface.material_override=ink

func hang(row: Dictionary) -> void:
	if not host_world(): return
	if game.inventory.set_preference("study_photo",row):
		show_frame(row)
		share("frame",row)
		note("照片已挂进书房")
		refresh("album")

func panel() -> void:
	var album: Dictionary=game.inventory.preference("wildlife_album",{})
	paragraph("已收录 %d / 3 · 每个观察主题保留最近拍到的一张" % album.size())
	var picker:=OptionButton.new()
	for key: String in TITLES:
		picker.add_item(("✓  " if album.has(key) else "○  ")+TITLES[key])
		picker.set_item_metadata(picker.item_count-1,key)
		if selected==key: picker.select(picker.item_count-1)
	game.hud._page_body.add_child(picker)
	picker.item_selected.connect(func(i: int): selected=str(picker.get_item_metadata(i)); refresh("album"))
	paragraph(TIPS[selected]+"。在本区营地开启观察，或循踪迹到达兽径。")
	var shot: Dictionary=album.get(selected,{})
	if not shot.is_empty():
		show_print(shot)
		if host_world(): action("挂进我的书房",hang.bind(shot))
	action("标记观察地点",navigate.bind(World.Geo.DRINK if selected=="drink" else (World.Trails.BASK_BANK if selected=="bask" else World.Trails.WOLF_GROVE),"观察地点"))
	if not game.indoors: action("举起相机 · P",toggle,ride()==0 and not viewing)
	if not hanging.is_empty():
		paragraph("书房墙上 · "+str(TITLES.get(hanging.get("subject"),"风景")))
		if not host_world(): show_print(hanging)

func show_print(shot: Dictionary) -> void:
	var image:=TextureRect.new()
	image.texture=texture(shot)
	image.custom_minimum_size=Vector2(240,140)
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	game.hud._page_body.add_child(image)
	var crew:Array=shot.get("crew",[])
	paragraph("%s · %s · 摄影 %s\n%s" % [shot.region,shot.time,shot.photographer,"独自观察" if crew.is_empty() else "同行 "+"、".join(crew)])
	var at:Array=shot.get("at",[])
	if at.size()==2: action("在地图上标记拍摄位置",navigate.bind(point(at),"拍摄位置"))
