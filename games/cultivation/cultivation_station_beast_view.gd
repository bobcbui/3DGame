extends RefCounted

const RoadView := preload("res://games/cultivation/cultivation_road_view.gd")
const TAIL_RADII := [0.205, 0.176, 0.144, 0.106, 0.062]

const CRESTS := {
	"wolf": ["WolfMask", preload("res://games/cultivation/assets/models/crest_wolf.glb")],
	"crane": ["Neck", preload("res://games/cultivation/assets/models/crest_crane.glb")],
	"stag": ["Head", preload("res://games/cultivation/assets/models/crest_stag.glb")],
	"serpent": ["Neck", preload("res://games/cultivation/assets/models/crest_serpent.glb")]
}
static var _templates: Dictionary = {}
static func build(parent: Node3D, species: String, seed_text: String) -> Node3D:
	if species == "road_wolf":
		species = "wolf"
	if species not in ["wolf", "crane", "stag", "serpent"]:
		return null
	if not _templates.has(species):
		_templates[species] = load("res://games/cultivation/assets/models/%s.scn" % species)
	var scene: PackedScene = _templates[species]
	var animal := scene.instantiate() as Node3D
	var sample := float(posmod(seed_text.hash(), 997)) / 996.0
	animal.scale = Vector3.ONE * lerpf(0.92, 1.035, sample)
	parent.add_child(animal)
	attach_crest(animal, species, sample * TAU)
	return animal

static func attach_crest(animal: Node3D, species: String, phase := 0.0) -> void:
	animal.set_meta("species", species)
	animal.set_meta("stride_phase", phase)
	animal.set_meta("idle_phase", phase)
	animal.set_meta("gait", phase)
	var crest: Array = CRESTS[species]
	animal.get_node(crest[0]).add_child((crest[1] as PackedScene).instantiate())
	pose(animal, 0.0, 0.0)

static func pose(model: Node3D, delta: float, speed: float) -> void:
	if not is_instance_valid(model):
		return
	var species: String = model.get_meta("species")
	if species == "wolf":
		RoadView.pose_wolf(model, delta, speed)
		return
	var motion := clampf(speed, 0.0, 3.0)
	var stride_phase := fposmod(float(model.get_meta("stride_phase")) + delta * (3.4 + motion * 4.4), TAU)
	var idle_phase := fposmod(float(model.get_meta("idle_phase")) + delta * 2.05, TAU)
	model.set_meta("stride_phase", stride_phase)
	model.set_meta("idle_phase", idle_phase)
	var step := sin(stride_phase)
	var sway := sin(idle_phase)
	match species:
		"crane":
			var stride := step * minf(motion * 0.28, 0.61)
			_pivot(model, "LeftLeg").rotation.x = stride
			_pivot(model, "RightLeg").rotation.x = -stride
			_pivot(model, "Neck").rotation.x = sway * 0.063 + cos(stride_phase * 2.0) * motion * 0.018
			var flex := 0.035 + sway * 0.027 + absf(step) * motion * 0.052
			_pivot(model, "LeftWing").rotation.z = -flex
			_pivot(model, "RightWing").rotation.z = flex
		"stag":
			var stride := step * minf(motion * 0.27, 0.55)
			_pivot(model, "LeftFront").rotation.x = stride
			_pivot(model, "RightHind").rotation.x = stride
			_pivot(model, "RightFront").rotation.x = -stride
			_pivot(model, "LeftHind").rotation.x = -stride
			var head := _pivot(model, "Head")
			head.rotation.x = sin(idle_phase + 0.34) * 0.039 + cos(stride_phase * 2.0) * motion * 0.018
			head.rotation.y = sway * 0.08
			_pivot(model, "Tail").rotation.y = sin(idle_phase * 2.0) * 0.15
		"serpent":
			var neck := _pivot(model, "Neck")
			neck.rotation.y = sway * 0.15 + step * motion * 0.052
			neck.rotation.x = sin(idle_phase + 0.5) * 0.052
			var segment := _pivot(model, "Tail")
			for index in TAIL_RADII.size():
				segment.rotation.y = sin(idle_phase - float(index) * 0.84) * 0.17 + \
					sin(stride_phase - float(index) * 0.82) * motion * 0.087
				segment = segment.get_node_or_null("Next") as Node3D

static func _pivot(model: Node3D, path: NodePath) -> Node3D:
	return model.get_node(path) as Node3D
