extends SceneTree
## A field attack alternates its footprint even at the same distance.
## Exercise actual countdown, ground mesh, recovery and both guest layouts.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Cast:=Beast.TurtleCast
const Kind:=Beast.Fauna.POND_TURTLE
const HERE:=Vector3(0.,.001,-596.)
const DT:=1./60.
var releases:=0
var last:Cast.Wave

func _initialize() -> void:
	create_timer(24.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func spawn() -> Beast:
	var b:=Beast.new()
	b.setup(HERE,Kind)
	root.add_child(b)
	releases=0
	b.ground_strike.connect(func(effect:Node3D):
		releases+=1
		last=effect
		assert(last.global_position.distance_to(HERE)<.001)
		assert(last.wash.mesh==b.attack.mesh and last.foam.mesh!=null))
	return b

func swing(range_m:float,step_to:float,damage:int) -> void:
	var b:=spawn()
	var attack:=b.animated_cast as Cast
	var start:=HERE+Vector3.RIGHT*range_m
	assert(b.step(DT,start)==0 and is_equal_approx(b.warmup,.86))
	var ring:=range_m>3.15
	assert(b.combat_hint()==(" · 外环震荡" if ring else " · 近身震荡"))
	var area:=attack.impacts[0]
	assert(area==Vector4(HERE.x,HERE.z,5.15 if ring else 3.15,1.83 if ring else 0.))
	assert(attack.visible and attack.current.is_visible_in_tree() and attack.material_override.shader==Cast.Tide)
	assert(attack.covers(HERE)!=ring)
	assert(not attack.covers(start+Vector3.UP*3.61))
	var at:=HERE+Vector3.RIGHT*step_to
	for i in 51:
		assert(b.step(DT,at)==0 and releases==0)
		assert(attack.current.global_position.distance_to(attack.pose.crest())<.001)
	assert(b.step(DT,at)==damage and releases==1 and attack.count==1)
	assert(b.combat_hint().is_empty())
	assert(not attack.current.is_visible_in_tree())
	var vertices:PackedVector3Array=last.foam.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var inner:=false
	var outer:=false
	for v in vertices:
		var r:=v.slide(Vector3.UP).length()
		if absf(r-area.z)<.001: outer=true
		elif absf(r-area.w)<.001: inner=true
		else: assert(false,"wave not on hit boundary")
		var p:=HERE+v
		assert(absf(p.y-Beast.Geo.floor_at(Vector2(p.x,p.z)))<.002)
	assert(inner==ring and outer)
	for i in 44: assert(b.step(DT,at)==0 and releases==1)
	b.free()
	assert(is_instance_valid(last) and last.is_visible_in_tree())
	last._process(Cast.Wave.LIFE)
	assert(last.is_queued_for_deletion())
	print("POND ",area," at=",step_to," damage=",damage)

func replay(id:int,alternate:bool) -> void:
	var b:=spawn()
	var guest:=Activities.new()
	if id<0: guest.herds.live[id]=b
	else: guest._wolves[id]=b
	var at:=HERE+Vector3.RIGHT*2.45
	var state:=[HERE,0.,b.maximum,Kind,b.level,HERE,0.,0.] if id<0 else [HERE,0.,b.maximum,Kind,0.,0.,"",b.level]
	guest._sample_animal(null,id,state+[{"tides":0}])
	b.follow_echo(DT)
	var frame:=state+[{"tides":1,"landing":[HERE,at],"recovery":1.65,"surge":alternate}]
	# Lose the entire preview, then deliver two confirmations together.
	guest._sample_animal(null,id,frame)
	guest._sample_animal(null,id,frame)
	b.follow_echo(DT)
	assert(releases==1 and b.animated_cast.count==1 and b.attack.covers(HERE)==alternate)
	assert(is_equal_approx(b.attack.impacts[0].w,0. if alternate else 1.83))
	var obsolete:=state.duplicate()
	var cast:=[.2,HERE,at,false,alternate]
	if id<0: obsolete.append_array(cast)
	obsolete.append({"tides":0,"cast":cast})
	guest._sample_animal(null,id,obsolete)
	b.follow_echo(DT)
	assert(releases==1 and not b.attack.visible and b.warmup==0.)
	b.free()

func run() -> void:
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	body.add_child(shape)
	root.add_child(body)
	await physics_frame
	for distance in [0.,1.829,1.83,4.,5.15,5.151]:
		swing(4.,distance,8 if distance>=1.83 and distance<=5.15 else 0)
	for distance in [.35,3.15,3.151]:
		swing(2.45,distance,8 if distance<=3.15 else 0)
	for id in [Kind,-Kind]:
		for alternate in [true,false]: replay(id,alternate)
	var b:=spawn()
	for i in 38: assert(b.step(DT,HERE+Vector3.RIGHT*4.)==0)
	assert(b.step(DT,HERE+Vector3.RIGHT*42.)==0)
	assert(releases==0 and not b.attack.visible and not b.animated_cast.count)
	b.free()
	print("ESTATE_POND_WAVE_OK")
	quit()
