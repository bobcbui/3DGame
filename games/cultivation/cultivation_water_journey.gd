extends RefCounted
const W := preload("res://games/cultivation/cultivation_waterworks.gd")
const Mill := preload("res://games/cultivation/cultivation_waterworks_view.gd")
const Cave := preload("res://games/cultivation/cultivation_water_archive.gd")
const Beast := preload("res://games/cultivation/cultivation_ridge_beast.gd")
const Vfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const Collection := preload("res://scripts/cosmetic_collection.gd")
const CAPS := {"tower_view":"眺望瀑后石门","view":"凭栏观水","ditch":"察看花沟","gate":"查看分水闸","door":"进入松涛水工洞","mill":"与水车木匠交谈","dye_water":"拜访晾布架旁的染娘","catch":"拉开挡木","plan":"展开旧水车图纸","exit":"回松涛瀑"}
var game
var cavern: Cave
var observing:=false
var tower_view:=false
var capturing:=false

func _init(session) -> void: game=session

func inside() -> bool: return game.in_trial and game.active_realm==W.REALM

func action() -> String:
	if game.party.travel_pending or game.frontier_journey.sailing or game.ferry_side!=0: return ""
	var p=game.progress
	if inside():
		if game._near(Vector2(0,7.05),1.65): return "exit"
		if not p.archive_open and game._near(W.LEVER,1.48) and game.player.position.y>2.85: return "catch"
		if p.archive_open and p.water_stage==W.Stage.CAVE and game._near(W.SCROLL,1.5): return "plan"
		return ""
	if game.in_trial: return ""
	if p.ridge_flags.has("lowered") and game._near(Mill.Atlas.Ridge.LADDER+Vector2(0,-1.8),1.7) and game.player.position.y>Mill.Atlas.height(Mill.Atlas.Ridge.LADDER)+3.6: return "tower_view"
	if p.ridge_flags.has("terrace") and game._near(W.TERRACE,2.05) and game.player.position.y>Mill.Atlas.height(W.TERRACE)+2.2: return "view"
	if p.ridge_flags.has("walkway") and game._near(W.DITCH,2): return "ditch"
	if game._near(W.DOOR,2.05): return "door"
	if p.water_stage!=W.Stage.UNKNOWN:
		if game._near(W.GATE,2.15): return "gate"
		if game._near(W.WHEEL+Vector2(-2,2.1),2.0): return "mill"
	if p.water_stage==W.Stage.RESTORED and game._near(W.RACK,2.6): return "dye_water"
	return ""

func use(id: String) -> void:
	if id!=action(): return
	var p=game.progress
	match id:
		"tower_view":
			tower_view=true
			observing=true
			game.journal.show_dialogue("旧巡林台","瀑帘旁露着半扇石门。沿山腰可以绕到门前，也可从西侧入潭，游到东岸上山。")
			game._update_camera(1.0)
		"view","ditch":
			if p.water_stage==W.Stage.UNKNOWN:
				p.water_stage=W.Stage.SLUICE
				game._commit()
			if id=="view":
				tower_view=false
				observing=true
				var words: String="河边旧轮停着，旁边的溢水槽却一直流。顺槽往上看，闸门有一截青绳。" if p.water_stage<W.Stage.CAVE else W.HINTS[p.water_stage]
				var options: Array[Dictionary]=[{"label":"用这个机位留影","action":capture}]
				game.journal.show_dialogue("望桥客栈 · 观水",words,options)
				game._update_camera(1.0)
			else:
				game.journal.show_dialogue("花田引水沟","水沿沟流到了花根旁。" if p.water_stage==W.Stage.RESTORED else "沟泥已经干裂。沿着木槽往河边走，溢水声越来越响。")
		"gate":
			game.journal.show_dialogue("河边分水闸",("新轴已合，轮叶正带水入渠。" if p.water_stage==W.Stage.RESTORED else "提一次青绳，闸板就升一档。看轮叶和旁边的两条水槽；升过头还可以再放下。"+("靠近后施放引藤诀。" if p.learned("vine_pull") else "断松岭的守林人懂得引藤诀。")))
		"mill":
			if p.water_stage==W.Stage.PLAN:
				p.water_stage=W.Stage.RESTORED
				p.water_gate=2
				game._commit()
				game.journal.show_dialogue("水车木匠","图上果然有第二枚轴销！看，水已送进花沟。栈道边的染娘为你留了水纹染方。")
			else: game.journal.show_dialogue("水车木匠",W.HINTS[p.water_stage])
		"door":
			if p.water_stage<W.Stage.CAVE:
				game.journal.show_dialogue("瀑后石门","门额刻着一架水轮。花坞的木匠也许认识它。")
			else:
				game.journal.close_page()
				game._load_map_transition(W.TITLE,game._replace_local_trial.bind(W.REALM,"",W.DOOR,game.yaw))
		"catch": open_drain("walkway")
		"plan":
			p.water_stage=W.Stage.PLAN
			game._commit()
			game.journal.show_dialogue("旧水车图纸","沿着水位留下的白线，找到了高架上的油纸卷。图中画着水车缺失的轴销，可从入口返回花坞。")
		"exit": game._leave_trial(game._outside_facing)
		"dye_water":
			var choices: Array[Dictionary]=[]
			var owned:=Collection.owned(game.profile_path,game.character_data.get("wardrobe",{}))
			if owned.has(Mill.Atlas.Ridge.HAT) and not owned.has(W.HAT): choices.append({"label":"为松枝纹斗笠染水纹","action":dye})
			choices.append({"label":"绯蓼染坊","action":game.frontier_journey.open_dye_shop})
			var words:="沿帽檐染一道溪青色的水纹，还能换回素笠。"
			if not owned.has(Mill.Atlas.Ridge.HAT): words="先走过断松岭山腰桥，向守林人领一顶松枝纹斗笠，再来染水纹。"
			if owned.has(W.HAT): words="水纹斗笠已经收入大厅背包。"
			game.journal.show_dialogue("绯蓼染娘",words,choices)

func dye() -> void:
	if action()!="dye_water" or not Collection.owned(game.profile_path,game.character_data.get("wardrobe",{})).has(Mill.Atlas.Ridge.HAT): return
	var err:=Collection.grant(game.profile_path,W.HAT)
	if err not in [OK,ERR_ALREADY_EXISTS]:
		game.journal.notify("染色保存失败，可再试一次。")
		return
	game.cosmetic_earned.emit(W.HAT)
	game.journal.close_page()
	game.journal.notify("水纹松枝斗笠已收入共享背包，可以回大厅试戴。")

func cast_vine() -> bool:
	if inside():
		if action()!="catch": return false
		Vfx.flight(game.current_map,game.player.position+Vector3.UP,cavern.catch_ring.global_position,.16,Color("90d9a2"),"arc")
		open_drain("walkway")
		return true
	var p=game.progress
	if game.in_trial or p.water_stage not in [W.Stage.SLUICE,W.Stage.CAVE,W.Stage.PLAN]: return false
	var node=game.landscape.frontier_view.water_nodes.get("millworks")
	if not is_instance_valid(node) or not node.is_inside_tree(): return false
	var origin: Vector3=game.player.position+Vector3.UP
	var end: Vector3=node.knot.global_position
	if origin.distance_to(end)>8: return false
	Vfx.flight(game.landscape,origin,end,.16,Color("90d9a2"),"arc")
	p.water_gate=(p.water_gate+1)%4
	if p.water_gate==2 and p.water_stage==W.Stage.SLUICE: p.water_stage=W.Stage.CAVE
	game._commit()
	game.journal.notify(["闸板落底，水从溢水槽流走。","细流进了侧沟。","水打在轮叶上，旧轴空转。木匠认出了松涛瀑后石门上的水车印记。","闸板过高，水漫过槽沿。"][p.water_gate])
	return true

func enter() -> void:
	cavern=Cave.new()
	cavern.name="WaterArchive"
	game.current_map.add_child(cavern)
	cavern.build(game.progress.archive_open,game.progress.water_stage>=W.Stage.PLAN)
	if not game.progress.archive_open:
		var beast:=Beast.new()
		beast.flat_cave=true
		beast.home=Vector2(2.8,.8)
		beast.position=Vector3(2.8,0,.8)
		game.current_map.add_child(beast)
		beast.encounter="archive"
		game.enemies.append(beast)
	game.journal.notify("石壁的浅色水痕通往内室。洞口左侧是架高的检修木道。")

func open_drain(solution: String) -> void:
	if not inside() or game.progress.archive_open: return
	if solution=="walkway" and action()!="catch": return
	game.progress.archive_open=true
	game.progress.archive_solution=solution
	game._impact(Vector3(W.DAM.x,.45,W.DAM.y),1.8,Color("95c6b9"))
	game._commit()
	game.journal.notify("泄水口已开。沿白色水位线进内室取图。")

func sync() -> void:
	game.landscape.frontier_view.sync_water(game.progress.water_gate,game.progress.water_stage==W.Stage.RESTORED,game.progress.water_stage>=W.Stage.CAVE)
	if inside() and is_instance_valid(cavern): cavern.sync_state(game.progress.archive_open,game.progress.water_stage>=W.Stage.PLAN)

func tick() -> void:
	if observing and (game.journal.active_page!="dialogue" or action()!=("tower_view" if tower_view else "view")): observing=false
	if inside() and is_instance_valid(cavern): cavern.catch_ring.target(not game.progress.archive_open and aimed(cavern.catch_ring))
	if game.in_trial: return
	var node=game.landscape.frontier_view.water_nodes.get("millworks")
	if is_instance_valid(node) and node.is_inside_tree(): node.knot.target(not node.restored and aimed(node.knot))
	for id in ["cart","tower"]:
		var site=game.landscape.frontier_view.ridge_nodes.get(id)
		if is_instance_valid(site) and is_instance_valid(site.vine_knot) and site.is_inside_tree():
			site.vine_knot.target(not game.progress.ridge_flags.has("cart_saved" if id=="cart" else "lowered") and aimed(site.vine_knot))

func aimed(node: Node3D) -> bool:
	if not is_instance_valid(game.camera) or not is_instance_valid(node) or not node.is_inside_tree(): return false
	var target:=node.global_position
	if game.player.position.distance_squared_to(target)>64: return false
	var direction: Vector3=game.camera.global_position.direction_to(target)
	return direction.dot(-game.camera.global_basis.z)>.955

func frame_view() -> void:
	var eye:=Vector3(W.TERRACE.x+2.1,Mill.Atlas.height(Mill.Room.Streets.INN)+5.25,W.TERRACE.y+.45)
	var target:=Vector3(W.WHEEL.x,Mill.Atlas.height(W.WHEEL)+2.25,W.WHEEL.y)
	if tower_view:
		var tower:=Mill.Atlas.Ridge.LADDER
		eye=Vector3(tower.x-1.35,Mill.Atlas.height(tower)+5.65,tower.y-1.2)
		target=Vector3(W.DOOR.x,Mill.Atlas.height(W.DOOR)+2.5,W.DOOR.y)
	game.camera.global_position=eye
	game.camera.look_at(target)
	game.camera.fov=28 if tower_view else 37

func capture() -> void:
	if capturing or not observing or action()!="view": return
	var after: bool=game.progress.water_stage==W.Stage.RESTORED
	var path:=W.photo_path(game.progress.path,after)
	if path.is_empty() or DisplayServer.get_name()=="headless":
		game.journal.notify("当前无法保存留影。")
		return
	capturing=true
	var viewport: SubViewport=game.viewport
	frame_view()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport) or not observing or action()!="view":
		capturing=false
		return
	var img:=viewport.get_texture().get_image()
	if img!=null and not img.is_empty():
		img.resize(840,maxi(1,roundi(840.*img.get_height()/img.get_width())),Image.INTERPOLATE_LANCZOS)
		var tmp:=path+".tmp.png"
		if img.save_png(tmp)==OK and DirAccess.rename_absolute(tmp,path)==OK:
			game.journal.notify("已收入花坞修渠手记。")
		else: game.journal.notify("留影未能写入，请重试。")
	capturing=false
