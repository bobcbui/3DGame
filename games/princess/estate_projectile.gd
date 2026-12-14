extends RefCounted
## One shot, from gathering light to the last visible trace. Only the core
## samples the target. The wake replays positions that the core really visited.

const TRAIL_SECONDS:=.105
var _ribbon:MeshInstance3D
var _strip:ImmediateMesh
var _tint:Color
var point:Vector3
var _target:WeakRef
var _animated:=false
var _anchor:Vector3
var _core:MeshInstance3D
var _wake:MeshInstance3D
var _duration:float
var _lag:float
var _spin:bool
var _time:=0.
var _head:Vector3
var pierce_origin:=Vector3.INF
var _muzzle_y:=0.
var _frame:Basis
var _times:Array[float]=[]
var _points:Array[Vector3]=[]

func _init(end:Vector3,focus:Node3D) -> void:
	point=end
	if focus and focus.is_inside_tree():
		_target=weakref(focus)
		_animated=focus.has_method(&"impact_center")
		_anchor=end-_aim(focus)

func _aim(unit:Node3D) -> Vector3:
	return unit.call(&"impact_center") if _animated else unit.global_position

func sample(_weight:float) -> void:
	if not _target: return
	var unit:=_target.get_ref() as Node3D
	if unit and unit.is_inside_tree() and not unit.is_queued_for_deletion():
		point=_aim(unit)+_anchor
	else:
		# A despawn during windup or flight freezes the last valid aim.
		_target=null

func launch(core:MeshInstance3D,wake:MeshInstance3D,life:float,lag:float,arrow:bool,tint:Color) -> void:
	_core=core
	_wake=wake
	_duration=life
	_lag=lag
	_spin=not arrow
	_head=core.global_position
	_muzzle_y=_head.y
	_frame=_facing(point-_head,Vector3.UP)
	core.global_basis=_frame
	if wake:
		_points.append(_head)
		_times.append(0.)
		wake.global_basis=_frame
		_setup_ribbon(tint)
	var owner:=wake if wake else core
	# Keep the path alive through the last sample, even after the core fades.
	var path:=self
	var lifetime:=life+TRAIL_SECONDS if wake else life
	owner.create_tween().tween_method(func(age:float):path._advance(age),0.,lifetime,lifetime)

static func _facing(direction:Vector3,up:Vector3) -> Basis:
	var axis:=direction.normalized()
	if absf(axis.dot(up))>.999:
		up=Vector3.RIGHT if absf(axis.x)<.95 else Vector3.UP
	return Basis.looking_at(axis,up)

func _advance(age:float) -> void:
	var t:=minf(age,_duration)
	if t>_time:
		sample(t)
		# Spend the remaining flight time pursuing the updated aim. A turn
		# changes the next step, never the already travelled portion.
		var next:=_head.lerp(point,(t-_time)/(_duration-_time))
		if pierce_origin.is_finite():
			# Settle from the grip into a chest-high sweep across the lane.
			var height:=lerpf(pierce_origin.y,point.y,t/_duration)-.27
			next.y=lerpf(_muzzle_y,height,smoothstep(0.,minf(.06,_duration),t))
		if next.distance_squared_to(_head)>1e-10:
			_frame=_facing(next-_head,_frame.y)
		_head=next
		_time=t
		if is_instance_valid(_core):
			_core.global_position=_head
			_core.global_basis=_frame*Basis(Vector3.FORWARD,TAU*t/_duration) if _spin else _frame
		# Cap history even when rendering at uncapped frame rates.
		if _wake and (t-_times.back()>=1./480. or t>=_duration):
			_points.append(_head)
			_times.append(t)
	if not _wake or _points.size()<2: return
	var past:=clampf(age-_lag,0.,_duration)
	while _times.size()>2 and _times[1]<=age-TRAIL_SECONDS:
		_times.pop_front()
		_points.pop_front()
	_draw_ribbon(age)
	var i:=_times.size()-2
	while i>0 and _times[i]>past: i-=1
	_wake.global_position=_points[i].lerp(_points[i+1],inverse_lerp(_times[i],_times[i+1],past))
	var tangent:=_points[i+1]-_points[i]
	if tangent.length_squared()>1e-10:
		var basis:=_facing(tangent,_wake.global_basis.y.normalized())
		_wake.global_basis=basis.scaled_local(_wake.scale)

func _setup_ribbon(tint:Color) -> void:
	_tint=tint
	_ribbon=MeshInstance3D.new()
	_ribbon.name="FlightRibbon"
	_strip=ImmediateMesh.new()
	_ribbon.mesh=_strip
	_ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ribbon.top_level=true
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo=true
	_ribbon.material_override=paint
	_wake.add_child(_ribbon)
	_ribbon.global_position=_head

# A narrow bright spine and feathered margins keep the last tenth of a
# second legible against grass. Use the sampled path even on tight turns.
func _draw_ribbon(age:float) -> void:
	_strip.clear_surfaces()
	if age>=_duration+TRAIL_SECONDS: return
	var cam:=_ribbon.get_viewport().get_camera_3d()
	var eye:=cam.global_position if cam else _head+Vector3.BACK
	var origin:=_ribbon.global_position
	var axis:=_frame.x
	var prev:=Vector3.ZERO
	var edge:=Vector3.ZERO
	var light:=0.
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _points.size():
		var p:=_points[j]
		var tangent:=_points[mini(j+1,_points.size()-1)]-_points[maxi(j-1,0)]
		var side:=tangent.cross(eye-p)
		if side.length_squared()>.00001:
			axis=side.normalized() if side.dot(axis)>=0. else -side.normalized()
		var weight:=clampf(1.-(age-_times[j])/TRAIL_SECONDS,0.,1.)
		var w:=axis*(.115 if _spin else .085)*weight
		if j>0:
			for sign_x in [-1.,1.]:
				_vertex(prev,light)
				_vertex(p-origin,weight)
				_vertex(prev+edge*sign_x,0.)
				_vertex(prev+edge*sign_x,0.)
				_vertex(p-origin,weight)
				_vertex(p-origin+w*sign_x,0.)
		prev=p-origin
		edge=w
		light=weight
	_strip.surface_end()

func _vertex(p:Vector3,weight:float) -> void:
	var tint:=_tint.lerp(Color("fffbe1"),weight*.72)
	tint.a=sqrt(weight)*.96
	_strip.surface_set_color(tint)
	_strip.surface_add_vertex(p)
