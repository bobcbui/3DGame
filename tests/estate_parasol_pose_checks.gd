extends SceneTree
## Standalone, no island, network peer or graphics device required.
const Pose:=preload("res://games/princess/estate_parasol_pose.gd")
const Model:=preload("res://games/princess/assets/fauna/parasol.glb")
const Reaction:=preload("res://games/princess/estate_fauna_reaction.gd")
const Fauna:=preload("res://games/princess/estate_fauna.gd")
const DT:=1./60.
const CAST:=.86
const KIND:=15
const SIZE:=.88
var actor:=Node3D.new()
var model:=Model.instantiate() as Node3D
var body:MeshInstance3D=model.get_node("Wildling/Body")
var cap:MeshInstance3D=model.get_node("Wildling/Head")
var pose:Pose
var shapes:={}
var feet:Array[MeshInstance3D]=[]
var tip:=Vector3.ZERO
var low:=INF
var rise:=0.
var joint:=0.
var aim:=0.
var slip:=0.
var recoil:=0.

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func collect() -> void:
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var vertices:=PackedVector3Array()
		for i in part.mesh.get_surface_count():
			vertices.append_array(part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		shapes[part]=vertices
		if part.name.ends_with("Foot"): feet.append(part)
		if part==cap:
			for v:Vector3 in vertices:
				if v.y>tip.y: tip=v
	assert(feet.size()==2 and shapes.size()==8)

func gap(part:MeshInstance3D,up:Vector3) -> float:
	var axis:=part.global_basis.transposed()*up
	var height:=INF
	for p:Vector3 in shapes[part]: height=minf(height,p.dot(axis))
	return height+up.dot(part.global_position-actor.global_position)

func measure(up:Vector3) -> bool:
	assert(pose.crest().distance_to(cap.to_global(tip))<.001)
	assert(pose.crown_height(actor.position.y)>pose.crest().y-actor.position.y)
	var point:=pose.center()-actor.global_position
	var radius:=SIZE*.33
	var top:=Fauna.aim_height(KIND)+SIZE*.31-radius
	var nearest:=Vector3.UP*clampf(point.y,radius,top)
	aim=maxf(aim,point.distance_to(nearest))
	var contact:=false
	for part:MeshInstance3D in shapes:
		var h:=gap(part,up)
		low=minf(low,h)
		assert(h>-.0005,"Ground clip on %s: %.5f m"%[part.name,h])
		if part not in feet: continue
		contact=contact or h<.002
		rise=maxf(rise,h)
		var root_position:=body.to_local(part.get_parent().global_position)
		var target:=Vector3(signf(root_position.x)*.111,.323,0.)
		joint=maxf(joint,root_position.distance_to(target))
		assert(absf(part.global_basis.determinant()-SIZE*SIZE*SIZE)<.001)
	assert(contact)
	return true

func hit(up:Vector3,direction:Vector3) -> bool:
	var reaction:=Reaction.new(model,KIND,0,pose)
	var pads:={}
	for foot in feet: pads[foot]=foot.global_position
	var start:=pose.center()
	var moved:=0.
	reaction.strike(direction,1.5)
	for frame in 11:
		if frame==5: reaction.strike(direction,1.2)
		reaction.sample(DT,actor.global_basis.inverse(),pose.recoil_weight())
		moved=maxf(moved,start.distance_to(pose.center()))
		for foot in feet:
			recoil=maxf(recoil,foot.global_position.distance_to(pads[foot]))
		if not measure(up): return false
	reaction.restore()
	assert(moved>.003 and start.distance_to(pose.center())<.0001)
	return true

func traverse(up:Vector3,speed:float) -> bool:
	actor.position=Vector3(-2.,1.,5.)
	actor.rotation.y=0.
	pose.reset()
	var support:={}
	var release:=Vector3.INF
	for i in range(-89,80):
		var pace:=speed if i<0 else 0.
		if speed==0. and i<0: actor.rotation.y+=.024
		actor.position+=Vector3.BACK.slide(up).normalized()*pace*DT
		var saved:=model.transform
		var left:=maxf(0.,CAST-DT*i) if i>=0 else 0.
		if i==52: pose.landed()
		pose.pose(DT,i*.17,absf(pace),left,CAST,up,pace<0.)
		assert(saved==model.transform)
		if not measure(up): return false
		if i==22: release=pose.launch()
		if i>=22 and i<52: assert(pose.launch()==release)
		for foot in feet:
			if gap(foot,up)<.0011:
				var toe:=foot.to_global(Vector3(0.,-.096,.091))
				if support.has(foot): slip=maxf(slip,toe.distance_to(support[foot]))
				else: support[foot]=toe
			else: support.erase(foot)
		if i>7: assert(support.size()==2)
		if i in [-61,-55,29] and up!=Vector3.UP:
			if not hit(up,up.slide(Vector3.UP).normalized()): return false
		elif i in [13,22,29,52,75]:
			if not hit(up,Vector3.RIGHT if i%2 else Vector3.DOWN): return false
	return true

func cast() -> bool:
	actor.rotation.y=0.
	actor.position=Vector3(5.,3.,7.)
	pose.reset()
	var neutral:=pose.crest()
	pose.pose(DT,0.,0.,CAST*(1.-.247),CAST)
	var low_cap:=pose.crest()
	pose.pose(DT,0.,0.,CAST*(1.-Pose.RELEASE),CAST)
	var start:=pose.launch()
	assert(start.distance_to(pose.crest())<.00001)
	assert(start.y-low_cap.y>.15 and start.z-low_cap.z>.26)
	assert(near_release(start,.39,.43) and near_release(start,0.,.77))
	actor.position.x+=2.
	actor.rotation.y=1.7
	pose.pose(DT,0.,0.,.13,CAST)
	assert(start.distance_to(pose.launch())<.00001)
	actor.position.x-=2.
	actor.rotation.y=0.
	pose.reset()
	pose.pose(DT,0.,0.,.64,CAST)
	var at:=pose.crest()
	pose.cancel()
	pose.pose(0.,0.,0.,0.,CAST)
	assert(pose.crest().distance_to(at)<.0001)
	pose.pose(.20,0.,0.,0.,CAST)
	assert(pose.crest().distance_to(neutral)<.0001)
	pose.landed()
	pose.pose(.10,0.,0.,0.,CAST)
	assert(pose.recoil_weight()<.60 and pose.crest().y<neutral.y)
	pose.reset()
	assert(pose.launch().distance_to(neutral)<.0001)
	return true

func near_release(expected:Vector3,before:float,after:float) -> bool:
	pose.reset()
	if before>0.: pose.pose(DT,2.,0.,CAST*(1.-before),CAST)
	pose.pose(.105,3.,0.,CAST*(1.-after),CAST)
	return pose.launch().distance_to(expected)<.00001

func run() -> void:
	root.add_child(actor)
	actor.add_child(model)
	model.scale=Vector3.ONE*SIZE
	pose=Pose.new(model)
	collect()
	if not cast(): return
	if not traverse(Vector3.UP,3.): return
	if not traverse(Vector3(0.,.84,-.53).normalized(),1.): return
	if not traverse(Vector3(.53,.84,0.).normalized(),-2.01): return
	if not traverse(Vector3(.6615,.75,0.).normalized(),3.): return
	if not traverse(Vector3(.468,.75,.468).normalized(),3.): return
	if not traverse(Vector3(.5,.80,.5).normalized(),0.): return
	print("ESTATE_PARASOL_POSE floor=",low," lift=",rise," root=",joint," capsule=",aim,
		" toe=",slip," recoil=",recoil)
	assert(low>.0004 and rise>.08 and joint<.085 and aim<SIZE*.33 and slip<.002 and recoil<.0001)
	quit()
