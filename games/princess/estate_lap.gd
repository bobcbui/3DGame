extends RefCounted

const INTERVAL_MS := 100
const MAX_SAMPLES := 4800
var token := ""
var car_id := ""
var recording: Array=[]
var reference: Dictionary={}
var cursor := 0
var start_tick := 0
var interval := INTERVAL_MS
var ghost: Node3D
var last_sector := 0
var split_text := ""
var saved_token := ""

func update(game,race: Dictionary) -> void:
	if race.is_empty() or not game.activities.car:
		if not token.is_empty(): clear()
		return
	if int(race.get("gate",0))==0: return
	var current:=str(race.get("lap",""))
	if current.is_empty(): return
	if token!=current:
		clear()
		token=current
		car_id=race.vehicle
		start_tick=Time.get_ticks_msec()-int(race.get("elapsed",0))
		var records: Dictionary=game.inventory.preference("vehicle_laps",{})
		reference=records.get(car_id,{}).get("last",{})
		if reference.get("path",[]).size()>1 and game.inventory.preference("show_ghost",true):
			ghost=game.activities.make_vehicle(car_id)
			ghost.name="PreviousLapGhost"
			var glass:=StandardMaterial3D.new()
			glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			glass.albedo_color=Color(.33,.86,.94,.32)
			for mesh: MeshInstance3D in ghost.find_children("*","MeshInstance3D",true,false):
				mesh.material_override=glass
				mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ghost is CollisionObject3D:
				ghost.collision_layer=0
				ghost.collision_mask=0
			game.estate.outside.add_child(ghost)
	var elapsed:=maxi(0,Time.get_ticks_msec()-start_tick)
	var total:=int(race.get("time",0))
	var sector_times: Array=race.get("sectors",[])
	if last_sector<sector_times.size():
		last_sector=sector_times.size()
		var split:=int(sector_times[-1])
		split_text="第 %d 段 %.2f 秒" % [last_sector,split*.001]
		var old: Array=reference.get("sectors",[])
		if old.size()>=last_sector:
			var diff:=split-int(old[last_sector-1])
			split_text+=" · "+("快" if diff<=0 else "慢")+" %.2f 秒" % (absi(diff)*.001)
		game._note(split_text)
	if total>0 and saved_token==token: return
	if recording.is_empty() or total>0 or elapsed-int(recording[-1][0])>=interval:
		var p: Vector3=game.player.global_position
		var sample:=[total if total>0 else elapsed,snappedf(p.x,.01),snappedf(p.y,.01),snappedf(p.z,.01),snappedf(game.activities.heading,.001)]
		if total>0:
			while not recording.is_empty() and int(recording[-1][0])>=total: recording.pop_back()
		recording.append(sample)
		if recording.size()>=MAX_SAMPLES:
			recording=recording.slice(0,recording.size(),2)
			interval*=2
	if total>0:
		if is_instance_valid(ghost): ghost.hide()
		var records: Dictionary=game.inventory.preference("vehicle_laps",{}).duplicate(true)
		var car: Dictionary=records.get(car_id,{})
		car.last={"time":total,"sectors":sector_times.duplicate(),"path":recording.duplicate()}
		if total<int(car.get("best",{}).get("time",2147483647)):
			car.best={"time":total,"sectors":sector_times.duplicate()}
		records[car_id]=car
		if game.inventory.set_preference("vehicle_laps",records): saved_token=token
	elif is_instance_valid(ghost):
		playback(elapsed)

func playback(tick: int) -> void:
	var path: Array=reference.path
	while cursor+1<path.size()-1 and int(path[cursor+1][0])<tick: cursor+=1
	var a: Array=path[cursor]
	var b: Array=path[cursor+1]
	var t:=clampf(float(tick-int(a[0]))/maxi(1,int(b[0])-int(a[0])),0,1)
	ghost.position=Vector3(a[1],a[2]+.055,a[3]).lerp(Vector3(b[1],b[2]+.055,b[3]),t)
	ghost.rotation.y=lerp_angle(a[4],b[4],t)
	ghost.visible=tick<=int(path[-1][0])

func clear() -> void:
	if is_instance_valid(ghost):
		ghost.hide()
		ghost.queue_free()
	ghost=null
	token=""
	recording=[]
	reference={}
	cursor=0
	interval=INTERVAL_MS
	last_sector=0
	split_text=""
