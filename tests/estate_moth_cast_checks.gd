extends SceneTree
## Verify the actual host countdown, its animated source, the frozen ground
## patch and both LAN packet layouts. The slope height comes from the island.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Geo:=Beast.Geo
const Cast:=preload("res://games/princess/estate_spore_cast.gd")
const ID:=Beast.Fauna.STAR_MOTH
var species:=ID
const ORIGIN:=Vector3(0.,.001,-596.)
const TARGET:=ORIGIN+Vector3.BACK*5.5
const DT:=1./60.
var soil:=TARGET
var started:Array
var ready:Array
var landed:Array
var interrupted:Array
var ended:Array
var releases:=0
var failures:=0
var bloom:Cast.Bloom

class Sender:
	var mode:=Activities.Room.Mode.HOST
	var state:Array
	func broadcast_activity(kind:String,values:Dictionary) -> void:
		assert(kind=="hunt")
		state=values.wolves[ID].duplicate(true)

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func check(ok:bool,why:String) -> void:
	if not ok:
		failures+=1
		push_error(why)

func spawn() -> Beast:
	var moth:=Beast.new()
	moth.setup(ORIGIN,species)
	root.add_child(moth)
	releases=0
	moth.ground_strike.connect(func(node):
		bloom=node
		check(node is Cast.Bloom and node.global_position.distance_to(soil)<.001,"bloom missed soil")
		check(node.print_mesh.mesh==moth.attack.mesh and node.spray.mesh!=null,"ground or dust missing")
		releases+=1)
	return moth

func snapshot(moth:Beast) -> Array:
	var host:=Activities.new()
	var sender:=Sender.new()
	host._wolves[ID]=moth
	host._share_hunt({"room":sender})
	return sender.state

func strike(offset:float) -> void:
	var moth:=spawn()
	var cast:=moth.animated_cast as Cast
	started=snapshot(moth)
	check(moth.step(DT,TARGET)==0 and cast.visible and is_equal_approx(moth.warmup,.86),"warning missing")
	check(cast.impacts.size()==1 and is_equal_approx(cast.impacts[0].z,1.76),"wrong radius")
	var shader:=cast.seed.material_override as ShaderMaterial
	var launch_frame:=22 if species==Beast.Fauna.PARASOL else 18
	var hero:=TARGET+Vector3.RIGHT*offset
	var from:=Vector3.INF
	for i in range(1,52):
		check(moth.step(DT,hero)==0 and releases==0,"early hit")
		check(cast.seed.is_visible_in_tree() and cast.target==TARGET,"lost locked target")
		var source:Vector3=cast.seed.global_position+Vector3(shader.get_shader_parameter("launch"))
		if i<launch_frame:
			var anchor:Vector3=cast.pose.crest() if species==Beast.Fauna.PARASOL else cast.pose.source()
			check(source.distance_to(anchor)<.001,"lost animated emitter")
		elif i==launch_frame:
			from=source
			if species==Beast.Fauna.PARASOL:
				check(from.distance_to(cast.pose.launch())<.001 and from.distance_to(cast.pose.crest())<.026,"missed spring")
		else: check(source.distance_to(from)<.001,"source moved after launch")
		if i==43: ready=snapshot(moth)
	var hit:=moth.step(DT,hero)
	check(hit==(8 if offset<=1.76 else 0),"incorrect damage at %.4f"%offset)
	check(releases==1 and cast.count==1 and not cast.seed.is_visible_in_tree(),"contact not synchronized")
	landed=snapshot(moth)
	for i in 40:
		check(moth.step(DT,hero)==0 and releases==1,"repeat strike")
		check(bloom.global_position.distance_to(soil)<.001,"bloom tracked retreat")
	ended=snapshot(moth)
	check(landed.back().landing==[ORIGIN,TARGET] and not ended.back().has("landing"),"bad landing lifetime")
	moth.free()
	check(is_instance_valid(bloom) and bloom.is_visible_in_tree(),"death erased a confirmed bloom")
	bloom._process(Cast.Bloom.LIFE)
	check(bloom.is_queued_for_deletion(),"bloom did not expire")
	print("SPORE_STRIKE kind=",species," offset=",offset," hit=",hit," frame=52")

func cancel() -> void:
	var moth:=spawn()
	for i in 32: moth.step(DT,TARGET)
	check(moth.animated_cast.visible,"no cast to cancel")
	for i in 30: check(moth.step(DT,ORIGIN+Vector3.RIGHT*45.)==0,"cancelled damage")
	check(not moth.attack.visible and releases==0 and moth.animated_cast.count==0,"cancelled bloom")
	interrupted=snapshot(moth)
	moth.free()

func feed(guest:Activities,id:int,state:Array) -> void:
	if id>0:
		guest._sample_animal(null,id,state)
		return
	var extra:Dictionary=state.back()
	var packet:=[state[0],state[1],state[2],species,state[7],ORIGIN,extra.pace,0.]
	packet.append_array(extra.get("cast",[]))
	packet.append(extra)
	guest._sample_animal(null,id,packet)

func echo(id:int) -> void:
	var guest:=Activities.new()
	for mode in ["join","cancel","lost","predicted","same_tick"]:
		var moth:=spawn()
		if id>0: guest._wolves[id]=moth
		else: guest.herds.live[id]=moth
		feed(guest,id,landed if mode=="join" else started)
		moth.follow_echo(DT)
		check(releases==0,"played pre-join bloom")
		if mode not in ["join","lost"]:
			feed(guest,id,ready)
			moth.follow_echo(DT)
			check(moth.attack.visible and moth.attack.target==TARGET,"warning absent")
		if mode=="cancel":
			feed(guest,id,interrupted)
			for i in 12: moth.follow_echo(DT)
			check(releases==0 and not moth.attack.visible,"cancelled strike replayed")
			moth.free()
			continue
		if mode=="predicted":
			for i in 12: moth.follow_echo(DT)
			check(releases==1,"prediction missed")
		feed(guest,id,landed)
		feed(guest,id,landed)
		if mode=="same_tick": feed(guest,id,ready)
		moth.follow_echo(DT)
		feed(guest,id,ready)
		moth.follow_echo(DT)
		feed(guest,id,ended)
		for i in 12: moth.follow_echo(DT)
		check(releases==int(mode!="join") and moth.animated_cast.count==1 and not moth.attack.visible,"bad echo "+mode)
		moth.free()
	print("SPORE_ECHO kind=",species," id=",id," cases=5")

func sidestep() -> void:
	var caster:=spawn()
	caster.step(DT,TARGET)
	var behind:=ORIGIN+Vector3.FORWARD*3.
	for i in 51:
		check(caster.step(DT,behind)==0 and absf(caster.rotation.y)<.005,"followed player behind caster")
	check(caster.step(DT,behind)==0 and releases==1,"sidestep hit")
	caster.free()

func run() -> void:
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	body.add_child(shape)
	root.add_child(body)
	await physics_frame
	soil.y=Geo.floor_at(Vector2(TARGET.x,TARGET.z))
	for kind:int in [ID,Beast.Fauna.PARASOL]:
		species=kind
		for offset in [0.,1.759,1.76,1.761,3.]: strike(offset)
		cancel()
		echo(ID)
		echo(-ID)
	sidestep()
	print("ESTATE_MOTH_CAST failures=",failures)
	quit(int(failures>0))
