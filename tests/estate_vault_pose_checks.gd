extends SceneTree
## Isolated flat-floor casts. The second actor runs the same combat with
## only the presentation layer disabled; no dungeon or profile is loaded.
const Beast:=preload("res://games/princess/princess_wildling.gd")
const F:=Beast.Fauna
const DT:=1./60.
const FEATURES:={F.ELDER:"ArmL",F.NINE_TAILS:"Tail",F.WYRM:"WingL"}
const AXES:={F.ELDER:Vector3.DOWN,F.NINE_TAILS:Vector3.UP,F.WYRM:Vector3.LEFT}

func _initialize() -> void:
	create_timer(30,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func spawn(kind:int,vault:=true) -> Beast:
	var b:=Beast.new()
	b.setup(Vector3.ZERO,kind,20)
	b.in_vault=vault
	root.add_child(b)
	return b

func tip(part:MeshInstance3D,axis:Vector3) -> Vector3:
	var best:=Vector3.ZERO
	for surface in part.mesh.get_surface_count():
		var vertices:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			if v.dot(axis)>best.dot(axis): best=v
	return best

func check_cast(kind:int,dodge:bool) -> void:
	var b:=spawn(kind)
	var reference:=spawn(kind)
	reference._vault_pose=null
	assert(b._vault_pose)
	if dodge:
		for actor in [b,reference]:
			actor.health=actor.maximum/2
			actor.attack.surge=true
	var part:=b.visual.get_node("Wildling/"+FEATURES[kind]) as MeshInstance3D
	var marker:=tip(part,AXES[kind])
	var gathered:=Vector3.ZERO
	var released:=Vector3.ZERO
	var hit_frame:=-1
	var frame:=0
	var min_floor:=INF
	var soles:Dictionary[Node3D,PackedVector3Array]={}
	for leg:MeshInstance3D in part.get_parent().get_children():
		if not leg.name in ["ForeL","ForeR","HindL","HindR"]: continue
		var points:=PackedVector3Array()
		for surface in leg.mesh.get_surface_count():
			points.append_array(leg.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		soles[leg]=points
	for i in 110:
		var hero:=Vector3.BACK*5.
		if dodge and i>=19: hero=Vector3(5.9,0,-2.)
		var damage:=b.step(DT,hero)
		var expected:=reference.step(DT,hero)
		if dodge and i in [7,41,66]:
			b.react_to_hit(Vector3.DOWN if i==41 else Vector3.BACK,1.5)
		b._process(DT)
		assert(damage==expected and b.transform==reference.transform and b.velocity==reference.velocity)
		assert(b.warmup==reference.warmup and b.recovery==reference.recovery)
		assert(b.attack.visible==reference.attack.visible and b.attack.impacts==reference.attack.impacts)
		assert(b.attack.global_transform==reference.attack.global_transform)
		if i==0:
			assert(b.attack.visible and b.attack.angry==dodge and b.attack.surge!=dodge)
			frame=ceili(b.attack.windup/DT)
		if damage>0:
			assert(hit_frame<0)
			hit_frame=i
		if i==46: gathered=part.global_transform*marker
		if i<=frame:
			for leg in soles:
				var pose:=leg.global_transform
				for p in soles[leg]: min_floor=minf(min_floor,(pose*p).y)
		if i==frame:
			released=part.global_transform*marker
			assert(not b.attack.visible and b.recovery>0.)
			assert(b.visual.global_basis.z.normalized().dot(Vector3.BACK)>.999)
			if dodge: assert(b.global_basis.z.dot(Vector3.BACK)<.1)
		await physics_frame
	assert(hit_frame==(-1 if dodge else frame))
	assert(min_floor>-.001 and min_floor<.005)
	match kind:
		F.ELDER: assert(gathered.y>1.55 and released.y>-.005 and released.y<.12)
		F.NINE_TAILS: assert((released.x-gathered.x)*(-1. if dodge else 1.)>1.2)
		F.WYRM: assert(gathered.y-released.y>2.6)
	assert(not b.is_processing() and b.visual.rotation.is_zero_approx())
	for joint:Node3D in part.get_parent().get_children():
		var other:=reference.visual.get_node(b.visual.get_path_to(joint)) as Node3D
		assert(joint.transform.is_equal_approx(other.transform),str(kind," stale pose ",joint.name))
	print("VAULT_POSE kind=",kind," dodge=",dodge," hit=",hit_frame," sole=",min_floor,
		" draw=",gathered," release=",released)
	b.free()
	reference.free()

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	var guard:=spawn(41)
	assert(not guard._vault_pose)
	guard.free()
	for kind in FEATURES:
		var field:=spawn(kind,false)
		assert(not field._vault_pose)
		field.free()
		await check_cast(kind,false)
		await check_cast(kind,true)
	print("ESTATE_VAULT_POSE_OK")
	quit()
