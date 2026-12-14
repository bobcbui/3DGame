extends SceneTree
## Headless replay with a local player capsule on the same layer as walls.
const Activities:=preload("res://games/princess/space_activities.gd")
const Stream:=preload("res://games/princess/estate_stream.gd")
const Herds:=preload("res://games/princess/estate_herds.gd")
const Beast:=Activities.Wildling
const State:=Beast.TigerMove
const START:=Vector3(-62.,0.,-590.)
const DT:=1./60.
var completed:=0

func _initialize() -> void:
	create_timer(100,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var cases:=["open","dodge","front","outside","rear","tree","wall","late tree","late wall",
		"trim","edge","vault","spawn","jump","dash","dive"]
	for label:String in cases: await trial(label)
	assert(completed==cases.size())
	await crag()
	assert(completed==cases.size()+1)
	print("ESTATE_CHARGE_OK ",completed)
	quit()

func collider(body:PhysicsBody3D,shape:Shape3D,at:=Vector3.ZERO) -> void:
	var col:=CollisionShape3D.new()
	col.shape=shape
	col.position=at
	body.add_child(col)

func wall(body:StaticBody3D,point:Vector3) -> void:
	var box:=BoxShape3D.new()
	box.size=Vector3(4.,2.6,.2)
	collider(body,box,point+Vector3.UP*1.3)

func ground(p:Vector2) -> Vector3:
	return Vector3(p.x,Beast.Geo.floor_at(p)+.03,p.y)

# A real streamed slope at White Crag used to shorten the launch by 33 cm.
func crag() -> void:
	Beast.Geo.generate_world(2013534544)
	var stream:=Stream.new()
	root.add_child(stream)
	var timber:=Beast.Timber.new()
	stream.set_meta(Stream.Field.TIMBER,timber)
	var site:=Beast.Geo.WHITE_CRAG
	stream.center=Vector2i((site/Stream.TILE).floor())
	stream.needs_floor[stream.center]=true
	stream._load(stream.center)
	await physics_frame
	var hero:=CharacterBody3D.new()
	hero.position=ground(site+Vector2.LEFT*10.5)
	stream.add_child(hero)
	var game:={"estate":{"outside":stream},"player":hero,"_wildlings":[]}
	var actor:=Activities.new()._spawn_wolf(game,Herds.TIGER_ID,ground(site),Beast.TIGER,18)
	assert(actor.position.distance_to(ground(site))>1.)
	assert(await tiger("crag",actor,hero,timber,null,Vector3.ZERO))
	stream.free()
	completed+=1

func trial(label:String) -> void:
	var field:=Node3D.new()
	root.add_child(field)
	var floor_body:=StaticBody3D.new()
	collider(floor_body,WorldBoundaryShape3D.new())
	field.add_child(floor_body)
	var timber:=Beast.Timber.new()
	field.set_meta(Beast.Timber.Field.TIMBER,timber)
	var kind:int={"spawn":5,"dash":11,"jump":10,"dive":13}.get(label,Beast.TIGER)
	var start:=Vector3(-62,0,-564) if label=="edge" else START
	var heading:=Vector3.BACK if label=="edge" else Vector3.FORWARD
	var distance:=5.2
	if label in ["open","dodge","front","outside","rear"]: distance=10.
	if label.begins_with("late"): distance=4.6
	if label=="edge": distance=3.
	if label=="jump": distance=3.5
	var hero:=CharacterBody3D.new()
	var cap:=CapsuleShape3D.new()
	cap.height=1.95
	cap.radius=.27
	collider(hero,cap,Vector3.UP)
	hero.position=start+heading*distance
	field.add_child(hero)
	var obstacle:=start+heading*(4. if kind==Beast.TIGER else 2.)
	if label=="spawn": obstacle=start
	if label in ["tree","spawn","dash","jump","dive","vault"]:
		timber._index("oak",Transform3D(Basis.IDENTITY,obstacle),null)
	if label=="wall": wall(floor_body,obstacle)
	if label=="trim": wall(floor_body,start+heading*7.)
	await physics_frame
	var game:={"estate":{"outside":field},"player":hero,"combat":{"target":null},"_wildlings":[]}
	var acts:=Activities.new()
	var actor:=acts._spawn_wolf(game,-1,start,kind,8)
	actor.in_vault=label=="vault"
	if label=="spawn":
		assert(actor.position==actor.home and actor.position.distance_to(start)>1.15)
		var echo:=acts._spawn_wolf(game,-2,start,kind,8,true)
		assert(echo.position==start and echo.home==start)
	elif kind==Beast.TIGER:
		assert(await tiger(label,actor,hero,timber,floor_body,obstacle))
	else:
		var hit:=0
		var cast_at:=-1
		for n in 130:
			hit=actor.step(DT,hero.position,acts._field_pack)
			if actor.warmup>0. and cast_at<0: cast_at=n
			assert(actor.position.distance_to(obstacle)>.64)
			if hit>0: break
			await physics_frame
		assert(hit>0 and cast_at>0,label)
	for id in acts._field_pack.keys(): acts._remove_wolf(game,id)
	field.free()
	completed+=1
	await physics_frame

func tiger(label:String,actor:Beast,hero:CharacterBody3D,timber:Beast.Timber,
		body:StaticBody3D,obstacle:Vector3) -> bool:
	var transitions:=[]
	var hits:=[]
	var origin:=actor.position
	var heading:=Vector3.ZERO
	var end:=Vector3.ZERO
	for n in 250:
		if n==12:
			match label:
				"dodge": hero.position.x+=3.5
				"front": hero.position=START+Vector3.FORWARD*14.6
				"outside": hero.position=START+Vector3.FORWARD*14.8
				"rear": hero.position=START+Vector3.BACK*1.
				"late tree": timber._index("late",Transform3D(Basis.IDENTITY,obstacle),null)
				"late wall": wall(body,obstacle)
		var prior:=actor.tiger_move
		var hit:=actor.step(DT,hero.position)
		assert(actor.telegraph.visible==(actor.tiger_move==State.WARN))
		if hit>0:
			assert(hit==23 and prior==State.POUNCE)
			hits.append(actor.pounces)
		assert(Beast.Geo.hunt_contains(Vector2(actor.position.x,actor.position.z)))
		if label=="tree" or label=="late tree": assert(actor.position.distance_to(obstacle)>1.15)
		if prior==State.WARN: assert((actor.position-origin).slide(Vector3.UP).length()<.01)
		if prior==actor.tiger_move and prior in [State.WARN,State.POUNCE]: assert(actor.tiger_dir==heading)
		if prior!=actor.tiger_move:
			transitions.append(n)
			if prior==State.POUNCE and not label.begins_with("late"):
				var drift:=(actor.position-end).slide(Vector3.UP).length()
				assert(drift<(.05 if label=="crag" else .015),label)
			if actor.tiger_move==State.WARN:
				origin=actor.position
				heading=actor.tiger_dir
				var length:=actor.tiger_speed*Beast.POUNCE_SECONDS
				end=origin+heading*length
				var path:=actor.telegraph
				assert(path.global_basis.z.is_equal_approx(heading))
				assert(absf(path.get_aabb().size.x-2.*Beast.POUNCE_RADIUS)<.001)
				assert(absf(path.get_aabb().position.z+Beast.POUNCE_REAR)<.001)
				assert(absf(path.get_aabb().end.z-length-Beast.POUNCE_RADIUS)<.001)
				assert(actor.warning_progress()<.001)
				if transitions.size()==1 and label=="trim": assert(length>5.9 and length<6.1)
				if transitions.size()==1 and label=="edge": assert(length<4.)
			if actor.tiger_move==State.EXPOSED: break
		await physics_frame
	assert(actor.tiger_move==State.EXPOSED and actor.tiger_time==Beast.EXPOSED_SECONDS,label)
	var first:int=transitions.front()
	assert(transitions==[first,first+52,first+80,first+118,first+146],label)
	if label in ["tree","wall"]: assert(first>0)
	else: assert(first==0)
	if label.begins_with("late"): assert(hits.is_empty(),label)
	elif label in ["outside","rear","dodge"]: assert(hits==[2],label)
	else: assert(hits==[1,2],label)
	return true
