extends MeshInstance3D
## A single world-space ribbon sampled from the animated hand. The two
## rails follow the bright bevels on the estate's original ceremonial blade.
const Motion:=preload("res://scripts/character_motion.gd")
const Paint := preload("res://games/princess/assets/estate_blade_trail.gdshader")
const TIP := 1.09
const BEGIN := .22
const END := .85
var _strip := ImmediateMesh.new()
var _paint := ShaderMaterial.new()
var _actor:MorphAvatar
var _weapon:Node3D
var _action:String
var _age:=0.
var _last:=-1.
var _fade:=.21
var _recording:=true
var _samples:Array[Transform3D]=[]
var _times:PackedFloat32Array
var _phases:PackedFloat32Array

static func begin(game,actor:MorphAvatar,weapon:Node3D,action:String,tint:Color) -> void:
	var trail:=new()
	trail.name="BladeTrail"
	trail._actor=actor
	trail._weapon=weapon
	trail._action=action
	trail.mesh=trail._strip
	if action in ["heavy","finishing_slash"]: trail._fade=.27
	trail._paint.shader=Paint
	trail._paint.set_shader_parameter("life",trail._fade)
	trail._paint.set_shader_parameter("tint",tint)
	trail.material_override=trail._paint
	trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.process_physics_priority=1
	var parent:Node=game.dungeons.arena if game.dungeons.active() else game.player.get_parent()
	parent.add_child(trail)
	trail.top_level=true
	trail.global_transform=Transform3D(Basis.IDENTITY,actor.global_position)

func _physics_process(delta:float) -> void:
	_age+=delta
	if _recording:
		_recording=_sample()
	if _age>1. or (not _recording and (_times.is_empty() or _age>=_times[-1]+_fade)):
		queue_free()
		return
	_paint.set_shader_parameter("age",_age)

func _sample() -> bool:
	if not is_instance_valid(_actor) or not is_instance_valid(_weapon) or not _weapon.is_visible_in_tree(): return false
	var motion:Motion=_actor.motion
	var action:=motion.combat
	var phase:=action.progress()
	if action.kind!=_action or phase<_last or phase>END: return false
	if phase==_last: return true
	_last=phase
	if phase<BEGIN: return true
	# BoneAttachment3D can still contain last frame's pose during physics.
	var rig:=_actor.skeleton
	var hand:=rig.get_bone_global_pose(motion.limbs[1].hand)
	var pose:=rig.global_transform*hand*_weapon.transform
	pose.origin-=global_position
	if not _samples.is_empty() and _samples[-1].origin.distance_squared_to(pose.origin)>1.45: return false
	_samples.append(pose)
	_times.append(_age)
	_phases.append(phase)
	if _samples.size()>=2: _draw_strip()
	return true

func _rail(pose:Transform3D,stamp:float,phase:float) -> void:
	var amount:=sin(PI*clampf((phase-BEGIN)/(END-BEGIN),0.,1.))
	var width:=(.64 if _action=="finishing_slash" else .48)*(.26+.74*amount)
	_strip.surface_set_uv(Vector2(stamp,0.))
	_strip.surface_add_vertex(pose*Vector3.UP*(TIP+.026))
	_strip.surface_set_uv(Vector2(stamp,1.))
	_strip.surface_add_vertex(pose*Vector3.UP*(TIP-width))

func _draw_strip() -> void:
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_rail(_samples[0],_times[0],_phases[0])
	for i in range(1,_samples.size()):
		var a:=_samples[i-1]
		var b:=_samples[i]
		# Interpolate rotation, not tip positions, so fast changes of angle
		# keep their radius even with relatively few physics samples.
		var steps:=clampi(ceili(a.basis.y.angle_to(b.basis.y)/.16),1,6)
		for j in range(1,steps+1):
			var t:=float(j)/steps
			_rail(a.interpolate_with(b,t),lerpf(_times[i-1],_times[i],t),lerpf(_phases[i-1],_phases[i],t))
	_strip.surface_end()
