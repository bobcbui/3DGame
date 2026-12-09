extends Node3D
## A doorway with physical leaves on their hinges. The leaves swing away from the caller.

const SWING := deg_to_rad(98.0)
const SWING_SECONDS := .68

var opened := false
var _leaves: Array[AnimatableBody3D] = []
var _handedness: Array[float] = []

func add_leaf(model: PackedScene, hinge: Vector3, angle: float, extent: Vector3, handedness: float) -> void:
	var leaf := AnimatableBody3D.new()
	leaf.position = hinge
	leaf.rotation.y = angle
	leaf.add_child(model.instantiate())
	var shape := BoxShape3D.new()
	shape.size = extent
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(extent.x, extent.y, 0.0) * .5
	leaf.add_child(collider)
	add_child(leaf)
	_leaves.append(leaf)
	_handedness.append(handedness)

func push_open(direction: float) -> void:
	if opened:
		return
	opened = true
	var swing := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in _leaves.size():
		var leaf := _leaves[i]
		var goal := leaf.rotation.y + SWING * direction * _handedness[i]
		swing.tween_property(leaf, "rotation:y", goal, SWING_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
