extends SceneTree
## Inspect the actual island moth, including its companion-sized instance.
## Run without the estate scene or a rendering device.
const Pose:=preload("res://games/princess/estate_moth_pose.gd")
const Model:=preload("res://games/princess/assets/fauna/star_moth.glb")
const Reaction:=preload("res://games/princess/estate_fauna_reaction.gd")
const Pet:=preload("res://games/princess/estate_pet_view.gd")
const DT:=1./60.
const CAST:=.86
var actor:=Node3D.new()
var model:=Model.instantiate() as Node3D
var flight:Pose
var body:MeshInstance3D=model.get_node("Wildling/Body")
var wing:MeshInstance3D=model.get_node("Wildling/WingR")
var shapes:={}
var gap:=INF
var anchor:=Vector3.INF
var folded:=0.
var spread:=0.

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func geometry() -> void:
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var vertices:=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			var points:PackedVector3Array=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			vertices.append_array(points)
			if mesh==body and mesh.mesh.surface_get_material(i).resource_name=="Runes":
				# The central vertex of the star is furthest forward.
				for p:Vector3 in points:
					if not anchor.is_finite() or p.z>anchor.z: anchor=p
		shapes[mesh]=vertices
	assert(anchor.is_finite())

func surface(up:Vector3) -> void:
	for mesh:MeshInstance3D in shapes:
		var xf:=mesh.global_transform
		var axis:=xf.basis.transposed()*up
		var low:=INF
		for p:Vector3 in shapes[mesh]: low=minf(low,axis.dot(p))
		low+=up.dot(xf.origin-actor.global_position)
		gap=minf(gap,low)
		assert(low>.01,"%s clipped the hill by %.4f"%[mesh.name,-low])
	assert(flight.source().distance_to(body.to_global(anchor))<.001)

func half_span() -> float:
	var high:=0.
	var xf:=actor.global_transform.affine_inverse()*wing.global_transform
	for p:Vector3 in shapes[wing]: high=maxf(high,(xf*p).x)
	return high

func cycle(plane:Vector3) -> bool:
	flight.reset()
	var up:=actor.global_basis*plane
	var start:=model.transform
	var reaction:=Reaction.new(model,21)
	var rear:=wing.get_node("HindWingR") as Node3D
	var feeler:=model.get_node("Wildling/Head/AntennaR") as Node3D
	var tail:=model.get_node("Wildling/Tail") as Node3D
	var lag:=Vector2(INF,-INF)
	var sweep:=Vector2(INF,-INF)
	var pulse:=Vector2(INF,-INF)
	var raised:=Vector3.ZERO
	for frame in range(-44,89):
		var remaining:=maxf(0.,CAST-frame*DT) if frame>=0 else 0.
		var speed:=3.6 if frame<-18 or frame>54 else 0.
		flight.pose(DT,frame*.09,speed,remaining,CAST,up,frame>54)
		assert(model.transform==start and flight.center().is_finite())
		assert(flight.crown_height(actor.global_position.y)>1.4)
		surface(up)
		if frame<0:
			lag.x=minf(lag.x,rear.rotation.z)
			lag.y=maxf(lag.y,rear.rotation.z)
			sweep.x=minf(sweep.x,feeler.rotation.x)
			sweep.y=maxf(sweep.y,feeler.rotation.x)
			pulse.x=minf(pulse.x,tail.rotation.x)
			pulse.y=maxf(pulse.y,tail.rotation.x)
		if frame==18:
			raised=flight.source()
			assert(flight.recoil_weight()<=.56)
			if plane==Vector3.UP: folded=half_span()
		if frame==29:
			assert(flight.source().y<raised.y-.21)
			if plane==Vector3.UP: spread=half_span()
		if frame in [-41,-22,18,29,52,73,81]:
			var before:=flight.source()
			reaction.strike(Vector3.DOWN,1.5)
			reaction.sample(.02,actor.global_basis.inverse(),flight.recoil_weight())
			assert(flight.source().y<before.y-.025)
			surface(up)
			reaction.restore()
			assert(flight.source().distance_to(before)<.0001)
	assert(lag.y-lag.x>.25 and sweep.y-sweep.x>.18 and pulse.y-pulse.x>.17)
	assert(flight.recoil_weight()==1.)
	return true

func interruptions() -> bool:
	flight.reset()
	var idle:=flight.source()
	flight.pose(DT,0.,0.,CAST*(1.-Pose.OPEN),CAST)
	var at:=flight.source()
	var high:=flight.crown_height(actor.global_position.y)
	var closed:=wing.global_transform
	flight.cancel()
	flight.pose(0.,0.,0.,0.,CAST)
	assert(wing.global_transform.is_equal_approx(closed))
	assert(absf(high-flight.crown_height(actor.global_position.y))<.001)
	for i in 12:
		flight.pose(DT,0.,0.,0.,CAST)
		assert(flight.source().distance_to(at)<.07)
		at=flight.source()
	assert(flight.recoil_weight()==1.)
	flight.reset()
	assert(flight.source().is_equal_approx(idle))
	# A delayed confirmation should start with the same outstretched
	# silhouette as a full cast, independent of the visitor's wing phase.
	flight.pose(DT,3.,0.,.005,CAST)
	flight.pose(DT,3.,0.,0.,CAST)
	var open:=wing.global_transform
	flight.reset()
	flight.landed()
	flight.pose(.12,2.,3.6,0.,CAST)
	assert(open.is_equal_approx(wing.global_transform))
	return true

func companion() -> bool:
	var view:=Pet.new()
	root.add_child(view)
	view.setup("star_moth")
	var front:=view._rig.right
	var back:=front.get_node("HindWingR") as Node3D
	var rest:=back.global_transform
	var pivot:=front.position
	for i in 5: view.step(DT,4.)
	assert(front.position==pivot and not back.global_transform.is_equal_approx(rest))
	view.strike(Vector3(0.,1.,5.))
	view.step(DT,1.)
	assert(view._shots.has_node("CompanionStrike"))
	view.setup("river_kingfisher")
	view.setup("star_moth")
	assert(view._rig.right.has_node("HindWingR") and view._shots.get_child_count()==0)
	view.free()
	return true

func run() -> void:
	root.add_child(actor)
	actor.set_meta("space_wolf",219)
	actor.position=Vector3(-48.,1.5,70.)
	actor.rotation.y=.92
	model.scale=Vector3.ONE*.96
	actor.add_child(model)
	flight=Pose.new(model)
	geometry()
	for slope in [Vector3.UP,Vector3(.58,.86,0.),Vector3(0.,.8,.55),Vector3(.5,.8,-.5),Vector3(-.5,.8,.5)]:
		if not cycle(slope.normalized()): return
	assert(spread>folded*1.46)
	if not interruptions() or not companion(): return
	print("ESTATE_MOTH_POSE_OK wingspan=",2.*folded," -> ",2.*spread," clearance=",gap," star=",anchor)
	quit()
