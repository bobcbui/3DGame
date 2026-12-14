extends RefCounted
## The cap springs from the stalk and throws the spore well before the
## ground strike. Keep the launch point in world space after it separates.
const RELEASE:=.42
const STALK:=Vector3(0.,.19,0.)
const AIM:=Vector3(0.,.55,0.)
const EASE:=.16
const STRIDE:=.79
const TURN_RADIUS:=.415

class LimbPair:
	var sign_x:float
	var arm:Node3D
	var shoulder:Vector3
	var leg:MeshInstance3D
	var hip:Vector3
	var foot:MeshInstance3D
	var rest:Vector3
	var pad:Vector3
	var start:Vector3
	var lifted:=false
	var since:float
	var yaw:=0.
	var pitch:=0.

	func _init(frame:Node3D,key:String,x:float) -> void:
		sign_x=x
		arm=frame.get_node_or_null("Arm"+key)
		if arm: shoulder=arm.position
		leg=frame.get_node("Fore"+key)
		hip=leg.position
		foot=leg.get_node_or_null("Fore"+key+"Foot")
		if foot:
			rest=hip+foot.position
			rest.y=.001-foot.get_aabb().position.y
		else:
			# Earlier models have a single mesh from hip to toe.
			rest=hip
			rest.y=.001-leg.get_aabb().position.y

var _model:Node3D
var _frame:Node3D
var _body:Node3D
var _cap:MeshInstance3D
var _neck:Vector3
var _tip:Vector3
var _sides:Array[LimbPair]
var _upper:Array[Node3D]=[]
var _from:Array[Transform3D]=[]
var _blend:=0.
var _previous:=Transform3D.IDENTITY
var _step:=.25
var _pace:=0.
var _back:=0.
var _seed:=0.
var _level:=Basis.IDENTITY
var _rise:=0.
var _clock:=INF
var _landed:=false
var _launch:=Vector3.INF
var _weight:=1.
var _last_weight:=1.

func _init(visual:Node3D) -> void:
	_model=visual
	_frame=visual.get_node("Wildling")
	_body=_frame.get_node("Body")
	_cap=_frame.get_node("Head")
	_neck=_cap.position
	_tip=Vector3(-.035,_cap.get_aabb().end.y,-.022) if _frame.has_node("ArmL") else Vector3.UP*_cap.get_aabb().end.y
	_sides=[LimbPair.new(_frame,"L",-1.),LimbPair.new(_frame,"R",1.)]
	_upper=[_body,_cap]
	for side in _sides:
		if side.arm: _upper.append(side.arm)
	if visual.get_parent():
		_seed=fposmod(2.4*int(visual.get_parent().get_meta("space_wolf",0)),TAU)
	reset()

func reset() -> void:
	_from.clear()
	_clock=INF
	_landed=false
	_launch=Vector3.INF
	_pace=0.
	_back=0.
	_step=.25 if _seed<PI else .75
	_previous.origin=Vector3.INF
	for side in _sides:
		side.pad=side.rest
		side.lifted=false
		side.pitch=0.
		side.yaw=0.
	pose(0.,0.,0.,0.,.86)
	_previous.origin=Vector3.INF

func center() -> Vector3:
	return _body.to_global(AIM)

func crest() -> Vector3:
	return _cap.to_global(_tip)

func launch() -> Vector3:
	return _launch if _launch.is_finite() else crest()

func crown_height(foot_y:float) -> float:
	var bounds:AABB=_cap.global_transform*_cap.get_aabb()
	return bounds.end.y-foot_y+.045*_model.scale.y

func recoil_weight() -> float:
	return _weight

func cancel() -> void:
	if _clock>=0. and not _landed: return
	_from.clear()
	for part in _upper: _from.append(part.transform)
	_last_weight=_weight
	_blend=0.
	_clock=INF
	_landed=false
	_launch=Vector3.INF

func landed() -> void:
	_landed=true
	_from.clear()

func pose(delta:float,phase:float,speed:float,warmup:float,windup:float,ground_normal:=Vector3.UP,orbiting:=false) -> void:
	if _landed:
		_clock=0.
		_landed=false
	elif warmup>0.:
		if _clock>=0.:
			_launch=Vector3.INF
			_from.clear()
		_clock=-warmup
	elif _clock<0.: _clock=0.
	else: _clock+=delta
	var up:=Vector3.UP
	if ground_normal!=Vector3.UP and ground_normal.is_finite() and ground_normal.y>.35:
		up=_model.global_basis.orthonormalized().transposed()*ground_normal.normalized()
	_frame.basis=Basis(Quaternion(Vector3.UP,up))
	# Soles follow the full slope. The short stalk stays closer to vertical,
	# keeping the aim point in the capsule and the uphill cheek off the dirt.
	_level=Basis.IDENTITY.slerp(_frame.basis.transposed(),.81)
	_rise=.011*smoothstep(.01,.26,1.-up.y)
	_walk(delta,speed,orbiting)
	var t:=clampf(1.+_clock/maxf(.01,windup),0.,1.)
	if _clock<0. and t>=RELEASE-.000001 and not _launch.is_finite():
		# A late visitor or slow frame can skip the entire upward stroke.
		# Evaluate its exact peak once, using this actor's real transform.
		_shape(RELEASE,phase)
		_launch=crest()
	_shape(t,phase)
	# Keep the stalk inside the standing capsule even for a downhill hit.
	_weight*=1.-.44*smoothstep(.08,.24,1.-up.y)
	if not _from.is_empty():
		_blend+=delta
		var mix:=smoothstep(0.,EASE,_blend)
		_weight=lerpf(_last_weight,_weight,mix)
		for i in _upper.size():
			_upper[i].transform=_from[i].interpolate_with(_upper[i].transform,mix)
		if _blend>=EASE: _from.clear()
	place_feet()

func _shape(t:float,phase:float) -> void:
	var press:=smoothstep(0.,.247,t)*(1.-smoothstep(.247,RELEASE,t))
	var spring:=smoothstep(.286,RELEASE,t)*(1.-smoothstep(RELEASE,.59,t))
	var bow:=smoothstep(RELEASE,.57,t)*(1.-smoothstep(.57,.75,t))
	var watch:=smoothstep(.61,.79,t)*(1.-smoothstep(.028,.25,_clock))
	var nod:=smoothstep(.88,1.,t)*(1.-smoothstep(.026,.18,_clock))
	var free:=1.-smoothstep(0.,.19,t)*(1.-smoothstep(.015,.25,_clock))
	_weight=.54+.32*free-.26*spring-.15*press
	var pace:=_pace*free
	var beat:=TAU*_step
	var lean:=sin(beat)*pace
	var spring_step:=sin(beat)*lean
	var breath:=sin(.88*phase+_seed)*free
	var pitch:=.10*pace-.19*_back*pace-.13*press+.075*spring+.195*bow-.055*watch+.065*nod
	var turn:=_level*Basis.from_euler(Vector3(pitch,-.081*cos(beat)*pace,.078*lean))
	var lift:=.009*breath+.043*spring_step-.060*press+.074*spring-.023*bow-.016*nod
	var shift:=Vector3(-.035*lean,_rise+lift,-.034*press+.015*spring+.034*bow)
	# Most of the vertical stroke comes from the stem. Keep the cap,
	# sleeves and boots rigid while the stem straightens out of the skirt.
	var stretch:=.105*spring-.059*press+.042*spring_step
	var stem:=turn.scaled_local(Vector3(1.-.2*stretch,1.+stretch,1.-.2*stretch))
	_body.transform=Transform3D(stem,STALK+shift+turn*(_neck-STALK)-stem*_neck)
	# Let the brim lag a footfall, open like a bell, then dip after launch.
	var rim:=-.095*press+.116*spring+.128*bow-.106*watch+.081*nod
	rim+=.033*breath-.055*_back*pace-.061*sin(2.*beat-.6)*pace
	var roll:=-.095*sin(beat-.83)*pace+.03*sin(.51*phase+_seed)*free
	var cap:=Basis.from_euler(Vector3(rim,.15*press-.12*spring+.05*bow,roll))
	var flex:=.069*press-.062*spring+.04*bow+.026*cos(beat*2.-.5)*pace
	cap=cap.scaled_local(Vector3(1.+.42*flex,1.-flex,1.+.42*flex))
	_cap.transform=Transform3D(turn*cap,_body.transform*_neck)
	for side in _sides:
		if not side.arm: continue
		var s:=side.sign_x
		var reach:=.72*press-.16*spring+.31*bow+.36*_back*pace
		reach+=s*.56*cos(beat-.27)*pace*(1.-2.*_back)
		var raise:=.076*breath-.16*press+.34*spring-.25*bow-.12*watch+.21*_back*pace
		var sweep:=Basis.from_euler(Vector3(.16*press-.12*spring,-s*reach,s*raise))
		side.arm.transform=Transform3D(turn*sweep,_body.transform*side.shoulder)

func _walk(delta:float,speed:float,backwards:bool) -> void:
	var now:=_frame.global_transform if _frame.is_inside_tree() else _frame.transform
	var travel:=Transform3D.IDENTITY
	if _previous.origin.is_finite() and now.origin.distance_squared_to(_previous.origin)<1.:
		travel=now.affine_inverse()*_previous
	_previous=now
	var drift:=travel.origin.slide(Vector3.UP)
	if drift.length_squared()<.00000001 and speed>.01 and _clock>=0.:
		# A preview and the first echo sample have no preceding position.
		travel.origin.z=speed*delta/maxf(.1,_model.scale.x)*(1. if backwards else -1.)
		drift=travel.origin.slide(Vector3.UP)
	var turn:=atan2(travel.basis.z.x,travel.basis.z.z)
	var distance:=Vector2(drift.length(),turn*TURN_RADIUS).length()
	var moving:=distance>.0001
	_pace=move_toward(_pace,1. if moving else 0.,delta*9.)
	_back=move_toward(_back,1. if backwards or drift.z>.003 else 0.,delta*8.)
	var stride:=STRIDE-.09*_back
	var advance:=distance/stride
	_step=fposmod(_step+advance,1.)
	var yaw_per_stride:=turn/maxf(.00001,advance)
	for side in _sides:
		if not moving:
			side.pad.y=move_toward(side.pad.y,side.rest.y,delta*1.12)
			side.pitch=move_toward(side.pitch,0.,delta*3.)
			side.lifted=false
			continue
		var cycle:=fposmod(_step+(.5 if side.sign_x>0. else 0.),1.)
		var heading:=(side.rest-travel*side.rest).slide(Vector3.UP).normalized()
		side.yaw=clampf(side.yaw+turn,-.52,.52)
		if cycle>.5:
			if not side.lifted:
				side.since=maxf(.5,cycle-advance)
				side.start=side.pad
			side.start=travel*side.start
			var u:=(cycle-side.since)/(1.-side.since)
			var arc:=sin(PI*u)
			var reach:=side.rest+heading*(stride*(1.25-cycle))
			side.pad=side.start.lerp(reach,smoothstep(0.,1.,u))
			side.pad.y=side.rest.y+arc*(.118-.031*_back)*_pace
			side.pitch=.245*sin(TAU*u)*arc*_pace*(1.-2.*_back)
			side.yaw=lerpf(side.yaw,-.25*yaw_per_stride,smoothstep(0.,1.,u))
			side.lifted=true
		else:
			var at:=travel*side.pad
			if side.lifted:
				at=side.rest+heading*(stride*(.25-cycle))
				side.yaw=(cycle-.25)*yaw_per_stride
			side.pad=side.rest+(at-side.rest).slide(Vector3.UP).limit_length(.225)
			side.pitch=0.
			side.lifted=false
		# Do not cross the two broad toes when circling at close range.
		side.pad.x=side.sign_x*clampf(side.pad.x*side.sign_x,.103,.266)

func place_feet() -> void:
	for side in _sides:
		if not side.foot:
			side.leg.position=side.pad
			side.leg.basis=Basis.IDENTITY
			continue
		var hip:=_body.transform*(side.hip*Vector3(.81,.935,1.))
		var reach:=side.pad-hip
		var bind:=side.foot.position
		var ratio:=clampf(reach.length()/bind.length(),.66,1.35)
		var bone:=Basis.from_scale(Vector3(1.,ratio,1.))
		var shin:=Basis(Quaternion((bone*bind).normalized(),reach.normalized()))*bone
		side.leg.transform=Transform3D(shin,side.pad-shin*bind)
		side.foot.basis=shin.inverse()*Basis.from_euler(Vector3(side.pitch,side.yaw,0.))
