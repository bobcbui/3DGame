extends "res://games/princess/estate_activity.gd"

const SCHOOL:=World.STABLE_SITE+Vector2(-4.1,3.3)
const PRACTICE:=[World.STABLE_SITE+Vector2(-6,9),World.STABLE_SITE+Vector2(-12,16)]
var skills:Dictionary
var lesson:=""
var traces:=0
var trail:Array[Vector2]=[]
var path:Array[Vector2]=[]
var calling:=false
var slowed:=false
var riding_last:=false
var tracked:=Vector2i(-1,-1)
var last_sniff:=0.0
var route_time:=0.0

func setup(session) -> void:
	super.setup(session)
	skills=game.inventory.preference("riding_lessons",{}).duplicate()
	label_at("栗子的训练场",SCHOOL,1.9,12)
	for p:Vector2 in PRACTICE:
		for j in 4: prop(World.Trails.Paw,p+Vector2(j*.36,(j%2)*.13),.4,1.5)
	trail.append(horse_point())

func horse_point() -> Vector2:
	return Vector2(game.horse.position.x,game.horse.position.z)

func begin(which: String) -> void:
	if here().distance_to(SCHOOL)>11: return
	lesson=which
	traces=0
	if which=="recall":
		note("下马后走开 5 至 20 米，按 F6 吹哨等栗子走来")
	else:
		game.hud._waypoints[0]=PRACTICE[0]
		note("骑上栗子，依次辨认两组爪印")
	game._show("")

func taught(which: String) -> void:
	var next:=skills.duplicate()
	next[which]=true
	if not game.inventory.set_preference("riding_lessons",next): return
	skills=next
	lesson=""
	note("栗子学会了"+("听哨归来" if which=="recall" else "辨认兽迹"))

func whistle() -> void:
	if World.Geo.pedestrian_only(here()):
		note("湖心岛是步行区，请到本岸吹哨")
		return
	if ride()!=0 or game.indoors or game.building:
		note("请在室外下马、下车后吹哨")
		return
	var distance:=here().distance_to(horse_point())
	if not skills.get("recall",false) and (lesson!="recall" or distance<5 or distance>20):
		note("在马场练习听哨，和栗子拉开 5 至 20 米再按 F6")
		return
	if distance<1.8:
		note("栗子就在身旁")
		return
	calling=true
	rebuild_path()
	note("栗子循着哨声赶来")

func rebuild_path() -> void:
	var start:=horse_point()
	var dest:=here()
	path.clear()
	if not trail.is_empty() and start.distance_to(trail[0])<18 and trail[-1].distance_to(dest)<12:
		path.assign(trail)
	elif start.distance_to(dest)>26:
		var graph:AStar2D=game.estate.trails.roads[0]
		var route:=graph.get_point_path(graph.get_closest_point(start),graph.get_closest_point(dest))
		for p:Vector2 in route: path.append(p)
	path.append(dest)
	route_time=0

func step(delta: float) -> void:
	last_sniff=maxf(0,last_sniff-delta)
	slowed=false
	if game.mounted:
		calling=false
		if not riding_last: trail.clear()
		riding_last=true
		var clue:=World.Trails.clue(here(),10)
		var target:=Vector2.INF
		if lesson=="scent" and traces<PRACTICE.size():
			target=PRACTICE[traces]
			if here().distance_to(target)<3.0:
				traces+=1
				if traces==PRACTICE.size(): taught("scent")
				else:
					game.hud._waypoints[0]=PRACTICE[traces]
					note("第一组爪印已辨认，去下一处")
		elif skills.get("scent",false) and clue.x>=0:
			target=World.Trails.TRAILS[clue.x][clue.y]
			if clue!=tracked and last_sniff<=0:
				tracked=clue
				last_sniff=5
				note("栗子竖起耳朵 · "+str(World.Trails.CLUES[clue.x][clue.y]))
		if target.is_finite() and here().distance_to(target)<10:
			slowed=true
			game.horse.ears_toward(ground(target),delta)
		else: game.horse.relax_ears(delta)
		return
	if riding_last:
		trail=[horse_point()]
		riding_last=false
	game.horse.relax_ears(delta)
	var p:=here()
	if game.indoors or game.activities.car or World.Geo.pedestrian_only(p):
		calling=false
		return
	if not calling:
		if trail.is_empty() or trail[-1].distance_to(p)>30:
			trail.clear()
			trail.append(p)
		elif trail[-1].distance_to(p)>2.0:
			trail.append(p)
			if trail.size()>3200: trail.pop_front()
		return
	var at:=horse_point()
	if at.distance_to(p)<1.75:
		calling=false
		trail=[at]
		if lesson=="recall": taught("recall")
		else: note("栗子到了 · F 骑乘")
		return
	route_time+=delta
	if path.is_empty() or (path[-1].distance_to(p)>4 and route_time>1.2): rebuild_path()
	while path.size()>1 and at.distance_to(path[0])<1.15: path.pop_front()
	var forward:=at.direction_to(path[0])
	var speed:=minf(9.0,3.0+at.distance_to(p)*.35)
	var step_len:=minf(at.distance_to(path[0]),delta*speed)
	for turn:float in [0.0,.55,-.55,1.08,-1.08,1.52,-1.52]:
		var direction:=forward.rotated(turn)
		var next:=at+direction*step_len
		if not walkable(at,next,direction): continue
		var feet:=ground(next)
		if absf(next.y-World.Geo.BRIDGE.y)<2.45 and absf(next.x-World.Geo.BRIDGE.x)<17.5:
			feet.y=maxf(feet.y,World.Geo.river_level(World.Geo.BRIDGE.y)+1.14)
		game.horse.follow_rider(feet,lerp_angle(game.horse.rotation.y,atan2(direction.x,direction.y),1.0-exp(-delta*8)),speed,delta)
		return
	if route_time>3:
		calling=false
		note("栗子停在障碍物前，移到空旷处可再次吹哨")

func walkable(at: Vector2,next: Vector2,direction: Vector2) -> bool:
	if World.Geo.pedestrian_only(next) or World.Geo.pedestrian_only(next+direction*.47): return false
	if not World.Geo.playable(next) or not game.estate.room_at(next).is_empty(): return false
	var a:=ground(at)+Vector3.UP*.82
	var b:=ground(next+direction*.47)+Vector3.UP*.82
	if absf(a.y-b.y)>1.25: return false
	var ray:=PhysicsRayQueryParameters3D.create(a,b,1,[game.player.get_rid()])
	return game.player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func panel() -> void:
	paragraph("听哨后，栗子会沿你走过的小路赶来。学会辨迹后，骑近新鲜兽迹时它会放慢脚步，转耳示意。")
	if game.inventory.count(game.Inventory.TIGER_CLOTH)>0:
		action("换回酒红马毯" if game.horse.tiger_cloth else "换上白虎纹马毯",_change_cloth)
	var near:=here().distance_to(SCHOOL)<11
	for entry:Array in [["recall","听哨归来"],["scent","辨认兽迹"]]:
		if skills.get(entry[0],false): paragraph("已学会 · "+entry[1])
		else: action("练习"+entry[1],begin.bind(entry[0]),near)
	if not near: action("前往马场",navigate.bind(SCHOOL,"马术训练场"))
	if skills.get("recall",false) or lesson=="recall": action("吹哨唤回 · F6",func(): game._show(""); whistle(),ride()==0)

func _change_cloth() -> void:
	if game.inventory.count(game.Inventory.TIGER_CLOTH)==0: return
	if game.inventory.set_preference("tiger_cloth",not game.horse.tiger_cloth):
		game.horse.set_tiger_cloth(not game.horse.tiger_cloth)
		game._show("riding")

func status() -> String:
	if calling: return "栗子正在赶来 · %d 米" % roundi(here().distance_to(horse_point()))
	if lesson=="recall": return "听哨课 · 下马走开 5 至 20 米，按 F6"
	if lesson=="scent": return "辨迹课 · 骑近训练爪印 %d / 2" % traces
	return ""
