extends RefCounted

const Models := preload("res://engine/geometry/model_pipeline.gd")

# Shared six-pane garden light, measured from the ground ring in the Blender recipe.
const LANTERN_HEIGHT := 1.466
const LANTERN_CENTER := 1.10

## Places a shared, pre-baked mesh in the local coordinates of its game world.
static func place(parent: Node3D, asset: PackedScene, point: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	return Models.instantiate_scene(parent, asset, point, yaw, size)
