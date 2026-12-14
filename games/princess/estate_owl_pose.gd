extends RefCounted
## +Z faces the prey. Keep the collision root in place and turn the entire
## articulated bird around its keel. Reaction subsequently layers onto the
## individual meshes, so the aim and claw anchors also follow an impact.
const KEEL:=Vector3(0.,.89,0.)
const CHEST:=Vector3(0.,.963,.076)
const TALON:=Vector3(0.,-.183,.191)
const LAUNCH:=1.-.57
const CANCEL_TIME:=.14

class Flight:
	var side:float
	var wing:Node3D
	var elbow:Node3D
	var wrist:Node3D
	var foot:Node3D
	var ankle:Vector3

	func _init(bird:Node3D,suffix:String,x:float) -> void:
		side=x
		wing=bird.get_node("Wing"+suffix)
		# The earlier model had one rigid wing and talons on the breast.
		elbow=wing.get_node_or_null("Elbow"+suffix)
		if elbow: wrist=elbow.get_node_or_null("Wrist"+suffix)
		foot=bird.get_node_or_null("Foot"+suffix)
		if foot: ankle=foot.position

var _model:Node3D
var _bird:Node3D
var _body:Node3D
var _head:MeshInstance3D
var _tail:Node3D
var _sides:Array[Flight]
var _parts:Array[Node3D]=[]
var _cancelled:Array[Transform3D]=[]
var _blend:=0.
var _rhythm:=0.
var _beat:=0.
var _pace:=0.
var _bank:=0.
var _release:=INF
var _impact:=false
var _weight:=1.
var _mantle:=0.

func _init(visual:Node3D) -> void:
	_model=visual
	_bird=visual.get_node("Wildling")
	_body=_bird.get_node("Body")
	_head=_bird.get_node("Head")
	_tail=_bird.get_node("Tail")
	_sides=[Flight.new(_bird,"L",-1.),Flight.new(_bird,"R",1.)]
	_parts.assign([_bird,_head,_tail])
	for limb in _sides:
		_parts.append(limb.wing)
		if limb.elbow: _parts.append(limb.elbow)
		if limb.wrist: _parts.append(limb.wrist)
		if limb.foot: _parts.append(limb.foot)
	if visual.get_parent():
		_rhythm=fposmod(2.4*int(visual.get_parent().get_meta("space_wolf",0)),TAU)
	reset()

func reset() -> void:
	_cancelled.clear()
	_release=INF
	_impact=false
	_pace=0.
	_bank=0.
	_beat=_rhythm
	pose(0.,0.,0.,0.,.60)

func cancel() -> void:
	if _release>=0. and not _impact: return
	_cancelled.clear()
	for part in _parts: _cancelled.append(part.transform)
	_blend=0.
	_release=INF
	_impact=false

# The guest can receive a release without its earlier cast. Hold the exact
# contact pose for the first sample even if that frame is unusually long.
func landed() -> void:
	_impact=true
	_cancelled.clear()

func center() -> Vector3:
	return _body.to_global(CHEST)

func claws() -> PackedVector3Array:
	var points:=PackedVector3Array()
	for limb in _sides:
		if limb.foot: points.append(limb.foot.to_global(TALON))
		else: points.append(_body.to_global(Vector3(limb.side*.121,.468,.086)))
	return points

func crown_height(foot_y:float) -> float:
	var box:AABB=_head.global_transform*_head.get_aabb()
	return maxf(box.end.y-foot_y+.05*_model.scale.y,(1.42+.45*_mantle)*_model.scale.y)

func recoil_weight() -> float:
	return _weight

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,ground_normal:=Vector3.UP,orbiting:=false) -> void:
	if _impact:
		_release=0.
		_impact=false
	elif warmup>0.: _release=-warmup
	elif _release<0.: _release=0.
	else: _release+=delta
	var t:=clampf(1.+_release/maxf(windup,.01),0.,1.)
	var gather:=smoothstep(0.,.13,t)*(1.-smoothstep(.13,.31,t))
	var climb:=smoothstep(.075,LAUNCH,t)
	var drop:=smoothstep(LAUNCH,1.,t)
	var rush:=smoothstep(LAUNCH,.69,t)*(1.-smoothstep(.74,.985,t))
	var hold:=1.-smoothstep(.035,.295,_release)
	var rake:=smoothstep(.74,1.,t)*hold
	var rise:=climb*(1.-drop)
	var pull:=smoothstep(.05,.235,_release)*(1.-smoothstep(.235,.49,_release))
	var attack:=smoothstep(0.,.30,t)*(1.-smoothstep(.16,.48,_release))
	_weight=(1.-.55*attack)*(1.-.79*rake)
	_mantle=rise+.28*pull
	_pace=move_toward(_pace,smoothstep(.55,4.3,speed),delta*4.6)
	_bank=move_toward(_bank,1. if orbiting else 0.,delta*4.1)
	_beat=fposmod(_beat+delta*lerpf(14.,10.3,_pace),TAU*3.)
	var cruise:=_pace*(1.-attack)
	var turn:=_bank*cruise
	var normal:=Vector3.UP
	if ground_normal!=Vector3.UP and ground_normal.is_finite() and ground_normal.y>.35:
		normal=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	var floor_basis:=Basis(Quaternion(Vector3.UP,normal))
	# The downstroke pushes the body up a fraction of a beat later.
	var bob:=-.047*sin(_beat-.66)*(1.-.47*_pace)*(1.-attack)
	var altitude:=.89+bob-.085*gather+.37*rise-.355*drop*hold+.13*pull
	var forward:=.054*cruise-.086*rise+.10*rush+.285*rake
	var pitch:=-.095+.219*cruise-.24*rise+.645*rush-.155*rake-.12*pull
	var roll:=.24*turn+.022*sin(_beat*.6667)*(1.-attack)
	# Stay over the collision root on hills. As the feet come forward the
	# stroke is measured normal to the floor, so both claws skim together.
	var settle:=smoothstep(.58,.90,t)*hold
	var level:=Basis.IDENTITY.slerp(floor_basis,.16+.84*settle)
	var origin:=Vector3(0.,altitude,forward)
	origin.y+=maxf(0.,(minf(.82,altitude-.035)-normal.dot(origin))/maxf(normal.y,.35))
	origin=origin.lerp(floor_basis*Vector3(0.,altitude,forward),settle)
	var attitude:=level*Basis.from_euler(Vector3(pitch,0.,roll))
	_bird.transform=Transform3D(attitude,origin-attitude*KEEL)
	# Keep the facial disc trained on the target while the body banks.
	var scan:=sin(phase*.32+_rhythm)*(1.-attack)
	var look:=Vector3(.10*rise+.165*rush-.08*rake,.19*scan,-.085*scan+.044*turn)
	_head.basis=attitude.inverse()*level*Basis.from_euler(look)
	_tail.rotation=Vector3(.09+.14*rise-.17*rush+.38*rake+.13*pull,-.22*turn+.055*scan,-.16*turn)
	var wing_frame:=attitude.inverse()*floor_basis*Basis(Vector3.BACK,.69*roll)
	for limb in _sides:
		_wing(limb,wing_frame,attack,gather,rise,rush,rake,pull)
		if limb.foot:
			var tuck:=.73*cruise+.62*rush
			limb.foot.position=limb.ankle+Vector3(limb.side*.034,-.016,.08)*rake+Vector3.UP*.025*tuck
			limb.foot.rotation=Vector3(.77+tuck-.25*rake,limb.side*.14*rake,.11*limb.side*rake)
	if not _cancelled.is_empty():
		_blend+=delta
		var mix:=smoothstep(0.,CANCEL_TIME,_blend)
		for i in _parts.size():
			_parts[i].transform=_cancelled[i].interpolate_with(_parts[i].transform,mix)
		if _blend>=CANCEL_TIME: _cancelled.clear()

func _wing(limb:Flight,frame:Basis,attack:float,gather:float,rise:float,rush:float,rake:float,pull:float) -> void:
	# One long glide between pairs of strokes at speed. The three joints
	# reverse in sequence, from the shoulder out to the primary feathers.
	var side:=limb.side
	var glide:=smoothstep(1.35,1.98,_beat/TAU)*(1.-smoothstep(2.64,3.,_beat/TAU))
	var flap:=(1.-_pace*glide)*(1.-attack)
	var swing:=sin(_beat)*flap
	var beat:=.13+(.54-.10*_pace)*swing-.21*gather+.745*rise+.50*rake-.40*pull
	var sweep:=.12+.16*_pace*(1.-attack)+.64*rush-.17*rake
	limb.wing.basis=frame*Basis.from_euler(Vector3(-.13+.14*swing-.39*rush,side*sweep,side*beat))
	if limb.elbow:
		var bend:=.22*flap*sin(_beat-.83)+.21*rise-.18*rush+.14*rake-.085*pull
		limb.elbow.rotation=Vector3(-.08*rush,side*(.29*rush-.09*rake),side*bend)
	if limb.wrist:
		var flex:=.20*flap*sin(_beat-1.37)-.20*rise+.26*rush+.08*rake
		limb.wrist.rotation=Vector3(.14*swing+.16*rake,side*(.12+.32*rush),side*flex)
