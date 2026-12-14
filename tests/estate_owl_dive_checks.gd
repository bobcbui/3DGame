extends SceneTree
## Actual Wildling.step on a flat physics floor, then the host's hunt
## snapshots fed through both visitor decoders. No island or sockets.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Claw:=preload("res://games/princess/estate_moon_claw.gd")
const ID:=22
const HERE:=Vector3(0.,.001,-596.)
const TARGET:=HERE+Vector3.BACK*5.5
const DT:=1./60.
var failures:=0
var releases:=0
var initial:Array
var warning:Array
var approaching:Array
var contact:Array
var departed:Array
var cancelled:Array
var recorded:=Vector3.INF

class Sender:
	var mode:=Activities.Room.Mode.HOST
	var state:Array
	func broadcast_activity(kind:String,values:Dictionary) -> void:
		assert(kind=="hunt")
		state=values.wolves[ID].duplicate(true)

func _initialize() -> void:
	create_timer(18.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func check(ok:bool,reason:String) -> void:
	if ok: return
	failures+=1
	push_error(reason)

func spawn() -> Beast:
	var bird:=Beast.new()
	bird.setup(HERE,ID)
	root.add_child(bird)
	releases=0
	bird.ground_strike.connect(func(node):
		check(node is Claw and node.mesh!=null,"release without MoonClaw mesh")
		releases+=1)
	return bird

func snapshot(bird:Beast) -> Array:
	var host:=Activities.new()
	var sender:=Sender.new()
	host._wolves[ID]=bird
	host._share_hunt({"room":sender})
	return sender.state

func horizontal(a:Vector3,b:Vector3) -> float:
	return (a-b).slide(Vector3.UP).length()

func strike(offset:float,expected:int) -> void:
	var bird:=spawn()
	var dive:=bird.dive
	initial=snapshot(bird)
	check(bird.step(DT,TARGET)==0 and dive.visible and is_equal_approx(bird.warmup,.60),"missing dive warning")
	check(dive.impacts.size()==1 and is_equal_approx(dive.impacts[0].z,1.42),"wrong warning radius")
	warning=snapshot(bird)
	var hero:=TARGET+Vector3.RIGHT*offset
	var damage:=0
	var frames:=0
	while bird.warmup>0. and frames<40:
		frames+=1
		damage=bird.step(DT,hero)
		check(dive.target==TARGET and dive.origin==HERE,"retargeted after dodge")
		if bird.warmup>0.:
			check(damage==0 and dive.visible and dive.count==0 and releases==0,"early claw")
			if bird.warmup>.57*dive.windup: check(horizontal(bird.position,HERE)<.001,"moved during lift")
		if frames==27: approaching=snapshot(bird)
	check(frames==36 and damage==expected,"damage %d at %.3fm after %d frames"%[damage,offset,frames])
	check(not dive.visible and dive.count==1 and releases==1,"missing or duplicate contact")
	var mark:=bird.get_node_or_null("MoonClaw") as Claw
	check(mark and mark._air.global_position.distance_to(TARGET)<.001,"air strokes moved with hero")
	var at:=bird.position
	if not recorded.is_finite(): recorded=at
	check(horizontal(recorded,at)<.002 and absf(horizontal(at,TARGET)-dive.BRAKE)<.06,"brake varied by dodge")
	contact=snapshot(bird)
	check(contact.back().dives==1 and contact.back().landing==[HERE,TARGET],"missing landing in snapshot")
	for i in 39:
		check(bird.step(DT,hero)==0 and releases==1 and dive.count==1,"repeated damage during recovery")
		if i<4: check(horizontal(at,bird.position)<.003,"no plant at contact")
	departed=snapshot(bird)
	check(horizontal(at,bird.position)>1. and not departed.back().has("landing"),"stale landing after departure")
	print("OWL_STRIKE offset=",offset," damage=",damage," frames=",frames," at=",at)
	bird.free()

func cancel() -> void:
	var bird:=spawn()
	for i in 20: check(bird.step(DT,TARGET)==0,"early hit before cancellation")
	check(bird.dive.visible and bird.warmup>0.,"no warning to cancel")
	for i in 30:
		check(bird.step(DT,HERE+Vector3.RIGHT*45.)==0,"cancelled dive hit")
	cancelled=snapshot(bird)
	check(not bird.dive.visible and bird.warmup==0. and bird.recovery==0. and releases==0 and bird.dive.count==0,
		"disengaging awarded a phantom strike")
	bird.free()

func feed(guest:Activities,id:int,state:Array) -> void:
	if id>0:
		guest._sample_animal(null,id,state)
		return
	var extra:Dictionary=state.back()
	var resident:=[state[0],state[1],state[2],ID,state[7],HERE,extra.pace,0.]
	resident.append_array(extra.get("cast",[]))
	resident.append(extra)
	guest._sample_animal(null,id,resident)

func echo(id:int) -> void:
	var guest:=Activities.new()
	for scenario in ["fresh","cancel","lost","repeat","late","predicted","same_tick"]:
		var bird:=spawn()
		if id>0: guest._wolves[id]=bird
		else: guest.herds.live[id]=bird
		feed(guest,id,contact if scenario=="fresh" else initial)
		bird.follow_echo(DT)
		check(releases==0 and not bird.has_node("MoonClaw"),"pre-join contact replayed")
		if scenario not in ["fresh","lost"]:
			feed(guest,id,approaching)
			bird.follow_echo(DT)
			check(bird.warmup>0. and bird.dive.visible and bird.dive.target==TARGET,"visitor lost warning")
		if scenario=="cancel":
			feed(guest,id,cancelled)
			for i in 16: bird.follow_echo(DT)
			check(not bird.dive.visible and bird.dive.count==0 and releases==0,"cancel replayed as contact")
			bird.free()
			continue
		if scenario=="predicted":
			for i in 14:
				bird.follow_echo(DT)
				if releases>0: break
			check(releases==1,"countdown did not predict contact")
			bird.follow_echo(DT)
			check(horizontal(bird.position,recorded)<.08,"prediction rewound %.3fm"%horizontal(bird.position,recorded))
		feed(guest,id,contact)
		feed(guest,id,contact)
		# A queued confirmation and an obsolete preview can arrive in the
		# same render frame, before animate() has consumed that confirmation.
		if scenario=="same_tick": feed(guest,id,warning)
		bird.follow_echo(DT)
		var expected:=0 if scenario=="fresh" else 1
		check(bird.dive.count==1 and releases==expected,"wrong count for "+scenario)
		if expected:
			var claw:=bird.get_node_or_null("MoonClaw") as Claw
			check(claw and claw._air.global_position.distance_to(TARGET)<.001,"wrong visitor target")
		if scenario=="late":
			feed(guest,id,warning)
			for i in 5: bird.follow_echo(DT)
			check(horizontal(bird.position,recorded)<.08,"old preview rewound %.3fm"%horizontal(bird.position,recorded))
		feed(guest,id,contact)
		bird.follow_echo(DT)
		feed(guest,id,departed)
		for i in 15: bird.follow_echo(DT)
		check(releases==expected and bird.dive.count==1 and not bird.dive.visible,"duplicate visitor claw")
		check(horizontal(bird.position,departed[0])<.01,"visitor failed to leave impact")
		bird.free()
	print("OWL_ECHO id=",id," cases=7")

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	for offset in [0.,1.419,1.42,1.421,3.5]:
		strike(offset,8 if offset<=1.42 else 0)
	cancel()
	echo(ID)
	echo(-ID)
	print("ESTATE_OWL_DIVE failures=",failures)
	quit(int(failures>0))
