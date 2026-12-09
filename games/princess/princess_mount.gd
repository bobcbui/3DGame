extends Node3D

const HORSE := preload("res://games/princess/assets/royal_horse.glb")
var body: Node3D
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var tiger_cloth:=false
var cloth_part: MeshInstance3D
var cloth_surface:=-1
var reins: MeshInstance3D
var seat: Node3D
var tail: Node3D
var beat := 0.0
var ears:Array[Node3D]=[]

func _ready() -> void:
	body = HORSE.instantiate()
	add_child(body)
	for joint in ["ForeL","ForeR","HindL","HindR"]:
		legs.append(body.find_child(joint,true,false) as Node3D)
		knees.append(body.find_child(joint+"Joint",true,false) as Node3D)
	for part: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var material:=part.mesh.surface_get_material(i)
			if material and material.resource_name=="Burgundy weave":
				cloth_part=part
				cloth_surface=i
	reins = body.find_child("Reins",true,false) as MeshInstance3D
	seat = body.find_child("SaddleSeat",true,false)
	tail = body.find_child("Tail",true,false) as Node3D
	for joint in ["EarL","EarR"]:
		var ear:=body.find_child(joint,true,false) as Node3D
		if ear: ears.append(ear)

func follow_rider(point: Vector3, heading: float, speed: float, delta: float) -> float:
	global_position = point
	rotation.y = heading
	var moving := smoothstep(.10,2.0,speed)
	var gallop := smoothstep(4.9,10.0,speed)
	beat += delta * (3.7 + speed*.97)
	var bob := (-.012 + cos(2.0*beat)*.012 + gallop*(.026*cos(beat)-.012)) * moving
	body.position.y = bob
	for i in legs.size():
		var shift: float = [0.0,PI,.86+PI,.86][i]
		var run_shift: float = [0.44,0.0,3.46,2.90][i]
		var phase := beat + shift + angle_difference(shift,run_shift)*gallop
		legs[i].rotation.x = sin(phase) * moving * (.29 + .29*gallop)
		var folding := smoothstep(-.12, .91, -cos(phase)) * moving
		knees[i].rotation.x = folding * (.42 + .46*gallop) * (1.0 if i < 2 else -.74)
	tail.rotation.x = sin(beat+.8)*(.045+.14*gallop)*moving
	tail.rotation.y = .12*sin(beat*.50)
	return bob

func set_tiger_cloth(enabled: bool) -> void:
	if enabled==tiger_cloth or cloth_surface<0: return
	tiger_cloth=enabled
	var material: ShaderMaterial
	if enabled:
		material=ShaderMaterial.new()
		material.shader=preload("res://games/princess/assets/white_crag_cloth.gdshader")
	cloth_part.set_surface_override_material(cloth_surface,material)

func saddle_height() -> float:
	return seat.position.y

func seat_rider(avatar: MorphAvatar, stride: float) -> void:
	if reins.get_blend_shape_value(0)<1.0: reins.set_blend_shape_value(0,1.0)
	var hip_rest := avatar.skeleton.to_global(avatar.motion.rest_hips)
	avatar.global_position += seat.global_position + Vector3.UP*.10 - hip_rest
	avatar.motion.pose_rider(stride,body.global_transform)

func ears_toward(target: Vector3,delta: float) -> void:
	var offset:=to_local(target)
	var angle:=clampf(atan2(offset.x,offset.z),-.98,.98)
	for ear in ears:
		ear.rotation.y=lerp_angle(ear.rotation.y,angle,1.0-exp(-delta*7))
		ear.rotation.z=lerp_angle(ear.rotation.z,-angle*.38,1.0-exp(-delta*7))

func relax_ears(delta: float) -> void:
	for ear in ears:
		ear.rotation=ear.rotation.lerp(Vector3.ZERO,1.0-exp(-delta*5))

func idle(delta: float) -> void:
	if reins.get_blend_shape_value(0)>0.0: reins.set_blend_shape_value(0,0.0)
	follow_rider(global_position,rotation.y,0.0,delta)
