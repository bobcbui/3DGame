extends RefCounted

const Book := preload("res://games/cultivation/cultivation_revival_book.gd")
const View := preload("res://games/cultivation/cultivation_revival_view.gd")
const Road := View.Road
const Vfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
var game
var view: View
var book: Book:
	get: return game.progress.revival
const PATROL_COOLDOWN := 600
const WATCH_TRAIL := Rect2(-99,-254,18,10)
var defending := false
var incursion := false
var crossed_trail := false
var round_index := 0
var integrity := 0
var remaining := 0
var next_spawn := 0.0
var pulse_wait := 0.0
var cooldowns := {}
var beasts: Array[Dictionary] = []

func _init(session) -> void:
	game = session

func sync() -> void:
	if not is_instance_valid(view):
		view = View.new()
		view.name = "SectRevival"
		game.landscape.add_child(view)
	view.sync(book)
	game.opening.sync()

func overworld() -> bool:
	return not game.in_trial and game.ferry_side==0 and not game.frontier_journey.sailing and not game.party.travel_pending

func action() -> String:
	if not overworld(): return ""
	var here: Vector2 = game._location()
	if not Sect.GROUNDS.grow(3).has_point(here):
		if book.sworn:
			for id: String in Book.DISCIPLES:
				if id not in book.disciples and here.distance_squared_to(Book.DISCIPLES[id].point)<4: return id
		return ""
	if here.distance_to(Book.BOARD)<2: return "board"
	if not book.sworn: return ""
	# Close northern fittings share a terrace. Select the nearest usable object.
	var nearest := ""
	var distance := 1.95*1.95
	for id: String in Book.BUILDINGS:
		var d:=here.distance_squared_to(Book.threshold(id))
		if d<distance:
			nearest=id
			distance=d
	for id: String in book.disciples:
		if game.progress.opening.active and game.progress.opening.follower==id: continue
		var post: Vector2=game.progress.opening.senior_point(id) if game.progress.opening.active else Book.DISCIPLES[id].home
		var d:=here.distance_squared_to(post)
		if d<distance:
			nearest=id
			distance=d
	for id: String in Book.PADS:
		var d:=here.distance_squared_to(Book.PADS[id])
		if d<distance:
			nearest=id
			distance=d
	if here.distance_squared_to(Book.CORE)<distance: return "core"
	return nearest

func caption(id: String) -> String:
	if Book.DISCIPLES.has(id): return "与"+str(Book.DISCIPLES[id].title)+"交谈"
	if Book.BUILDINGS.has(id): return "查看"+str(Book.BUILDINGS[id].title)
	if Book.PADS.has(id): return "布置"+str(Book.PAD_NAMES[id])
	if id=="board": return "翻开宗谱"
	return ("催动阵眼" if pulse_wait<=0 else "阵眼回气 %d 秒"%ceili(pulse_wait)) if defending else "查看护山阵眼"

func choice(label: String, verb: String, at: String, value := "") -> Dictionary:
	return {"label":label,"action":apply.bind(verb,at,value)}

func show(id: String) -> void:
	if id != action(): return
	var options: Array[Dictionary] = []
	var title := ""
	var body := ""
	if id=="board":
		title="萝莉宗 · 宗谱碑"
		body="你是萝莉宗第108代弟子。前人留下这片旧院，也留下了三个空着的名字。把屋子修起来，去山下请人上山，再点亮北界的阵眼。"
		if not book.sworn: options.append(choice("立愿中兴宗门","swear",id))
		else: body=book.summary_text()+"\n"+str(book.next_step().text)
	elif Book.BUILDINGS.has(id):
		var site: Dictionary=Book.BUILDINGS[id]
		title=site.title
		if id in book.repaired: body=site.use
		elif id not in book.cleared:
			body=site.ruin
			options.append(choice("清理废墟，回收旧料","clear",id))
		else:
			body="旧料已理齐。复建还需"+str(site.part)+"。"
			if site.need=="" or site.need in book.disciples: options.append(choice("动工修复","repair",id))
			else: body+="\n"+str(book.invitation(site.need).text)
	elif Book.DISCIPLES.has(id):
		var person: Dictionary=Book.DISCIPLES[id]
		title="%s · %s"%[person.role,person.title]
		body=person.words
		if id in book.disciples:
			body={"yu":"炉架已经校好。三座阵位都可装上飞星灯，拆换时灯芯也能回收。","lan":"守元阵能多拦下两头兽影。聚灵阵让设备攻得更远、更重；两阵都可在阵眼催动一次灵潮。","ning":"兽影从北边三条石径过来。把鸣雷盏放在交汇处，一道雷可以击退好几头。"}[id]
		elif person.requires in book.repaired: options.append(choice("邀请入宗","enlist",id))
		else: body+="\n先修复"+str(Book.BUILDINGS[person.requires].title)+"，再来相邀。"
	elif Book.PADS.has(id):
		title=Book.PAD_NAMES[id]
		var current: String=book.devices.get(id,"")
		body="现设"+str(Book.DEVICES[current].title)+"。" if current!="" else "这块阵石还空着。"
		if not defending:
			for item: String in Book.DEVICES:
				if book.available(item) and item!=current:
					options.append(choice(Book.DEVICES[item].title,"equip",id,item))
			if book.available("star"): body+="\n飞星连发，霜铃减速，鸣雷能击中相邻的兽影。设备可在试阵间隙免费更换。"
			else: body+="修好百工坊，凤榆就能为这里备灯。"
		else: body+="等本轮试阵结束即可更换。"
	elif id=="core":
		if defending:
			pulse()
			return
		title="北界 · 护山阵眼"
		body="守元阵加固结界，聚灵阵增强设备威力与射程。试阵在北界外进行，靠近阵眼按 F 可催动灵潮。"
		if book.can_form():
			for form: String in Book.MODES:
				if form!=book.mode: options.append(choice(Book.MODES[form],"form",id,form))
			if book.mode!="": body+="\n当前："+str(Book.MODES[book.mode])+"。"
			if book.victories==3:
				options.append(choice("暂停巡防" if book.on_watch else "开启北界巡防","duty",id))
				body+="\n沿阵线北侧石径巡查会引出山兽，击退可获巡防赏。两次警讯至少相隔十分钟。"
			if book.ready_for_wave(): options.append(choice("试阵 · "+str(Book.WAVES[mini(book.victories,2)]),"start",id))
			else: body+="\n请招齐三位弟子，点亮大阵并布满三座阵位。"
		else: body+="\n先请阵师闻岚入宗，修好观阵楼。"
	else: return
	var more: String=game.opening.enrich(id,options)
	if not more.is_empty(): body+="\n"+more
	game.journal.show_dialogue(title,body,options)

func toggle_tracking() -> void:
	if not book.sworn: return
	book.tracked=not book.tracked
	game._commit()

func swear_at_host() -> void:
	if overworld() and game._near(Sect.RECEPTION): swear()

func swear() -> void:
	if book.sworn: return
	book.sworn=true
	book.tracked=true
	game._commit()
	game.journal.show_dialogue("第108代弟子 · 中兴宗门","宗谱上落下了你的名字。先去西边营建坪，从同门舍的旧木梁开始。按 L 打开主线可标出下一处目的地。")

func apply(verb: String,at: String,value := "") -> void:
	if action()!=at: return
	var last: Vector2=book.next_step().point
	var changed:=false
	var note:=""
	match verb:
		"swear":
			if at=="board": swear()
			return
		"clear":
			changed=book.salvage(at)
			note="旧料已归堆。"
		"repair":
			changed=book.repair(at)
			note="已修复"+str(Book.BUILDINGS[at].title)+"。"
		"enlist":
			changed=book.enlist(at)
			note=str(Book.DISCIPLES[at].title)+"已入宗，正在营建坪等你。"
		"form":
			changed=at=="core" and not defending and book.set_formation(value)
			note="已启用"+str(Book.MODES.get(value,""))+"。"
		"equip":
			changed=not defending and book.equip(at,value)
			note="阵位布置完成。"
		"duty":
			if at=="core" and book.victories==3 and not defending:
				book.on_watch=not book.on_watch
				changed=true
				note="已开启北界巡防。" if book.on_watch else "已暂停巡防。"
		"start":
			if at=="core": start_wave()
			return
	if not changed: return
	advance_marker(last)
	game._commit()
	game.journal.close_page()
	game.sounds.play_cue("mark")
	game.journal.notify(note)

func advance_marker(previous: Vector2) -> void:
	if game.progress.marker_position().is_equal_approx(previous):
		var point: Vector2=book.next_step().point
		game.progress.set_travel_marker("",point,game.journal.point_layer(point))

func start_wave() -> void:
	if defending or not book.ready_for_wave() or action()!="core": return
	begin_defense(false)

func begin_defense(on_trail: bool) -> void:
	if game.progress.opening.active: game.opening.start_report()
	incursion=on_trail
	round_index=mini(book.victories,2)
	integrity=5 if book.mode=="shelter" else 3
	remaining=4+round_index*2
	next_spawn=0
	pulse_wait=0
	cooldowns.clear()
	defending=true
	game.journal.close_page()
	game.journal.notify("北界兽潮！回阵眼按 F 催动灵潮。" if incursion else "北界试阵已启。守住阵线，按 F 催动阵眼。")

func status() -> String:
	return "结界 %d　余兽 %d　灵潮%s"%[integrity,remaining+beasts.size(),"就绪" if pulse_wait<=0 else " %d 秒"%ceili(pulse_wait)]

func spawn_beast() -> void:
	var sequence:=4+round_index*2-remaining
	var lane: int=[0,2,1][sequence%3]
	var speed:=1.35+.10*round_index
	if game.progress.opening.active:
		lane=game.progress.opening.lane(sequence)
		if game.opening.lanes.size()==3: game.opening.lanes[lane].sent+=1
		if game.progress.opening.evidence_lane()==0: speed*=1.20
	var side: float=lane-1
	var start:=Book.BOUNDARY+Vector2(side*6.2,-14.0)
	var end:=Book.BOUNDARY+Vector2(side*2.8,0)
	var model:=Road.build_wolf(view)
	if incursion: model.scale=Vector3.ONE*1.16
	model.position=view.foot(start)
	model.rotation.y=atan2(end.x-start.x,end.y-start.y)
	beasts.append({"model":model,"start":start,"end":end,"t":0.0,"hp":7.0+round_index*2+(2.0 if incursion else 0.0),"slow":0.0,"speed":speed,"lane":lane})
	remaining-=1

func tick(delta: float) -> void:
	if not defending:
		if book.on_watch and overworld():
			var within := WATCH_TRAIL.has_point(game._location())
			if within and not crossed_trail and game.journal.active_page.is_empty():
				var now := int(Time.get_unix_time_from_system())
				if now-book.last_alarm>=PATROL_COOLDOWN:
					book.last_alarm=now
					begin_defense(true)
					game._commit()
			crossed_trail=within
		else:
			crossed_trail=false
		return
	if not overworld() or game._location().distance_squared_to(Book.CORE)>42*42:
		finish(false,"已离开北界，本轮试阵中止。")
		return
	if not game.journal.active_page.is_empty(): return
	pulse_wait=maxf(0,pulse_wait-delta)
	next_spawn-=delta
	if remaining>0 and next_spawn<=0:
		spawn_beast()
		next_spawn=1.85-round_index*.15
		if game.progress.opening.active and game.progress.opening.evidence_lane()==1: next_spawn=.53 if remaining%3!=0 else 2.35
	for enemy: Dictionary in beasts.duplicate():
		enemy.slow=maxf(0,enemy.slow-delta)
		var speed: float=enemy.speed*(.46 if enemy.slow>0 else 1.0)
		enemy.t+=delta*speed/enemy.start.distance_to(enemy.end)
		var model: Node3D=enemy.model
		model.position=view.foot(enemy.start.lerp(enemy.end,minf(1,enemy.t)))
		Road.pose_wolf(model,delta,speed)
		if enemy.t>=1:
			integrity-=1
			if game.opening.lanes.size()==3: game.opening.lanes[enemy.lane].leaked+=1
			Vfx.impact(view,model.position+Vector3.UP,.8,Color("a1e9dd"))
			remove(enemy)
	if integrity<=0:
		finish(false,"结界灵光已散，可调整阵位后重试。")
		return
	for pad: String in book.devices:
		cooldowns[pad]=maxf(0,float(cooldowns.get(pad,0))-delta)
		if cooldowns[pad]<=0: fire(pad,book.devices[pad])
	if remaining==0 and beasts.is_empty(): finish(true,"北界守住了。")

func fire(pad: String,item: String) -> void:
	var spec: Dictionary=Book.DEVICES[item]
	var reach: float=spec.radius+(2.8 if book.mode=="surge" else 0.0)
	var target: Dictionary={}
	for enemy: Dictionary in beasts:
		var here: Vector2=enemy.start.lerp(enemy.end,enemy.t)
		if here.distance_squared_to(Book.PADS[pad])>reach*reach: continue
		if target.is_empty() or enemy.t>target.t: target=enemy
	if target.is_empty(): return
	cooldowns[pad]=spec.period
	var at: Vector3=target.model.position+Vector3.UP*.65
	Vfx.flight(view,view.pads[pad].position+Vector3.UP*1.6,at,.09,spec.color,"lightning" if item=="thunder" else "arc")
	var damage: float=spec.damage*(1.24 if book.mode=="surge" else 1.0)
	if item=="frost": target.slow=2.3
	if item=="thunder":
		Vfx.impact(view,at,2.2,spec.color)
		for enemy: Dictionary in beasts.duplicate():
			if enemy.model.position.distance_squared_to(target.model.position)<4.5*4.5: hurt(enemy,damage)
	else: hurt(target,damage)

func pulse() -> void:
	if pulse_wait>0: return
	pulse_wait=5.5
	Vfx.impact(view,view.ward.position+Vector3.UP,5.0,Color("9ceee0"))
	for enemy: Dictionary in beasts.duplicate():
		var at: Vector3=enemy.model.position+Vector3.UP*.65
		Vfx.flight(view,view.altar.position+Vector3.UP,at,.13,Color("adebc3"),"arc")
		hurt(enemy,3.0)

func hurt(enemy: Dictionary,amount: float) -> void:
	enemy.hp-=amount
	if enemy.hp<=0:
		if game.opening.lanes.size()==3: game.opening.lanes[enemy.lane].stopped+=1
		Vfx.impact(view,enemy.model.position+Vector3.UP*.55,.62,Color("c4c8ef"))
		remove(enemy)

func remove(enemy: Dictionary) -> void:
	beasts.erase(enemy)
	enemy.model.queue_free()

func finish(won: bool,words: String) -> void:
	var interrupted:=not won and integrity>0
	game.opening.report_end(won,interrupted)
	defending=false
	for enemy: Dictionary in beasts: enemy.model.queue_free()
	beasts.clear()
	remaining=0
	if won and incursion:
		book.repelled+=1
		game.progress.spirit_stones+=6
		words+=" 巡防赏灵石 ×6。"
		game._commit()
	elif won and book.victories==round_index:
		book.victories+=1
		var stones: int=(round_index+1)*12
		game.progress.spirit_stones+=stones
		game.progress.xp+=stones
		words+=" 首通获得灵石与修为各%d。"%stones
		if book.victories==3:
			book.tracked=false
			words+="「中兴宗门」已达成。"
		game._commit()
	if game.progress.opening.active and not interrupted: game._save_journey()
	incursion=false
	game.journal.notify(words)
