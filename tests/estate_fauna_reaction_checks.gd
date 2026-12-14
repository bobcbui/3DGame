extends SceneTree
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Fx:=preload("res://games/princess/estate_skill_fx.gd")
const STEP:=1./60.
const PAD:=Vector3(0,-.768,.075)

func _initialize() -> void:
	create_timer(20,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func spawn(kind:int) -> Beast:
	var b:=Beast.new()
	b.setup(Vector3.ZERO,kind)
	b.in_vault=true
	root.add_child(b)
	return b

# Use mesh vertices here: a planted paw alone would miss a grounded tail.
func lowest_y(model:Node3D) -> float:
	var low:=INF
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var pose:=part.global_transform
		for surface in part.mesh.get_surface_count():
			var points:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for p in points: low=minf(low,(pose*p).y)
	return low

func wolf_drop(id:int) -> Array[float]:
	var wolf:=spawn(5)
	wolf.set_meta("space_wolf",id)
	Beast.Rig.pose_wolf(wolf.visual,STEP,0.,0.)
	var neck:=wolf.visual.get_node("WolfMask") as Node3D
	var leg:=wolf.visual.get_node("LFront") as Node3D
	var nose:=Vector3(0,.1,.69)
	var muzzle:=neck.global_transform*nose
	var shoulder:=leg.global_position
	var pad:=leg.global_transform*PAD
	var curve:Array[float]=[]
	var low:=0.
	wolf.react_to_hit(Vector3.DOWN,1.)
	for i in 23:
		var drift:=leg.global_position-shoulder
		curve.append(drift.y)
		low=minf(low,(neck.global_transform*nose-muzzle).y)
		assert(drift.slide(Vector3.UP).length()<.001)
		assert((leg.global_transform*PAD).distance_to(pad)<.001)
		wolf._process(STEP)
	assert(low<-.16 and low>-.28)
	assert(curve.front()<0. and curve.min()<-.06 and curve.max()>.009 and curve.back()==0.)
	assert(not wolf.is_processing())
	wolf.free()
	return curve

func extremity(part:MeshInstance3D,axis:Vector3) -> Vector3:
	var tip:=Vector3.ZERO
	for i in part.mesh.get_surface_count():
		for vertex:Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			if vertex.dot(axis)>tip.dot(axis): tip=vertex
	return tip

# Interrupt the face, chest and tail at different points of their curves.
# Sample both the instant the direction changes and every displayed frame.
func check_combo(kind:int) -> void:
	var b:=spawn(kind)
	b.sample_echo(Vector3.ZERO,0.,0.,.1)
	b.follow_echo(STEP)
	var wolf:=kind==5
	var head:MeshInstance3D=b.visual.get_node("WolfMask/Geometry") if wolf else b.visual.find_child("crest_stag",true,false)
	var tail:=b.visual.get_node("Tail/Geometry") as MeshInstance3D
	var nose:=extremity(head,Vector3.BACK if wolf else Vector3.UP)
	var brush:=extremity(tail,Vector3.FORWARD)
	var pad:=Beast.Rig.WolfPose.PAD if wolf else Beast.Rig.StagPose.SOLE
	var feet:Dictionary[Node3D,Vector3]={}
	for limb in (["LFront","RFront","LHind","RHind"] if wolf else ["LeftFront","RightFront","LeftHind","RightHind"]):
		var leg:=b.visual.get_node(limb) as Node3D
		feet[leg]=leg.global_transform*pad
	var jump:=0.
	var slip:=0.
	var peak:=Vector2.ZERO
	var rest:=head.global_transform
	for frames in [3,5,8,12,15]:
		var previous:=head.global_transform*nose
		var last_tail:=tail.global_transform*brush
		for hit in 12:
			b.react_to_hit(Vector3.LEFT if hit%2 else Vector3.RIGHT,1.4)
			if hit>0:
				jump=maxf(jump,previous.distance_to(head.global_transform*nose))
				jump=maxf(jump,last_tail.distance_to(tail.global_transform*brush))
			for i in frames:
				b._process(STEP)
				if hit>0:
					peak.x=maxf(peak.x,previous.distance_to(head.global_transform*nose))
					peak.y=maxf(peak.y,last_tail.distance_to(tail.global_transform*brush))
				previous=head.global_transform*nose
				last_tail=tail.global_transform*brush
				for leg in feet:
					slip=maxf(slip,feet[leg].distance_to(leg.global_transform*pad))
		b._process(.6)
		assert(head.global_transform.is_equal_approx(rest))
	assert(jump<.0001 and slip<.001)
	assert(peak.x>.1 and peak.x<.43 and peak.y>.03 and peak.y<.26)
	print("FAUNA_COMBO kind=",kind," jump=",jump," peak/frame=",peak," slip=",slip)
	# A lethal follow-up detaches the model during recoil. The same pose
	# should survive the change of parent until the dissolve takes over.
	var field:=Node3D.new()
	root.add_child(field)
	field.rotation.y=.41
	b.react_to_hit(Vector3.LEFT,1.)
	b._process(.032)
	var final_pose:=head.global_transform
	var remnant:=b.visual
	b.health=0
	remnant.reparent(field,true)
	b._process(STEP)
	b.free()
	await process_frame
	assert(head.global_transform.is_equal_approx(final_pose))
	Fx.dissolve(remnant,Vector3.ZERO,2.,Color.WHITE)
	await create_timer(.1).timeout
	assert(head.global_transform.is_equal_approx(final_pose))
	await create_timer(.5).timeout
	assert(not is_instance_valid(remnant))
	field.free()

func run() -> void:
	await check_combo(5)
	await check_combo(4)
	var moved:=0
	var peak_slip:=0.
	var ground_loss:=0.
	var peaks:=[]
	for id in [-3,-2,-1]:
		var curve:=wolf_drop(id)
		assert(curve==wolf_drop(id))
		peaks.append(curve.find(curve.min()))
	assert(peaks[0]<peaks[1] and peaks[1]<peaks[2] and peaks[2]-peaks[0]<=3)
	for kind in Beast.SPECIES.size():
		var b:=spawn(kind)
		b.rotation.y=.68
		if kind==5: Beast.Rig.pose_wolf(b.visual,STEP,0.,0.)
		var before:={}
		for joint in b.visual.find_children("*","Node3D",true,false):
			before[joint]=joint.transform
		var at:=b.transform
		var model:=b.visual.transform
		var col:=b.get_child(0) as CollisionShape3D
		var collision:=col.transform
		var floor_y:=minf(.10,lowest_y(b.visual))
		b.react_to_hit(Vector3.DOWN,1.5)
		var compressed:=false
		for i in 6:
			b._process(.023)
			ground_loss=maxf(ground_loss,floor_y-lowest_y(b.visual))
			for joint:Node3D in before:
				assert(joint.transform.is_finite())
				if not joint.transform.is_equal_approx(before[joint]): compressed=true
				if Beast.Fauna.is_slime(kind) and joint.name=="Body":
					var rest:Transform3D=before[joint]
					assert(is_equal_approx(joint.basis.determinant(),rest.basis.determinant()))
		assert(compressed and ground_loss<.0025,Beast.SPECIES[kind][0])
		b._process(.5)
		for joint:Node3D in before: assert(joint.transform==before[joint])
		b.react_to_hit(Vector3.RIGHT,1.5)
		b._process(.04)
		var changed:=false
		for joint:Node3D in before:
			assert(joint.transform.is_finite())
			if not joint.transform.is_equal_approx(before[joint]): changed=true
		if changed: moved+=1
		assert(changed,Beast.SPECIES[kind][0])
		var interrupted:={}
		for joint:Node3D in before: interrupted[joint]=joint.transform
		for i in 36:
			if i%3==0: b.react_to_hit(Vector3.LEFT if i%2 else Vector3.FORWARD,1.5)
			if i==0:
				for joint:Node3D in interrupted:
					assert(joint.transform.is_equal_approx(interrupted[joint]),str(kind," interrupted ",joint.name))
			b._process(STEP)
			if kind==5:
				for key in ["LFront","LHind","RFront","RHind"]:
					var leg:=b.visual.get_node(key) as Node3D
					var prior:Transform3D=before[leg]
					peak_slip=maxf(peak_slip,(prior*PAD).distance_to(leg.transform*PAD))
		assert(b.transform==at and b.visual.transform==model and col.transform==collision)
		b._process(.5)
		assert(not b.is_processing())
		for joint:Node3D in before: assert(joint.transform==before[joint])
		b.free()
	assert(peak_slip<.001)
	var wolf:=spawn(5)
	wolf.rotation.y=PI*.5
	var neck:=wolf.visual.get_node("WolfMask") as Node3D
	var rest:=neck.global_position
	wolf.react_to_hit(Vector3.RIGHT,1.)
	wolf._process(.042)
	assert(neck.global_position.x>rest.x+.08)
	wolf.react_to_hit(Vector3.LEFT,1.)
	wolf._process(.042)
	assert(neck.global_position.x<rest.x-.08)
	wolf.free()
	var tiger:=spawn(7)
	var recoil:=[]
	for move in [Beast.TigerMove.POUNCE,Beast.TigerMove.WARN,Beast.TigerMove.EXPOSED]:
		tiger.tiger_move=move
		tiger.tiger_time=.27
		tiger.pose_tiger(0.)
		var idle:=tiger.tiger_head.transform
		tiger.react_to_hit(Vector3.FORWARD,1.)
		tiger._process(.05)
		recoil.append(tiger.tiger_head.position.distance_to(idle.origin))
		tiger._process(.6)
		assert(tiger.tiger_head.transform==idle)
	assert(recoil[2]>recoil[1]*2 and recoil[1]>recoil[0])
	tiger.free()
	# An intermittent remote snapshot must not preserve the hit pose or
	# accumulate it into the next stride.
	var echo:=spawn(5)
	var reference_echo:=spawn(5)
	for b in [echo,reference_echo]:
		b.echo_position=Vector3(5.,0.,-4.)
		b.echo_speed=4.
		b.echo_heading=.9
	echo.react_to_hit(Vector3.DOWN,.94)
	for i in 30:
		if i%3==0:
			echo.follow_echo(STEP*3.)
			reference_echo.follow_echo(STEP*3.)
		await physics_frame
	assert(not echo.is_processing() and echo.transform==reference_echo.transform)
	for key in ["WolfMask","Tail","RFront","LHind","mantle_wolf"]:
		assert(echo.visual.get_node(key).transform==reference_echo.visual.get_node(key).transform)
	echo.free()
	reference_echo.free()
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	for kind in [4,5,7,11,48]:
		var b:=spawn(kind)
		var control:=spawn(kind)
		var player:=Vector3.BACK*(8. if kind==7 else 2.)
		for i in 155:
			if i%6==0: b.react_to_hit(Vector3(-.68,0,-1) if i%12 else Vector3.DOWN,.95)
			var actual:=b.step(STEP,player)
			var reference:=control.step(STEP,player)
			b._process(STEP)
			assert(actual==reference and b.warmup==control.warmup and b.transform==control.transform)
			assert(b.tiger_move==control.tiger_move and b.tiger_dir==control.tiger_dir)
			if b.telegraph:
				assert(b.telegraph.visible==control.telegraph.visible)
				assert(b.telegraph.global_transform==control.telegraph.global_transform)
			await physics_frame
		b._process(.6)
		for part:Node3D in b.visual.find_children("*","Node3D",true,false):
			var other:=control.visual.get_node(b.visual.get_path_to(part)) as Node3D
			assert(part.transform.is_equal_approx(other.transform),str(kind," ",part.name))
		control.free()
		# A lethal follow-up may reparent the model before dissolving it.
		b.react_to_hit(Vector3.FORWARD,.8)
		var remnant:=b.visual
		remnant.reparent(floor_body,true)
		b.health=0
		b.react_to_hit(Vector3.LEFT,1.5)
		b._process(STEP)
		b.free()
		remnant.free()
	print("ESTATE_FAUNA_REACTION_OK species=",moved," pad drift=",peak_slip," tiger=",recoil,
		" overhead peak frames=",peaks," ground loss=",ground_loss)
	quit()
