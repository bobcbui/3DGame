extends RefCounted

## Places a shared, pre-baked mesh in the local coordinates of its game world.
static func place(parent: Node3D, asset: PackedScene, point: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	var model := asset.instantiate() as Node3D
	model.position = point
	model.rotation.y = yaw
	model.scale = Vector3.ONE * size
	parent.add_child(model)
	return model

