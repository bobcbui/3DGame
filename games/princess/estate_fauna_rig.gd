extends RefCounted
## Mesh pivots are exported in metres with their joint at local zero.
## Cache them once, including on LAN echoes. No per-frame scene traversal.
var head: Node3D
var tail: Node3D
var left: Node3D
var right: Node3D
var stride_a: Array[Node3D] = []
var stride_b: Array[Node3D] = []

const MANTLES := {
	4: preload("res://games/princess/assets/fauna/mantle_stag.glb"),
	5: preload("res://games/princess/assets/fauna/mantle_wolf.glb"),
	8: preload("res://games/princess/assets/fauna/mantle_serpent.glb"),
	9: preload("res://games/princess/assets/fauna/mantle_crane.glb"),
}

static func attach_mantle(model: Node3D, kind: int) -> void:
	var pivot:=model.get_node("Neck") if kind==8 else model
	var mantle: Node3D=MANTLES[kind].instantiate()
	pivot.add_child(mantle)
	for part: MeshInstance3D in mantle.find_children("*","MeshInstance3D",true,false):
		_paint(part)

func _init(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		match part.name:
			"Head": head=part
			"Tail": tail=part
			"WingL": left=part
			"WingR": right=part
			"ForeL","HindR","ArmL": stride_a.append(part)
			"ForeR","HindL","ArmR": stride_b.append(part)
		_paint(part)

static func _paint(part: MeshInstance3D) -> void:
	# Some imported glTF surfaces keep COLOR_0 with the albedo flag off.
	for i in part.mesh.get_surface_count():
		var material := part.mesh.surface_get_material(i) as StandardMaterial3D
		if material:
			material.vertex_color_use_as_albedo=true
			material.vertex_color_is_srgb=false
			material.metallic_specular=.26 if material.resource_name=="Coat" else .49

func pose(phase: float, speed: float, casting: bool) -> void:
	var stride:=sin(phase)*minf(.39,speed*.094)
	for joint in stride_a: joint.rotation.x=stride
	for joint in stride_b: joint.rotation.x=-stride
	if left and right:
		left.rotation.z=sin(phase*.86)*.37+(.51 if casting else .0)
		right.rotation.z=-left.rotation.z
	if tail: tail.rotation.y=.19*sin(phase*.42)
	if head:
		head.rotation.x=.045*sin(phase*.51)-(.21 if casting else 0.0)
		head.rotation.y=.092*sin(phase*.27)
