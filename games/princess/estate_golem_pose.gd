extends RefCounted
## The stone joints float. Drive their arcs in model space, then solve the
## nested pivots so the knuckles reach the ground on the damage frame.
const BREAK_SECONDS:=3.
const PRESS:=.08
const RETURN:=.50
const REACH:=.60
const HALF_SPAN:=.48
const STONE:=preload("res://games/princess/assets/fauna/golem_stone.gdshader")
static var _rock:ShaderMaterial

class Arm:
	var side:float
	var shoulder:Node3D
	var elbow:Node3D
	var fist:Node3D
	var shoulder_rest:Vector3
	var elbow_rest:Vector3
	var fist_rest:Vector3
	var knuckle:Vector3
	var middle:Vector3
	var half:Vector3

	func _init(chest:Node3D,suffix:String,sign_x:float) -> void:
		side=sign_x
		shoulder=chest.get_node("Arm"+suffix)
		elbow=shoulder.get_node("Elbow"+suffix)
		fist=elbow.get_node("Fist"+suffix)
		shoulder_rest=shoulder.position
		elbow_rest=elbow.position
		fist_rest=fist.position
		knuckle=Vector3(side*.011,-.248,.056)
		if fist is MeshInstance3D and fist.mesh:
			var box:AABB=fist.get_aabb()
			knuckle.y=box.position.y
			middle=box.get_center()
			half=box.size*.5

var _model:Node3D
var _large:bool
var _base:Node3D
var _chest:Node3D
var _head:Node3D
var _head_rest:=Vector3.ZERO
var _arms:Array[Arm]=[]
var _parts:Array[Node3D]=[]
var _rest:Array[Transform3D]=[]
var _interrupted:Array[Transform3D]=[]
var _blend_time:=INF
var _shielded:=false
var _broken:=false
var _guard:=0.
var _pace:=0.
var _release:=INF
var _weight:=1.
var _hit:=Vector3.ZERO
var _soil:=Vector3.UP
var _tilt:=Basis.IDENTITY
var _gloves:ShaderMaterial
var _pulse:=Vector2.ZERO

func _init(model:Node3D,kind:int) -> void:
	_model=model
	_large=kind==6
	_chest=model.find_child("Chest",true,false)
	if _chest and _chest.has_node("ArmL/ElbowL/FistL") and _chest.has_node("ArmR/ElbowR/FistR"):
		_base=_chest.get_parent().get_node("Base")
		_head=_chest.get_node("Head")
		_head_rest=_head.position
		_parts.assign([_base,_chest,_head])
		for side in [-1,1]:
			var arm:=Arm.new(_chest,"L" if side<0 else "R",side)
			_arms.append(arm)
			_parts.append_array([arm.shoulder,arm.elbow,arm.fist])
		_stone_finish()
	else:
		# Legacy golem.scn has a single baked mesh and no separate joints.
		_base=model.find_child("Geometry",true,false)
		if _base: _parts.append(_base)
	for part in _parts: _rest.append(part.transform)

# Shared rock, one independent windup for the pair of gauntlets. Keep the
# original rune materials and leave material_override free for dissolution.
func _stone_finish() -> void:
	if not _rock:
		_rock=ShaderMaterial.new()
		_rock.shader=STONE
	_gloves=ShaderMaterial.new()
	_gloves.shader=STONE
	for part in _parts:
		var mesh:=part as MeshInstance3D
		if not mesh or not mesh.mesh: continue
		for i in mesh.mesh.get_surface_count():
			var paint:=mesh.mesh.surface_get_material(i)
			if paint and paint.resource_name=="Horn":
				mesh.set_surface_override_material(i,_gloves if mesh.name in [&"FistL",&"FistR"] else _rock)

func _charge(value:Vector2) -> void:
	if not _gloves or _pulse==value: return
	_pulse=value
	_gloves.set_shader_parameter("pulse",value)

func reset() -> void:
	_charge(Vector2.ZERO)
	_release=INF
	_guard=0.
	_pace=0.
	_weight=1.
	_broken=false
	_shielded=false
	_interrupted.clear()
	_blend_time=INF
	_hit=Vector3.ZERO
	_soil=Vector3.UP
	_tilt=Basis.IDENTITY
	for i in _parts.size(): _parts[i].transform=_rest[i]

func recoil_weight() -> float:
	return _weight

func crown_height(foot:float) -> float:
	if not _head is MeshInstance3D: return 1.4*_model.scale.y
	var bounds:AABB=_head.global_transform*_head.get_aabb()
	return bounds.end.y-foot+.06*_model.scale.y

# The shared recoil moves the body. Let the jaw and loose forearms follow
# with their own slight twist, limiting the impulse across rapid contacts.
func flinch(direction:Vector3,strength:float) -> void:
	var axis:=_model.global_basis.orthonormalized().transposed()*direction.normalized()
	_hit=(_hit*.35+axis*strength).limit_length(1.5)

func _landing(side:float) -> Vector3:
	var p:=Vector3(side*HALF_SPAN,-.65,REACH)
	p.y-=(p.x*_soil.x+p.z*_soil.z)/_soil.y
	return p

func contacts() -> PackedVector3Array:
	return PackedVector3Array([_model.to_global(_landing(-1.)),_model.to_global(_landing(1.))])

func _blend_interrupt(delta:float) -> void:
	if _interrupted.is_empty(): return
	if _blend_time>=.17:
		_interrupted.clear()
		return
	var weight:=smoothstep(0.,.17,_blend_time)
	for i in _parts.size():
		_parts[i].transform=_interrupted[i].interpolate_with(_parts[i].transform,weight)
	_blend_time+=delta

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,stagger_left:=0.,enraged:=false,shielded:=false,ground_normal:=Vector3.UP) -> void:
	if not _base: return
	var stunned:=stagger_left>0.
	shielded=shielded and not stunned
	if (stunned and not _broken) or (shielded and not _shielded):
		_interrupted.clear()
		for part in _parts: _interrupted.append(part.transform)
		_blend_time=maxf(0.,BREAK_SECONDS-stagger_left) if stunned else 0.
	_broken=stunned
	_shielded=shielded
	# Negative time tracks the host's windup. Breaks interrupt a pending
	# strike, while a miss still drives the same short ground contact.
	if stunned or shielded: _release=INF
	elif warmup>0.: _release=-warmup
	elif _release<0.: _release=0.
	else: _release+=delta
	var t:=clampf(1.+_release/maxf(.01,windup),0.,1.)
	_charge(Vector2(t,1.-smoothstep(0.,.12,_release)) if _release<.12 else Vector2.ZERO)
	var prep:=smoothstep(0.,.13,t)*(1.-smoothstep(.13,.35,t))
	var raised:=smoothstep(.08,.62,t)
	# Preserve downward speed up to contact. The ground stops the strike.
	var fall:=clampf((t-.72)/.28,0.,1.)
	var drop:=fall*fall*(2.12-1.12*fall)
	var lift:=raised*(1.-drop)
	var slam:=drop*(1.-smoothstep(PRESS,RETURN,_release))
	var rebound:=smoothstep(PRESS,.24,_release)*(1.-smoothstep(.24,RETURN,_release))
	var weak:=smoothstep(0.,.46,stagger_left)
	var collapse:=weak*(1.-smoothstep(.13,.48,BREAK_SECONDS-stagger_left))
	var loose:=(1.-weak)*(1.-lift-slam)
	_guard=1. if shielded else move_toward(_guard,0.,delta*6.5)
	var guard:=_guard*loose
	_pace=move_toward(_pace,clampf(speed/2.6,0.,1.),delta*5.)
	var wave:=phase*(.39 if _large else .59)
	var sway:=sin(wave)*_pace*loose
	var hover:=sin(wave*2.)*(.015+.016*_pace)
	var lean:=.11*_pace+.035*float(enraged)
	_weight=(1.-slam)*(1.-.60*lift)*(1.-.48*guard)
	_hit*=exp(-delta*10.)
	var hit:=_hit*_weight
	_soil=Vector3.UP
	if ground_normal.is_finite() and ground_normal.y>.35 and not ground_normal.is_equal_approx(Vector3.UP):
		_soil=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	_tilt=Basis(Quaternion(Vector3.UP,_soil))
	# The pendulum under the waist trails the core. Keep the tip of the
	# lower stone clear of the floor, including on a broken guard.
	var bank:=1.-_soil.y
	var bob:=(.024+hover)*loose+.115*lift+.025*rebound+.20*bank
	var base_rot:=Vector3(lean*.38*loose-.11*lift+.13*slam+.13*weak,-.085*sway,.058*sway)
	_base.transform=Transform3D(Basis.from_euler(base_rot),Vector3(.025*sway,bob,.03*slam))
	if _arms.is_empty():
		_blend_interrupt(delta)
		return
	var rise:=(.034+hover)*loose-.065*prep+.205*lift-.177*slam+.083*rebound
	rise+=bank*(.34*slam+.48*weak)
	var offset:=Vector3(.046*sway,rise-.16*weak-.055*collapse,.048*_pace*loose-.058*lift+.185*slam+.046*weak)
	var pitch:=lean*loose+.15*prep-.24*lift+.48*slam-.10*rebound+.41*weak+.18*collapse
	var twist:=Vector3(pitch,.135*sway,-.068*sway+.085*weak*sin(.7*wave))
	_chest.transform=Transform3D(Basis.from_euler(twist),offset)
	var nod:=Vector3(-.54*pitch+.26*weak+.13*collapse-.11*hit.z-.1*hit.y,-.11*sway+.15*hit.x,-.12*hit.x)
	_head.transform=Transform3D(Basis.from_euler(nod),_head_rest)
	for arm in _arms: _pose_arm(arm,sway,lift,slam,guard,weak,hit)
	_blend_interrupt(delta)

func _pose_arm(arm:Arm,sway:float,lift:float,slam:float,guard:float,weak:float,hit:Vector3) -> void:
	var side:=arm.side
	var swing:=.44*side*sway+.13*hit.z-.11*hit.y
	var roll:=side*(.27*lift-.16*guard+.11*weak)+.12*hit.x
	var upper:=Vector3(swing-1.97*lift-.81*slam-.74*guard,.19*side*guard,roll)
	arm.shoulder.transform=Transform3D(Basis.from_euler(upper),arm.shoulder_rest)
	var shoulder:=_chest.transform*arm.shoulder.transform
	var bend:=Basis(Vector3.RIGHT,-.36*lift-.15*guard-.08*hit.length())
	var elbow:=shoulder*Transform3D(bend,arm.elbow_rest)
	var fist:=elbow*Transform3D(Basis.IDENTITY,arm.fist_rest)
	# A broad high arc, a short stop with both fists planted, then a softer
	# release. A young golem lifts lower and keeps its arms closer together.
	var raised:=Vector3(side*(.65 if _large else .57),.74 if _large else .625,.13)
	var up:=Basis.from_euler(Vector3(-2.58,-.18*side,.13*side))
	var down:=_tilt*Basis(Vector3.UP,.09*side)
	var strike:=lift+slam
	if strike>0.:
		var amount:=slam/strike
		var aim:=raised.lerp(_landing(side)-down*arm.knuckle,amount)
		aim.z+=.25*sin(PI*amount)
		fist.origin=fist.origin.lerp(aim,strike)
		fist.basis=fist.basis.slerp(up.slerp(down,amount),strike)
	if guard>0.:
		var brace:=Vector3(.20*side,.015,.335)
		var closed:=Basis.from_euler(Vector3(-1.12,-.36*side,-.58*side))
		fist=fist.interpolate_with(_chest.transform*Transform3D(closed,brace),guard)
	if weak>0.:
		fist.origin=fist.origin.lerp(Vector3(side*.64,-.335,.20),weak)
		fist.basis=fist.basis.slerp(Basis(Vector3.BACK,side*.13),weak)
	# Stop the uphill fist from sinking on the way back up, or when
	# hanging loose during the shield break. Use the imported local bounds.
	if _soil!=Vector3.UP:
		var axis:=fist.basis.transposed()*_soil
		var bottom:=_soil.dot(fist.origin)+axis.dot(arm.middle)-axis.abs().dot(arm.half)
		fist.origin.y+=maxf(0.,-.65-bottom/_soil.y)
	# Solve from the knuckle upwards. The floating elbow keeps a little
	# outward bend as the gauntlets close in front of the core.
	var hinge:=shoulder.origin.lerp(fist.origin,.55)
	hinge+=Vector3(side*(.058+.11*guard),.038*slam-.067*guard,-.089*strike)
	elbow.origin=elbow.origin.lerp(hinge,strike+guard+weak)
	arm.elbow.transform=shoulder.inverse()*elbow
	arm.fist.transform=elbow.inverse()*fist
