extends "res://games/princess/estate_animated_cast.gd"
const Turtle:=preload("res://games/princess/estate_pond_turtle_pose.gd")
const Wave:=preload("res://games/princess/estate_pond_wave.gd")
const Tide:=preload("res://games/princess/assets/estate_turtle_tide.gdshader")
var current:MeshInstance3D

func _init(visual:Node3D) -> void:
	pose=Turtle.new(visual)
	_serial_key="tides"

func _area_shader() -> Shader:
	return Tide

func motion(actor,desired:Vector3) -> Vector3:
	var movement:=super.motion(actor,desired)
	return movement*smoothstep(.095,.30,RECOVERY-actor.recovery)

func _in_flight(progress:float) -> void:
	if not current:
		current=Wave.gather()
		add_child(current)
	current.global_position=pose.crest()
	current.material_override.set_shader_parameter("age",progress-1.)

func _contact() -> Node3D:
	return Wave.play(self,impacts[0],_vault)
