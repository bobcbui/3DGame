extends SceneTree
## Exercise the actual limb links, not just their pivot heights. All walks
## take place on a plane without creating the island or a rendering device.
const Model:=preload("res://games/princess/assets/fauna/pond_turtle.glb")
const Pose:=preload("res://games/princess/estate_pond_turtle_pose.gd")
const Reaction:=preload("res://games/princess/estate_fauna_reaction.gd")
const DT:=1./60.
const WINDUP:=.86
const SIZE:=1.20
var actor:=Node3D.new()
var model:=Model.instantiate() as Node3D
var shell:MeshInstance3D=model.get_node("Wildling/Body")
var pose:Pose
var shapes:={}
var feet:Array[MeshInstance3D]=[]
var rest:={}
var gem:=Vector3.ZERO
var drift:=0.
var twist:=0.
var recoil_slip:=0.
var min_body:=INF
var min_foot:=INF
var high_step:=0.
var drop:=0.

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func geometry() -> void:
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var points:=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			var vertices:PackedVector3Array=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			points.append_array(vertices)
			if mesh==shell:
				for p:Vector3 in vertices:
					if p.y>gem.y: gem=p
		shapes[mesh]=points
		if mesh.name.ends_with("Foot"): feet.append(mesh)
		if mesh.name.ends_with("Lower") or mesh.name.ends_with("Foot"): rest[mesh]=mesh.position
	assert(feet.size()==4 and rest.size()==8)

func clearance(mesh:MeshInstance3D,up:Vector3) -> float:
	var xf:=mesh.global_transform
	var axis:=xf.basis.transposed()*up
	var low:=INF
	for point:Vector3 in shapes[mesh]: low=minf(low,axis.dot(point))
	return low+up.dot(xf.origin-actor.global_position)

func measure(up:Vector3) -> bool:
	assert(pose.crest().distance_to(shell.to_global(gem))<.001)
	assert(pose.crown_height(actor.global_position.y)>pose.crest().y-actor.global_position.y)
	for mesh:MeshInstance3D in shapes:
		var gap:=clearance(mesh,up)
		if mesh in feet:
			min_foot=minf(min_foot,gap)
			high_step=maxf(high_step,gap)
		else: min_body=minf(min_body,gap)
		assert(gap>-.001,"%s entered the floor by %.4fm"%[mesh.name,-gap])
		if mesh in rest:
			assert(mesh.position.is_equal_approx(rest[mesh]))
			assert(absf(mesh.global_basis.determinant()-SIZE*SIZE*SIZE)<.001)
	return true

func impact(up:Vector3,direction:Vector3) -> bool:
	var reaction:=Reaction.new(model,20,0,pose)
	var planted:={}
	for foot in feet: planted[foot]=foot.global_position
	var at:=pose.crest()
	reaction.strike(direction,1.5)
	var moved:=0.
	for i in 9:
		reaction.sample(DT,actor.global_basis.inverse(),pose.recoil_weight())
		moved=maxf(moved,at.distance_to(pose.crest()))
		for foot in feet: recoil_slip=maxf(recoil_slip,planted[foot].distance_to(foot.global_position))
		if not measure(up): return false
	reaction.restore()
	assert(at.distance_to(pose.crest())<.0001 and moved>.002)
	for foot in feet: assert(planted[foot].distance_to(foot.global_position)<.0001)
	return true

func walk(up:Vector3,speed:float) -> bool:
	actor.position=Vector3(-3.,1.2,7.)
	actor.rotation.y=0.
	pose.reset()
	var planted:={}
	var claws:={}
	var head:=model.get_node("Wildling/Neck/Head") as Node3D
	var neck:=head.position.z
	var raised:=0.
	var drawn:=0.
	var hit:=ceili(WINDUP/DT)
	for frame in range(-95,hit+34):
		var pace:=speed if frame<0 else 0.
		actor.position+=Vector3.BACK.slide(up).normalized()*pace*DT
		if speed==0. and frame<0: actor.rotation.y+=.024
		var remaining:=maxf(0.,WINDUP-frame*DT) if frame>=0 else 0.
		var original:=model.transform
		pose.pose(DT,.16*frame,absf(pace),remaining,WINDUP,up,pace<0.)
		assert(model.transform==original)
		if not measure(up): return false
		var supports:=0
		for foot in feet:
			if clearance(foot,up)<.002:
				supports+=1
				var toe:=foot.to_global(Vector3(0.,-.076,.12))
				if planted.has(foot):
					var slip:Vector3=foot.global_position-planted[foot]
					drift=maxf(drift,slip.slide(up).length())
					twist=maxf(twist,toe.distance_to(claws[foot]))
				else: claws[foot]=toe
				planted[foot]=foot.global_position
			else: planted.erase(foot)
		assert(supports>=2)
		if frame>=10: assert(supports==4)
		var height:=up.dot(pose.crest()-actor.global_position)
		if frame==22:
			if not impact(up,Vector3.RIGHT): return false
		if frame==42:
			assert(head.position.z<neck-.06)
			drawn=height
		if frame==48:
			raised=height
			assert(raised>drawn+.095)
		if frame==hit:
			drop=raised-height
			assert(drop>.16 and pose.recoil_weight()<.13)
			if not impact(up,Vector3.DOWN): return false
		if frame==hit+31:
			assert(head.position.z>neck-.001)
			if not impact(up,Vector3.FORWARD): return false
	return true

func interrupt() -> bool:
	actor.rotation.y=0.
	pose.reset()
	var neutral:=pose.crest()
	pose.pose(DT,0.,0.,.063,WINDUP)
	var lift:=pose.crest()
	pose.cancel()
	pose.pose(0.,0.,0.,0.,WINDUP)
	assert(lift.distance_to(pose.crest())<.0001)
	for i in 15:
		pose.pose(DT,0.,0.,0.,WINDUP)
		assert(pose.crest().y>=neutral.y-.001)
	pose.landed()
	pose.pose(.13,0.,0.,0.,WINDUP)
	assert(pose.crest().y<neutral.y-.085)
	pose.reset()
	assert(pose.crest().is_equal_approx(neutral))
	return true

func run() -> void:
	root.add_child(actor)
	model.scale=Vector3.ONE*SIZE
	actor.add_child(model)
	pose=Pose.new(model)
	geometry()
	if not walk(Vector3.UP,2.4): return
	if not walk(Vector3(0.,.84,-.53).normalized(),1.): return
	if not walk(Vector3(.53,.84,0.).normalized(),-1.6): return
	if not walk(Vector3(.5,.80,.5).normalized(),0.): return
	if not interrupt(): return
	print("ESTATE_POND_TURTLE_POSE drop=",drop," foot=",min_foot," body=",min_body,
		" stride=",high_step," hold drift=",drift," toe=",twist," recoil drift=",recoil_slip)
	assert(min_foot>.0005 and high_step>.078 and drift<.001 and twist<.002 and recoil_slip<.0001)
	quit()
