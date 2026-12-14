extends SceneTree
## Run with --headless --fixed-fps 60. Use the real actor controller, floor,
## and a single streamed tile of the combat playtest's oak grove.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const Stream:=preload("res://games/princess/estate_stream.gd")
const HERO:=Vector2(-62,-590)
const STEP:=1./60.
const OFFSETS:=[Vector2(2.6,-11.),Vector2(0.,-11.5),Vector2(-2.6,-10.9),Vector2(-4.6,-10.)]
var completed:=0

func _initialize() -> void:
	create_timer(90,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var field:=Node3D.new()
	root.add_child(field)
	var ground:=StaticBody3D.new()
	var contact:=CollisionShape3D.new()
	contact.shape=WorldBoundaryShape3D.new()
	ground.add_child(contact)
	field.add_child(ground)
	await physics_frame
	await trial(field,"fan",[5,5,5],[Vector2(-1,-10),Vector2(0,-10),Vector2(1,-10)])
	await trial(field,"stack",[5,5,5],[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
	var mixed:=[Vector2(-1.4,-9),Vector2(0,-10),Vector2(1,-10),Vector2(1.6,-12)]
	await trial(field,"mixed",[1,2,3,5],mixed)
	await trial(field,"charge",[11,14,17,5],mixed)
	await trial(field,"pass",[5,5,5],[Vector2(-2,-8),Vector2(0,-8),Vector2(2,-8)])
	var line:=[]
	for i in 5: line.append(Vector2(-10.,-1.-1.15*i))
	await trial(field,"bank",[5,5,5,5,5],line,Vector2(-62,-560.07))
	var wall:=CollisionShape3D.new()
	wall.position=Vector3(HERO.x-1.65,1.,HERO.y-8.)
	var box:=BoxShape3D.new()
	box.size=Vector3(.2,2.,6.)
	wall.shape=box
	ground.add_child(wall)
	await trial(field,"wall",[5,5,5],[Vector2(-1,-10),Vector2(0,-10),Vector2(1,-10)])
	field.free()

	Beast.Geo.generate_world(2013534544)
	var stream:=Stream.new()
	root.add_child(stream)
	var timber:=Beast.Timber.new()
	stream.set_meta(Stream.Field.TIMBER,timber)
	stream.center=Vector2i((HERO/Stream.TILE).floor())
	stream.needs_floor[stream.center]=true
	stream._load(stream.center)
	await physics_frame
	await trial(stream,"grove",[5,5,5],OFFSETS)
	await trial(stream,"grove mixed",[5,4,3,5],OFFSETS)
	var at:=point(HERO+Vector2(3.42,-5.86),true)
	var trunk:=timber.trunks_near(at,.2)
	assert(trunk.size()==1)
	timber.restore({"removed":[trunk.front().id]})
	assert(timber.trunks_near(at,.2).is_empty())
	stream.free()
	assert(completed==9)
	print("ESTATE_PACK_SPACING_OK")
	quit()

func point(p:Vector2,terrain:bool) -> Vector3:
	return Vector3(p.x,Beast.Geo.floor_at(p) if terrain else .01,p.y)

func trial(field:Node3D,label:String,kinds:Array,offsets:Array,origin:=HERO) -> void:
	var acts:=Activities.new()
	var game:={"estate":{"outside":field},"combat":{"target":null},"_wildlings":[]}
	var grove:=field is Stream
	var hero:=point(origin,grove)
	for i in kinds.size():
		# Include one resident with the hunt pack to exercise both lifetimes.
		var id:=i+1 if i<kinds.size()-1 else -1
		var diff:Vector2=offsets[i]
		var actor:=acts._spawn_wolf(game,id,point(origin+diff,grove),kinds[i],8)
		actor.rotation.y=-atan2(diff.x,-diff.y)
	var pack:=acts._field_pack
	assert(pack.size()==kinds.size() and acts.herds.live.size()==1)
	var last_bite:=-100
	var warnings:={}
	var strikes:={}
	var gap:=INF
	var nearest:=INF
	var bark:=INF
	var settled:=INF
	var met_wall:=false
	await physics_frame
	for n in 400:
		if label=="pass" and n>=125 and n<165: hero.z-=.102
		for id in pack:
			var actor:=pack[id]
			var from:=actor.position
			var hit:=actor.step(STEP,hero,pack)
			assert(Beast.Geo.hunt_contains(Vector2(actor.position.x,actor.position.z)))
			if label=="wall" and actor.position.z<hero.z-5.:
				assert(actor.position.x>hero.x-1.14)
				for j in actor.get_slide_collision_count():
					if actor.get_slide_collision(j).get_normal().x>.99: met_wall=true
			if actor.warmup>0.:
				if not warnings.has(id): warnings[id]=n
				if not actor.attack:
					assert((actor.position-from).slide(Vector3.UP).length()<.005)
					assert(actor.telegraph.visible)
			if hit>0 and actor.kind==5 and label!="pass":
				assert((n-last_bite+1)*STEP>=Beast.WOLF_BITE_GAP,label+" bites too close")
				last_bite=n
			if hit>0 and not strikes.has(id):
				strikes[id]=n
				if not actor.attack: assert(n-warnings[id]==ceili(actor.windup_duration()/STEP))
			if grove:
				for tree in actor._timber.trunks_near(actor.position,3.5):
					bark=minf(bark,actor.position.distance_to(tree.base)-tree.radius())
					if actor.kind==5:
						var muzzle:=actor.position+actor.basis.z*1.6
						assert(muzzle.distance_to(tree.base)-tree.radius()>.45)
		await physics_frame
		if label=="stack" and n<16: continue
		for id in pack:
			var actor:=pack[id]
			nearest=minf(nearest,actor.position.distance_to(hero))
			for other in pack:
				if other<=id: continue
				var dist:=actor.position.distance_to(pack[other].position)
				gap=minf(gap,dist)
				if n>370: settled=minf(settled,dist)
	var result:="%s spacing %.2f settled %.2f hero %.2f" % [label,gap,settled,nearest]
	print(result+" bark %.2f"%bark if grove else result)
	assert(strikes.size()==pack.size(),label)
	assert(gap>.95 and settled>1.38 and nearest>.9,label)
	if grove: assert(bark>.7 and bark<1.5)
	if label=="wall": assert(met_wall)
	if label=="fan": assert(warnings[2]==94 and strikes[2]==123)
	for id in pack.keys(): acts._remove_wolf(game,id)
	assert(pack.is_empty() and acts.herds.live.is_empty() and acts._wolves.is_empty())
	completed+=1
	await physics_frame
