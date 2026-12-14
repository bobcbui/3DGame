extends SceneTree
## Reproduce the same fox, turtle, fungus and owl as the "fieldcasts"
## replay. No player assistance or manual delays between enemy updates.
const Activities:=preload("res://games/princess/space_activities.gd")
const Beast:=Activities.Wildling
const CENTER:=Vector3(-62.,.001,-590.)
const KINDS:=[11,20,15,22]
const STATIONS:=[Vector2(3.,-4.2),Vector2(-2.2,-3.4),Vector2(-4.4,-5.3),Vector2(.1,-5.6)]
const DT:=1./60.

func _initialize() -> void:
	create_timer(25.,true,false,true).timeout.connect(func():quit(1))
	run.call_deferred()

func spawn(parent:Node3D,index:int) -> Beast:
	var b:=Beast.new()
	var p:Vector2=STATIONS[index]
	b.setup(CENTER+Vector3(p.x,0.,p.y),KINDS[index],8)
	parent.add_child(b)
	b.prey="hero"
	return b

func group(order:Array) -> void:
	var yard:=Node3D.new()
	root.add_child(yard)
	var pack:Dictionary={}
	for i:int in order: pack[i]=spawn(yard,i)
	var started:Dictionary={}
	var resolved:Array[int]=[]
	var last:=-100
	var active_max:=0
	var min_gap:=100
	for frame in 330:
		var active:=0
		for i:int in pack:
			var beast:Beast=pack[i]
			var winding:=beast.warmup>0.
			var damage:=beast.step(DT,CENTER,pack)
			if beast.warmup>0.:
				active+=1
				if not winding:
					started[i]=frame
					assert(beast.warmup==beast.attack.windup)
			elif winding:
				assert(beast.recovery>0. and damage==9)
				assert(absf((frame-started[i])*DT-beast.attack.windup)<=DT+.0001)
				resolved.append(i)
				min_gap=mini(min_gap,frame-last)
				last=frame
		active_max=maxi(active_max,active)
		if resolved.size()>=4 and started.size()==4: break
	assert(active_max==2 and min_gap*DT>=Beast.FIELD_STRIKE_GAP-DT-.001)
	assert(started.size()==4 and started.values().min()==0)
	for i in 4: assert(i in resolved)
	print("FIELD order=",order," resolved=",resolved," starts=",started," minimum=",min_gap*DT," peak=",active_max)
	yard.free()

func independent() -> void:
	var yard:=Node3D.new()
	root.add_child(yard)
	var a:=spawn(yard,0)
	var b:=spawn(yard,3)
	var pack:={1:a,2:b}
	a.step(DT,CENTER,pack)
	assert(a.warmup>0. and not b._field_cast_open(CENTER,pack))
	b.prey="friend"
	assert(b._field_cast_open(CENTER,pack))
	b.prey=a.prey
	assert(b._field_cast_open(CENTER+Vector3.RIGHT*18.,pack))
	b.in_vault=true
	assert(b._field_cast_open(CENTER,pack))
	b.in_vault=false
	a.attack.step(a,CENTER,false,DT)
	b.step(DT,CENTER,pack)
	assert(b.warmup>0.)
	yard.free()

func run() -> void:
	var floor_body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	root.add_child(floor_body)
	await physics_frame
	for order in [[0,1,2,3],[3,2,1,0],[2,3,0,1],[1,0,3,2]]: group(order)
	independent()
	print("ESTATE_FIELD_PACING_OK")
	quit()
