extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Way := Data.Frontier.Huawu
const Streets := preload("res://games/cultivation/cultivation_market_streets.gd")
const Freight := preload("res://games/cultivation/cultivation_timber_freight.gd")
const Fitting := preload("res://games/cultivation/cultivation_wardrobe_preview.gd")
const Ferry := preload("res://games/cultivation/cultivation_ferry_view.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
var game
const RidgeJourney := preload("res://games/cultivation/cultivation_ridge_journey.gd")
const WaterJourney := preload("res://games/cultivation/cultivation_water_journey.gd")
var water: WaterJourney
var ridge: RidgeJourney
const Journal := preload("res://games/cultivation/cultivation_hud.gd")
var journal: Journal:
	get: return game.journal
var p: Progress:
	get: return game.progress
var weather := 0.0
var sailing := false
var ride_time := 0.0
var departure := Vector2.ZERO
var arrival := Vector2.ZERO
var launch: Node3D
var night_sky: Environment
var previous_sky: Environment
var scan_in := 0.0
var watching_bridge := false

func _init(session) -> void:
	game=session
	ridge=RidgeJourney.new(session)
	water=WaterJourney.new(session)

func sync() -> void:
	var view = game.landscape.frontier_view
	if is_instance_valid(view):
		view.sync_bridge(p.huawu_stage==Way.Stage.OPEN)
		view.sync_stock(p.frontier_gathered)
		view.sync_ridge(p.ridge_flags)
		water.sync()

func _near(at: Vector2, r := 3.0) -> bool:
	return not game.in_trial and not sailing and game.ferry_side==0 and game._near(at,r)

func _inside(id: String, upstairs := false) -> bool:
	var room = game.landscape.frontier_view.market_rooms.get(id)
	if not is_instance_valid(room) or not room.is_inside_tree(): return false
	var pos: Vector3 = room.to_local(game.player.global_position)
	return absf(pos.x)<5.38 and absf(pos.z)<3.94 and (pos.y>=3.25 if upstairs else pos.y<2.5)

func arrive_with_freight() -> void:
	if p.huawu_stage==Way.Stage.OPEN and p.timber_departure>0:
		var arrival_time := Time.get_unix_time_from_system()-Freight.outbound_time()-3
		if p.timber_departure>arrival_time:
			p.timber_departure=arrival_time
			game._commit()

func action() -> String:
	var water_action:=water.action()
	if water_action!="": return water_action
	if game.in_trial or sailing or game.ferry_side!=0 or game.party.travel_pending:
		return ""
	var ridge_action:=ridge.action()
	if not ridge_action.is_empty(): return ridge_action
	var here: Vector2 = game._location()
	var region := Data.Frontier.cell_at(here)
	if Data.Frontier.exterior(here):
		var site := Data.Frontier.site(region)
		if site.kind in [2,3] and _near(site.point+Vector2(5.5,3),2.4):
			return "primer"
	match region:
		Vector2i(1,0):
			if _near(Way.NOTICE): return "notice"
			if _near(Way.WEST) or _near(Way.EAST): return "bridge"
			if _near(Way.CART): return "cart"
			if _near(Way.DYE) and _inside("dye"): return "dye"
			if _near(Streets.WINDOWSILL,2) and _inside("inn",true): return "window"
			for i in Way.FLOWERS.size():
				if _near(Way.FLOWERS[i],1.9) and _ripe("flower"+str(i)): return "flower"+str(i)
		Vector2i(3,0):
			if _near(Way.LEDGER) and _inside("ledger"): return "ledger"
		Vector2i(0,2):
			if _near(Way.ANVIL): return "anvil"
			if _near(Way.ORE,2.4) and _ripe("ore"): return "ore"
		Vector2i(0,1):
			if _near(Way.DOCK_A,3.6) or _near(Way.DOCK_B,3.6): return "ferry"
	return ""

func caption(id: String) -> String:
	if water.CAPS.has(id): return water.CAPS[id]
	if id=="forester": return "与守林人交谈"
	if id=="outcrop": return "采集矿脉露头"
	if id=="ridge_ore": return "拾取青纹铁"
	if id.begins_with("flower"): return "采绯蓼花"
	if id=="window": return "合上木窗" if game.landscape.frontier_view.market_rooms.inn.opened else "推窗望花溪桥"
	return {"primer":"观察阵前留影","notice":"读修桥告示","bridge":"装回桥钉" if p.huawu_stage==Way.Stage.REPAIR else "察看花溪桥","cart":"查看运木车","ledger":"询问木行掌柜","dye":"到染坊染衣","anvil":"请炉师淬炼武器","ore":"采青纹铁","ferry":"询问夜渡"}.get(id,"")

func use(id: String) -> void:
	if id.is_empty() or id!=action():
		return
	if water.CAPS.has(id):
		water.use(id)
		return
	match id:
		"forester","ridge_ore","outcrop": ridge.use(id)
		"window":
			var window = game.landscape.frontier_view.market_rooms.inn
			window.toggle_window()
			watching_bridge=window.opened
			if window.opened:
				var aim: Vector2 = Way.CROSSING-game._location()
				game.yaw=atan2(-aim.x,-aim.y)
				game.pitch=.12
				journal.notify("窗外是花溪桥。按 F 合窗，或后退离开窗台。")
		"primer":
			var site:=Data.Frontier.site(Data.Frontier.cell_at(game._location()))
			var text:=str(Data.Realms.SITES[site.skin].summary)
			if int(site.kind)==3:
				text+="\n第一道术式亮过之后，第二道会重新定向。"+str(Data.Realms.SITES[Way.extra_rite(site.skin)].summary)
			journal.show_dialogue("阵前留影",text)
		"notice":
			if p.huawu_stage==Way.Stage.OFFER:
				journal.show_dialogue("木匠 · 阿栖","东溪断了桥，送木头的人也没回来。认准白布路桩，沿溪往南找青石浅滩。",[{"label":"接下《花溪修桥》","action":_accept}])
			else:
				journal.show_dialogue("木匠 · 阿栖",Way.DIRECTIONS[p.huawu_stage])
		"bridge":
			if p.huawu_stage==Way.Stage.REPAIR and p.count("bridge_nails")>0:
				p.adjust("bridge_nails",-1)
				p.huawu_tracked=false
				p.timber_departure=Time.get_unix_time_from_system()
				game._add_travel_reward(32,42)
				_step(Way.Stage.OPEN,"桥钉已稳，木车重新过溪。获得 32 灵石、42 修为。")
			else:
				journal.show_dialogue("花溪桥",Way.DIRECTIONS[Way.Stage.OPEN] if p.huawu_stage==Way.Stage.OPEN else "两头桥板还在，桥心已经塌入东溪。顺着白布往南，可从青石浅滩绕行。")
		"cart":
			if p.huawu_stage==Way.Stage.CART:
				_step(Way.Stage.LEDGER,"轮毂下压着星渡木行的货签。从星渡西门沿石板街走，木行檐下挂着四块木料样板。")
			else:
				journal.show_dialogue("运木车","木料捆上留着星渡木行的印记。")
		"ledger":
			if p.huawu_stage==Way.Stage.LEDGER:
				_step(Way.Stage.NAILS,"货单记着桥钉落在古城西边的松烟秘窟。击败守窟兽，带铁钉回东溪。")
			elif p.huawu_stage==Way.Stage.OPEN:
				var age:=Time.get_unix_time_from_system()-p.timber_departure
				var words := "你修的桥通了！木料已经码进棚里，这一批足够换掉南巷的旧梁。"
				if age<Freight.outbound_time(): words="花溪桥通了，车夫已启程。给他留着东边棚下的卸货位。"
				elif age<Freight.outbound_time()+Freight.STOP: words="木车刚进城！你听，伙计正在棚边卸木。"
				if ridge.timber_ready():
					words+="\n西门外双峰之间是断松岭。守林人留下三道斧痕，引人去伐木场。"
					if (p.ridge_flags.has("terrace") or p.ridge_flags.has("walkway")) and not p.ridge_flags.has("cart_saved"): words+="第二批木料还在山里，去帮守林人收住木车吧。"
				journal.show_dialogue("木行掌柜",words,ridge.works())
			else:
				journal.show_dialogue("木行掌柜","我们给花坞送木。望舒山城出青纹铁，望舒水镇雨歇后开夜船。")
		"dye": open_dye_shop()
		"anvil":
			var weapon := p.herb_reward_weapon()
			var cost := Data.Equipment.upgrade_cost(p.weapon_upgrades.get(weapon,0))
			if weapon.is_empty() or cost<=0:
				journal.show_dialogue("山城炉师","带一件还能淬炼的武器来。炉边东南的蓝纹石就是本地铁脉。")
			else:
				var choices: Array[Dictionary] = []
				if p.count(Way.METAL)>=cost:
					choices.append({"label":"淬炼 "+str(Data.Equipment.weapon(weapon).name),"action":_forge.bind(weapon)})
				journal.show_dialogue("山城炉师","%s可再淬一阶，需要 %d 份青纹铁，现有 %d 份。铁脉在炉边东南坡。"%[Data.Equipment.weapon(weapon).name,cost,p.count(Way.METAL)],choices)
		"ferry":
			if weather < 18.0:
				journal.show_dialogue("望舒渡娘","雨打水面，暂且收桨。檐下歇一会儿，等灯亮就能过湖。",[{"label":"在檐下等雨歇","action":_wait_at_dock}])
			else:
				journal.show_dialogue("望舒渡娘","雨已歇，两岸的灯都亮了。船只往返这片湖。",[{"label":"乘夜船过湖","action":_board}])
		_:
			if id=="ore" or id.begins_with("flower"):
				p.frontier_gathered[id]=int(Time.get_unix_time_from_system())+90
				var item := Way.METAL if id=="ore" else Way.PETAL
				var count := 3 if id=="ore" else 1
				p.adjust(item,count)
				game._commit()
				journal.notify("获得%s × %d"%[Data.ITEMS[item][0],count])

func _ripe(id: String) -> bool:
	return int(p.frontier_gathered.get(id,0))<=int(Time.get_unix_time_from_system())

func open_dye_shop() -> void:
	if action() not in ["dye","dye_water"]: return
	if p.count(Way.ROBE)>0:
		journal.open_page("wardrobe")
	elif p.count(Way.PETAL)>=3:
		journal.show_dialogue("绯蓼染坊","三束鲜花可以染一件绯霞袍。",[{"label":"试穿绯霞袍","action":_try_robe},{"label":"用三束花染袍","action":_dye}])
	else:
		journal.show_dialogue("绯蓼染坊","把三束绯蓼花带回来，我给你染一件绯霞交领袍。已采 %d / 3。"%p.count(Way.PETAL),[{"label":"试穿绯霞袍","action":_try_robe}])

func _try_robe() -> void:
	if action() not in ["dye","dye_water"]: return
	journal.show_dialogue("绯蓼染坊","绯霞交领袍 · 拖动人物可转身",[{"label":"返回染缸","action":open_dye_shop}])
	journal.modal_extent = Vector2(724,525)
	var fitting := Fitting.new()
	fitting.custom_minimum_size.y=225
	journal.page_content.add_child(fitting)
	journal.page_content.move_child(fitting,1)
	var outfit:=p.wardrobe_outfit().duplicate()
	outfit.robe=Way.ROBE
	fitting.present(game.character_data,outfit,"",[])

func _accept() -> void:
	if action()=="notice" and p.huawu_stage==Way.Stage.OFFER:
		p.huawu_tracked=true
		_step(Way.Stage.CART,Way.DIRECTIONS[Way.Stage.CART])

func _step(stage: int, words: String) -> void:
	p.huawu_stage=stage
	journal.close_page()
	game._commit()
	journal.show_dialogue("花溪修桥",words)

func cleared(realm: String) -> bool:
	if realm!=Way.CAVE or p.huawu_stage!=Way.Stage.NAILS:
		return false
	p.huawu_stage=Way.Stage.REPAIR
	p.adjust("bridge_nails",1)
	return true

func _dye() -> void:
	if action() not in ["dye","dye_water"] or p.count(Way.PETAL)<3 or p.count(Way.ROBE)>0:
		return
	p.adjust(Way.PETAL,-3)
	p.adjust(Way.ROBE,1)
	journal.close_page()
	var outfit := p.wardrobe_outfit()
	outfit.robe=Way.ROBE
	game._apply_wardrobe(outfit,"花坞绯霞袍已染成，已穿戴")

func _forge(weapon: String) -> void:
	if action()=="anvil" and not game._weapon_preparation_locked() and p.forge_weapon(weapon,Way.METAL):
		journal.close_page()
		game._commit()
		journal.notify("%s已淬炼至 +%d"%[Data.Equipment.weapon(weapon).name,p.weapon_upgrades[weapon]])

func on_route() -> bool:
	if game.in_trial:
		return game.active_realm==Way.CAVE
	var cell:=Data.Frontier.cell_at(game._location())
	return cell.y==0 and cell.x in [1,2,3]

func toggle_tracking() -> void:
	if p.huawu_stage in range(Way.Stage.CART,Way.Stage.OPEN):
		p.huawu_tracked=not p.huawu_tracked
		game._commit()

func _wait_at_dock() -> void:
	if action()!="ferry": return
	weather=19
	_weather_effects(true)
	use("ferry")

func _moorings(visible: bool) -> void:
	for boat in game.landscape.frontier_view.night_boats.values():
		if is_instance_valid(boat):
			boat.visible=visible

func _board() -> void:
	if action()!="ferry" or weather<18: return
	departure=Way.DOCK_A if _near(Way.DOCK_A,3.6) else Way.DOCK_B
	arrival=Way.DOCK_B if departure==Way.DOCK_A else Way.DOCK_A
	journal.close_page()
	game._stop_control_motion()
	game._save_journey()
	sailing=true
	_moorings(false)
	ride_time=0.0
	launch=Node3D.new()
	game.landscape.add_child(launch)
	Ferry._build_boat(launch,Ferry._paint("684e40"),Ferry._paint("aa8665"),Ferry._paint("bd9766"),Ferry._paint("ffd391",true))
	launch.get_node("Boat/Wake").show()
	game.sounds.play_cue("discover")

func end_ride() -> void:
	if sailing:
		_moorings(true)
	sailing=false
	if is_instance_valid(launch):
		launch.queue_free()
		launch=null

func tick(delta: float) -> bool:
	water.tick()
	ridge.tick(delta)
	if game.in_trial:
		_weather_effects(false)
		return false
	var here: Vector2=game._location()
	if p.huawu_stage==Way.Stage.OPEN:
		game.landscape.frontier_view.freight_tick(Time.get_unix_time_from_system()-p.timber_departure,here,delta)
	var by_lake := here.distance_squared_to(Way.LAKE)<68*68
	if by_lake:
		weather=fmod(weather+delta,60.0) if not sailing else maxf(weather,19)
	_weather_effects(by_lake)
	if sailing:
		ride_time+=delta
		var ratio:=clampf(ride_time/5.8,0,1)
		var axis:=departure.direction_to(arrival)
		var at: Vector2=(departure+axis*10.0).lerp(arrival-axis*10.0,smoothstep(0,1,ratio))
		launch.position=Vector3(at.x,Data.Journey.WATER_Y+0.04*sin(ride_time*2.5),at.y)
		launch.rotation.y=atan2(axis.x,axis.y)
		game.player.position=launch.position+Vector3.UP*Ferry.BOAT_DECK_HEIGHT
		game.player.velocity=Vector3.ZERO
		game.character.animate(delta)
		game._update_camera(delta)
		if ratio>=1:
			end_ride()
			game._ground_teleport(arrival,game.yaw)
			game._commit()
		return true
	scan_in-=delta
	if scan_in<=0:
		scan_in=.33
		_scan_danger(here)
	return false

func _weather_effects(by_lake: bool) -> void:
	var bank = game.landscape.frontier_view.rain_bank
	if is_instance_valid(bank) and bank.rain!=null:
		bank.rain.emitting=by_lake and weather<18
	if by_lake and night_sky==null:
		var original: Environment=game.camera.environment
		if original==null: original=game.landscape.get_world_3d().environment
		if original!=null:
			previous_sky=game.camera.environment
			night_sky=original.duplicate()
			night_sky.adjustment_enabled=true
			game.camera.environment=night_sky
	if by_lake and night_sky!=null:
		night_sky.adjustment_brightness=0.64 if weather<18 else 0.44
		night_sky.fog_light_color=Color("7a8e9d") if weather<18 else Color("586f94")
	elif not by_lake and night_sky!=null:
		game.camera.environment=previous_sky
		night_sky=null

func _scan_danger(here: Vector2) -> void:
	var rank := p.rank_index()+1
	var nearest := {}
	var best := INF
	for offset: Vector2 in [Vector2.ZERO,Vector2(-26,0),Vector2(26,0),Vector2(0,-26),Vector2(0,26)]:
		if not Data.Frontier.exterior(here+offset): continue
		var cell:=Data.Frontier.cell_at(here+offset)
		var region:=Data.Frontier.site(cell)
		if region.level<=rank or p.danger_seen.has(region.id): continue
		var start:=Data.Frontier.BOUNDS.position+Vector2(cell)*Data.Frontier.CELL
		var gap:=here.distance_squared_to(here.clamp(start,start+Data.Frontier.CELL))
		if gap<best:
			nearest=region
			best=gap
	if not nearest.is_empty():
		p.danger_seen[nearest.id]=true
		journal.notify("前方%s　此地 Lv.%d · 你 Lv.%d"%[nearest.title,nearest.level,rank])
		game._save_journey()
