extends "res://games/princess/estate_animated_cast.gd"
## Spore casts share one projectile anchor, terrain sample and hit clock.
## Only the launch pose, geometry and colours belong to the species.
const Bloom:=preload("res://games/princess/estate_spore_bloom.gd")
var opening:float
var flight:Shader
var spray:=Bloom.Powder
var seed:MeshInstance3D
var _released:=false
var _soil:Vector3

func _flight_mesh() -> ArrayMesh:
	return null

func _source() -> Vector3:
	return pose.source()

func cast(from:Vector3,aim:Vector3,rage:bool,alternate:bool,vault:bool) -> void:
	super.cast(from,aim,rage,alternate,vault)
	_soil=aim
	_soil.y=from.y if vault else Geo.floor_at(Vector2(aim.x,aim.z))
	_released=false
	if seed: seed.hide()

func _in_flight(progress:float) -> void:
	if not seed:
		var camera:=get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_squared_to(_soil)>45.*45.: return
		seed=MeshInstance3D.new()
		seed.name="StarSeed"
		seed.mesh=_flight_mesh()
		seed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint:=ShaderMaterial.new()
		paint.shader=flight
		paint.render_priority=14
		seed.material_override=paint
		add_child(seed)
	if not _released:
		seed.global_position=_soil
		var start:Vector3=_source()-_soil
		seed.custom_aabb=AABB(Vector3.ZERO,Vector3.ZERO).expand(start).grow(2.6)
		seed.material_override.set_shader_parameter("launch",start)
		_released=progress>=opening
		seed.show()
	seed.material_override.set_shader_parameter("travel",(progress-opening)/(1.-opening))

func _contact() -> Node3D:
	return Bloom.play(self,_soil,impacts[0].z,_vault,spray)
