extends SceneTree
## Advance the actual wildling and its LAN receiver without loading the island.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Activities:=preload("res://games/princess/space_activities.gd")
const Quake:=preload("res://games/princess/estate_quake.gd")
const DT:=1./60.
const NEAR:=Vector3(0.,0.,1.15)
var failures:=0

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func check(ok:bool,message:String) -> void:
	if ok: return
	failures+=1
	push_error(message)

func spawn(kind:int) -> Beast:
	var beast:=Beast.new()
	beast.setup(Vector3.ZERO,kind)
	beast.in_vault=true # flat floor, no island geography or terrain streaming
	root.add_child(beast)
	return beast

func waves(beast:Beast) -> int:
	var n:=0
	for child in beast.get_children():
		if child is Quake: n+=1
	return n

# Exercise a real hit reaction during windup. The forearms can flinch but the
# last part of the windup and the two contacts stay fixed when prey sidesteps.
func strike(kind:int,dodge:bool) -> void:
	var b:=spawn(kind)
	var label:="kind %d dodge %s "%[kind,dodge]
	check(b.step(DT,NEAR)==0 and b.warmup==b.windup_duration(),label+"windup")
	var warn:=b.telegraph
	var radius:=b.attack_range+Beast.REACH_MARGIN
	check(warn.visible and is_equal_approx(warn.material_override.get_shader_parameter("radius"),radius),
		label+"preview radius")
	var locked:=false
	var yaw:=0.
	var center:=Vector3.ZERO
	var flinched:=false
	var frames:=0
	while b.warmup>DT+.000001 and frames<90:
		frames+=1
		if not locked and b.warmup<b.windup_duration()*.30:
			locked=true
			yaw=b.rotation.y
			center=warn.global_position
			b.react_to_hit(Vector3.RIGHT,.9)
		var aim:=Vector3.RIGHT if locked else NEAR
		var hit:=b.step(DT,aim)
		b._process(DT)
		check(hit==0 and b.slams==0 and waves(b)==0 and warn.visible,label+"early impact")
		if locked:
			check(is_equal_approx(b.rotation.y,yaw) and warn.global_position.distance_to(center)<.002,
				label+"warning moved during downswing")
			flinched=flinched or absf(b.visual.get_node("Chest/Head").rotation.y)>.001
	check(locked and flinched,label+"missing hit reaction")
	# Exit or stay just inside the painted edge on the damage frame only.
	var target:=b.position+Vector3.RIGHT*(radius+(.02 if dodge else -.02))
	var damage:=b.step(maxf(DT,b.warmup),target)
	b._process(DT)
	var expected:=0 if dodge else (24 if kind==6 else 10)
	check(damage==expected and b.warmup==0. and b.recovery>0.,label+"damage %s"%damage)
	check(b.slams==1 and waves(b)==1 and not warn.visible,label+"missing or repeated quake")
	check(is_equal_approx(b.rotation.y,yaw),label+"turned on contact")
	var wave:=b.get_node_or_null("Quake") as Quake
	if wave:
		check(wave.top_level and wave.mesh==warn.mesh and wave.material_override!=warn.material_override,
			label+"impact lost the preview surface")
		var marks:Vector4=wave.material_override.get_shader_parameter("knuckles")
		for side in ["L","R"]:
			var hand:MeshInstance3D=b.visual.get_node("Chest/Arm%s/Elbow%s/Fist%s"%[side,side,side])
			var local:=Vector3(-.011 if side=="L" else .011,hand.get_aabb().position.y,.056)
			var point:=wave.to_local(hand.to_global(local))
			var imprint:=Vector2(marks.x,marks.y) if side=="L" else Vector2(marks.z,marks.w)
			check(Vector2(point.x,point.z).distance_to(imprint*radius)<.012 and absf(hand.to_global(local).y)<.012,
				label+"knuckle missed its ground imprint "+side)
	else: check(false,label+"missing named Quake node")
	for i in 80:
		check(b.step(DT,NEAR)==0 and b.warmup==0. and b.slams==1 and waves(b)==1,
			label+"repeated hit in recovery")
	if wave:
		b.position+=Vector3.RIGHT*2.
		check(wave.global_position.distance_to(center)<.002,label+"wave followed actor")
		wave._process(Quake.LIFE+.01)
		check(wave.is_queued_for_deletion(),label+"expired wave retained")
	print("QUAKE_CONTACT ",label,"damage=",damage," slams=",b.slams)
	b.free()

func ward() -> void:
	var b:=spawn(6)
	b.step(DT,NEAR)
	b.step(b.warmup-DT,NEAR)
	check(b.warmup>0. and b.telegraph.visible,"ward requires a pending strike")
	b.health=b.maximum/2
	b.set_ward(true)
	for i in 72:
		check(b.step(DT,NEAR)==0 and b.shielded and b.warmup==0. and not b.telegraph.visible,
			"ward failed to interrupt")
	check(b.slams==0 and waves(b)==0,"interrupted slam leaked through shield")
	b.set_ward(false,true)
	check(not b.shielded and is_equal_approx(b.stagger_left,3.),"wrong stagger duration")
	# Sixteenths avoid a floating-point remainder at the exact 3s boundary.
	for i in 48:
		check(b.step(.0625,NEAR)==0 and b.warmup==0. and waves(b)==0,"premature post-break attack")
	check(b.stagger_left==0. and b.step(DT,NEAR)==0 and b.telegraph.visible,"did not recover after 3s")
	check(b.step(b.windup_duration(),NEAR)==36 and b.slams==1 and waves(b)==1,"enraged follow-up")
	b.free()

func echo(kind:int,resident:bool) -> void:
	var acts:=Activities.new()
	var b:=spawn(kind)
	var id:=-1 if resident else 1
	if resident: acts.herds.live[id]=b
	else: acts._wolves[id]=b
	# Feed both packet layouts through the production receiver. The order of
	# sample_strike and sample_echo matters for initial and stale snapshots.
	var receive:=func(count:int,left:float,shield:=false,stagger:=0.) -> void:
		var state:=[Vector3.ZERO,0.,b.health,kind]
		if resident: state.append_array([1,b.home,0.,0.,{"windup":left,"slams":count}])
		else: state.append_array([left,0.,"",1,{"pace":0.,"slams":count,"shielded":shield,"stagger":stagger}])
		acts._sample_animal(null,id,state)
	var label:="echo %d resident %s "%[kind,resident]
	receive.call(7,0.)
	b.follow_echo(DT)
	receive.call(7,0.)
	check(b.slams==7 and waves(b)==0,label+"played old impact on arrival")
	receive.call(7,.11)
	b.follow_echo(DT)
	check(b.telegraph.visible,label+"missing remote warning")
	# Host packet reaches zero before the visitor's countdown.
	receive.call(8,0.)
	receive.call(8,0.)
	b.follow_echo(DT)
	check(b.slams==8 and waves(b)==1 and not b.telegraph.visible,label+"packet crossing")
	if b.has_node("Quake"): b.get_node("Quake").free()
	# This time the local countdown runs out first. A late warning followed
	# by the authoritative landing must never launch the wave a second time.
	receive.call(8,DT*1.5)
	b.follow_echo(DT)
	b.follow_echo(DT)
	check(b.slams==9 and waves(b)==1,label+"missed local landing")
	receive.call(8,DT*.5)
	b.follow_echo(DT)
	receive.call(9,0.)
	receive.call(9,0.)
	b.follow_echo(DT)
	check(b.slams==9 and waves(b)==1 and not b.telegraph.visible,label+"replayed landing")
	b.follow_echo(.8)
	receive.call(14,0.)
	check(b.slams==14 and waves(b)==1,label+"replayed stale history")
	if kind==6 and not resident:
		# A host can land, then raise the ward before the next movement
		# packet. Consume its counter now, not when the shield breaks.
		if b.has_node("Quake"): b.get_node("Quake").free()
		receive.call(14,.09)
		b.follow_echo(DT)
		receive.call(15,0.,true)
		b.follow_echo(DT)
		check(b.shielded and b.slams==15 and not b.telegraph.visible and waves(b)==0,
			label+"shield packet did not consume the impact")
		receive.call(15,0.,false,3.)
		b.follow_echo(DT)
		check(not b.shielded and b.stagger_left>2.9 and waves(b)==0,label+"replayed quake on break")
	b.free()

func dissolve() -> void:
	var b:=spawn(6)
	b.warmup=.2
	b._pose_body(DT,0.,false)
	var model:=b.visual
	model.reparent(root,true)
	b.queue_free()
	await process_frame
	preload("res://games/princess/estate_skill_fx.gd").dissolve(model,Vector3.ZERO,3.,Color.GOLD)
	for part:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		check(part.material_override!=null,"missing dissolve material")
		for i in part.get_surface_override_material_count():
			check(not part.get_surface_override_material(i),"stale material during dissolve")
	await create_timer(.58).timeout
	check(not is_instance_valid(model),"lingering golem after defeat")

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	for kind in [3,6]:
		strike(kind,false)
		strike(kind,true)
		echo(kind,false)
		echo(kind,true)
	ward()
	await dissolve()
	print("ESTATE_QUAKE failures=",failures)
	quit(int(failures>0))
