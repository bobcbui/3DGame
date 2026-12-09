extends "res://games/princess/estate_activity.gd"

const SITE:=World.RANGE_SITE+Vector2(-5.1,-1)
const BRONZE:=preload("res://games/princess/assets/outing_bell.glb")
const TINTS:=[Color("f5bf74"),Color("77dccc"),Color("c4a4ef")]
const NOTES:=["金","青","紫"]
var state:Dictionary={}
var bells:Array[Node3D]=[]
var sounds:Array[AudioStreamPlayer3D]=[]
var halos:Array[MeshInstance3D]=[]
var deadline:=0.0
var serial:=0
var played:=""

func setup(session) -> void:
	super.setup(session)
	var stand:=prop(World.Trails.ARCH,SITE,.0,.65)
	World.Landmark.place(stand,preload("res://games/princess/assets/outing_bell_rail.glb"),Vector3.ZERO)
	for i in 3:
		var bell:=StaticBody3D.new()
		bell.name="CopperBell%d" % i
		bell.set_meta("relay_bell",i)
		bell.collision_layer=World.Target.COLLISION_LAYER
		bell.collision_mask=0
		bell.position=Vector3((i-1)*1.16,2.33,0)
		stand.add_child(bell)
		var hinge:=Node3D.new()
		bell.add_child(hinge)
		World.Landmark.place(hinge,BRONZE,Vector3.DOWN*.91)
		bells.append(hinge)
		var shape:=CollisionShape3D.new()
		var capsule:=CapsuleShape3D.new()
		capsule.radius=.38
		capsule.height=.94
		shape.shape=capsule
		shape.position.y=-.47
		bell.add_child(shape)
		var sound:=AudioStreamPlayer3D.new()
		sound.stream=tone([523.25,659.25,783.99][i])
		sound.unit_size=6
		sound.max_distance=46
		bell.add_child(sound)
		sounds.append(sound)
		var plate:Node3D=game.estate.targets[i]
		var ring:=MeshInstance3D.new()
		var rim:=TorusMesh.new()
		rim.inner_radius=.54
		rim.outer_radius=.62
		rim.rings=32
		rim.ring_segments=8
		ring.mesh=rim
		var paint:=StandardMaterial3D.new()
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color=TINTS[i]
		ring.material_override=paint
		ring.rotation.x=PI/2
		ring.position.z=.12
		plate.add_child(ring)
		ring.hide()
		halos.append(ring)
	label_at("钟声接力",SITE,3.9,17)

func tone(hz: float) -> AudioStreamWAV:
	var sample:=AudioStreamWAV.new()
	sample.format=AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate=16000
	var bytes:=PackedByteArray()
	bytes.resize(16000)
	for i in 8000:
		var t:=float(i)/16000
		var wave:=(sin(TAU*hz*t)+.36*sin(TAU*hz*2.41*t)+.12*sin(TAU*hz*4.12*t))*exp(-t*8.5)*minf(1,t*150)
		bytes.encode_s16(i*2,roundi(wave*10000))
	sample.data=bytes
	return sample

func busy() -> bool: return state.get("phase","") in ["invite","bell","shoot","failed"]
func nearby(p: Vector2) -> bool: return p.distance_to(SITE)<13

func command(kind: String,values: Dictionary,actor: String,p: Vector2) -> void:
	if kind!="bell_leave" and not nearby(p): return
	var phase:=str(state.get("phase",""))
	match kind:
		"bell_start":
			if busy() or (values.get("duo",false)==true and game.room.mode==Net.Mode.SOLO): return
			state={"phase":"invite" if values.get("duo",false)==true else "bell","team":[actor],"names":[name_of(actor)],"round":0,"step":0,"streak":0,"best":0,"failed":-1,"seq":[],"sound":-1,"serial":0}
			deadline=Time.get_ticks_msec()+60000
		"bell_join":
			if phase!="invite" or actor in state.team: return
			state.team.append(actor)
			state.names.append(name_of(actor))
			state.phase="bell"
			deadline=Time.get_ticks_msec()+60000
		"bell_strike":
			if phase!="bell" or actor!=ringer(): return
			var pitch:=int(values.get("note",-1))
			if pitch not in range(3): return
			var stride:=1 if int(state.round)==0 else 2
			state.seq=[pitch,(pitch+stride)%3,(pitch+2*stride)%3]
			state.step=0
			state.phase="shoot"
			play_note(pitch)
			deadline=Time.get_ticks_msec()+18000
		"bell_target":
			if phase!="shoot" or actor!=shooter(): return
			var mark:=int(values.get("note",-1))
			if mark not in range(3): return
			if mark!=int(state.seq[state.step]):
				fail()
				return
			play_note(mark)
			state.streak+=1
			state.best=maxi(state.best,state.streak)
			state.step+=1
			if state.step>=state.seq.size():
				state.round+=1
				state.phase="done" if int(state.round)>=2 else "bell"
				state.step=0
			deadline=Time.get_ticks_msec()+(18000 if state.phase=="shoot" else 60000)
		"bell_retry":
			if phase!="failed" or actor not in state.team: return
			state.phase="shoot"
			state.step=state.failed
			state.streak=0
			deadline=Time.get_ticks_msec()+18000
		"bell_leave":
			if actor not in state.get("team",[]): return
			state={}
		_: return
	publish()

func play_note(index: int) -> void:
	serial+=1
	state.sound=index
	state.serial=serial

func ringer() -> String:
	return str(state.team[int(state.round)%state.team.size()])

func shooter() -> String:
	return str(state.team[(int(state.round)+1)%state.team.size()])

func fail() -> void:
	state.phase="failed"
	state.failed=state.step
	deadline=Time.get_ticks_msec()+120000
	publish()

func step() -> void:
	if host_world() and busy() and Time.get_ticks_msec()>deadline:
		if state.phase=="shoot": fail()
		else:
			state={}
			publish()

func leave(actor: String) -> void:
	if host_world() and actor in state.get("team",[]):
		state={}
		publish()

func publish() -> void:
	render(state)
	share("bells",state)

func render(next: Dictionary) -> void:
	state=next.duplicate(true)
	for i in halos.size():
		halos[i].visible=state.get("phase","")=="shoot" and int(state.seq[state.step])==i
	var key:="%s/%d" % [str(state.get("team",[])),int(state.get("serial",-1))]
	var idx:=int(state.get("sound",-1))
	if key!=played and idx in range(3):
		sounds[idx].play()
		var tween:Tween=game.create_tween()
		tween.tween_property(bells[idx],"rotation:x",.26,.09)
		tween.tween_property(bells[idx],"rotation:x",0,.32)
	played=key
	if state.get("phase","") in ["failed","done"] and local_id() in state.team:
		var best:=int(game.inventory.preference("bell_best",0))
		if int(state.best)>best: game.inventory.set_preference("bell_best",int(state.best))
		note(status())
	refresh("bells")

func status() -> String:
	if state.is_empty() or (not nearby(here()) and (state.phase=="done" or local_id() not in state.team)): return ""
	match state.phase:
		"invite": return "钟声接力 · 等待一位好友在钟架旁加入"
		"bell": return "%s 敲钟选靶 · 第 %d 轮" % [state.names[int(state.round)%state.team.size()],int(state.round)+1]
		"shoot": return "%s 接射 · %s靶 %d / 3" % [state.names[(int(state.round)+1)%state.team.size()],NOTES[int(state.seq[state.step])],int(state.step)+1]
		"failed": return "在第 %d 轮第 %d 靶中断 · 最长连段 %d · J 可重试" % [int(state.round)+1,int(state.failed)+1,int(state.best)]
		"done": return "钟声合奏完成 · 最长连段 %d" % int(state.best)
	return ""

func panel() -> void:
	paragraph("敲一口铜钟选择起音，按亮起的次序击中三面彩靶。双人完成一轮后交换敲钟和接射。")
	var close:=nearby(here())
	if not close: action("标记钟架",navigate.bind(SITE,"钟声靶场"))
	if not state.is_empty(): paragraph(status() if not status().is_empty() else "靶场有一组练习记录")
	if not busy():
		action("单人练习",func(): ask("bell_start",{}); game._show(""),close)
		action("邀请同房好友接力",func(): ask("bell_start",{"duo":true}),close and game.room.mode in [Net.Mode.HOST,Net.Mode.GUEST])
	if state.get("phase","")=="invite" and local_id() not in state.team:
		action("加入接力",func(): ask("bell_join"); game._show(""),close)
	if state.get("phase","")=="bell" and local_id()==ringer():
		for i in 3: action("敲响"+NOTES[i]+"钟",func(): ask("bell_strike",{"note":i}); game._show(""),close)
	if state.get("phase","")=="failed" and local_id() in state.team: action("从中断的那一靶继续",func(): ask("bell_retry"); game._show(""),close)
	if busy() and local_id() in state.team: action("结束这场接力",func(): ask("bell_leave"))
	paragraph("个人最长连段  %d" % int(game.inventory.preference("bell_best",0)))
