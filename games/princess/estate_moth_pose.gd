extends RefCounted
## The star on the underside of the thorax is the pollen emitter. Keep
## it on Body so a hit reaction and a moving visitor carry it together.
const THORAX:=Vector3(0.,.944,0.)
const STAR:=Vector3(0.,.833,.286)
const OPEN:=.34
const UNWIND:=.16

class Pair:
	var side:float
	var fore:Node3D
	var hind:Node3D
	var feeler:Node3D
	var legs:Array[Node3D]=[]

	func _init(insect:Node3D,suffix:String,x:float) -> void:
		side=x
		fore=insect.get_node("Wing"+suffix)
		hind=fore.get_node_or_null("HindWing"+suffix)
		feeler=insect.get_node_or_null("Head/Antenna"+suffix)
		for key in ["Fore","Mid","Hind"]:
			var leg:=insect.get_node_or_null(key+suffix) as Node3D
			if leg: legs.append(leg)

var _model:Node3D
var _insect:Node3D
var _body:Node3D
var _head:Node3D
var _tail:Node3D
var _wings:Array[Pair]
var _joints:Array[Node3D]=[]
var _interrupted:Array[Transform3D]=[]
var _before_cancel:=Vector2.ZERO
var _blend:=0.
var _seed:=0.
var _beat:=0.
var _speed:=0.
var _bank:=0.
var _clock:=INF
var _landing:=false
var _weight:=1.
var _top:=.78

func _init(visual:Node3D) -> void:
	_model=visual
	_insect=visual.get_node("Wildling")
	_body=_insect.get_node("Body")
	_head=_insect.get_node_or_null("Head")
	_tail=_insect.get_node_or_null("Tail")
	_wings=[Pair.new(_insect,"L",-1.),Pair.new(_insect,"R",1.)]
	_joints.append(_insect)
	if _head: _joints.append(_head)
	if _tail: _joints.append(_tail)
	for pair in _wings:
		_joints.append(pair.fore)
		if pair.hind: _joints.append(pair.hind)
		if pair.feeler: _joints.append(pair.feeler)
		_joints.append_array(pair.legs)
	if visual.get_parent():
		_seed=fposmod(2.4*int(visual.get_parent().get_meta("space_wolf",0)),TAU)
	reset()

func reset() -> void:
	_interrupted.clear()
	_bank=0.
	_speed=0.
	_beat=_seed
	_clock=INF
	_landing=false
	pose(0.,0.,0.,0.,.86)

func cancel() -> void:
	if _clock>=0. and not _landing: return
	_interrupted.clear()
	for joint in _joints: _interrupted.append(joint.transform)
	_before_cancel=Vector2(_top,_weight)
	_blend=0.
	_clock=INF
	_landing=false

func landed() -> void:
	_interrupted.clear()
	_landing=true

func center() -> Vector3:
	return _body.to_global(THORAX)

func source() -> Vector3:
	return _body.to_global(STAR)

func crown_height(foot_y:float) -> float:
	# A smooth envelope avoids vibrating the bar at wingbeat frequency.
	return center().y-foot_y+_top*_model.scale.y

func recoil_weight() -> float:
	return _weight

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,ground_normal:=Vector3.UP,orbiting:=false) -> void:
	if _landing:
		_clock=0.
		_landing=false
	elif warmup>0.: _clock=-warmup
	elif _clock<0.: _clock=0.
	else: _clock+=delta
	var t:=clampf(1.+_clock/maxf(.01,windup),0.,1.)
	# Close over the back, fling both panels out as the pollen leaves,
	# then glide while the spores travel to the ground.
	var gather:=smoothstep(0.,OPEN,t)*(1.-smoothstep(OPEN,.56,t))
	var throw_out:=smoothstep(OPEN,.55,t)*(1.-smoothstep(.55,.83,t))
	var coast:=smoothstep(.48,.73,t)*(1.-smoothstep(.04,.28,_clock))
	var recover:=smoothstep(.02,.14,_clock)*(1.-smoothstep(.14,.34,_clock))
	var casting:=smoothstep(0.,.31,t)*(1.-smoothstep(.095,.37,_clock))
	_weight=1.-.45*casting-.19*throw_out
	_speed=move_toward(_speed,smoothstep(.25,3.6,speed),delta*5.5)
	_bank=move_toward(_bank,1. if orbiting else 0.,delta*4.)
	_beat=fposmod(_beat+delta*TAU*(3.35+.78*_speed),TAU)
	var drift:=sin(.82*phase+_seed)
	var idle:=1.-casting
	var flying:=_speed*idle
	var turn:=_bank*flying
	var stroke:=sin(_beat+.19*sin(_beat))*idle
	var normal:=Vector3.UP
	if ground_normal!=Vector3.UP and ground_normal.is_finite() and ground_normal.y>.35:
		normal=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	var slope:=Basis(Quaternion(Vector3.UP,normal))
	var pitch:=.14*flying-.22*gather+.16*throw_out-.075*coast-.14*turn
	var roll:=.042*drift*idle+.14*turn
	var attitude:=Basis.IDENTITY.slerp(slope,.20)*Basis.from_euler(Vector3(pitch,.07*drift*idle,roll))
	var lift:=(.038*drift-.019*sin(_beat-.66))*idle+.139*gather-.074*throw_out+.061*coast+.024*recover
	# Reserve room for the downward recoil on the uphill side.
	lift+=.095*smoothstep(.08,.28,1.-normal.y)
	var offset:=Vector3(.029*drift*idle,lift,-.074*gather+.095*throw_out-.029*coast)
	_insect.transform=Transform3D(attitude,THORAX+offset-attitude*THORAX)
	_top=.82+.245*gather-.14*coast+.37*(1.-normal.y)+.072*turn
	if _head:
		_head.rotation=Vector3(-.70*pitch+.055*stroke,.12*drift*idle,-.72*roll)
	if _tail:
		_tail.rotation=Vector3(-.13*flying+.093*sin(_beat-1.08)*idle-.24*gather+.18*throw_out,
			-.14*turn-.10*drift*idle,.061*drift)
	var tilt:=Basis.IDENTITY.slerp(slope,.62)
	var frame:=attitude.inverse()*tilt*Basis.from_euler(Vector3(.47*pitch,0.,roll))
	var fold:=-.14+.50*stroke+.84*gather-.27*throw_out-.063*coast+.22*recover
	var sweep:=.055+.10*flying+.16*gather-.075*throw_out+.09*cos(_beat)*idle
	var lag:=-.15*cos(_beat-.26)*idle-.11*gather+.14*throw_out-.07*recover
	for pair in _wings:
		var side:=pair.side
		pair.fore.basis=frame*Basis.from_euler(Vector3(-.14*stroke,side*sweep,side*fold))
		if pair.hind:
			# The trailing panel rolls over just after the leading edge.
			pair.hind.rotation=Vector3(.09*stroke,side*(.08*stroke+.14*gather),side*lag)
		if pair.feeler:
			var twitch:=sin(_beat-.85+.36*side)*idle
			pair.feeler.rotation=Vector3(.12*twitch-.24*gather+.19*throw_out,
				side*.12*drift,side*(.09*twitch+.21*gather-.17*throw_out))
		for i in pair.legs.size():
			var swing:=.078*sin(_beat-.48*i)*idle
			pair.legs[i].rotation=Vector3(.38*flying+swing-.19*gather+.21*throw_out,
				0.,side*(.062*stroke+.13*throw_out-.08*gather))
	if not _interrupted.is_empty():
		_blend+=delta
		var weight:=smoothstep(0.,UNWIND,_blend)
		_top=lerpf(_before_cancel.x,_top,weight)
		_weight=lerpf(_before_cancel.y,_weight,weight)
		for i in _joints.size():
			_joints[i].transform=_interrupted[i].interpolate_with(_joints[i].transform,weight)
		if _blend>=UNWIND: _interrupted.clear()
