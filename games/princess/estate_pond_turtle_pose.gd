extends RefCounted
## Four staggered footholds carry the shell. The body, strike and reaction
## have separate clocks, but all three keep the same planted soles.
const STRIDE:=.635
const STANCE:=.58
const START:=.263
const PIVOT:=Vector3(0.,.346,0.)
const CHEST:=Vector3(0.,.52,-.015)
const RAISE:=.15
const EASE:=.16

class Leg:
	var upper:Node3D
	var lower:Node3D
	var foot:MeshInstance3D
	var hip:Vector3
	var bend:Vector3
	var rest:Vector3
	var pad:Vector3
	var takeoff:Vector3
	var lift_at:float
	var yaw:=0.
	var phase:float
	var moving:=false
	var a:float
	var b:float

	func _init(frame:Node3D,key:String,offset:float) -> void:
		phase=offset
		upper=frame.get_node(key)
		hip=upper.position
		lower=upper.get_node_or_null(key+"Lower")
		if lower: foot=lower.get_node(key+"Foot")
		if foot:
			rest=hip+lower.position+foot.position
			a=lower.position.length()
			b=foot.position.length()
			bend=lower.position.slide((rest-hip).normalized()).normalized()
		else:
			# Older turtles have a single mesh all the way to the toes.
			foot=upper as MeshInstance3D
			rest=hip
		rest.y=.001-foot.get_aabb().position.y
		pad=rest

var _model:Node3D
var _frame:Node3D
var _body:MeshInstance3D
var _neck:Node3D
var _head:Node3D
var _root:Vector3
var _skull:Vector3
var _crown:Vector3
var _depth:float
var _legs:Array[Leg]=[]
var _previous:=Transform3D.IDENTITY
var _step:=START
var _stride:=0.
var _weight:=1.
var _clock:=INF
var _contact:=false
var _ease:=EASE
var _from:Array[Transform3D]=[]
var _old_weight:=1.

func _init(visual:Node3D) -> void:
	_model=visual
	_frame=visual.get_node("Wildling")
	_body=_frame.get_node("Body")
	_neck=_frame.get_node_or_null("Neck")
	_head=_neck.get_node("Head") if _neck else _frame.get_node("Head")
	_skull=_head.position
	if _neck: _root=_neck.position
	_crown=Vector3(0.,.922 if _neck else .952,-.04)
	_depth=clampf(_body.get_aabb().position.y-.027,.025,.085)
	_legs=[Leg.new(_frame,"ForeL",0.),Leg.new(_frame,"HindR",.085),
		Leg.new(_frame,"ForeR",.50),Leg.new(_frame,"HindL",.585)]
	reset()

func reset() -> void:
	_previous=Transform3D.IDENTITY
	_previous.origin=Vector3.INF
	_step=START
	_stride=0.
	_clock=INF
	_contact=false
	_from.clear()
	for leg in _legs:
		leg.pad=leg.rest
		leg.yaw=0.
		leg.moving=false
	pose(0.,0.,0.,0.,.86)
	# The first real sample supplies the floor. Do not mistake its initial
	# tilt for a turn made by the animal.
	_previous.origin=Vector3.INF

func center() -> Vector3:
	return _body.to_global(CHEST)

func crest() -> Vector3:
	return _body.to_global(_crown)

func crown_height(foot_y:float) -> float:
	var bounds:AABB=_body.global_transform*_body.get_aabb()
	return bounds.end.y-foot_y+.055*_model.scale.y

func recoil_weight() -> float:
	return _weight

func cancel() -> void:
	if _clock>=0. and not _contact: return
	_from=[_body.transform,_head.transform]
	if _neck: _from.append(_neck.transform)
	_old_weight=_weight
	_ease=0.
	_clock=INF
	_contact=false

func landed() -> void:
	_contact=true
	_from.clear()

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,ground_normal:=Vector3.UP,orbiting:=false) -> void:
	if _contact:
		_clock=0.
		_contact=false
	elif warmup>0.: _clock=-warmup
	elif _clock<0.: _clock=0.
	else: _clock+=delta
	var normal:=Vector3.UP
	if ground_normal.is_finite() and ground_normal.y>.35 and ground_normal!=Vector3.UP:
		normal=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	_frame.basis=Basis(Quaternion(Vector3.UP,normal))
	var t:=clampf(1.+_clock/maxf(windup,.01),0.,1.)
	var brace:=smoothstep(0.,.65,t)*(1.-smoothstep(.045,.32,_clock))
	var tuck:=smoothstep(.045,.55,t)*(1.-smoothstep(.005,.29,_clock))
	# The rise always begins 150 ms before contact, even on a shortened
	# warning. Catch the shell at the bottom, then let it rebound once.
	var lift:=smoothstep(-RAISE,-.064,_clock)*(1.-smoothstep(-.064,0.,_clock))
	var press:=smoothstep(-.064,0.,_clock)*(1.-smoothstep(.046,.245,_clock))
	var rebound:=smoothstep(.072,.23,_clock)*(1.-smoothstep(.23,.415,_clock))
	_weight=(.68-.29*brace)*(1.-.72*press)
	_walk(delta,speed,orbiting)
	var pace:=_stride*(1.-brace)
	var sway:=sin(_step*TAU)*pace
	var breath:=sin(phase*.63)*(1.-brace)
	var height:=.007*breath+.012*cos(_step*TAU*2.)*pace
	height+=-.034*brace+.106*lift-(_depth-.034)*press+.029*rebound
	var rock:=Vector3(.034*sway-.086*lift+.056*press,.049*sway,-.038*sway)
	var turn:=Basis.from_euler(rock)
	var shift:=Vector3(.019*sway,height,-.026*brace+.044*press)
	_body.transform=Transform3D(turn,PIVOT+shift-turn*PIVOT)
	var glance:=.096*sin(.44*phase)*(1.-tuck)
	var nod:=.046*breath+.045*sway+.21*tuck-.17*lift+.14*press-.14*rebound
	if _neck:
		var draw:=Vector3(0.,-.038,-.090)*tuck
		_neck.transform=_body.transform*Transform3D(Basis.from_euler(Vector3(nod*.45,glance,0.)),_root+draw)
		_head.transform=Transform3D(Basis.from_euler(Vector3(nod*.55,glance*.36,.025*sway)),
			_skull+Vector3(0.,-.032,-.067)*tuck)
	else:
		_head.transform=_body.transform*Transform3D(Basis.from_euler(Vector3(nod,glance,0.)),
			_skull+Vector3(0.,-.028,-.12)*tuck)
	if not _from.is_empty():
		_ease+=delta
		var mix:=smoothstep(0.,EASE,_ease)
		_weight=lerpf(_old_weight,_weight,mix)
		_body.transform=_from[0].interpolate_with(_body.transform,mix)
		_head.transform=_from[1].interpolate_with(_head.transform,mix)
		if _neck: _neck.transform=_from[2].interpolate_with(_neck.transform,mix)
		if _ease>=EASE: _from.clear()
	place_feet()

func _walk(delta:float,speed:float,backwards:bool) -> void:
	var now:=_frame.global_transform if _frame.is_inside_tree() else _frame.transform
	var travel:=Transform3D.IDENTITY
	if _previous.origin.is_finite() and now.origin.distance_squared_to(_previous.origin)<1.:
		travel=now.affine_inverse()*_previous
	_previous=now
	var distance:=travel.origin.slide(Vector3.UP).length()
	var spin:=atan2(travel.basis.z.x,travel.basis.z.z)
	if distance<.00001 and speed>.01 and _clock>=0.:
		# Previews and the first visitor packet have no previous stride.
		distance=speed*delta/maxf(.1,_model.scale.x)
		travel.origin.z=distance if backwards else -distance
	distance=Vector2(distance,spin*.54).length()
	var moving:=distance>.00001
	# Set the toes across the next half turn, then plant them until lift.
	var angle_per_stride:=spin*STRIDE/maxf(.00001,distance)
	_stride=move_toward(_stride,1. if moving else 0.,delta*8.)
	_step=fposmod(_step+distance/STRIDE,1.)
	for leg in _legs:
		var cycle:=fposmod(_step+leg.phase,1.)
		var along:=(leg.rest-travel*leg.rest).slide(Vector3.UP)
		var heading:=along.normalized()
		leg.yaw=clampf(leg.yaw+spin,-.385,.385)
		if moving and cycle>STANCE and along.length()>.00001:
			if not leg.moving:
				# A resting turtle can resume in the middle of a stride.
				# Lift from this spot instead of jumping to the old arc.
				leg.takeoff=leg.pad
				leg.lift_at=maxf(STANCE,cycle-distance/STRIDE)
			leg.takeoff=travel*leg.takeoff
			var u:=(cycle-leg.lift_at)/(1.-leg.lift_at)
			var ahead:=leg.rest+heading*(STRIDE*(.5*STANCE+(1.-cycle)))
			leg.pad=leg.takeoff.lerp(ahead,smoothstep(0.,1.,u))
			leg.pad.y=leg.rest.y+.074*sin(PI*u)*_stride
			leg.yaw=lerpf(leg.yaw,-.5*STANCE*angle_per_stride,smoothstep(0.,1.,u))
			leg.moving=true
		else:
			# Roll the previous world support point into the new local frame.
			# Stop in the current stance, without sliding back to the bind pose.
			if moving:
				var at:=travel*leg.pad
				if leg.moving:
					at=leg.rest+heading*(STRIDE*(STANCE*.5-cycle))
					leg.yaw=(cycle-STANCE*.5)*angle_per_stride
				leg.pad=leg.rest+(at-leg.rest).slide(Vector3.UP).limit_length(.205)
			else:
				leg.pad.y=move_toward(leg.pad.y,leg.rest.y,delta*.82)
			leg.moving=false

# Re-solve the stance after a generic hit tilts the torso. The upper leg
# pivots sit inside the shell, so a short reach correction can stay hidden
# there while both bones keep their authored lengths.
func place_feet() -> void:
	for leg in _legs:
		if not leg.lower:
			leg.upper.transform=Transform3D(Basis.IDENTITY,leg.pad)
			continue
		var hip:=_body.transform*leg.hip
		var ray:=leg.pad-hip
		var axis:=ray.normalized()
		var d:=clampf(ray.length(),absf(leg.a-leg.b)+.001,leg.a+leg.b-.002)
		var along:=(leg.a*leg.a-leg.b*leg.b+d*d)/(2.*d)
		var bend:=leg.bend.slide(axis).normalized()
		var radius:=sqrt(maxf(0.,leg.a*leg.a-along*along))
		# Keep the elbow above the ankle when a twist compresses the
		# shorter, uphill leg. Rotate the bend around the hip-to-foot axis.
		var midpoint:=leg.pad-axis*(d-along)
		if midpoint.y+radius*bend.y<.128:
			var up:=Vector3.UP.slide(axis).normalized()
			var v:=clampf((.128-midpoint.y)/maxf(.001,up.y*radius),-1.,1.)
			bend=up*v+bend.slide(up).normalized()*sqrt(1.-v*v)
		var knee:=axis*along+bend*radius
		var thigh:=Basis(Quaternion(leg.lower.position.normalized(),knee.normalized()))
		var shank:=Basis(Quaternion(leg.foot.position.normalized(),(axis*d-knee).normalized()))
		leg.upper.transform=Transform3D(thigh,leg.pad-axis*d)
		leg.lower.basis=thigh.transposed()*shank
		leg.foot.basis=shank.transposed()*Basis(Vector3.UP,leg.yaw)
