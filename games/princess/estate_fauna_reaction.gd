extends RefCounted
## Add a brief recoil to this frame's animated joints. Nothing above the
## mesh hierarchy (movement, targeting, telegraphs) inherits the impulse.
const Fauna:=preload("res://games/princess/estate_fauna.gd")
const Rig:=preload("res://games/princess/estate_fauna_rig.gd")
const FEET:=["LFront","RFront","LHind","RHind","LeftFront","RightFront","LeftHind",
	"RightHind","ForeL","ForeR","HindL","HindR","LeftLeg","RightLeg"]
var _joints:Array[Node3D]=[]
var _pose:Array[Transform3D]=[]
var _rotations:=PackedVector3Array()
var _scales:=PackedVector3Array()
var _pads:Array[Vector3]=[]
var _applied:=false
var _kind:int
var _foot_solver:RefCounted
var _pivot:=Vector3.UP*.6
var _dip:=0.
var _bow:=0.
var _stagger:=0.
var _peak:=.16
var _duration:=.27
var _age:=INF
var _interrupted:=false
var _impulse:=Vector3.ZERO
var _carry:=Vector3.ZERO
var _drive:=Vector3.ZERO
var _face:=Vector3.ZERO
var _brush:=Vector3.ZERO
var _carry_face:=Vector3.ZERO
var _carry_brush:=Vector3.ZERO
var _compression:=0.
var _carry_compression:=0.

func _init(model:Node3D,kind:int,animal_id:=0,foot_solver:RefCounted=null) -> void:
	_kind=kind
	_foot_solver=foot_solver
	# A shared hunt ID gives both peers the same settling rhythm in a pack.
	_stagger=.05*posmod(animal_id,3)
	var body:=model
	for node in ["Wildling","IslandSlime","FieldStag"]:
		if model.has_node(node):
			body=model.get_node(node)
			break
	var airborne:=kind==Fauna.STAR_MOTH or (body.has_node("WingL") and (not body.has_node("Head") or not body.has_node("ForeL")))
	if _foot_solver and kind not in [Fauna.POND_TURTLE,Fauna.PARASOL]:
		_dip=.072
		_bow=.068
	elif airborne or kind==Fauna.DRAGON:
		_dip=.12
		_bow=.058
	elif kind in [3,6]:
		# A solid rock tips on impact without sinking into the ground.
		_bow=.058
	for child in body.get_children():
		if not child is Node3D: continue
		_joints.append(child)
		var pad:=Vector3.ZERO
		if not airborne and child.name in FEET and kind!=Fauna.AMBER_FOX:
			_pivot=Vector3.UP*child.position.y
			# Limit compression by leg length, even on the shortest beetles.
			_dip=clampf(.095*(_pivot.y-.11),0.,.072)
			_bow=minf(.022,.030*_pivot.y)
			pad=Vector3.DOWN*absf(child.position.y)
			if kind in [1,5]: pad=Rig.WolfPose.PAD
			if kind==4: pad=Rig.StagPose.SOLE
			if kind==7: pad.z=.14
		_pads.append(pad)
	_pose.resize(_joints.size())
	_rotations.resize(_joints.size())
	_scales.resize(_joints.size())
	if kind in [3,6] or Fauna.is_slime(kind): _pivot=Vector3.ZERO
	if kind==5 or Fauna.is_slime(kind): _duration=.34
	if Fauna.tier(kind)==Fauna.Tier.BOSS: _duration=.42

func strike(direction:Vector3,strength:float) -> void:
	# A second hit can arrive while the head is already recoiling and
	# the tail is still following the previous hit. Keep each phase.
	_interrupted=_age<_duration
	_carry=_drive if _interrupted else Vector3.ZERO
	_carry_face=_face
	_carry_brush=_brush
	_carry_compression=_compression if _interrupted else 0.
	_impulse=direction*clampf(strength,.6,1.5)
	_peak=.16-_stagger*direction.y
	# Give the chest at least 60 ms to reverse, even on a small animal.
	if _interrupted: _peak=maxf(_peak,.060/_duration)
	_age=0. if _interrupted else .017

func restore() -> void:
	if not _applied: return
	for i in _joints.size():
		var joint:=_joints[i]
		joint.transform=_pose[i]
		# Rotation-driven rigs cache scale apart from their basis. Repeated
		# decomposition can otherwise shrink a swinging tail over a long fight.
		if joint.scale!=_scales[i]:
			joint.rotation=_rotations[i]
			joint.scale=_scales[i]
	if _foot_solver: _foot_solver.place_feet()
	_applied=false

static func _pulse(t:float) -> float:
	var recoil:=smoothstep(0.,.16,t)*(1.-smoothstep(.19,.58,t))
	var rebound:=smoothstep(.38,.64,t)*(1.-smoothstep(.64,1.,t))
	return recoil-.19*rebound

# Move the shoulder with the chest. Solve the leg rotation and length so
# its original pad follows the unmodified walk, leap or planted stance.
static func _plant(initial:Transform3D,origin:Vector3,pad:Vector3) -> Basis:
	var target:=initial*pad-origin
	var axis:=initial.basis
	var down:=sqrt(maxf(0.,target.length_squared()-axis.z.length_squared()*pad.z*pad.z))
	var ratio:=down/maxf(.01,absf(pad.y)*axis.y.length())
	axis.y*=clampf(ratio,.82,1.15)
	if target.length_squared()<.0001: return initial.basis
	return Basis(Quaternion((axis*pad).normalized(),target.normalized()))*axis

func sample(delta:float,world_to_body:Basis,weight:float) -> bool:
	restore()
	_age+=delta
	if _age>=_duration: return false
	var t:=_age/_duration
	if _peak>.16:
		# Only vary when the legs finish yielding, never the hit or end time.
		t=.16*t/_peak if t<_peak else .16+.84*(t-_peak)/(1.-_peak)
	var recoil:=_pulse(t)
	var carry:=1.-smoothstep(0.,.16,t)
	_drive=_impulse*recoil+_carry*carry
	_face=_impulse*_pulse(t+.045)
	_brush=_impulse*_pulse((t-.13)/.87)
	if _interrupted:
		var turn:=.13+.19*minf(1.,_carry_face.length())
		_face=_carry_face.lerp(_face,smoothstep(0.,turn,t))
		_brush+=_carry_brush*(1.-smoothstep(0.,.20,t))
	var drive:=world_to_body*_drive*weight
	var down:=-drive.y
	drive.y=0.
	var face:=world_to_body*_face*weight
	var brush:=world_to_body*_brush*weight
	var spring:=.115 if _kind==5 else .093
	if _kind in [2,3,6,8]: spring=.038
	var twist:=Basis.from_euler(Vector3(.076*drive.z,.09*drive.x,-.10*drive.x))
	var shift:=drive*spring-Vector3.UP*(.032*drive.length())
	if _kind==7:
		# The tiger catches the blow low on its forelegs. A crystal wolf
		# instead snaps its muzzle up and pulls back under its mantle.
		twist=Basis.from_euler(Vector3(-.028*drive.z,.09*drive.x,-.082*drive.x))
		shift=drive*.077-Vector3.UP*(.072*drive.length())
	elif Fauna.is_slime(_kind):
		_compression=_impulse.length()*recoil+_carry_compression*carry
		var squash:=1.-.15*_compression*weight
		var spread:=1./sqrt(squash)
		# Shear the upper bell without tilting the footprint.
		twist=Basis(Vector3.RIGHT*spread,Vector3.UP*squash+drive*.12,Vector3.BACK*spread)
		shift=Vector3.ZERO
	if down!=0.:
		twist=Basis(Vector3.RIGHT,_bow*down)*twist
		shift.y-=_dip*down
	var chest:=Transform3D(twist,_pivot-twist*_pivot+shift)
	for i in _joints.size():
		var joint:=_joints[i]
		_pose[i]=joint.transform
		_rotations[i]=joint.rotation
		_scales[i]=joint.scale
		var result:=chest*_pose[i]
		if _pads[i]!=Vector3.ZERO:
			result.basis=_plant(_pose[i],result.origin,_pads[i])
		elif joint.name=="TigerHead":
			var tuck:=Vector3(-.105*face.z-.10*face.y,.21*face.x-.08*face.z,.074*face.z-.11*face.x)
			result.basis=Basis.from_euler(tuck)*result.basis
		elif joint.name in ["Head","Neck","WolfMask","Crown"]:
			var nod:=.28 if _kind==5 else .18
			result.basis=Basis.from_euler(Vector3(nod*(face.z-.62*face.y),.24*face.x,-.13*face.x))*result.basis
		elif joint.name in ["Tail","TigerTail"]:
			# Long tails carried near the ground have no room to droop.
			var droop:=.11*brush.y*smoothstep(.41,.63,_pose[i].origin.y)
			result.basis=Basis.from_euler(Vector3(-.23*brush.z+droop,.31*brush.x,0))*result.basis
		elif joint.name in ["WingL","WingR","LeftWing","RightWing"]:
			var side:=-1. if joint.name in ["WingL","LeftWing"] else 1.
			result.basis=Basis(Vector3.BACK,side*.25*brush.length())*result.basis
		joint.transform=result
	if _foot_solver: _foot_solver.place_feet()
	_applied=true
	return true
