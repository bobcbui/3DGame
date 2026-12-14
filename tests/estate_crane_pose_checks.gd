extends SceneTree
## Real imported feet and primary feathers. Sweep through an approach,
## a 470 ms cast, a miss or hit, and the sideways recovery in one pass.
const Crane:=preload("res://games/princess/estate_crane_pose.gd")
const Model:=preload("res://games/princess/assets/fauna/frost_crane.glb")
const DT:=1./60.
const SIZE:=1.06
const WARN:=.47
const STOP:=57
const HIT:=STOP+29
var actor:=Node3D.new()
var model:=Model.instantiate() as Node3D
var body:Node3D=model.get_node("Body")
var head:MeshInstance3D=body.get_node("Neck/Head")
var feet:Array[MeshInstance3D]=[]
var wings:Array[MeshInstance3D]=[]
var vertices:={}
var impact:=Vector2(INF,-INF)
var chest:=Vector2(INF,-INF)
var clearance:=INF

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func lowest(mesh:MeshInstance3D,normal:Vector3) -> float:
	var xf:=mesh.global_transform
	# Project the ground normal into the mesh once per frame.
	var axis:=xf.basis.transposed()*normal
	var low:=INF
	for p:Vector3 in vertices[mesh]: low=minf(low,axis.dot(p))
	return low+normal.dot(xf.origin-actor.global_position)

func exercise(pose:Crane,normal:Vector3,walking:bool) -> bool:
	pose.reset()
	var reference:=model.transform
	var up:=actor.global_basis*normal
	var wing:MeshInstance3D=body.get_node("WingL/ElbowL/WristL")
	var foot:=feet[0]
	var tip_low:=INF
	var tip_high:=-INF
	var raised:=0.
	var stepped:=0.
	var last:=wing.global_position
	for frame in 126:
		var speed:=1. if walking else 5.1
		if frame>=STOP: speed=0. if frame<HIT+3 else 5.1
		var left:=maxf(0.,WARN-(frame-STOP)*DT) if frame>=STOP else 0.
		pose.pose(DT,float(frame)*.16,speed,left,WARN,up,frame>=HIT+3)
		assert(model.transform==reference)
		assert(wing.global_position.distance_to(last)<.35)
		last=wing.global_position
		var crown:float=(head.global_transform*head.get_aabb()).end.y-actor.global_position.y
		var top:=pose.crown_height(actor.global_position.y)
		assert(top>=crown+.059*SIZE and top<=2.05*SIZE)
		if frame>=STOP+18 and frame<=HIT: assert(top>1.96*SIZE)
		chest.x=minf(chest.x,body.position.y*SIZE)
		chest.y=maxf(chest.y,body.position.y*SIZE)
		for toe in feet:
			var sole:=lowest(toe,up)
			assert(sole>-.001)
			if frame>=STOP+16 and frame<=HIT: assert(sole<.012)
			if frame>=15 and frame<STOP:
				if walking: stepped=maxf(stepped,sole)
				else: assert(sole>.18)
		for segment in wings:
			var gap:=lowest(segment,up)
			clearance=minf(clearance,gap)
			assert(gap>.01)
			if frame==HIT and segment.name.begins_with("Wrist"):
				impact.x=minf(impact.x,gap)
				impact.y=maxf(impact.y,gap)
				assert(gap>.09 and gap<.21)
		if frame>=15 and frame<STOP and not walking:
			tip_low=minf(tip_low,wing.global_position.y)
			tip_high=maxf(tip_high,wing.global_position.y)
			assert(actor.to_local(foot.global_position).z<-.5)
		if frame==STOP+18:
			raised=up.dot(wing.global_position-actor.global_position)
			assert(raised>1.1)
		if frame==HIT:
			assert(raised-up.dot(wing.global_position-actor.global_position)>.52)
			assert(pose.recoil_weight()<.14)
		if frame==HIT+32:
			assert(body.rotation.y>.75 and body.rotation.z>.1)
			assert(head.global_basis.z.normalized().dot(actor.global_basis.z)>.85)
	if walking: assert(stepped>.065)
	else: assert(tip_high-tip_low>.28)
	return true

func run() -> void:
	root.add_child(actor)
	actor.position=Vector3(29.,6.,51.)
	actor.rotation.y=.72
	model.scale=Vector3.ONE*SIZE
	actor.add_child(model)
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.name.begins_with("Foot"): feet.append(mesh)
		elif mesh.name.begins_with("Wing") or mesh.name.begins_with("Elbow") or mesh.name.begins_with("Wrist"):
			wings.append(mesh)
		else: continue
		var points:=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			points.append_array(mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		vertices[mesh]=points
	assert(feet.size()==2 and wings.size()==6)
	var pose:=Crane.new(model)
	var folded:=body.get_node("WingR/ElbowR/WristR") as Node3D
	var rest:=folded.global_transform
	assert(absf(actor.to_local(rest.origin).x)<.4)
	if not exercise(pose,Vector3.UP,true): return
	for slope in [Vector3.UP,Vector3(.55,.85,0.),Vector3(0.,.85,-.55),Vector3(.5,.8,.5),Vector3(-.5,.8,-.5)]:
		if not exercise(pose,slope.normalized(),false): return
	assert(chest.x>.80 and chest.y<1.15)
	pose.reset()
	assert(folded.global_transform.is_equal_approx(rest))
	var neutral:=head.transform
	pose.flinch(actor.global_basis.x,1.5)
	for i in 4: pose.pose(DT,0.,0.,0.,WARN)
	assert(head.rotation.y>.08)
	for i in 72: pose.pose(DT,0.,0.,0.,WARN)
	assert(head.transform.is_equal_approx(neutral))
	print("ESTATE_CRANE_POSE_OK impact frame=",HIT-STOP," tips=",impact," chest=",chest," wing clearance=",clearance)
	quit()
