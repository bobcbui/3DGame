extends SceneTree
## Run with --headless. Measure the imported owl itself through a timed
## approach, interrupted windup, airborne recovery and missed LAN cast.
const Owl:=preload("res://games/princess/estate_owl_pose.gd")
const Model:=preload("res://games/princess/assets/fauna/moon_owl.glb")
const Reaction:=preload("res://games/princess/estate_fauna_reaction.gd")
const SIZE:=.96
const WARN:=.60
var actor:=Node3D.new()
var model:=Model.instantiate() as Node3D
var owl:Owl
var points:={}
var closest:=INF
var wing_gap:=INF
var anchor_error:=0.
var neutral:Vector3

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func ground_gap(mesh:MeshInstance3D,up:Vector3) -> float:
	var xf:=mesh.global_transform
	var axis:=xf.basis.transposed()*up
	var low:=INF
	for p:Vector3 in points[mesh]: low=minf(low,axis.dot(p))
	return low+up.dot(xf.origin-actor.global_position)

func check_dive(fps:int,plane:Vector3) -> bool:
	owl.reset()
	var up:=actor.global_basis*plane
	var dt:=1./fps
	var hit:=ceili(WARN*fps)
	var old:=model.transform
	var peak:=-INF
	var peak_time:=0.
	var wrist:=model.get_node("Wildling/WingL/ElbowL/WristL") as Node3D
	var high:=-INF
	var low:=INF
	var original:=wrist.position
	var first_wing:=wrist.global_position
	for frame in range(-fps,hit+fps):
		var remaining:=maxf(0.,WARN-dt*frame) if frame>=0 else 0.
		var speed:=4.8 if frame<0 or frame>=hit else (11. if remaining<WARN*.57 else 0.)
		owl.pose(dt,frame*dt*9.,speed,remaining,WARN,up,frame>=hit)
		assert(model.transform==old and wrist.position==original)
		assert(owl.center().is_finite() and owl.crown_height(actor.global_position.y)>1.3)
		var height:=owl.center().y-actor.global_position.y
		if frame<0:
			high=maxf(high,wrist.global_position.y)
			low=minf(low,wrist.global_position.y)
		elif frame<hit and height>peak:
			peak=height
			peak_time=dt*frame
		if fps==60:
			for part:MeshInstance3D in points:
				var gap:=ground_gap(part,up)
				closest=minf(closest,gap)
				if part.name.begins_with("Wrist") or part.name.begins_with("Elbow") or part.name.begins_with("Wing"):
					wing_gap=minf(wing_gap,gap)
				assert(gap>.02,"%s grounded at frame %d" % [part.name,frame])
		if frame==hit:
			assert(owl.recoil_weight()<.12)
			var marks:=owl.claws()
			assert(marks.size()==2 and marks[0].distance_to(marks[1])>.34)
			for i in 2:
				var foot:=model.get_node("Wildling/Foot"+("L" if i==0 else "R")) as MeshInstance3D
				var clearance:=up.dot(marks[i]-actor.global_position)
				assert(clearance>.04 and clearance<.06)
				anchor_error=maxf(anchor_error,absf(clearance-ground_gap(foot,up)))
			if plane==Vector3.UP:
				assert(actor.to_local(marks[0]).z>.43 and height<.65)
		if frame>hit+fps*.55: assert(owl.recoil_weight()>.99)
	assert(first_wing.distance_to(wrist.global_position)>.05)
	assert(high-low>.28 and peak>1.21)
	assert(absf(peak_time-WARN*.43)<.07)
	return true

func check_echo() -> bool:
	owl.reset()
	owl.pose(.016,0.,0.,.31,WARN)
	var high:=owl.center()
	owl.cancel()
	owl.pose(0.,0.,0.,0.,WARN)
	assert(high.distance_to(owl.center())<.0001)
	for i in 19:
		owl.pose(1./60.,0.,0.,0.,WARN)
		assert(owl.claws()[0].y-actor.global_position.y>.22)
	owl.landed()
	owl.pose(.115,0.,0.,0.,WARN)
	var marks:=owl.claws()
	assert(marks[0].y-actor.global_position.y<.06)
	var center:=owl.center()
	model.position.y+=.2
	assert(absf(owl.center().y-center.y-.2)<.00001)
	model.position.y-=.2
	# Recoil may bend the meshes but must not feed back into the next pose.
	var reaction:=Reaction.new(model,22)
	reaction.strike(Vector3.DOWN,1.5)
	reaction.sample(.018,actor.global_basis.inverse(),owl.recoil_weight())
	assert(owl.center().y<center.y and owl.claws()[0].y>actor.global_position.y)
	reaction.restore()
	assert(owl.claws()[0].is_equal_approx(marks[0]))
	for i in 9: owl.pose(.09,0.,0.,0.,WARN)
	assert(owl.claws()[0].y-actor.global_position.y>.24)
	owl.reset()
	assert(owl.center().is_equal_approx(neutral))
	return true

func run() -> void:
	root.add_child(actor)
	actor.position=Vector3(16.,8.,-25.)
	actor.rotation.y=.73
	actor.set_meta("space_wolf",219)
	model.scale=Vector3.ONE*SIZE
	actor.add_child(model)
	owl=Owl.new(model)
	neutral=owl.center()
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var data:=PackedVector3Array()
		for i in mesh.mesh.get_surface_count():
			data.append_array(mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		points[mesh]=data
	for fps in [20,60,144]:
		if not check_dive(fps,Vector3.UP): return
	for n in [Vector3(.55,.8,0.),Vector3(0.,.8,.55),Vector3(.5,.8,-.5),Vector3(-.5,.8,.5)]:
		if not check_dive(60,n.normalized()): return
	assert(anchor_error<.002 and wing_gap>.06)
	if not check_echo(): return
	print("ESTATE_OWL_POSE_OK 20/60/144 fps lowest=",closest," wing gap=",wing_gap," claw error=",anchor_error)
	quit()
