extends "res://games/princess/estate_activity.gd"

const STONE:=preload("res://games/princess/assets/outing_runestone.glb")
const WINDOW:=24.0
const REACH:=3.4
const SHELL:=preload("res://games/princess/assets/estate_rune_shell.gdshader")
var state: Dictionary={}
var stones: Array[Node3D]=[]
var shell: MeshInstance3D
var remaining:=0.0
var inlays: Array[Array]=[]

func setup(session) -> void:
	super.setup(session)
	for i in 2:
		var stone:=prop(STONE,Vector2.ZERO)
		stone.hide()
		stones.append(stone)
		var lights:Array[StandardMaterial3D]=[]
		for part:MeshInstance3D in stone.find_children("*","MeshInstance3D",true,false):
			for surface in part.mesh.get_surface_count():
				var source:=part.get_active_material(surface) as StandardMaterial3D
				if not source or "inlay" not in source.resource_name.to_lower(): continue
				var paint:=source.duplicate() as StandardMaterial3D
				paint.emission_enabled=true
				paint.emission=Color("71f1dc")
				part.set_surface_override_material(surface,paint)
				lights.append(paint)
		inlays.append(lights)
	var orb:=SphereMesh.new()
	orb.radius=2.15
	orb.height=3.88
	orb.radial_segments=32
	orb.rings=16
	var material:=ShaderMaterial.new()
	material.shader=SHELL
	shell=MeshInstance3D.new()
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.mesh=orb
	shell.material_override=material
	game.estate.outside.add_child(shell)
	shell.hide()

func blocked(id: int) -> bool:
	return int(state.get("id",-1))==id and not state.is_empty()

func raise_shield(animal,id: int) -> void:
	var center:=Vector2(animal.position.x,animal.position.z)
	var points:Array=[]
	for direction in [-1.,1.]:
		var best:=center+Vector2(direction*9,2)
		for z: float in [2.,-3.,5.,-6.]:
			var probe:=center+Vector2(direction*9,z)
			if ground(probe).y<=ground(best).y+.25 and absf(ground(probe).y-ground(center).y)<3.5:
				best=probe
				break
		points.append(coords(best))
	animal.set_meta("shield_used",true)
	animal.set_ward(true)
	state={"id":id,"encounter":animal.reward_key,"center":coords(center),"points":points,"next":0,"seconds":0}
	remaining=0
	publish()

func command(values: Dictionary,actor: String,p: Vector2,mount: int) -> void:
	if state.is_empty() or mount!=0 or str(values.get("encounter",""))!=str(state.encounter): return
	var index:=int(values.get("index",-1))
	if index!=int(state.next) or p.distance_to(point(state.points[index]))>REACH: return
	var animal=game.activities._wolves.get(int(state.id))
	if not is_instance_valid(animal) or animal.reward_key!=state.encounter: return
	animal.participants[actor]=name_of(actor)
	var role: Dictionary=animal.roles.get(actor,{})
	role.stones=int(role.get("stones",0)) | (1<<index)
	role.runes=int(bool(int(role.stones)&1))+int(bool(int(role.stones)&2))
	animal.roles[actor]=role
	if index==0:
		state.next=1
		remaining=WINDOW
		state.seconds=int(WINDOW)
	else:
		animal.set_ward(false,true)
		state={}
		remaining=0
		_shatter()
		note("岩盾已碎 · 巨像倒伏 3 秒")
	publish()

func step(delta: float) -> void:
	if not host_world() or state.is_empty() or int(state.next)!=1: return
	remaining=maxf(0,remaining-delta)
	if remaining<=0:
		state.next=0
	var second:=ceili(remaining)
	if second!=int(state.seconds):
		state.seconds=second
		publish()

func reset() -> void:
	if state.is_empty(): return
	var animal=game.activities._wolves.get(int(state.id))
	if is_instance_valid(animal): animal.set_ward(false)
	state={}
	remaining=0
	publish()

func publish() -> void:
	render(state)
	share("runes",state)

func _shatter() -> void:
	if not shell.visible: return
	var remains:=shell.duplicate() as MeshInstance3D
	var shell_paint:=shell.material_override.duplicate() as ShaderMaterial
	remains.material_override=shell_paint
	game.estate.outside.add_child(remains)
	game.combat_audio.landing(remains,&"chime",game.player,0.)
	var fade:=remains.create_tween()
	fade.tween_method(func(progress:float): shell_paint.set_shader_parameter("fracture",progress),0.,1.,.57)
	fade.tween_callback(remains.queue_free)
	game._burst(shell.position,Color("85efe3"),1.8)

func render(values: Dictionary) -> void:
	if values.get("next",-1)==1 and values.get("seconds",0)==int(WINDOW) and not stones.is_empty():
		game.combat_audio.landing(stones[0],&"chime",game.player,0.)
	if values.is_empty() and state.get("next",-1)==1 and not host_world(): _shatter()
	state=values.duplicate(true)
	for i in stones.size():
		stones[i].visible=not state.is_empty()
		if state.is_empty(): continue
		stones[i].position=ground(point(state.points[i]))
		for paint:StandardMaterial3D in inlays[i]: paint.emission_energy_multiplier=1.7 if i==int(state.next) else .05
	shell.visible=not state.is_empty()
	if shell.visible:
		shell.position=ground(point(state.center))+Vector3.UP*1.35
		shell.material_override.set_shader_parameter("charge",float(state.next))

func near_index(p: Vector2) -> int:
	if state.is_empty(): return -1
	var index:=int(state.next)
	return index if p.distance_to(point(state.points[index]))<=REACH else -1

func activate() -> void:
	var index:=near_index(here())
	if index>=0: ask("rune_activate",{"encounter":state.encounter,"index":index})

func status() -> String:
	if state.is_empty() or here().distance_to(point(state.center))>90: return ""
	return "古岩巨像举盾 · F 激活西侧符石，再去东侧" if int(state.next)==0 else "东侧符石已亮 · 剩余 %d 秒" % int(state.seconds)
