extends RefCounted
## The body follows a shallow flight path inside the target capsule. The
## feet, wing tips and head each follow their own arc around that centre.
const STRIDE:=.68
const FOOT_CLEARANCE:=.001

class Limb:
	var sign_x:float
	var wing:Node3D
	var elbow:Node3D
	var wrist:Node3D
	var thigh:Node3D
	var shin:Node3D
	var foot:Node3D
	var upper:float
	var lower:float
	var ankle:Vector3
	var sole:float
	var toes:AABB

	func _init(body:Node3D,suffix:String,side:float) -> void:
		sign_x=side
		wing=body.get_node("Wing"+suffix)
		elbow=wing.get_node("Elbow"+suffix)
		wrist=elbow.get_node("Wrist"+suffix)
		thigh=body.get_node("Thigh"+suffix)
		shin=thigh.get_node("Shin"+suffix)
		foot=shin.get_node("Foot"+suffix)
		upper=shin.position.length()
		lower=foot.position.length()
		ankle=body.position+thigh.position+shin.position+foot.position
		sole=ankle.y
		if foot is MeshInstance3D and foot.mesh:
			toes=foot.get_aabb()
			sole=FOOT_CLEARANCE-toes.position.y

var _model:Node3D
var _body:Node3D
var _neck:Node3D
var _head:Node3D
var _tail:Node3D
var _sides:Array[Limb]=[]
var _centre:=Vector3.ZERO
var _last:=Vector3.INF
var _floor:=Basis.IDENTITY
var _step:=0.
var _pace:=0.
var _flight:=0.
var _wingbeat:=0.
var _leg_pose:=Vector3.ZERO
var _rhythm:=0.
var _bank:=0.
var _release:=INF
var _fan:=0.
var _weight:=1.
var _hit:=Vector3.ZERO
var _follow:=Vector3.ZERO

func _init(model:Node3D) -> void:
	_model=model
	_body=model.get_node_or_null("Body")
	if not _body: return
	_centre=_body.position
	_neck=_body.get_node("Neck")
	_head=_neck.get_node("Head")
	_tail=_body.get_node("Tail")
	_sides=[Limb.new(_body,"L",-1.),Limb.new(_body,"R",1.)]
	# Flock mates share the strike clock, but not their glide and step.
	if model.get_parent():
		_rhythm=fposmod(2.4*int(model.get_parent().get_meta("space_wolf",0)),TAU)
	reset()

func reset() -> void:
	_step=_rhythm/TAU
	_pace=0.
	_flight=0.
	_wingbeat=_rhythm
	_bank=0.
	_release=INF
	_weight=1.
	_hit=Vector3.ZERO
	_follow=Vector3.ZERO
	_floor=Basis.IDENTITY
	_last=Vector3.INF
	if _body: pose(0.,0.,0.,0.,.47)

func recoil_weight() -> float:
	return _weight

func flinch(direction:Vector3,strength:float) -> void:
	var offset:=_model.global_basis.orthonormalized().transposed()*direction.normalized()
	_hit=(_hit*.28+offset*strength).limit_length(1.5)

func crown_height(foot_y:float) -> float:
	if not _head is MeshInstance3D: return 1.7*_model.scale.y
	var box:AABB=_head.global_transform*_head.get_aabb()
	# Make room for the raised far wing in profile and the tail when
	# striking. Do not let the bar plunge with the bill on the downbeat.
	return maxf(box.end.y-foot_y+.06*_model.scale.y,(1.67+.30*_fan)*_model.scale.y)

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,ground_normal:=Vector3.UP,orbiting:=false) -> void:
	if not _body: return
	if warmup>0.: _release=-warmup
	elif _release<0.: _release=0.
	else: _release+=delta
	var t:=clampf(1.+_release/maxf(.01,windup),0.,1.)
	var cast:=smoothstep(0.,.38,t)*(1.-smoothstep(.045,.37,_release))
	var gather:=smoothstep(0.,.24,t)*(1.-smoothstep(.24,.51,t))
	var lift:=smoothstep(.08,.61,t)
	_fan=cast*lift
	var strike:=smoothstep(.64,1.,t)
	var beat:=cast*strike*(1.-smoothstep(.025,.24,_release))
	var normal:=Vector3.UP
	if ground_normal!=Vector3.UP and ground_normal.is_finite() and ground_normal.y>.35:
		normal=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	_floor=Basis(Quaternion(Vector3.UP,normal))
	# A circling crane faces its quarry. Measure lateral travel locally so
	# the same bank works on visitors receiving only positions and speed.
	var slip:=1. if orbiting else 0.
	if _model.is_inside_tree():
		var at:=_model.global_position
		if _last.is_finite() and at.distance_squared_to(_last)>.000001:
			var lateral:=_model.global_basis.x.normalized().dot((at-_last).normalized())
			if not orbiting: slip=lateral
		_last=at
	_bank=move_toward(_bank,slip,4.7*delta)
	_flight=move_toward(_flight,smoothstep(1.32,3.6,speed) if warmup<=0. else 0.,delta*4.4)
	_pace=move_toward(_pace,minf(1.,speed*2.) if warmup<=0. else 0.,delta*7.)
	_step=fposmod(_step+minf(speed,1.8)*delta/STRIDE,1.)
	_wingbeat=fmod(_wingbeat+delta*(9.5+.52*speed),TAU*3.)
	var air:=_flight*(1.-cast)
	_weight=lerpf(.72,1.,air)*(1.-.61*cast)*(1.-.74*beat)
	_follow=_follow.lerp(_hit,1.-exp(-delta*19.))
	_hit*=exp(-delta*15.)
	var lag:=_follow*_weight
	var walk:=_pace*(1.-_flight)*(1.-cast)
	var side:=_bank*air
	var turn:=side*.93
	var sway:=sin(TAU*_step)*walk
	var breath:=sin(.73*phase+_rhythm)*(1.-cast)
	var bob:=.008*breath+.018*walk*cos(2.*TAU*_step)
	var height:=bob+.090*air-.032*air*sin(_wingbeat-.45)
	height-=.052*gather+.089*beat+.18*(1.-normal.y)*(1.-air)
	var bow:=.108*air+.043*walk+.092*gather-.11*cast*lift+.35*beat
	_body.position=_centre+Vector3(.021*sway,height,.067*beat-.028*gather)
	_body.rotation=Vector3(bow,turn-.048*sway,.18*side+.035*sway)
	var reach:=.52*air+.09*walk+.078*sway+.25*gather-.13*cast*lift+.59*beat
	_neck.rotation=Vector3(reach+.032*breath,-turn*.54+.061*sin(.48*phase),.045*side)
	_head.rotation=Vector3(-reach*.79-bow*.81+.065*beat,-turn*.43+.075*sin(.68*phase),-.036*breath)
	_head.rotation+=Vector3(.32*(lag.z-lag.y),.36*lag.x,-.21*lag.x)
	_tail.rotation=Vector3(-.14*air+.072*air*cos(_wingbeat)+.19*beat,-.14*side-.085*sway,.09*side)
	for limb in _sides:
		_wing(limb,air,cast,lift,strike,breath)
	_leg_pose=Vector3(walk,air,turn)
	place_feet()

# Impact and animation run on separate clocks. Reuse the exact step and
# flight blend when the chest recoils, without advancing the stride.
func place_feet() -> void:
	for limb in _sides:
		_leg(limb,_leg_pose.x,_leg_pose.y,_leg_pose.z)

func _wing(limb:Limb,air:float,cast:float,lift:float,strike:float,breath:float) -> void:
	var side:=limb.sign_x
	var brush:=_follow.length()*_weight
	var folded:=Basis.from_euler(Vector3(-1.75,side*1.45,side*(-.015+.012*breath+.12*brush)))
	# A short glide interrupts every two strokes. The elbow and outer
	# feathers trail the shoulder on each change of direction.
	var flap:=1.-smoothstep(1.55,2.15,_wingbeat/TAU)*(1.-smoothstep(2.65,3.,_wingbeat/TAU))
	var flex:=flap*sin(_wingbeat)
	var soar:=Basis.from_euler(Vector3(-.16+.12*flex,side*.09,side*(.17+.47*flex+.18*brush)))
	var align:=_body.basis.inverse()*_floor
	if _floor!=Basis.IDENTITY:
		var uphill:=align*Basis(Vector3.UP,_body.rotation.y)*soar
		soar=soar.slerp(uphill,.82*smoothstep(0.,.21,1.-_floor.y.y))
		folded=folded.slerp(align*_body.basis*folded,.5*smoothstep(.095,.28,1.-_floor.y.y))
	var open:=smoothstep(0.,.84,air+cast)
	var power:=lift*(1.-strike)
	# Match each shoulder's stroke to the ground plane on a cross-slope.
	var height:=_floor.y.dot(_body.transform*limb.wing.position)
	var low:=asin(clampf((.12-height)/1.1,-.91,-.08))
	var stroke:=Basis.from_euler(Vector3(-.13-.19*power+.29*strike,side*(.05-.28*strike),
			side*(.19+.56*power+(low-.19)*strike)))
	var spread:=soar.slerp(align*stroke,cast)
	limb.wing.basis=folded.slerp(spread,open)
	var elbow:=.14*flap*sin(_wingbeat-.87)
	var outer:=.22*flap*sin(_wingbeat-1.29)
	elbow=lerpf(elbow,.28*power-.12*strike,cast)
	outer=lerpf(outer,.06*power+.064*strike,cast)
	limb.elbow.rotation=Vector3(0.,side*lerpf(-.18,-.08,open),side*elbow*open)
	limb.wrist.rotation=Vector3(-.08*open,side*lerpf(-.10,.14,open),side*outer*open)

func _leg(limb:Limb,walk:float,air:float,turn:float) -> void:
	var hip:=_body.transform*limb.thigh.position
	var step:=fposmod(_step+(.5 if limb.sign_x>0. else 0.),1.)
	var kick:=sin(PI*clampf((step-.5)*2.,0.,1.))
	var sweep:=.25-step if step<.5 else .5*smoothstep(.5,1.,step)-.25
	var at:=limb.ankle
	at.z+=walk*(STRIDE*sweep-.041)
	at.y=limb.sole+.11*walk*kick
	var yaw:=Basis(Vector3.UP,turn)
	var target:=_floor*at
	var trail:=Vector3(.022*limb.sign_x,-.29+.024*sin(_wingbeat+limb.sign_x),-.74)
	target=target.lerp(hip+_floor*yaw*trail,air)
	var toe:=2.52*smoothstep(.14,.96,air)+.28*kick*walk
	var point:=Basis(Vector3.RIGHT,toe)
	if toe>0.:
		var clearance:float=(Transform3D(point,Vector3.ZERO)*limb.toes).position.y+_floor.y.dot(target)
		target+=_floor.y*maxf(0.,FOOT_CLEARANCE-clearance)
	# Solve a two-link hock towards the rear, preserving segment lengths.
	# The toes rotate last on takeoff, once they are clear of the grass.
	var ray:=target-hip
	var distance:=clampf(ray.length(),absf(limb.upper-limb.lower)+.001,limb.upper+limb.lower-.0002)
	var axis:=ray.normalized()
	var across:=(limb.upper*limb.upper-limb.lower*limb.lower+distance*distance)/(2.*distance)
	var bend:=_floor*yaw*Vector3(0.,.86*air,-1.)
	var knee:=axis*across+bend.slide(axis).normalized()*sqrt(maxf(0.,limb.upper*limb.upper-across*across))
	var thigh:=Basis(Quaternion(limb.shin.position.normalized(),knee.normalized()))
	var shin:=Basis(Quaternion(limb.foot.position.normalized(),(axis*distance-knee).normalized()))
	limb.thigh.basis=_body.basis.inverse()*thigh
	limb.shin.basis=thigh.inverse()*shin
	limb.foot.basis=shin.inverse()*_floor*yaw*point
