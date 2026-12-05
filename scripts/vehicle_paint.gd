extends RefCounted

static func mount(parent: Node3D, scene: PackedScene, tint: Color, trim_shade: float) -> Node3D:
	var body := scene.instantiate() as Node3D
	parent.add_child(body)
	var paint := {}
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var original := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not original or original.resource_name not in ["BodyPaint", "BodyTrim"]:
				continue
			if not paint.has(original):
				var local := original.duplicate() as StandardMaterial3D
				local.albedo_color = tint if original.resource_name == "BodyPaint" else tint.darkened(trim_shade)
				paint[original] = local
			part.set_surface_override_material(i, paint[original])
	return body
