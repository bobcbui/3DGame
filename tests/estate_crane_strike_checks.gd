extends SceneTree
## Exercise the frost crane's actual windup, recovery and visitor packet
## decoder on a flat collision floor, with no island or player scene.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const Activities:=preload("res://games/princess/space_activities.gd")
const Gust:=preload("res://games/princess/estate_frost_gust.gd")
const DT:=1./60.
var failures:=0
var releases:=0

func _initialize() -> void:
	create_timer(20.,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func check(ok:bool,message:String) -> void:
	if ok: return
	failures+=1
	push_error(message)

func spawn() -> Beast:
	var bird:=Beast.new()
	bird.setup(Vector3.ZERO,9,1)
	bird.in_vault=true
	root.add_child(bird)
	releases=0
	bird.ground_strike.connect(func(_source): releases+=1)
	return bird

func gusts(bird:Beast) -> int:
	var count:=0
	for child in bird.get_children():
		if child is Gust: count+=1
	return count

func strike(dodge:bool) -> void:
	var bird:=spawn()
	var body:Node3D=bird.visual.get_node("Body")
	check(bird.step(DT,Vector3.BACK*3.12)==0 and bird.warmup==0.,"triggered outside 3.1 m")
	var hero:=bird.position+Vector3.BACK*3.08
	check(bird.step(DT,hero)==0 and is_equal_approx(bird.warmup,.47),"missed trigger inside 3.1 m")
	var warn:=bird.telegraph
	check(warn.visible and "霜翼旋风" in bird.combat_hint(),"missing windup")
	check(is_equal_approx(warn.material_override.get_shader_parameter("radius"),3.45),"wrong warning radius")
	var center:=warn.global_position
	var retreat:=0.
	var frames:=0
	while bird.warmup>DT and frames<64:
		frames+=1
		var damage:=bird.step(DT,hero)
		# Take a counter-hit without shifting the collision body or the
		# warning. Measure the visible retreat against this frame's pose.
		var before:=body.global_position
		if frames==4: bird.react_to_hit(Vector3.FORWARD,1.)
		bird._process(DT)
		retreat=maxf(retreat,before.z-body.global_position.z)
		check(damage==0 and releases==0 and bird.slams==0 and gusts(bird)==0,"early damage or gust")
		check(warn.visible and warn.global_position.distance_to(center)<.002,"moving windup")
	check(retreat>.015 and not bird.is_processing(),"missing or stuck hit reaction")
	var range_at_contact:=3.47 if dodge else 3.43
	hero=bird.position+Vector3.BACK*range_at_contact
	var damage:=bird.step(DT,hero)
	check(damage==(0 if dodge else 24),"incorrect damage at %.2f m"%range_at_contact)
	check(bird.slams==1 and releases==1 and not warn.visible and gusts(bird)==1,"strike count")
	var wind:=bird.get_node_or_null("FrostGust") as Gust
	if wind:
		check(wind.top_level and wind.mesh!=null and wind.global_position.distance_to(center)<.002,
			"gust origin did not match the preview")
		check(wind._rim.visible and wind._rim.mesh==warn.mesh and wind._rim.material_override!=warn.material_override,
			"burst must mark the original warning without changing the next windup")
		var slope:=Vector2(.83,-.42)
		for j in 16:
			var p:=Gust._ground(Vector2.RIGHT.rotated(j*TAU/16.)*3.45,null,slope)
			check(absf(p.length()-3.45)<.003 and absf(p.y-slope.dot(Vector2(p.x,p.z)))<.002,"sloping rim")
	else: check(false,"missing named FrostGust")
	var from:=bird.global_position
	var yaw:=bird.rotation.y
	for i in 40:
		check(bird.step(DT,hero)==0 and bird.warmup==0.,"repeat hit during orbit")
		if i in [12,39]:
			var snapshot:={}
			bird.store_strike(snapshot)
			check(snapshot.slams==1 and snapshot.recovery==bird.recovery,"missing strike recovery")
			if i==12:
				check(snapshot.has("strike_at") and snapshot.strike_at.distance_to(from)<.002,"orbit moved anchor")
			else:
				check(not snapshot.has("strike_at"),"expired anchor in snapshot")
		if wind: wind._process(DT)
	check("盘旋" in bird.combat_hint() and bird.global_position.x>from.x+1.,"did not circle prey")
	check(absf(angle_difference(yaw,bird.rotation.y))>.26 and bird.basis.z.dot(bird.position.direction_to(hero))>.90,
		"orbit lost target facing")
	if wind:
		check(not wind._rim.visible,"rim outlasted the damage frame")
		check(not wind.is_queued_for_deletion() and wind.global_position.distance_to(center)<.002,
			"gust expired early or followed bird")
		wind._process(.87-40*DT)
		check(wind.is_queued_for_deletion(),"gust remained after 0.86 s")
	for i in 46:
		check(bird.step(DT,hero)==0 and bird.warmup==0.,"recovery ended too early")
	check("盘旋" not in bird.combat_hint() and bird.slams==1 and releases==1,"repeat release in recovery")
	print("CRANE_CONTACT range=",range_at_contact," damage=",damage," recoil=",retreat," releases=",releases)
	bird.free()

func echo(resident:bool) -> void:
	var acts:=Activities.new()
	var bird:=spawn()
	var id:=-9 if resident else 9
	if resident: acts.herds.live[id]=bird
	else: acts._wolves[id]=bird
	var sample:=func(count:int,remaining:float,recovery:=0.,at:=Vector3.ZERO,anchor:=Vector3.INF) -> void:
		var frame:=[at,.5,bird.health,9]
		var extra:={"slams":count,"recovery":recovery}
		if anchor.is_finite(): extra.strike_at=anchor
		if resident:
			extra.windup=remaining
			frame.append_array([bird.level,bird.home,0.,0.,extra])
		else:
			extra.pace=0.
			frame.append_array([remaining,0.,"",bird.level,extra])
		acts._sample_animal(null,id,frame)
	sample.call(4,0.)
	bird.follow_echo(DT)
	sample.call(4,0.)
	check(bird.slams==4 and releases==0 and gusts(bird)==0,"replayed pre-join strike")
	# The first windup sample can be shorter than a physics tick. There
	# is no previous preview mesh from which to borrow the release origin.
	sample.call(4,DT*.5)
	bird.follow_echo(DT)
	sample.call(5,0.,1.6)
	check(releases==1 and gusts(bird)==1 and bird.slams==5,"first sub-frame gust missing or repeated")
	if bird.has_node("FrostGust"): bird.get_node("FrostGust").free()
	releases=0
	# Host event wins the race with the local countdown.
	sample.call(5,.09)
	bird.follow_echo(DT)
	check(bird.telegraph.visible,"remote preview missing")
	sample.call(6,0.,1.56)
	sample.call(6,0.,1.56)
	bird.follow_echo(DT)
	check(releases==1 and gusts(bird)==1 and bird.slams==6 and not bird.telegraph.visible,
		"repeated authoritative strike")
	check(is_equal_approx(bird.recovery,1.56-DT) and "盘旋" in bird.combat_hint(),"missing orbit sample")
	if bird.has_node("FrostGust"): bird.get_node("FrostGust").free()
	# Now predict the crossing locally, then receive a delayed windup
	# and repeated confirmations of the strike we have already shown.
	sample.call(6,DT*1.5)
	bird.follow_echo(DT)
	bird.follow_echo(DT)
	check(releases==2 and gusts(bird)==1 and bird.slams==7,"predicted strike missing")
	sample.call(6,DT*.5)
	bird.follow_echo(DT)
	sample.call(7,0.,1.5)
	sample.call(7,0.,1.5)
	bird.follow_echo(DT)
	check(releases==2 and gusts(bird)==1 and bird.slams==7,"replayed predicted strike")
	bird.follow_echo(.8)
	sample.call(10,0.)
	check(bird.slams==10 and releases==2,"replayed stale history")
	if bird.has_node("FrostGust"): bird.get_node("FrostGust").free()
	var next:=Vector3(2.,0.,1.)
	sample.call(10,DT*.5,0.,next)
	bird.follow_echo(DT)
	var gust:=bird.get_node_or_null("FrostGust") as Gust
	check(gust!=null and (gust.global_position-next).slide(Vector3.UP).length()<.002,
		"late windup reused the previous gust's origin")
	if gust: gust.free()
	# Two LAN packets can be drained before a single follow_echo tick.
	# The contact still belongs at this new host position.
	next=Vector3(-1.,0.,3.)
	sample.call(11,.16,0.,next)
	sample.call(12,0.,1.6,next)
	sample.call(12,0.,1.6,next)
	bird.follow_echo(DT)
	gust=bird.get_node_or_null("FrostGust") as Gust
	check(releases==4 and bird.slams==12 and gusts(bird)==1 and gust!=null
		and (gust.global_position-next).slide(Vector3.UP).length()<.002,"back-to-back packets")
	if gust: gust.free()
	next=Vector3(3.,0.,2.)
	# No warning at all was received. The bird has started to orbit,
	# and the previous warning mesh belongs to a different location.
	sample.call(13,0.,1.42,next+Vector3.RIGHT,next)
	sample.call(13,0.,1.39,next+Vector3.RIGHT,next)
	gust=bird.get_node_or_null("FrostGust") as Gust
	check(releases==5 and gusts(bird)==1 and gust!=null and not bird.telegraph.visible
		and (gust.global_position-next).slide(Vector3.UP).length()<.002,"lost warning placed gust off target")
	bird.free()

func planted_recoil() -> void:
	var bird:=spawn()
	var body:Node3D=bird.visual.get_node("Body")
	var feet:Dictionary[Node3D,Vector3]={}
	for limb in bird._crane_pose._sides: feet[limb.foot]=limb.foot.global_position
	var height:=body.position.y
	var dip:=0.
	var slip:=0.
	for direction in [Vector3.DOWN,Vector3.RIGHT,Vector3.LEFT,Vector3.DOWN]:
		bird.react_to_hit(direction,1.5)
		for i in 4:
			bird._process(DT)
			dip=maxf(dip,height-body.position.y)
			for foot:Node3D in feet:
				slip=maxf(slip,foot.global_position.distance_to(feet[foot]))
	check(dip>.05 and slip<.002,"crane did not keep its feet under impact")
	print("CRANE_RECOIL dip=",dip," drift=",slip)
	bird.free()

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	strike(false)
	strike(true)
	planted_recoil()
	echo(false)
	echo(true)
	print("ESTATE_CRANE_STRIKE failures=",failures)
	quit(int(failures>0))
