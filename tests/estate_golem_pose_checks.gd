extends SceneTree
## Inspect the real imported gauntlets against an inclined floor. No combat
## controller or terrain scene is needed to verify the animation clock.
const Pose:=preload("res://games/princess/estate_golem_pose.gd")
const ANCIENT:=preload("res://games/princess/assets/fauna/ancient_golem.glb")
const YOUNG:=preload("res://games/princess/assets/fauna/young_golem.glb")
const LEGACY:=preload("res://games/cultivation/assets/models/golem.scn")
const DT:=1./60.
var actor:=Node3D.new()
var error:=0.
var deepest:=0.

func _initialize() -> void:
	create_timer(10.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func model_for(scene:PackedScene,size:float) -> Node3D:
	var model:=scene.instantiate() as Node3D
	model.scale=Vector3.ONE*size
	model.position.y=.65*size
	actor.add_child(model)
	return model

func check_strike(kind:int,normal:Vector3) -> bool:
	var size:=2. if kind==6 else .63
	var duration:=.85 if kind==6 else .47
	var model:=model_for(ANCIENT if kind==6 else YOUNG,size)
	var start:=model.transform
	var pose:=Pose.new(model,kind)
	var hands:=[model.get_node("Chest/ArmL/ElbowL/FistL"),model.get_node("Chest/ArmR/ElbowR/FistR")]
	var vertices:={}
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var points:=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			points.append_array(mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		vertices[mesh]=points
	var peak:=0.
	var hit:=ceili(duration/DT)
	for frame in hit+33:
		var remaining:=maxf(0.,duration-frame*DT)
		pose.pose(DT,frame*.05,0.,remaining,duration,0.,true,false,normal)
		assert(model.transform==start)
		for mesh:MeshInstance3D in vertices:
			var xf:=mesh.global_transform
			var low:=INF
			for p:Vector3 in vertices[mesh]:
				low=minf(low,normal.dot(xf*p-actor.global_position))
			deepest=maxf(deepest,-low)
			assert(low>-.002,"%s penetrated by %.4f at frame %d" % [mesh.name,-low,frame])
			if not mesh in hands: continue
			if frame<hit: assert(low>.0001)
			if frame>=hit and frame<hit+4:
				error=maxf(error,absf(low))
				assert(absf(low)<.001 and pose.recoil_weight()<.001)
				var impact:=pose.contacts()[hands.find(mesh)]
				assert(absf(normal.dot(impact-actor.global_position))<.001)
				var local:=actor.to_local(impact)/size
				assert(absf(absf(local.x)-Pose.HALF_SPAN)<.001 and absf(local.z-Pose.REACH)<.001)
			if normal==Vector3.UP: peak=maxf(peak,low)
	if normal==Vector3.UP:
		print("kind=",kind," fist clearance at peak=",peak," contact frame=",hit)
		assert(peak>size)
	assert(pose.recoil_weight()==1.)
	model.free()
	return true

func check_interruption() -> bool:
	var model:=model_for(ANCIENT,2.)
	var pose:=Pose.new(model,6)
	var head:=model.get_node("Chest/Head") as Node3D
	var left:=model.get_node("Chest/ArmL/ElbowL/FistL") as Node3D
	var right:=model.get_node("Chest/ArmR/ElbowR/FistR") as Node3D
	pose.pose(DT,.4,0.,.24,.85)
	var high:=left.global_position
	pose.pose(DT,.4,0.,.18,.85,0.,false,true)
	assert(high.distance_to(left.global_position)<.001)
	for i in 18:
		pose.pose(DT,.4,0.,0.,.85,0.,false,true)
		assert(left.global_position.y-actor.position.y>.6)
	assert(left.global_position.distance_to(right.global_position)<.92)
	assert(model.to_local(left.global_position).z>.31)
	var guarded:=left.global_position
	for i in 181:
		pose.pose(DT,.4,0.,0.,.85,Pose.BREAK_SECONDS-i*DT)
		if i==0: assert(guarded.distance_to(left.global_position)<.001)
		if i==90:
			assert(left.global_position.distance_to(right.global_position)>2.)
			assert(left.global_position.y<guarded.y-.5)
			assert(model.get_node("Chest").rotation.x>.36)
	var initial:=head.transform
	for i in 30:
		pose.flinch(actor.global_basis.x,1.5)
		pose.pose(DT,.4,0.,0.,.85)
		assert(absf(head.rotation.y)>.10 and absf(head.rotation.y)<.25)
	for i in 120: pose.pose(DT,.4,0.,0.,.85)
	assert(initial.is_equal_approx(head.transform))
	pose.reset()
	assert(left.position.is_equal_approx(Vector3(-.037,-.126,.028)))
	pose.pose(.25,.2,2.7,0.,.85)
	var stride:=left.global_position
	pose.pose(.25,4.2,2.7,0.,.85)
	assert(stride.distance_to(left.global_position)>.12)
	model.free()
	return true

func run() -> void:
	root.add_child(actor)
	actor.position=Vector3(14,5,-17)
	actor.rotation.y=.78
	var before:=actor.transform
	for kind in [3,6]:
		for slope:Vector3 in [Vector3.UP,Vector3(.3,1.,-.22),Vector3(-.16,1.,.42),Vector3(.36,.804,-.432)]:
			assert(check_strike(kind,actor.basis*slope.normalized()))
	assert(check_interruption())
	var old:=model_for(LEGACY,2.)
	var pose:=Pose.new(old,6)
	var rest:Transform3D=old.get_child(0).transform
	pose.pose(DT,.4,0.,.25,.85)
	assert(old.get_child(0).transform!=rest)
	pose.pose(DT,.4,0.,0.,.85)
	assert(pose.contacts().size()==2 and actor.transform==before)
	pose.reset()
	assert(old.get_child(0).transform==rest)
	actor.free()
	print("ESTATE_GOLEM_POSE_OK contact error=",error," deepest=",deepest)
	quit()
