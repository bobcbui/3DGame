extends RefCounted
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Ridge := Atlas.Ridge
const Way := Atlas.Huawu
const Beast := preload("res://games/cultivation/cultivation_ridge_beast.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Freight := preload("res://games/cultivation/cultivation_timber_freight.gd")
const Collection := preload("res://scripts/cosmetic_collection.gd")
const Vfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
var game
var foes: Array[Enemy]=[]
var respawn := {}
var bridge_entry := 0
var bridge_middle := false
var cart_time := 0.0
var scan_left := 0.0

func _init(session) -> void: game=session
func flags() -> Dictionary: return game.progress.ridge_flags

func active() -> bool:
	return not game.in_trial and game.ferry_side==0 and not game.frontier_journey.sailing and not game.party.travel_pending

func tick(delta: float) -> void:
	var here: Vector2=game._location()
	if not active() or not Ridge.LOCAL.grow(12).has_point(here):
		for beast in foes: beast.queue_free()
		foes.clear()
		bridge_entry=0
		bridge_middle=false
		return
	var playing: bool=game.journal.active_page.is_empty() and game.health>0
	if not playing: return
	scan_left-=delta
	if scan_left<=0:
		scan_left=.18
		discover(here)
		_stream_beasts(here)
	for beast: Beast in foes: beast.step(delta,game,self)
	var cart = game.landscape.frontier_view.ridge_nodes.get("cart")
	if is_instance_valid(cart) and game.progress.learned("vine_pull"):
		if not flags().has("cart_saved"): cart_time+=delta
		var at:=cart_point()
		cart.global_position=Vector3(at.x,Atlas.height(at),at.y)
		cart.rotation.y=PI*.5

func cart_point() -> Vector2:
	if flags().has("cart_saved"): return Ridge.CART+Vector2(game.progress.pine_cart_offset,0)
	return Ridge.CART+Vector2(8*(1-cos(cart_time*.48))*.5,0)

func discover(here: Vector2) -> void:
	var changed:=false
	var deck:=Ridge.bridge_top(here.x,Atlas.height(Ridge.BRIDGE_A)+.09,Atlas.height(Ridge.BRIDGE_B)+.09)
	var on_bridge:=absf(here.y-Ridge.LOOKOUT.y)<1.75 and absf(game.player.position.y-deck)<1.65
	for id: String in Ridge.MARKS:
		if flags().has(id) or (id=="bridge" and not on_bridge): continue
		if here.distance_to(Ridge.MARKS[id][0])<4.6:
			flags()[id]=true
			changed=true
			game.journal.notify("舆图已标注 · "+str(Ridge.MARKS[id][1]))
	if not flags().has("crossed"):
		if not on_bridge or here.x<Ridge.BRIDGE_B.x-2 or here.x>Ridge.BRIDGE_A.x+2:
			bridge_entry=0
			bridge_middle=false
		else:
			var side:=1 if here.x>=Ridge.BRIDGE_A.x-1.9 else (-1 if here.x<=Ridge.BRIDGE_B.x+1.9 else 0)
			if side!=0 and bridge_entry==0: bridge_entry=side
			if bridge_entry!=0 and absf(here.x-Ridge.LOOKOUT.x)<2: bridge_middle=true
			if bridge_middle and side==-bridge_entry:
				flags().crossed=true
				changed=true
				game.journal.notify("已走通山腰旧道，守林人有一份谢礼。")
	if changed: game._save_journey()

func _stream_beasts(here: Vector2) -> void:
	for i in 2:
		var den:=Ridge.DEN+Vector2(i*15,i*2)
		var id:="pine_beast_"+str(i)
		if here.distance_to(den)>66 or int(respawn.get(id,0))>Time.get_ticks_msec(): continue
		var found:=false
		for beast in foes:
			if beast.appearance_seed==id: found=true
		if found: continue
		var beast:=Beast.new()
		beast.appearance_seed=id
		beast.home=den
		beast.phase=i*2.0
		beast.position=Vector3(den.x,Atlas.height(den),den.y)
		game.landscape.add_child(beast)
		beast.raise_level(maxi(2,game.progress.rank_index()+1))
		foes.append(beast)

func defeat(foe: Enemy) -> void:
	respawn[foe.appearance_seed]=Time.get_ticks_msec()+45000
	foes.erase(foe)
	foe.queue_free()
	game.progress.defeated+=1
	game._add_travel_reward(3,5)
	game._commit()

func break_wall() -> void:
	if flags().has("breached"): return
	flags().breached=true
	game._impact(Vector3(Ridge.WALL.x,Atlas.height(Ridge.WALL)+.4,Ridge.WALL.y),2.6,Color("e8cda1"))
	game._commit()
	game.journal.notify("矿壁崩开，碎石间露出了青纹铁。沿矿道往东可回星渡。")

func action() -> String:
	if not active(): return ""
	if not flags().has("outcrop") and game._near(Ridge.OUTCROP,2.3): return "outcrop"
	if game._near(Ridge.MILL,3.0): return "forester"
	if flags().has("breached") and not flags().has("mined") and game._near(Ridge.WALL,2.35): return "ridge_ore"
	return ""

func use(id: String) -> void:
	if action()!=id: return
	if id=="outcrop":
		flags().outcrop=true
		game.progress.adjust(Way.METAL,1)
		game._commit()
		game.journal.notify("从露头采得青纹铁 × 1。")
		return
	if id=="ridge_ore":
		flags().mined=true
		game.progress.adjust(Way.METAL,4)
		game._commit()
		game.journal.notify("拾得青纹铁 × 4，可带到望舒山城淬炼武器。")
		return
	var choices: Array[Dictionary]=[]
	if not game.progress.learned("vine_pull"): choices.append({"label":"学习引藤诀","action":teach})
	if flags().has("crossed") and not flags().has("hat"): choices.append({"label":"收下松枝纹斗笠","action":gift})
	var words:="树上的三道浅痕是我们留下的。听见水声就快到瀑布了。旧车道近，可得留神低头刨地的碎岩兽。它背甲亮到最后一片就会往前冲。"
	if game.progress.learned("vine_pull"): words+="\n"+Ridge.report(flags(),true)
	game.journal.show_dialogue("守林人 · 青箬",words,choices)

func teach() -> void:
	if action()!="forester" or not game.progress.learn("vine_pull"): return
	game.progress.assign("vine_pull",6)
	game.journal.close_page()
	game._commit()
	game.journal.show_dialogue("守林人 · 引藤诀","引藤诀已装入 4 键。去追旁边的木车，八米内按 4 牵住它。西门旧道的悬梯也能这样放下。按 K 可以自行换键。")

func gift() -> void:
	if action()!="forester" or not flags().has("crossed") or flags().has("hat"): return
	var err:=Collection.grant(game.profile_path,Ridge.HAT)
	if err not in [OK,ERR_ALREADY_EXISTS]:
		game.journal.notify("共享背包暂时无法写入，可再向守林人领取。")
		return
	game.cosmetic_earned.emit(Ridge.HAT)
	flags().hat=true
	game.journal.close_page()
	game._commit()
	game.journal.notify("获得松枝纹斗笠 · 得于断松岭。可在大厅装扮页穿戴。")

func cast_vine() -> bool:
	if not active(): return false
	var origin: Vector3=game.player.position+Vector3.UP
	var target:=Vector3.INF
	var key:=""
	for id: String in ["cart_saved","lowered"]:
		if flags().has(id): continue
		var point:=cart_point() if id=="cart_saved" else Ridge.LADDER
		var tip:=Vector3(point.x,Atlas.height(point)+(1.1 if id=="cart_saved" else 2.65),point.y)
		if origin.distance_to(tip)<=8 and origin.distance_squared_to(tip)<origin.distance_squared_to(target):
			target=tip
			key=id
	if key.is_empty():
		game.journal.notify("八米内没有可牵引的木车或悬梯。")
		return false
	Vfx.flight(game.landscape,origin,target,.17,Color("80db92"),"arc")
	game._impact(target,.85,Color("bedf8e"))
	if key=="cart_saved": game.progress.pine_cart_offset=target.x-Ridge.CART.x
	flags()[key]=true
	game._commit()
	game.journal.notify("青藤缠住了木车。木行可多调一批木料。" if key=="cart_saved" else "旧悬梯已经放下，沿木梯可走上巡林台。")
	return true

func timber_ready() -> bool:
	return game.progress.huawu_stage==Way.Stage.OPEN and Time.get_unix_time_from_system()-game.progress.timber_departure>=Freight.outbound_time()

func works() -> Array[Dictionary]:
	var choices: Array[Dictionary]=[]
	if not timber_ready(): return choices
	if (flags().has("terrace") or flags().has("walkway")) and not flags().has("cart_saved"): return choices
	for id: String in ["terrace","walkway"]:
		if not flags().has(id):
			choices.append({"label":"修客栈观景台" if id=="terrace" else "修河畔花圃栈道","action":build.bind(id)})
	return choices

func build(id: String) -> void:
	if game.frontier_journey.action()!="ledger" or id not in ["terrace","walkway"] or flags().has(id) or works().is_empty(): return
	flags()[id]=true
	game.journal.close_page()
	game._commit()
	var place:="望桥客栈二楼南侧开了露台，可出门望瀑。" if id=="terrace" else "花坞河岸新铺了木栈道，沿路直达绯蓼花圃。"
	game.journal.show_dialogue("木行掌柜",place+("两处木作都已完工。" if flags().has("terrace") and flags().has("walkway") else "守林场的木车送稳后，还能再修一处。"))
