extends SceneTree
## Two territories in one guest stream. Compare visible pose changes while
## the exact same movement, recovery and cast clocks advance on both.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const DT:=1./60.
const HERE:=Vector3(-62.,4.,-590.)
const OTHER:=HERE+Vector3(0.,0.,-512.)
const TYPE:=Beast.Fauna.PARASOL
var guest:=Activities.new()
var outside:=Node3D.new()
var player:=Node3D.new()
var game:Dictionary
var near_frames:=0
var far_frames:=0

class Visitor:
	var mode:=Activities.Room.Mode.GUEST
	func player_id() -> String: return "guest"

func _initialize() -> void:
	create_timer(15.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func sample(at:Vector3,step:int) -> Array:
	return [at+Vector3.RIGHT*step*.02,.002*step,49,TYPE,1,at,1.2,0.,{"spores":0,"recovery":.74}]

func patrol() -> bool:
	for i in 120:
		if i%8==0:
			guest._receive_snapshot(game,"residents",{-11:sample(HERE,i),-1:sample(OTHER,i)})
		var local:=guest.animal(-11)
		var remote:=guest.animal(-1)
		var near_cap:=local.visual.get_node("Wildling/Head") as Node3D
		var far_cap:=remote.visual.get_node("Wildling/Head") as Node3D
		var a:=near_cap.transform
		var b:=far_cap.transform
		guest.step(game,DT)
		if a!=near_cap.transform: near_frames+=1
		if b!=far_cap.transform: far_frames+=1
		assert((local.position-HERE).distance_to(remote.position-OTHER)<.0001)
		assert(local.rotation.y==remote.rotation.y and local.phase==remote.phase)
		assert(local._echo_age==remote._echo_age and local.recovery==remote.recovery)
		assert(local._echo_period==0.)
	assert(near_frames>=119 and far_frames>=11 and far_frames<=15)
	# Walk in between two distant updates, with a fresh ground sample pending.
	var remote:=guest.animal(-1)
	var target:=sample(OTHER,120)
	guest._sample_animal(game,-1,target)
	assert(remote._echo_floor_due)
	var cap:=remote.visual.get_node("Wildling/Head") as Node3D
	var before:=cap.transform
	player.position=OTHER
	guest.step(game,DT)
	assert(before!=cap.transform and remote._echo_period==0. and not remote._echo_floor_due)
	assert(remote._echo_normal.is_equal_approx(Beast.Geo.floor_normal(Vector2(target[0].x,target[0].z))))
	for i in 10:
		before=cap.transform
		guest.step(game,DT)
		assert(before!=cap.transform)
	return true

func warning() -> bool:
	var remote:=guest.animal(-1)
	player.position=HERE
	for i in 4: guest.step(game,DT)
	var at:=remote.echo_position
	var aim:=at+Vector3.BACK*3.
	var actor:=[at,0.,49,TYPE,1,OTHER,0.,0.]
	var cast:=actor+[.08,at,aim,false,false,{"spores":0}]
	guest._sample_animal(game,-1,cast)
	for i in 4:
		guest.step(game,DT)
		assert(remote.attack.visible and remote._echo_period==0.)
		var paint:=remote.attack.material_override as ShaderMaterial
		var fraction:=1.-(.08-(i+1)*DT)/remote.attack.windup
		assert(is_equal_approx(paint.get_shader_parameter("progress"),fraction))
	guest.step(game,DT)
	assert(remote.animated_cast.count==1 and not remote.attack.visible)
	for i in 4: guest.step(game,DT)
	# A missed cast can first arrive as two copies of its confirmation.
	# Even while distant, consume it on this tick and reject the stale cast.
	assert(remote._echo_elapsed>0.)
	var landed:=actor+[{"spores":2,"recovery":1.6,"landing":[at,aim]}]
	for i in 2: guest._sample_animal(game,-1,landed)
	guest.step(game,DT)
	assert(remote.animated_cast.count==2 and not remote.attack.visible)
	guest._sample_animal(game,-1,cast)
	assert(remote.warmup==0. and not remote.attack.visible)
	for i in 4: guest.step(game,DT)
	assert(remote._echo_elapsed>0.)
	var warp:=sample(OTHER+Vector3.LEFT*300.,0)
	warp[-1]={"spores":2}
	guest._sample_animal(game,-1,warp)
	assert(remote.position==warp[0] and remote._echo_elapsed==0.)
	guest.step(game,DT)
	assert(remote._echo_elapsed==0. and remote.animated_cast.count==2)
	return true

func run() -> void:
	root.add_child(outside)
	outside.add_child(player)
	player.position=HERE
	guest._track_mark=Label3D.new()
	outside.add_child(guest._track_mark)
	var room:=Visitor.new()
	game={"room":room,"inventory":room,"estate":{"outside":outside},
		"player":player,"combat":{"target":null},"_wildlings":[]}
	if not patrol() or not warning(): return
	guest._receive_snapshot(game,"residents",{})
	assert(guest._field_pack.is_empty() and game._wildlings.is_empty())
	print("ESTATE_DISTANT_ECHO_OK near=",near_frames," distant=",far_frames)
	quit()
