extends "res://games/princess/estate_activity.gd"

const FLAG:=preload("res://games/princess/assets/outing_standard.glb")
const SAMPLE:="stable_ford"
const TYPES:=["步行","骑马","汽车"]
var book: Dictionary
var draft: Dictionary
var runs: Dictionary={}
var marker: Node3D
var marker_text: Label3D
var standings: Dictionary={}
var picked:=SAMPLE
var marked_start:=Vector2.INF
var editing:=false
var title_input: LineEdit
var versions: OptionButton

func setup(session) -> void:
	super.setup(session)
	marker=prop(FLAG,World.HORSE_SITE)
	marker_text=game.estate._placard(marker,"",Vector3(0,2.85,0),Color("ffde97"),120)
	restore()

func restore() -> void:
	book=game.inventory.preference("courses",{"routes":{},"records":{}}).duplicate(true)
	draft=game.inventory.preference("course_draft",{}).duplicate(true)
	if not book.routes.has(SAMPLE):
		var gates:Array=[]
		for p: Vector2 in [World.HORSE_SITE+Vector2(0,-7),World.JUMPS[0],World.JUMPS[2],World.Geo.CAMPS[0],World.Geo.FORD,World.Geo.CAMPS[0],Vector2(21,12)]: gates.append(coords(p))
		book.routes[SAMPLE]=[{"name":"风向旗与浅渡","mode":1,"gates":gates,"revision":1,"jumps":[1,2]}]
	runs.clear()
	standings.clear()
	marked_start=Vector2.INF
	editing=false
	picked=SAMPLE
	update_marker()

func revision(id: String,number: int) -> Dictionary:
	var series: Array=book.get("routes",{}).get(id,[])
	if number<1 or number>series.size(): return {}
	return series[number-1]

func keep_draft(next: Dictionary) -> bool:
	if not game.inventory.set_preference("course_draft",next):
		note("路线草稿未能写入存档")
		return false
	draft=next
	update_marker()
	return true

func begin(title: String,mode: int,replace: String) -> void:
	if not host_world() or not editing or not draft.is_empty() or mode not in [1,2]: return
	var at:=here()
	if game.indoors or (mode==2 and not game.estate.drivable(at)):
		note("请在室外可通行的起点放旗，汽车起点须在道路上")
		return
	if replace.is_empty() and book.routes.size()>=13:
		note("庄园已有十二条自建路线，请修订已有路线")
		return
	var id:=Bag.make_id() if replace.is_empty() else replace
	var series: Array=book.routes.get(id,[])
	var name:=title.strip_edges().left(24)
	if name.is_empty(): name="我的庄园路线"
	if keep_draft({"id":id,"name":name,"mode":mode,"revision":series.size()+1,"gates":[coords(at)],"sealed":false}):
		picked=id
		editing=false
		game._show("")
		note("已立起点旗 · "+TYPES[mode]+"经过想记录的地点按 F9")

func add_gate(finish: bool) -> void:
	if not host_world() or draft.is_empty() or draft.sealed: return
	if ride()!=int(draft.mode):
		note("请先"+("骑上栗子" if int(draft.mode)==1 else "驾驶车辆"))
		return
	var p:=here()
	var gates:Array=draft.gates
	if point(gates[-1]).distance_to(p)<5 or gates.size()>=(18 if finish else 17) or (finish and gates.size()<2):
		note("相邻旗点至少相隔 5 米，至少设置一个途中检查点")
		return
	if not World.Geo.playable(p) or (int(draft.mode)==2 and not game.estate.drivable(p)): return
	var next:=draft.duplicate(true)
	next.gates.append(coords(p))
	next.sealed=finish
	if keep_draft(next):
		game._show("")
		note("终点已设好，回起点试跑" if finish else "已记录第 %d 个旗点 · J 可设置终点" % next.gates.size())
		if finish: game.hud._waypoints[0]=point(next.gates[0])

func request_start(id: String,number: int,trial: bool) -> void:
	ask("course_start",{"id":id,"revision":number,"trial":trial})
	game._show("")

func start(values: Dictionary,actor: String,p: Vector2,mount: int) -> void:
	if runs.has(actor): return
	var trial: bool=values.get("trial",false)==true
	var id:=str(values.get("id",""))
	var number:=int(values.get("revision",0))
	var route:=revision(id,number)
	if trial:
		if actor!=local_id() or not draft.get("sealed",false) or draft.id!=id or int(draft.revision)!=number: return
		route=draft
	if route.is_empty() or mount!=int(route.mode) or p.distance_to(point(route.gates[0]))>6: return
	if actor==local_id(): marked_start=Vector2.INF
	runs[actor]={"id":id,"revision":number,"trial":trial,"next":1,"started":Time.get_ticks_msec(),"last":p,"gates":route.gates,"jumps":route.get("jumps",[]),"mode":mount,"name":route.name}
	broadcast()

func step() -> void:
	if not host_world() or runs.is_empty(): return
	for actor: String in runs.keys():
		var run: Dictionary=runs[actor]
		var pos: Vector3=game.player.position
		var mount:=ride()
		if actor!=local_id():
			var peer: Array=game.room.positions.get(actor,[])
			if peer.is_empty(): continue
			pos=peer[0]
			mount=int(peer[2])
		var p:=Vector2(pos.x,pos.z)
		if mount!=int(run.mode) or p.distance_to(run.last)>25:
			cancel(actor)
			continue
		run.last=p
		var gate:=point(run.gates[int(run.next)])
		if int(run.next) in run.jumps:
			if p.distance_to(gate)>2.0 or pos.y-ground(p).y<.32: continue
		elif p.distance_to(gate)>4.0: continue
		run.next+=1
		if int(run.next)<run.gates.size():
			broadcast()
			continue
		complete(actor,run)

func complete(actor: String,run: Dictionary) -> void:
	var next:=book.duplicate(true)
	var rev:=int(run.revision)
	if run.trial:
		var route:=draft.duplicate(true)
		route.erase("sealed")
		route.erase("id")
		if not next.routes.has(run.id): next.routes[run.id]=[]
		if next.routes[run.id].size()!=rev-1:
			cancel(actor)
			return
		next.routes[run.id].append(route)
	var key:="%s/%d/%d" % [run.id,rev,run.mode]
	var scores: Dictionary=next.records.get(key,{})
	var ms:=maxi(1,Time.get_ticks_msec()-int(run.started))
	if ms<int(scores.get(actor,{}).get("ms",2147483647)):
		scores[actor]={"name":name_of(actor),"ms":ms}
	next.records[key]=scores
	var data: Dictionary=game.inventory.snapshot()
	data.settings.courses=next
	if run.trial: data.settings.course_draft={}
	if game.inventory.commit(data)!=OK:
		cancel(actor)
		note("完赛记录未能保存，可回到起点再试")
		return
	book=next
	if run.trial: draft={}
	runs.erase(actor)
	if actor==local_id(): note("已试跑并向好友开放" if run.trial else "路线完赛 %.2f 秒" % (ms*.001))
	share("course_book",book)
	broadcast()

func cancel(actor: String) -> void:
	if runs.erase(actor): broadcast()

func broadcast() -> void:
	var state: Dictionary={}
	for actor: String in runs:
		var row: Dictionary=runs[actor]
		state[actor]={"name":row.name,"index":row.next,"total":row.gates.size()-1,"point":row.gates[row.next],"trial":row.trial}
	receive_runs(state)
	share("course_runs",state)

func receive_runs(state: Dictionary) -> void:
	var ended:=standings.has(local_id()) and not state.has(local_id())
	standings=state.duplicate(true)
	update_marker()
	if ended and not host_world(): note("本次路线已结束 · J 查看路线纪录")

func update_marker() -> void:
	if not marker: return
	var row: Dictionary=standings.get(local_id(),{})
	var drafting:=host_world() and not draft.is_empty()
	marker.visible=not row.is_empty() or drafting or marked_start.is_finite()
	if not marker.visible: return
	var p:=point(row.point) if not row.is_empty() else (point(draft.gates[0]) if drafting else marked_start)
	marker.position=ground(p)
	marker_text.text="第 %d 旗" % int(row.index) if not row.is_empty() else "路线起点"

func mark_start(p: Vector2) -> void:
	marked_start=p
	update_marker()
	navigate(p,"路线起点")

func status() -> String:
	var row: Dictionary=standings.get(local_id(),{})
	if not row.is_empty(): return "%s · 第 %d / %d 旗 · %d 米" % [row.name,row.index,row.total,roundi(here().distance_to(point(row.point)))]
	if host_world() and not draft.is_empty():
		return "回起点试跑 · J 路线" if draft.sealed else "路线记录中 · F9 加旗 · J 设置终点"
	return ""

func panel() -> void:
	if book.get("routes",{}).is_empty():
		paragraph("正在等待房主的路线册")
		return
	if not book.routes.has(picked): picked=SAMPLE
	if host_world() and not draft.is_empty():
		paragraph("%s · %s · 已记录 %d 旗" % [draft.name,TYPES[int(draft.mode)],draft.gates.size()])
		if draft.sealed:
			action("导航到试跑起点",navigate.bind(point(draft.gates[0]),"试跑起点"))
			action("开始试跑",request_start.bind(str(draft.id),int(draft.revision),true),ride()==int(draft.mode) and here().distance_to(point(draft.gates[0]))<6 and not runs.has(local_id()))
		else:
			action("在此加一面途中旗 · F9",add_gate.bind(false))
			action("在此设终点",add_gate.bind(true))
		action("放弃本次草稿",func():
			cancel(local_id())
			if keep_draft({}): refresh("routes"))
	if standings.has(local_id()): action("退出当前路线",func(): ask("course_cancel"); game._show(""))
	var selector:=OptionButton.new()
	for id: String in book.routes:
		var series: Array=book.routes[id]
		selector.add_item(str(series[-1].name))
		selector.set_item_metadata(selector.item_count-1,id)
		if id==picked: selector.select(selector.item_count-1)
	game.hud._page_body.add_child(selector)
	selector.item_selected.connect(func(index: int): picked=str(selector.get_item_metadata(index)); refresh("routes"))
	var history: Array=book.routes[picked]
	versions=OptionButton.new()
	for i in history.size(): versions.add_item("第 %d 版 · %s" % [i+1,TYPES[int(history[i].mode)]])
	versions.select(history.size()-1)
	game.hud._page_body.add_child(versions)
	var times:=Label.new()
	times.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.hud._page_body.add_child(times)
	var show_scores:=func(i: int):
		var list: Array=book.records.get("%s/%d/%d" % [picked,i+1,int(history[i].mode)],{}).values()
		list.sort_custom(func(a,b): return int(a.ms)<int(b.ms))
		var lines:=PackedStringArray()
		for result in list.slice(0,8): lines.append("%s  %.2f 秒" % [result.name,int(result.ms)*.001])
		times.text="本版暂无完赛纪录" if list.is_empty() else "本版最佳\n"+"\n".join(lines)
	versions.item_selected.connect(show_scores)
	show_scores.call(versions.selected)
	action("标记起点",func(): mark_start(point(history[versions.selected].gates[0])))
	action("挑战所选版本",func():
		var row: Dictionary=history[versions.selected]
		if ride()!=int(row.mode) or here().distance_to(point(row.gates[0]))>6:
			note("请"+TYPES[int(row.mode)]+"到第一面旗附近")
			return
		request_start(picked,versions.selected+1,false))
	if editing and host_world() and draft.is_empty():
		title_input=LineEdit.new()
		title_input.max_length=24
		title_input.placeholder_text="路线名称"
		game.hud._page_body.add_child(title_input)
		var vehicle:=OptionButton.new()
		vehicle.add_item("骑马",1)
		vehicle.add_item("汽车",2)
		vehicle.select(1 if int(history[-1].mode)==2 else 0)
		game.hud._page_body.add_child(vehicle)
		action("在脚下创建新路线",func(): begin(title_input.text,vehicle.get_selected_id(),""))
		if picked!=SAMPLE:
			action("从这里修订所选路线",func():
				var title:=title_input.text.strip_edges()
				begin(str(history[-1].name) if title.is_empty() else title,vehicle.get_selected_id(),picked))
	elif host_world() and draft.is_empty(): paragraph("房主可在室外按 F5，选择「放下路线起点」设计路线。")
