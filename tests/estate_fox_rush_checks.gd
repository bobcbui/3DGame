extends SceneTree
## The real attack state machine and collision capsule, including prediction
## on both kinds of LAN snapshots. No substitute attack timer or damage.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Fox:=Beast.Fauna.AMBER_FOX
const Bloom:=preload("res://games/princess/estate_fox_petals.gd")
const Bars:=preload("res://games/princess/estate_enemy_bars.gd")
const DT:=1./60.
const HERE:=Vector3(0.,.001,-596.)
const TARGET:=HERE+Vector3.BACK*5.25
var initial:Array
var warning:Array
var contact:Array
var cancelled:Array
var strikes:=0
var landed:Vector3
var checks:=0

class Host:
	var mode:=Activities.Room.Mode.HOST
	var packet:Array
	func broadcast_activity(kind:String,values:Dictionary) -> void:
		assert(kind=="hunt")
		packet=values.wolves[11].duplicate(true)

func _initialize() -> void:
	create_timer(25.,true,false,true).timeout.connect(quit.bind(1))
	run.call_deferred()

func spawn() -> Beast:
	var animal:=Beast.new()
	animal.setup(HERE,Fox,1)
	root.add_child(animal)
	strikes=0
	animal.ground_strike.connect(func(effect):
		assert(effect is Bloom and effect.mesh and effect._spray.mesh and effect.top_level)
		strikes+=1)
	return animal

func capture(animal:Beast) -> Array:
	var sender:=Host.new()
	var hunter:=Activities.new()
	hunter._wolves[Fox]=animal
	hunter._share_hunt({"room":sender})
	return sender.packet

func charge(offset:float,damage:int) -> bool:
	var animal:=spawn()
	var rush:=animal.animated_cast as Beast.FoxRush
	initial=capture(animal)
	assert(rush and animal.step(DT,TARGET)==0 and rush.visible and rush.impacts.size()==5)
	var aim:=TARGET+Vector3.RIGHT*offset
	assert(rush.covers(aim)==(damage>0))
	var chest:=animal.impact_center().y
	var low:=chest
	var apex:=0.
	var travel:=0.
	var shin:=animal.visual.get_node("Wildling/ForeL/ForeShinL") as Node3D
	var flex:=0.
	var before:=animal.position
	var got:=0
	for i in 36:
		got+=animal.step(DT,aim)
		assert(Bars.crown(animal)>animal.impact_center().y-animal.global_position.y+.3)
		assert(rush.target==TARGET and rush.origin==HERE)
		assert(animal.global_basis.z.dot(Vector3.BACK)>.9999)
		var step:=(animal.position-before).slide(Vector3.UP).length()
		if i<15: assert(step<.0001)
		before=animal.position
		travel=maxf(step,travel)
		flex=maxf(flex,absf(shin.rotation.x))
		low=minf(low,animal.impact_center().y)
		apex=maxf(apex,animal.impact_center().y)
		if i==25: warning=capture(animal)
		if i<35: assert(strikes==0 and got==0 and rush.visible)
	assert(low<chest-.065 and apex>chest+.09 and flex>.35)
	assert(got==damage and strikes==1 and not rush.visible and rush.count==1)
	contact=capture(animal)
	landed=animal.position
	assert(absf((landed-TARGET).slide(Vector3.UP).length()-animal.stand_off)<.045)
	var print_mesh:=animal.get_node("FoxPetals") as Bloom
	var at:=print_mesh.global_transform
	var paw:=animal.visual.get_node("Wildling/ForeL/ForeShinL/ForePawL") as Node3D
	var pad:=Vector3(0.,-.063,.018)
	var start:=paw.to_global(pad)
	assert(absf(start.y)<.03 and travel<.32)
	animal.react_to_hit(Vector3.RIGHT,.88)
	assert(start.distance_to(paw.to_global(pad))<.013)
	for i in 28:
		assert(animal.step(DT,aim)==0 and strikes==1)
		animal._process(DT)
		assert(print_mesh.global_transform==at)
	print("FOX_RUSH offset=",offset," hit=",got," chest=",low,"..",apex," bend=",flex," pad=",start.y)
	animal.free()
	return true

func cancel() -> bool:
	var animal:=spawn()
	for i in 18: animal.step(DT,TARGET)
	assert(animal.warmup>0.)
	for i in 28: assert(animal.step(DT,HERE+Vector3.RIGHT*45.)==0)
	assert(strikes==0 and animal.warmup==0. and not animal.attack.visible)
	cancelled=capture(animal)
	animal.free()
	return true

func feed(guest:Activities,id:int,state:Array) -> void:
	if id>0:
		guest._sample_animal(null,id,state)
		return
	var extra:Dictionary=state.back()
	var resident:=[state[0],state[1],state[2],Fox,state[7],HERE,extra.pace,0.]
	resident.append_array(extra.get("cast",[]))
	resident.append(extra)
	guest._sample_animal(null,id,resident)

func echo(id:int) -> bool:
	var guest:=Activities.new()
	for scenario in ["join","cancel","predicted","lost","repeat"]:
		var animal:=spawn()
		if id>0: guest._wolves[id]=animal
		else: guest.herds.live[id]=animal
		feed(guest,id,contact if scenario=="join" else initial)
		animal.follow_echo(DT)
		assert(not strikes)
		if scenario not in ["join","lost"]:
			feed(guest,id,warning)
			animal.follow_echo(DT)
			assert(animal.attack.visible)
		if scenario=="cancel":
			feed(guest,id,cancelled)
			for i in 30: animal.follow_echo(DT)
			assert(strikes==0 and not animal.attack.visible)
			animal.free()
			continue
		if scenario=="predicted":
			for i in 13: animal.follow_echo(DT)
			assert(strikes==1 and (animal.position-landed).slide(Vector3.UP).length()<.065)
		feed(guest,id,contact)
		feed(guest,id,contact)
		feed(guest,id,warning)
		animal.follow_echo(DT)
		assert(strikes==(0 if scenario=="join" else 1) and not animal.attack.visible)
		assert(animal.animated_cast.count==1)
		animal.free()
	return true

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(collider)
	root.add_child(floor_body)
	var camera:=Camera3D.new()
	camera.position=HERE+Vector3(0.,2.,-3.)
	root.add_child(camera)
	await physics_frame
	for offset:float in [0.,1.059,1.06,1.061,-3.2]:
		if charge(offset,8 if absf(offset)<=1.06 else 0): checks+=1
	if cancel(): checks+=1
	if echo(Fox): checks+=1
	if echo(-Fox): checks+=1
	assert(checks==8)
	print("ESTATE_FOX_RUSH_OK cases=",checks)
	quit()
