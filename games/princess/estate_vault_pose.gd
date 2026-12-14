extends RefCounted
## Play the three vault attacks against the ground warning's clock. Only
## exported mesh pivots move. The actor still steers and resolves hits.
const Fauna:=preload("res://games/princess/estate_fauna.gd")
const Rig:=preload("res://games/princess/estate_fauna_rig.gd")
const Pattern:=preload("res://games/princess/estate_fauna_move.gd")
const SETTLE:=.48

var _model:Node3D
var _rig:Rig
var _kind:int
var _left:Node3D
var _right:Node3D
var _upper:Dictionary[Node3D,Transform3D]={}
var _feet:Dictionary[Node3D,PackedVector3Array]={}
var _hip:=Vector3.ZERO
var _clearance:=0.
var _released:=INF
var _heading:=0.

func _init(model:Node3D,rig:Rig,kind:int) -> void:
	_model=model
	_rig=rig
	_kind=kind
	var body:=rig.head.get_parent()
	for part:MeshInstance3D in body.get_children():
		if part.name in ["ForeL","ForeR","HindL","HindR"]:
			_hip.y=part.position.y
			var sole:=part.get_aabb().position.y
			_clearance=maxf(_clearance,(.001-sole-part.position.y)*model.scale.y)
			# A bounding box includes empty space below the sloping claws.
			# Cache only the bottom strip once, never read meshes on a hit.
			var pads:=PackedVector3Array()
			for surface in part.mesh.get_surface_count():
				var vertices:PackedVector3Array=part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for p in vertices:
					if p.y<sole+.08: pads.append(p)
			_feet[part]=pads
		else:
			_upper[part]=part.transform
	if kind==Fauna.ELDER:
		_left=body.get_node("ArmL")
		_right=body.get_node("ArmR")

# Keep the strike readable through incoming hits, then blend back into
# full recoil. A hit on the release frame must not double its amplitude.
func recoil_weight() -> float:
	return lerpf(.42,1.,smoothstep(.09,.39,_released))

func ground_recoil() -> void:
	# The recoil solver plants each leg's centre. Wide feet can still tip
	# through the floor at the toes. Lift only the temporary hit pose.
	var lift:=0.
	for foot in _feet:
		var height:=foot.position.y+_model.position.y/_model.scale.y
		var down:=-foot.basis.transposed().y
		for p in _feet[foot]: lift=maxf(lift,down.dot(p)-height)
	if lift<=0.: return
	for foot in _feet: foot.position.y+=lift
	for joint in _upper: joint.position.y+=lift

func pose(delta:float,phase:float,speed:float,yaw:float,remaining:float,attack:Pattern) -> void:
	if _released<SETTLE:
		for joint in _upper: joint.transform=_upper[joint]
	if remaining>0.:
		# The player may already have dodged to the other side. Finish
		# facing the marked ground, even when the strike will miss.
		if _released>=0.: _heading=yaw
		_released=-remaining
		var aim:=attack.target-attack.origin
		if aim.x*aim.x+aim.z*aim.z>.001:
			_heading=rotate_toward(_heading,atan2(aim.x,aim.z),delta*8.)
	else:
		_released=0. if _released<0. else _released+delta
		if _released>.05: _heading=rotate_toward(_heading,yaw,delta*12.)
	var active:=_released<SETTLE
	var pace:=speed*smoothstep(0.,.095,_released) if active else speed
	_rig.pose(phase,pace,false)
	_model.rotation=Vector3(0,angle_difference(yaw,_heading) if active else 0.,0)
	_model.position.y=_clearance+.045*absf(sin(phase))*smoothstep(0.,1.6,pace)
	if not active: return
	var t:=1.-remaining/attack.windup
	var mix:=smoothstep(0.,.26,t)*(1.-smoothstep(.16,SETTLE,_released))
	var draw:=smoothstep(.02,.67,t)*(1.-smoothstep(.79,1.,t))
	var strike:=smoothstep(.79,1.,t)*(1.-smoothstep(.045,.29,_released))
	var rebound:=smoothstep(.065,.28,_released)*(1.-smoothstep(.28,SETTLE,_released))
	var side:=1. if attack.surge else -1.
	if attack.angry: draw*=1.09
	var lean:=0.
	match _kind:
		Fauna.ELDER:
			# Lift the rooted hands in sequence, then plant both at once.
			var lift:=draw+.21*rebound
			var lead:=side*.19*draw*(1.-smoothstep(.39,.72,t))
			var slam:=.057*strike-1.23*lift
			_left.rotation=Vector3(slam-lead,-side*.23*draw,-.14*draw)*mix
			_right.rotation=Vector3(slam+lead,side*.23*draw,.14*draw)*mix
			_rig.head.rotation=_rig.head.rotation.lerp(Vector3(-.22*lift+.18*strike,0,.05*lead),mix)
			lean=-.046*lift+.044*strike
		Fauna.NINE_TAILS:
			# The nine tails share a single fan pivot. Counterbalance its
			# sweep with the head and reverse the lead on alternate casts.
			var sweep:=side*(.39*draw-.34*strike+.18*rebound)
			var fan:=Vector3(-.16*draw+.39*strike+.06*rebound,sweep,.18*sweep)
			var nod:=Vector3(.24*draw-.29*strike+.08*rebound,.57*sweep,.24*sweep)
			_rig.tail.rotation=_rig.tail.rotation.lerp(fan,mix)
			_rig.head.rotation=_rig.head.rotation.lerp(nod,mix)
			lean=.081*draw-.061*strike
		Fauna.WYRM:
			# Raise the outer wing tips while drawing the neck back. The
			# downstroke follows the muzzle into the line of lava.
			var wing:=Vector3(.08*draw,-.19*draw+.14*strike,-.73*draw+.31*strike-.21*rebound)
			_rig.left.rotation=_rig.left.rotation.lerp(wing,mix)
			_rig.right.rotation=_rig.right.rotation.lerp(wing*Vector3(1,-1,-1),mix)
			_rig.head.rotation=_rig.head.rotation.lerp(Vector3(-.31*draw+.38*strike-.11*rebound,0,0),mix)
			_rig.tail.rotation=_rig.tail.rotation.lerp(Vector3(.07*draw+.17*strike,side*.26*draw,0),mix)
			lean=-.076*draw+.092*strike
	# Pitch the upper body around the hip line without tilting the soles.
	var pitch:=Basis(Vector3.RIGHT,lean*mix)
	var bend:=Transform3D(pitch,_hip-pitch*_hip)
	for joint in _upper: joint.transform=bend*joint.transform
