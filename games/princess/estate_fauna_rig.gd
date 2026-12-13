extends RefCounted
## Mesh pivots are exported in metres with their joint at local zero.
## Cache them once, including on LAN echoes. No per-frame scene traversal.
var head: Node3D
var tail: Node3D
var left: Node3D
var right: Node3D
var stride_a: Array[Node3D] = []
var stride_b: Array[Node3D] = []

const SURFACE := preload("res://games/princess/assets/fauna/wild_surface.gdshader")
enum Finish { FUR, SHELL, SCALES, PLUMAGE, BARK, HORN, EYE, CRYSTAL, HIDE }
const DETAILS := {"Eye": Finish.EYE, "Horn": Finish.HORN, "Runes": Finish.CRYSTAL}
static var _finishes := {}

static func _coat(kind: int) -> int:
	match kind:
		12,13,19,21,24,27,35,36,38,39: return Finish.SHELL
		20,25,26,43,45,47: return Finish.SCALES
		22,29,44: return Finish.PLUMAGE
		42: return Finish.BARK
		15,18,31,34: return Finish.HIDE
		_: return Finish.FUR

static func _finish(index: int) -> ShaderMaterial:
	if not _finishes.has(index):
		var surface := ShaderMaterial.new()
		surface.shader = SURFACE
		surface.set_shader_parameter("finish", index)
		_finishes[index] = surface
	return _finishes[index]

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

func _init(model: Node3D, kind: int) -> void:
	var coat := _coat(kind)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		match part.name:
			"Head": head=part
			"Tail": tail=part
			"WingL": left=part
			"WingR": right=part
			"ForeL","HindR","ArmL": stride_a.append(part)
			"ForeR","HindL","ArmR": stride_b.append(part)
		_paint(part, coat)

static func _paint(part: MeshInstance3D, coat := -1) -> void:
	# Some imported glTF surfaces keep COLOR_0 with the albedo flag off.
	for i in part.mesh.get_surface_count():
		var material := part.mesh.surface_get_material(i) as StandardMaterial3D
		if material:
			material.vertex_color_use_as_albedo=true
			material.vertex_color_is_srgb=false
			var index: int = DETAILS.get(material.resource_name, coat)
			if index >= 0:
				part.set_surface_override_material(i, _finish(index))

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
