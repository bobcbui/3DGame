extends RefCounted
## The actor keeps the collision capsule and the fixed charge course. The
## shoulder frame, four articulated paws and brush live entirely below it.
const Wolf:=preload("res://games/princess/estate_wolf_pose.gd")
const SOLE:=.063
const CHEST:=Vector3(0.,.689,0.)
const SETTLE:=.34

class Leg:
	var upper:Node3D
	var shin:Node3D
	var foot:Node3D
	var front:bool
	var rest:Vector3
	var goal:Vector3
	var travel:=Vector3.ZERO
	var pad:=Basis.IDENTITY
	var a:float
	var b:float

	func _init(root:Node3D,label:String) -> void:
		var family:=label.left(4)
		var side:=label.right(1)
		front=family=="Fore"
		upper=root.get_node(label)
		shin=upper.get_node(family+"Shin"+side)
		foot=shin.get_node(family+"Paw"+side)
		a=shin.position.length()
		b=foot.position.length()
		goal=upper.position+shin.position+foot.position
		rest=goal.slide(Vector3.UP)

	func solve() -> void:
		# Keep the elbow behind the chest, but flex the stifle forward.
		# Use the exported lengths, including the backwards sweep of the hock.
		var target:=goal-upper.position
		var reach:=maxf(.01,target.length())
		var axis:=target/reach
		var bend:=(Vector3.FORWARD if front else Vector3.BACK).slide(axis).normalized()
		var stretch:=clampf(reach/(a+b-.001),1.,1.10)
		var d:=clampf(reach/stretch,absf(a-b)+.001,a+b-.001)
		var length:=(d*d+a*a-b*b)/(2.*d)
		var knee:=axis*length+bend*sqrt(maxf(0.,a*a-length*length))
		var thigh:=Basis(Quaternion(shin.position.normalized(),knee.normalized()))
		var calf:=Basis(Quaternion(foot.position.normalized(),(axis*d-knee).normalized()))
		upper.basis=thigh.scaled(Vector3.ONE*stretch)
		shin.basis=thigh.transposed()*calf
		foot.basis=(calf.transposed()*pad).scaled(Vector3.ONE/stretch)

var _model:Node3D
var _body:Node3D
var _coat:MeshInstance3D
var _head:Node3D
var _tail:Node3D
var _tip:Node3D
var _ears:Array[MeshInstance3D]=[]
var _legs:Array[Leg]=[]
var _size:float
var _last:=Transform3D.IDENTITY
var _ready:=false
var _up:=Vector3.UP
var _stride:=0.
var _gait:=0.
var _age:=SETTLE
var _wind:=0.
var _flight:=0.
var _floor:Wolf.Footing
var _steps:Array[Vector3]=[]
var _lift:=PackedFloat32Array([0.,0.,0.,0.])

func _init(model:Node3D) -> void:
	_model=model
	_size=model.scale.x
	_body=model.get_node("Wildling")
	_coat=_body.get_node("Body")
	_head=_body.get_node("Head")
	_tail=_body.get_node("Tail")
	_tip=_tail.get_node("TailTip")
	_ears=[_head.get_node("EarL"),_head.get_node("EarR")]
	# Diagonally paired trot. Footing fits a support plane in this order.
	for label in ["ForeL","HindR","ForeR","HindL"]:
		_legs.append(Leg.new(_body,label))
		_steps.append(_legs.back().rest)

func reset() -> void:
	_ready=false
	_floor=null
	_gait=0.
	_stride=0.
	cancel()

func cancel() -> void:
	_age=SETTLE
	_wind=0.
	_flight=0.

func landed() -> void:
	_age=0.

func center() -> Vector3:
	return _coat.to_global(CHEST+Vector3.BACK*.16)

func crown_height(foot_y:float) -> float:
	# Track both ear tips as they fold back, including the bank across a slope.
	var top:=center().y+.36*_size
	for ear in _ears: top=maxf(top,(ear.global_transform*ear.get_aabb()).end.y)
	return top-foot_y+.045*_size

func recoil_weight() -> float:
	return 1.-.76*_flight-.36*_wind

func place_feet() -> void:
	for leg in _legs: leg.solve()

func pose(delta:float,phase:float,speed:float,left:float,duration:float,normal:Vector3,_running:bool) -> void:
	var owner:=_model.get_parent() as Node3D
	var frame:=owner.global_transform
	var fresh:=not _ready or frame.origin.distance_squared_to(_last.origin)>1.44
	var target_up:=normal if normal.y>.74 else Vector3.UP
	if fresh:
		_up=target_up
		_floor=null
	elif _floor: target_up=_floor.support
	_up=_up.slerp(target_up,1.-exp(-delta*22.)).normalized()
	var tilt:=Basis(Quaternion(Vector3.UP,frame.basis.transposed()*_up))
	frame.basis=frame.basis*tilt
	if fresh:
		_last=frame
		_ready=true
		_stride=0.
		_gait=0.
	# Convert the old contact plane to this frame, including yaw and bank.
	# A pivot moves the outside paws even if the chest stays in place.
	var inv:=frame.basis.transposed()
	var pull:=Transform3D(inv*_last.basis,inv*(_last.origin-frame.origin)/_size)
	_last=frame

	# Match the charge's .57 flight window. The front pads catch the weight
	# on contact. The hind pair land 90 ms later, then the chest rebounds.
	var progress:=1.-clampf(left/duration,0.,1.) if left>0. else (1. if _age<SETTLE else 0.)
	var arc:=clampf((progress-.43)/.57,0.,1.)
	_wind=smoothstep(.015,.37,progress)*(1.-smoothstep(.40,.62,progress))
	_flight=sin(PI*arc)
	var catch:=smoothstep(.81,1.,progress)*(1.-smoothstep(.05,.27,_age))
	var spring:=smoothstep(.06,.19,_age)*(1.-smoothstep(.19,SETTLE,_age))
	var distance:=0.
	var sideways:=0.
	if left<=0. and _age>=SETTLE:
		for leg in _legs:
			leg.travel=(leg.rest-pull*leg.rest).slide(Vector3.UP)
			distance=maxf(distance,leg.travel.length())
			sideways=maxf(sideways,absf(leg.travel.x))
	var pace:=distance*_size/maxf(.001,delta)
	var trot:=minf(1.,pace*1.55)
	var prior_gait:=_gait
	_gait=move_toward(_gait,trot,delta*9.)
	var stride_length:=lerpf(.78,1.31,smoothstep(.8,4.6,maxf(speed,pace)))
	# Shorter steps keep the left and right paws apart when strafing.
	stride_length=lerpf(stride_length,.53,sideways/maxf(.0001,distance))
	# From rest the planted pair starts under the body, half a step in.
	if prior_gait==0. and trot>.1: _stride=.24
	var previous:=_stride
	_stride=fposmod(_stride+minf(.45,distance/stride_length),1.)
	var beat:=sin(_stride*TAU)
	var breath:=sin(phase*.65)
	var nod:=.102*_wind-.12*_flight+.09*catch-.04*spring
	var lean:=Basis.from_euler(Vector3(nod,.018*_gait*beat,.036*_gait*beat))
	var rise:=-.014+.009*breath-.118*_wind+.153*_flight-.103*catch+.022*spring+.03*_gait*absf(beat)
	var reach:=-.089*_wind+.029*_flight+.092*catch-.014*spring
	var shift:=Vector3(0.,rise,reach)+CHEST-lean*CHEST

	for i in 4:
		var leg:=_legs[i]
		var u:=fposmod(_stride+(.5 if i>=2 else 0.),1.)
		var swing:=clampf((u-.48)/.52,0.,1.)
		var step:=lerpf(-.24,.24,smoothstep(0.,1.,swing)) if u>.48 else .24-u
		var lag:=1.-smoothstep(.0,.105,_age)
		var extension:=.329*_flight+.162*catch if leg.front else -.35*_flight-.154*lag
		# Lead with one paw. A short delay separates the silhouettes in profile.
		extension+=.047*_flight*(1. if i<2 else -1.)
		var offset:=Vector3.ZERO
		if distance>.0001:
			offset=leg.travel*(step*stride_length*_gait/distance)
		elif prior_gait>0.:
			offset=(_steps[i]-leg.rest)*(_gait/prior_gait)
		var prior:=fposmod(previous+(.5 if i>=2 else 0.),1.)
		if u<=.48 and prior<=.48 and trot>.1 and _gait>.1:
			# Retain the support point until toe-off, even on a curved path.
			offset=(pull*_steps[i]-leg.rest).slide(Vector3.UP).limit_length(.34)
		_steps[i]=leg.rest+offset+Vector3.BACK*extension
		_lift[i]=.123*sin(PI*swing)*_gait
		_lift[i]+=(.273 if leg.front else .262)*_flight
		if not leg.front: _lift[i]+=.089*lag

	var camera:=_model.get_viewport().get_camera_3d()
	var view_distance:=camera.global_position.distance_to(frame.origin) if camera else INF
	if view_distance<Wolf.DETAIL_RANGE and not owner.in_vault:
		if not _floor:
			var hero:CharacterBody3D=owner._player
			_floor=Wolf.Footing.new(hero.get_rid() if is_instance_valid(hero) else RID())
		_floor.sample(owner.get_world_3d().direct_space_state,frame,_steps,_lift,_size,delta,view_distance,_up)
		shift.y+=_floor.height
	else: _floor=null
	_model.transform=Transform3D((tilt*lean).scaled(Vector3.ONE*_size),tilt*shift*_size)
	for i in 4:
		var leg:=_legs[i]
		var ankle:=_steps[i]
		var ground_up:=Vector3.UP
		if _floor:
			ankle+=inv.y*_floor.offsets[i]
			ground_up=inv*_floor.normals[i]
		var toe:=(-.29 if leg.front else .51)*_flight+.21*sin(_stride*TAU)*_lift[i]
		leg.pad=lean.transposed()*Basis(Quaternion(Vector3.UP,ground_up))*Basis(Vector3.RIGHT,toe)
		ankle+=ground_up*(SOLE+.003)+Vector3.UP*_lift[i]
		leg.goal=lean.transposed()*(ankle-shift)
	place_feet()
	_head.rotation=Vector3(-.5*nod+.044*breath+.059*catch,.083*sin(phase*.31)*(1.-progress),-.03*_gait*beat)
	for i in 2:
		var flick:=pow(maxf(0.,cos(phase*.8+float(i)*.66)),18.)
		_ears[i].rotation=Vector3(-.54*_flight-.30*_wind+.12*catch+.18*flick,0.,(.09+.14*flick)*(-1. if i else 1.))
	_tail.rotation=Vector3(.11+.31*_wind+.20*_flight+.41*catch+.08*breath,.26*sin(phase*.53)+.19*_flight,.085*beat)
	_tip.rotation=Vector3(.13*sin(phase*.65-.8)+.22*spring,.24*sin(phase*.53-1.26),.16*_wind)
	_age=minf(SETTLE,_age+delta)
