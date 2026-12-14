extends MeshInstance3D
## Keep the mesh on world axes. Only the clock turns with the attacker, so
## turning toward a moving player never rotates a hillside underneath the ring.
const LIFT:=.16
const Patch:=preload("res://games/princess/estate_ground_patch.gd")

var _paint:=ShaderMaterial.new()
var _anchor:=Vector3.INF

func _init(shader:Shader) -> void:
	name="StrikeRadius"
	top_level=true
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader=shader
	_paint.set_shader_parameter("lift",LIFT)
	material_override=_paint
	hide()

func warn(at:Vector3,yaw:float,radius:float,normal:Vector3,vault:bool,progress:float) -> void:
	if not visible or at.distance_squared_to(_anchor)>.01:
		_anchor=at
		_paint.set_shader_parameter("radius",radius)
		_paint.set_shader_parameter("floor_normal",Vector3.UP if vault else normal)
		_paint.set_shader_parameter("clearance",.02 if vault else .20)
		mesh=_surface(at,radius,normal,vault)
		show()
	global_position=at+Vector3.UP*LIFT
	_paint.set_shader_parameter("facing",Vector2(sin(yaw),cos(yaw)))
	_paint.set_shader_parameter("progress",clampf(progress,0.,1.))

func _surface(at:Vector3,radius:float,normal:Vector3,vault:bool) -> Mesh:
	var space:=get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(at,at+Vector3.DOWN,1)
	var slope:=-Vector2(normal.x,normal.z)/maxf(.55,normal.y)
	if vault or not is_finite(Patch.surface_y(space,ray,at,.8,.8)):
		# Flat vaults and isolated actor previews need no grid.
		var plane:=PlaneMesh.new()
		plane.size=Vector2.ONE*radius*2.
		_paint.set_shader_parameter("slope",Vector2.ZERO if vault else slope)
		return plane
	_paint.set_shader_parameter("slope",Vector2.ZERO)
	var height:=func(spot:Vector2) -> float:
		var delta:=spot-Vector2(at.x,at.z)
		var span:=.55+delta.length()
		var y:=Patch.surface_y(space,ray,Vector3(spot.x,at.y,spot.y),span,span)
		return y if is_finite(y) else at.y+slope.dot(delta)
	return Patch.build(at,radius,height)
