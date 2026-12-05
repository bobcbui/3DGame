extends Node3D
const Room := preload("res://games/cultivation/cultivation_market_room.gd")
var phase:=0.0

static func mount(parent: Node3D,at: Vector3) -> Node3D:
	var root=new()
	root.set_process(false)
	parent.add_child(root)
	root.position=at
	var ring:=TorusMesh.new()
	ring.inner_radius=.19
	ring.outer_radius=.26
	ring.rings=24
	ring.ring_segments=8
	var eye:=MeshInstance3D.new()
	eye.mesh=ring
	eye.rotation.x=PI*.5
	eye.material_override=Room.material("566c43")
	root.add_child(eye)
	for i in 4:
		Room.Road._rod(root,Vector3(-.11+i*.06,.18,-.05),Vector3(-.08+i*.06,.23,.065),.036,Room.material("9ac76e"))
	for i in 2:
		Room.Road._rod(root,Vector3(i*.08,-.18,0),Vector3(i*.14-.05,-.56,.06),.036,Room.material("76a95a"))
	return root

func target(lit: bool) -> void:
	set_process(lit)
	if not lit: rotation.z=0

func _process(delta: float) -> void:
	phase+=delta*7
	rotation.z=.18*sin(phase)
