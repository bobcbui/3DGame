extends RefCounted

const Book := preload("res://games/cultivation/cultivation_opening_book.gd")
const View := preload("res://games/cultivation/cultivation_opening_view.gd")
const Vfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const Estates := preload("res://games/cultivation/cultivation_revival_book.gd")
var game
var view: View
var book: Book:
	get: return game.progress.opening
var photo_busy := false
var crossing := 0
var trail := PackedVector3Array()
var last_position := Vector3.INF
var lanes: Array[Dictionary]=[]
var pending_lift := false

func _init(session) -> void: game=session

func sync() -> void:
	if not book.active: return
	if not is_instance_valid(view):
		view=View.new()
		view.name="OpeningTheGates"
		game.landscape.add_child(view)
		view.build(game)
	game.landscape.opening_bridge_open=book.lifted
	view.sync(book,pending_lift)
	pending_lift=false
	if not photo_busy: position_residents()

func actor(id: String) -> Node3D:
	return game.revival.view.people.get(id) if Book.JOBS.has(id) else view.candidates.get(id)

func return_to_post(id: String) -> void:
	var person:=actor(id)
	if not is_instance_valid(person): return
	var point:=book.senior_point(id) if Book.JOBS.has(id) else book.novice_point(id)
	var anchor:=person.get_parent() as Node3D
	anchor.position=view.foot(point)
	person.rotation.y=.4
	person.set_meta("walking",false)

func position_residents() -> void:
	for id: String in Book.JOBS:
		if id!=book.follower: return_to_post(id)
	for id: String in book.invited:
		if id!=book.follower and book.rite!=Book.Rite.TOUR: return_to_post(id)

func followers() -> Array[String]:
	var ids: Array[String]=[]
	if not book.follower.is_empty(): ids.append(book.follower)
	if book.rite==Book.Rite.TOUR:
		for id: String in book.invited:
			if id not in ids: ids.append(id)
	return ids

func tick(delta: float) -> void:
	if not book.active or not is_instance_valid(view) or photo_busy: return
	if not game.revival.overworld():
		trail.clear()
		last_position=Vector3.INF
		return
	if not game.journal.active_page.is_empty(): return
	var dusk:=book.evening()
	book.clock+=delta
	if book.clock>=Book.DAY_SECONDS:
		book.clock=fmod(book.clock,Book.DAY_SECONDS)
		book.day+=1
		game._commit()
	elif dusk!=book.evening(): game._commit()
	if not book.lifted and game._near(Book.BRIDGE_A,9): view.knot.target(book.timber and game.frontier_journey.water.aimed(view.knot))
	var group:=followers()
	if group.is_empty(): return
	var pos: Vector3=game.player.position
	if not last_position.is_finite() or pos.distance_squared_to(last_position)>100:
		trail.clear()
		crossing=0
	if trail.is_empty() or pos.distance_squared_to(trail[-1])>.09:
		trail.append(pos)
		if trail.size()>42: trail.remove_at(0)
	last_position=pos
	for i in group.size():
		var person:=actor(group[i])
		if not is_instance_valid(person): continue
		var root:=person.get_parent() as Node3D
		var target:=trail[maxi(0,trail.size()-6-i*4)]
		if trail.size()<3: target=trail[0]+Vector3(1.25,0,.65+i*.6)
		var flat:=Vector2(target.x,target.z)
		# Follow the traversed layer even when a deck and a valley share coordinates.
		target.y=game.landscape.road_height_at(flat.x,flat.y,target.y)
		if on_bridge(flat) and book.lifted: target.y=deck_height(flat)
		if game._swimming: target.y=maxf(target.y,pos.y)
		var diff:=target-root.position
		var speed:=0.0
		if diff.length_squared()>400:
			root.position=target
		elif diff.length_squared()>.025:
			var next:=root.position.move_toward(target,delta*(6.5 if diff.length()<4 else 11.0))
			speed=root.position.distance_to(next)/maxf(.001,delta)
			root.position=next
			if Vector2(diff.x,diff.z).length_squared()>.01: person.rotation.y=atan2(diff.x,diff.z)
		person.set_meta("walking",true)
		person.animate(delta,speed)
	update_crossing()

func on_bridge(p: Vector2) -> bool:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p,Book.BRIDGE_A,Book.BRIDGE_B))<1.4

func deck_height(p: Vector2) -> float:
	var a:=view.bridge_end(false)
	var b:=view.bridge_end(true)
	var along:=(p-Book.BRIDGE_A).dot(Book.BRIDGE_A.direction_to(Book.BRIDGE_B))/Book.BRIDGE_A.distance_to(Book.BRIDGE_B)
	return lerpf(a.y,b.y,clampf(along,0,1))

func update_crossing() -> void:
	if book.inspected or not book.lifted or book.follower!="yu": return
	var p: Vector2=game._location()
	if p.distance_to(Book.BRIDGE_A)<1.35: crossing=1
	if not on_bridge(p) or absf(game.player.position.y-deck_height(p))>1.15:
		crossing=0
		return
	if crossing==1 and p.distance_to(Book.BRIDGE_A.lerp(Book.BRIDGE_B,.5))<1.2: crossing=2

func action() -> String:
	if not book.active or not game.revival.overworld(): return ""
	var p: Vector2=game._location()
	if p.distance_to(Book.BELL)<1.85: return "ceremony"
	if not book.timber and p.distance_to(Book.TIMBER)<2: return "timber"
	if p.distance_to(Book.BRIDGE_A)<1.8: return "socket"
	if book.lifted and p.distance_to(Book.BRIDGE_B)<1.55: return "inspection"
	for i in Book.TRACKS.size():
		if book.visible_evidence(i) and p.distance_to(Book.TRACKS[i])<1.7: return "evidence"
	for id: String in Book.NOVICES:
		if book.rite in [Book.Rite.TOUR,Book.Rite.TEACH]: continue
		if id!=book.follower and p.distance_to(book.novice_point(id))<1.85: return id
	if book.follower=="he" and book.rite==Book.Rite.COMPLETE and book.clinic_day() and p.distance_to(Book.CLINIC)<2: return "he"
	for id: String in Book.FINDS:
		if (book.follower==id or id in book.finds) and p.distance_to(Book.FINDS[id].point)<1.85: return "find_"+id
	return ""

func caption(id: String) -> String:
	if Book.NOVICES.has(id): return "与"+str(Book.NOVICES[id].name)+"交谈"
	if id.begins_with("find_"): return Book.FINDS[id.trim_prefix("find_")].name
	return {"ceremony":"查看开山钟","timber":"辨认花坞木料","socket":"查看悬梁桥座","inspection":"验收北麓栈道","evidence":"察看足迹与折枝"}.get(id,"")

func option(label: String,site: String,verb: String,id := "") -> Dictionary:
	return {"label":label,"action":use.bind(site,verb,id)}

func enrich(site: String,options: Array[Dictionary]) -> String:
	if site=="board" and not book.active:
		if game.progress.revival.victories==3: options.append(option("筹办首届开山礼",site,"begin"))
		return ""
	if not book.active: return ""
	if site=="board":
		return "开山宗谱　"+(book.roster() if not book.invited.is_empty() else "尚未落名")+"。"+("亲传："+str(Book.NOVICES[book.pupil].name)+" · "+str(Book.LESSONS[book.lesson]) if book.rite==Book.Rite.COMPLETE else str(book.next_step().text))
	if Book.JOBS.has(site):
		options.append(option("邀约同行",site,"follow",site))
		match site:
			"yu": options.append(option("查看栈道修缮图",site,"plan"))
			"lan": options.append(option("开始校阵",site,"drill"))
			"ning":
				if book.evening(): options.append(option("领取巡山信",site,"forecast"))
				else: return "宁霁正在同门舍整理昨夜的巡记。傍晚会到北界交信。"
	if site=="hall":
		options.append(option("歇到傍晚",site,"dusk"))
		options.append(option("休息到次日清晨",site,"rest"))
		if book.rite==Book.Rite.COMPLETE and "he" in book.invited: options.append(option("赴下旬义诊日",site,"clinic_day"))
	if site=="tower" and not book.last_report.is_empty(): options.append(option("翻阅守山录",site,"review"))
	if book.rite==Book.Rite.TOUR and Book.ROOMS.has(site) and site not in book.visits: options.append(option("带新弟子认门",site,"visit"))
	return ""

func show(id: String) -> void:
	if id!=action(): return
	var title:=caption(id)
	var body:=""
	var opts: Array[Dictionary]=[]
	if Book.NOVICES.has(id):
		var row: Dictionary=Book.NOVICES[id]
		title=row.name+" · "+row.role
		if book.rite==Book.Rite.PREPARE:
			if id not in book.met:
				book.met.append(id)
				game._commit()
			body=row.wish
			if id in book.invited:
				body+="\n已订约："+str(row.duty)+"。"
				opts.append(option("商量暂缓入门",id,"defer"))
			else:
				opts.append(option(row.promise,id,"invite"))
				opts.append(option("容我再想想",id,"defer"))
		elif id not in book.invited:
			body="听说山上的开山钟响了。我这回留在这里，往后路过，记得来坐坐。"
		else:
			body="宗谱已录。入门所约："+str(row.duty)+"。"
			opts.append(option("邀约同行",id,"follow",id))
			if id=="he" and book.clinic_day() and game._near(Book.CLINIC,2):
				body+="今天渡口开诊，可以带另一位新弟子来帮忙。"
				if book.clinic_done!=book.day: opts.append(option("一起照料渡客",id,"clinic"))
			if id==book.pupil: opts.append(option("演示"+str(Book.LESSONS[book.lesson]),id,"demonstrate"))
	elif id=="timber":
		body="两堆木料都够长。一堆年轮密实，敲起来清脆；另一堆外皮完好，断面却有水渍。"
		opts.append(option("选年轮密实的杉料",id,"timber"))
		opts.append(option("检查有水渍的断面",id,"rotten"))
	elif id=="socket" or id=="inspection":
		title="北麓旧栈道"
		body="桥槽下挂着旧梁，藤结还系在梁上。"+("木料已齐，站在南端施展引藤诀。" if book.timber else "先到鹤栖花坞辨认合用的杉料。")
		if book.lifted: body="从南端起步，与凤榆一起过桥，在北端检查桥榫。"
		if book.inspected: body="新旧两道木纹都留在横梁上。这条道已向山门和巡山人开放。"
		if id=="inspection" and not book.inspected: opts.append(option("与凤榆检查桥榫",id,"inspect"))
	elif id=="evidence":
		body=Book.SIGNS[book.evidence_lane()] if book.forecast_read or book.follower=="ning" else "痕迹很新。宁霁的巡山信会说明该看哪一段。"
		if book.forecast_read or book.follower=="ning": opts.append(option("拓下兽踪",id,"scout"))
	elif id.begins_with("find_"):
		var who:=id.trim_prefix("find_")
		body=Book.FINDS[who].desc if who in book.finds else "同行的"+str(Estates.DISCIPLES[who].title)+"停下来，指向了这里。"
		if who not in book.finds: opts.append(option("一起察看",id,"discover",who))
		elif who=="yu": opts.append(option("转动绞盘提水",id,"wind"))
	elif id=="ceremony":
		title="首届开山礼"
		body=book.next_step().text
		match book.rite:
			Book.Rite.PREPARE:
				body+="\n本届拟录："+(book.roster() if not book.invited.is_empty() else "待定")+"。鸣钟后本届名册封存。"
				if book.ready(): opts.append(option("确认名册，鸣钟开山",id,"ring"))
			Book.Rite.TEACH:
				for student: String in book.invited: opts.append(option("传法给"+str(Book.NOVICES[student].name),id,"select",student))
			Book.Rite.COMPLETE:
				body="首届弟子："+book.roster()+"。亲传："+str(Book.NOVICES[book.pupil].name)+" · "+str(Book.LESSONS[book.lesson])+"。"
				opts.append(option("同机位重拍合影",id,"photo"))
	game.journal.show_dialogue(title,body,opts)

func close_note(words: String) -> void:
	game._commit()
	game.journal.close_page()
	game.journal.notify(words)

func at(site: String) -> bool:
	if not game.revival.overworld(): return false
	return action()==site or game.revival.action()==site

func use(site: String,verb: String,value := "") -> void:
	if not at(site): return
	if verb=="begin":
		if book.active or site!="board" or game.progress.revival.victories!=3: return
		book.active=true
		book.tracked=true
		close_note("开山在即。三位同门已就位，按 L 查行踪和筹备事项。")
		return
	if not book.active: return
	match verb:
		"plan":
			var choices: Array[Dictionary]=[option("在舆图标出木料",site,"mark_timber")]
			game.journal.show_dialogue("凤榆的修缮图","南座 → 悬梁 → 北榫。先去鹤栖花坞选无腐杉料，到南端牵梁。验收时带上我，我们要亲脚走完。",choices)
			var plan:=preload("res://games/cultivation/cultivation_trestle_plan.gd").new()
			plan.custom_minimum_size=Vector2(0,100)
			plan.has_stock=book.timber
			plan.has_beam=book.lifted
			plan.accepted=book.inspected
			game.journal.page_content.add_child(plan)
			game.journal.page_content.move_child(plan,1)
		"mark_timber": game._set_point_marker(Book.TIMBER)
		"follow":
			if value!=site or (not Book.JOBS.has(value) and (book.rite!=Book.Rite.COMPLETE or value not in book.invited)): return
			change_follower(value)
		"dusk","rest","clinic_day":
			if verb=="dusk":
				if book.evening(): book.day+=1
				book.clock=Book.DAY_SECONDS*.70
			else:
				book.day+=10-((book.day-1)%10) if verb=="clinic_day" else 1
				book.clock=Book.DAY_SECONDS*.20
			close_note("山历第%d日 · %s"%[book.day,"傍晚" if book.evening() else "清晨"])
		"timber":
			if site!="timber" or book.timber: return
			book.timber=true
			close_note("杉料已送上山，旧梁留在桥槽下。")
		"rotten": game.journal.show_dialogue("木行学徒","刀尖一触便陷下去。这根心材已朽，承不了人，再看看另一堆。")
		"inspect":
			if book.inspected or crossing!=2 or book.follower!="yu" or actor("yu").global_position.distance_to(game.player.global_position)>3:
				game.journal.notify("请带凤榆从南座走过桥心，一起到北座验榫。")
				return
			book.inspected=true
			close_note("凤榆落下木匠印。北麓栈道永久通行。")
		"invite","defer":
			if not Book.NOVICES.has(site) or book.rite!=Book.Rite.PREPARE: return
			if verb=="invite" and site not in book.invited: book.invited.append(site)
			if verb=="defer": book.invited.erase(site)
			close_note("已记入本届意向名册。" if verb=="invite" else "暂缓入门。鸣钟前随时可以再谈。")
		"forecast":
			if site!="ning" or not book.evening(): return
			book.forecast_read=true
			game._commit()
			var choices: Array[Dictionary]=[option("标出勘察处",site,"mark_tracks")]
			game.journal.show_dialogue("宁霁 · 今夜巡山信",Book.SIGNS[book.evidence_lane()],choices)
		"mark_tracks": game._set_point_marker(Book.TRACKS[book.evidence_lane()])
		"scout":
			if not book.forecast_read and book.follower!="ning": return
			book.scouted=true
			close_note("足迹已拓入巡记，可到阵台找闻岚试阵。")
		"drill":
			if game.revival.defending or not game.progress.revival.ready_for_wave(): return
			game.revival.begin_defense(false)
		"review":
			if book.last_report.is_empty(): return
			book.reviewed=true
			game._commit()
			game.journal.show_dialogue("观阵楼 · 守山录",book.recap())
		"discover":
			if value!=book.follower or value in book.finds or site!="find_"+value: return
			book.finds.append(value)
			if value=="yu": view.draw_water()
			Vfx.impact(view,view.discoveries[value].position+Vector3.UP*.45,1.1,Color("97dac0"))
			game._commit()
			game.journal.show_dialogue(Book.FINDS[value].name,Book.FINDS[value].desc)
		"wind":
			if site=="find_yu" and "yu" in book.finds:
				game.journal.close_page()
				view.draw_water()
		"ring":
			if site!="ceremony" or book.rite!=Book.Rite.PREPARE or not book.ready(): return
			book.rite=Book.Rite.TOUR
			book.follower=""
			trail.clear()
			view.ring()
			game.sounds.play_cue("old_bell_short")
			close_note("开山钟响。带首届弟子依次认一认三座屋。")
		"visit":
			if book.rite!=Book.Rite.TOUR or not Book.ROOMS.has(site) or site in book.visits: return
			for id: String in book.invited:
				if actor(id).global_position.distance_to(game.player.position)>6:
					game.journal.notify("等新弟子走到门前，再为他们介绍这里。")
					return
			book.visits.append(site)
			if book.visits.size()==3: book.rite=Book.Rite.TEACH
			close_note({"hall":"床榻已经铺好，门前留着刻名字的位置。","shop":"凤榆让每人摸过新桥同料的木榫。","tower":"闻岚在阵图上指给大家看北界三条兽径。"}[site])
		"select":
			if book.rite!=Book.Rite.TEACH or value not in book.invited: return
			var opts: Array[Dictionary]=[]
			for art: String in Book.LESSONS: opts.append(option(Book.LESSONS[art],site,"teach",value+"."+art))
			game.journal.show_dialogue("亲授基础术法","为"+str(Book.NOVICES[value].name)+"选择入门第一课。",opts)
		"teach":
			var parts:=value.split(".")
			if book.rite!=Book.Rite.TEACH or parts.size()!=2 or parts[0] not in book.invited or not Book.LESSONS.has(parts[1]): return
			book.pupil=parts[0]
			book.lesson=parts[1]
			demonstrate(book.pupil)
			book.rite=Book.Rite.COMPLETE
			book.tracked=false
			close_note("礼成，首届弟子姓名已刻入宗谱和门牌。")
			capture.call_deferred()
		"photo": capture()
		"demonstrate":
			if site==book.pupil: demonstrate(site)
		"clinic":
			if site!="he" or book.rite!=Book.Rite.COMPLETE or not book.clinic_day() or book.clinic_done==book.day or not game._near(Book.CLINIC,2): return
			book.clinic_done=book.day
			Vfx.impact(view,view.clinic.position+Vector3.UP*.65,1.15,Color("a1e9b9"))
			var helper:=book.follower
			var with_novice:=helper in book.invited and helper!="he" and actor(helper).global_position.distance_to(game.player.position)<5.5
			game.progress.xp+=12 if with_novice else 6
			close_note(("你和%s帮禾音为渡客换药，获得12点修为。"%Book.NOVICES[helper].name) if with_novice else "你帮禾音为渡客换药，获得6点修为。")

func change_follower(id: String) -> void:
	var old:=book.follower
	book.follower=id
	trail.clear()
	last_position=Vector3.INF
	crossing=0
	if old!="": return_to_post(old)
	close_note("同行已结束。" if id=="" else "已约好同行。任务簿可查看行踪或结束同行。")

func demonstrate(id: String) -> void:
	var pos:=actor(id).global_position+Vector3.UP
	var color: Color=game.Data.SKILLS[book.lesson].color
	if book.lesson=="spark": Vfx.flight(view,pos,pos+Vector3(2.6,1.4,-.6),.16,color,"arc")
	else: Vfx.impact(view,pos,1.45,color)
	game.sounds.play_art(game.Data.SKILLS[book.lesson])

func cast_vine() -> bool:
	if not book.active or book.lifted or not book.timber or not game.revival.overworld() or not game._near(Book.BRIDGE_A,2.6): return false
	Vfx.flight(view,game.player.position+Vector3.UP,view.knot.global_position,.17,Color("9edbb2"),"arc")
	book.lifted=true
	pending_lift=true
	game._commit()
	game.journal.notify("横梁已经归槽。与凤榆从南端过桥，到北端验收。")
	return true

func ledger_action(id: String) -> void:
	if not book.active: return
	if id=="dismiss":
		if not book.follower.is_empty(): change_follower("")
	elif id=="track":
		book.tracked=not book.tracked
		game._commit()
	elif id=="next": game._set_point_marker(book.next_step().point)
	elif Book.JOBS.has(id) or (id in book.invited and book.rite==Book.Rite.COMPLETE):
		var p: Vector3=actor(id).global_position
		game._set_point_marker(Vector2(p.x,p.z))

func start_report() -> void:
	lanes.clear()
	for i in 3: lanes.append({"sent":0,"stopped":0,"leaked":0})

func report_end(won: bool,interrupted: bool) -> void:
	if not book.active or interrupted or lanes.size()!=3: return
	var layout:=PackedStringArray()
	for pad: String in Estates.PADS:
		var item: String=game.progress.revival.devices.get(pad,"")
		if Estates.DEVICES.has(item): layout.append(str(Estates.PAD_NAMES[pad])+" · "+str(Estates.DEVICES[item].title))
	book.last_report={"result":"守住北界" if won else "结界失守","lanes":lanes.duplicate(true),"pattern":book.evidence_lane(),"layout":"　".join(layout)}
	book.reports+=1
	book.forecast_read=false
	view.refresh_tracks(book)

func capture() -> void:
	if photo_busy or book.rite!=Book.Rite.COMPLETE or not game.revival.overworld() or not game._near(Book.BELL,2.3): return
	var file:=Book.photo_path(game.progress.path)
	if DisplayServer.get_name()=="headless" or file.is_empty(): return
	photo_busy=true
	game.journal.close_page()
	var center:=view.foot(Book.BELL+Vector2(-1.65,-4.8))
	var people: Array=[game.character]
	for id: String in book.invited: people.append(actor(id).get_parent())
	for id: String in Book.JOBS: people.append(actor(id).get_parent())
	var original: Array[Transform3D]=[]
	var facings: Array[float]=[]
	var front:=Vector2(1,.13).normalized()
	var across:=Vector2(-front.y,front.x)
	var front_count:=book.invited.size()+1
	var hero_slot:=floori(front_count/2.0)
	var camera_point:=center+Vector3(front.x*8.8,2.85,front.y*8.8)
	for i in people.size():
		var node: Node3D=people[i]
		original.append(node.global_transform)
		var offset: Vector2
		if i<front_count:
			var slot:=hero_slot if i==0 else (i-1 if i<=hero_slot else i)
			offset=across*(slot-(front_count-1)*.5)*1.58
		else:
			var shift: float=-.76 if front_count==3 else 0.0
			offset=across*((i-front_count-1)*1.58+shift)-front*1.36
		var p:=Vector2(center.x,center.z)+offset
		node.global_position=view.foot(p)
		var facing:=atan2(camera_point.x-node.global_position.x,camera_point.z-node.global_position.z)
		var pivot: Node3D=game.character if i==0 else node.get_child(0)
		facings.append(pivot.rotation.y)
		pivot.rotation.y=facing
	var viewport:=SubViewport.new()
	viewport.size=Vector2i(1080,640)
	viewport.world_3d=game.landscape.get_world_3d()
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	game.add_child(viewport)
	var camera:=Camera3D.new()
	viewport.add_child(camera)
	camera.global_position=camera_point
	camera.look_at(center+Vector3.UP*1.05)
	camera.fov=29
	camera.current=true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport): return
	var img:=viewport.get_texture().get_image()
	viewport.queue_free()
	for i in people.size():
		var node: Node3D=people[i]
		node.global_transform=original[i]
		var pivot: Node3D=game.character if i==0 else node.get_child(0)
		pivot.rotation.y=facings[i]
	photo_busy=false
	if img!=null and not img.is_empty() and img.save_png(file+".tmp.png")==OK and DirAccess.rename_absolute(file+".tmp.png",file)==OK:
		game.journal.notify("首届开山合影已收入任务簿。")
	else: game.journal.notify("照片写入失败。回到钟旁可以重拍。")
