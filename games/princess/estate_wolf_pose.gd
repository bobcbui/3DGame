extends RefCounted
## Both RoadWolf coats use the same four leg pivots and sole coordinates.
## Keep paw targets in the previous body frame, not absolute map positions.
const PAD:=Vector3(0,-.768,.075)
const RECOVERY:=.29
const DETAIL_RANGE:=18.
var _neck:Node3D
var _rest:Basis
var _brush:Node3D
var _legs:Array[Node3D]=[]
var _home:Array[Vector3]=[]
var _paw:Array[Vector3]=[]
var _start:Array[Vector3]=[]
var _last:=Transform3D.IDENTITY
var _size:=1.
var _stride:=0.
var _breath:=0.
var _motion:=0.
var _turn:=0.
var _bite:=2.
var _settle:=0.
var _ready:=false
var _launch:=false
var _lift:=PackedFloat32Array([0.,0.,0.,0.])
var _ground:Footing

func _init(model:Node3D) -> void:
	_neck=model.get_node("WolfMask")
	_rest=_neck.basis
	_brush=model.get_node("Tail")
	_size=model.scale.y
	for tag in ["LFront","RHind","RFront","LHind"]:
		var leg:=model.get_node(tag) as Node3D
		_legs.append(leg)
		_home.append(Vector3(leg.position.x,0,leg.position.z+PAD.z))
	reset()

func reset() -> void:
	_ground=null
	_ready=false
	_paw.assign(_home)
	_start.assign(_home)
	_stride=0.
	_motion=0.
	_turn=0.
	_bite=2.
	_settle=0.
	_launch=false

# Stationary preview: advance an imaginary floor under the mesh.
func step(model:Node3D,delta:float,windup_left:float,speed:float) -> void:
	var frame:=Transform3D.IDENTITY
	if _ready: frame.origin.z=_last.origin.z+delta*speed
	follow(model,delta,windup_left,frame,Vector3.UP)

func follow(model:Node3D,delta:float,windup_left:float,frame:Transform3D,normal:Vector3,
		viewer:=Vector3.INF,ignore:=RID()) -> void:
	var fresh:=not _ready or frame.origin.distance_squared_to(_last.origin)>1.44
	if fresh: reset()
	var dt:=maxf(.001,delta)
	var up:=normal if normal.y>.74 else Vector3.UP
	var distance_sq:=frame.origin.distance_squared_to(viewer)
	if distance_sq>=DETAIL_RANGE*DETAIL_RANGE: _ground=null
	if not fresh:
		var slope:=_ground.support if _ground else up
		up=_last.basis.y.slerp(slope,1.-exp(-dt*24.)).normalized()
	if not _ground and distance_sq<DETAIL_RANGE*DETAIL_RANGE:
		_ground=Footing.new(ignore)
	var tilt:=Basis(Quaternion(Vector3.UP,frame.basis.transposed()*up))
	frame.basis=frame.basis*tilt
	if fresh:
		_last=frame
		_ready=true
	var inv:=frame.basis.transposed()
	var pull:=Transform3D(inv*_last.basis,inv*(_last.origin-frame.origin)/_size)
	_last=frame
	# An outside paw travels farther than the shoulders when cornering.
	# Even a turn in place must advance the diagonal support cycle.
	var distance:=0.
	for home in _home:
		var shift:=home-pull*home
		distance=maxf(distance,shift.x*shift.x+shift.z*shift.z)
	distance=sqrt(distance)
	var pace:=distance/dt
	var run:=smoothstep(.25,3.8,pace)
	var turning:=clampf(-atan2(pull.basis.z.x,pull.basis.z.z)/(dt*5.),-1.,1.)
	_turn=lerpf(_turn,turning,1.-exp(-dt*14.))
	_motion=lerpf(_motion,smoothstep(0.,.55,pace),1.-exp(-dt*18.))
	_breath=fposmod(_breath+dt*2.3,TAU)
	if windup_left>0.: _bite=1.-windup_left
	elif _bite<1.: _bite=1.
	else: _bite=minf(2.,_bite+dt/RECOVERY)
	var coil:=smoothstep(0.,.62,_bite)*(1.-smoothstep(.64,1.,_bite))
	var snap:=smoothstep(.68,1.,_bite)*(1.-smoothstep(1.,2.,_bite))
	var reach:=lerpf(.104,.228,run)
	# Start with a half step: the first supporting paw begins under its
	# shoulder, not a full stride ahead of it.
	if _settle<=0. and pace>.025:
		_stride=.25
		_launch=true
		_start.assign(_home)
	var old:=_stride
	if pace>.025: _settle=.26
	else: _settle=maxf(0.,_settle-dt)
	if _settle>0.:
		var advance:=maxf(dt*1.85,distance/(4.*reach)) if pace>.025 else dt/.25
		_stride=fposmod(_stride+minf(advance,.49),1.)
	var roll:=sin(_stride*TAU*2.)*_motion
	var rise:=-.057*coil-.018*snap+.012*roll+.006*sin(_breath)*(1.-_motion)
	var drive:=-.105*coil+.226*snap
	var spine:=Basis.from_euler(Vector3(.04*coil+.045*snap+.017*roll,0,-.093*_turn))
	var shift:=Vector3(0,rise,drive)
	_place_paws(pull,old,dt,pace,reach,run,distance)
	# On a slope the capsule's bottom plane clears the tangent by r(1-cos).
	var gap:=.34*(1.-up.y)
	if _ground:
		var tangent:=frame.translated(-up*gap*_size)
		_ground.sample(model.get_world_3d().direct_space_state,tangent,_paw,_lift,_size,dt,
			sqrt(distance_sq),normal if normal.y>.74 else Vector3.UP)
		shift+=inv.y*_ground.height
	model.basis=(tilt*spine).scaled_local(Vector3.ONE*_size)
	model.position=tilt*(shift-Vector3.UP*gap)*_size
	_neck.basis=Basis.from_euler(Vector3(.16*coil+.087*snap+.032*roll+.017*sin(_breath),
		.22*_turn+.068*sin(.7*_breath)*(1.-_motion)*(1.-coil-snap),.045*_turn+.02*sin(_breath)))*_rest
	_brush.rotation=Vector3(.16*_motion-.26*coil+.22*snap,
		.14*sin(1.5*_breath)+.21*_motion*sin(_stride*TAU)+.34*_turn,0.)
	_solve_legs(inv,shift,spine)

func _place_paws(pull:Transform3D,old:float,dt:float,pace:float,reach:float,run:float,distance:float) -> void:
	for i in 4:
		var phase:=fposmod(_stride*2.+(i>>1),2.)
		var prior:=fposmod(old*2.+(i>>1),2.)
		var home:=_home[i]
		var point:=pull*_paw[i]
		var hoist:=_motion
		if _settle<=0.:
			point=home
		elif phase>=1. or prior>=1.:
			# Keep the support pair fixed. Swing the free pair from its
			# last anchor to the projected landing point, easing both ends.
			var p:=phase-1. if phase>=1. else phase+1.
			_start[i]=point if prior<1. else pull*_start[i]
			var delta_paw:=home-pull*home
			var lead:=delta_paw*minf(reach/maxf(distance,.0001),.135/dt) if pace>.025 else Vector3.ZERO
			var landing:=home+lead*(3.-2.*p)
			# Finish gathering a trailing paw after a sudden brake, even if
			# the shoulders are already still for a bite.
			hoist=maxf(hoist,smoothstep(.015,.14,_start[i].distance_to(landing)))
			if _launch and i>=2: p=2.*p-1.
			var path:=_start[i].lerp(landing,smoothstep(0.,1.,p))
			# A sudden stop or turn cannot retarget a paw already touching down.
			var travel:=dt*13.5/_size*smoothstep(0.,.29,2.-prior)
			point=point.move_toward(path,travel)
		point.y=0.
		point=home+(point-home).limit_length(.38)
		_paw[i]=point
		_lift[i]=(.055+.044*run)*hoist*maxf(0.,-sin(phase*PI))
	if _stride>=.5: _launch=false

func _solve_legs(inv:Basis,shift:Vector3,spine:Basis) -> void:
	for i in 4:
		var point:=_paw[i]
		var surface:=Vector3.UP
		if _ground:
			point+=inv.y*_ground.offsets[i]
			surface=inv*_ground.normals[i]
		# Roll from the rounded rear pad onto the two forward toes. Their
		# lowest points move down as the planted leg tilts back or sideways.
		var offset:=point-shift-spine*_legs[i].position
		var lean:=Vector2(offset.x,offset.z-PAD.z)/offset.length()+Vector2(surface.x,surface.z)
		var toe:=.037*absf(lean.x)-.037*lean.y+.056*lean.length_squared()
		var heel:=.093*lean.y*lean.y+.074*lean.x*lean.x
		point.y+=clampf(maxf(toe,heel)+.001,.012,.055)+_lift[i]
		var target:=spine.transposed()*(point-shift)-_legs[i].position
		var length:=sqrt(maxf(.01,target.length_squared()-PAD.z*PAD.z))
		var axis:=Vector3(0,-length,PAD.z)
		var swing:=Basis(Quaternion(axis.normalized(),target.normalized()))
		_legs[i].basis=swing.scaled_local(Vector3(1.11,clampf(length,.50,.85)/-PAD.y,1.))

class Footing:
	# Retain the tangent of each landing. A planted paw is nearly stationary
	# in world space, so it usually needs no more rays before the next swing.
	var _ray:=PhysicsRayQueryParameters3D.new()
	var _contact:Array[Vector3]=[Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF]
	var _normal:Array[Vector3]=[Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP]
	var _points:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO]
	var _planted:Array[bool]=[false,false,false,false]
	var support:=Vector3.UP
	var normals:Array[Vector3]=[Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP]
	var offsets:=PackedFloat32Array([0.,0.,0.,0.])
	var height:=0.
	var queries:=0

	func _init(ignore:RID) -> void:
		_ray.collision_mask=1
		if ignore.is_valid(): _ray.exclude=[ignore]

	func sample(space:PhysicsDirectSpaceState3D,frame:Transform3D,paws:Array[Vector3],lift:PackedFloat32Array,
			size:float,dt:float,distance:float,base:Vector3) -> void:
		var detail:=1.-smoothstep(13.,DETAIL_RANGE,distance)
		var reuse:=lerpf(.035,.44,smoothstep(9.,DETAIL_RANGE,distance))
		var mean:=Vector3.ZERO
		var rise:=0.
		queries=0
		for i in 4:
			var point:=frame*(paws[i]*size)
			var travel:Vector3=point-_contact[i]
			# A contact from just before landing may be across the seam.
			var landing:=not _planted[i] and lift[i]<=.001 and distance<12.
			_planted[i]=lift[i]<=.001
			if landing or travel.x*travel.x+travel.z*travel.z>reuse*reuse:
				_ray.from=point+Vector3.UP*.48
				_ray.to=point-Vector3.UP*.48
				var hit:=space.intersect_ray(_ray)
				queries+=1
				if not hit.is_empty() and hit.normal.y>.72 and hit.collider is StaticBody3D:
					_contact[i]=hit.position
					_normal[i]=hit.normal
				else:
					_contact[i]=point
					_normal[i]=frame.basis.y
			var n:Vector3=_normal[i]
			var dy:=clampf(n.dot(_contact[i]-point)/n.y/size,-.32,.32)*detail
			_points[i]=point+Vector3.UP*dy*size
			normals[i]=frame.basis.y.lerp(n,detail).normalized()
			offsets[i]=dy
			mean+=n
			rise+=dy
		if mean.length_squared()<15.98: _clear_crease(size,detail)
		# Fit the shoulders and hips to the chord across the ridge. On a
		# tight turn, prefer the four normals if the support polygon narrows.
		var along:Vector3=_points[0]+_points[3]-_points[1]-_points[2]
		var across:Vector3=_points[2]+_points[1]-_points[0]-_points[3]
		var chord:=along.cross(across)
		mean=mean.normalized()
		if chord.y>.15*size*size and chord.normalized().y>.75:
			mean=mean.lerp(chord.normalized(),.72).normalized()
		support=base.lerp(mean,detail).normalized()
		height=lerpf(height,clampf(rise*.25,-.14,.14),1.-exp(-dt*30.))

	func _clear_crease(size:float,detail:float) -> void:
		# At the bottom of a V the pad and toes can be on different faces.
		# Check adjacent contact planes across the toe radius without extra rays.
		for i in 4:
			var lip:=0.
			for j in 4:
				var span:=(_points[j]-_points[i])/size
				if _normal[i].dot(span)<.002: continue
				var edge:=_normal[j].dot(span)
				if edge>.005 or edge<-.055: continue
				lip=maxf(lip,.067*_normal[i].distance_to(_normal[j])+edge)
			offsets[i]+=minf(.024,lip)*detail
