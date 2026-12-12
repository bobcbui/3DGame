extends RefCounted
## Compile analytic recipes into the bounded Zig sampler. Mesh data is output,
## never an input. Unsupported world recipes retain the reference GDScript path.

const Terrain := preload("res://engine/geometry/terrain_field.gd")
const Zig := preload("res://engine/native/zig_kernel.gd")
const OPS := {"sphere":0, "ellipsoid":1, "segment":2, "box":3, "rounded_box":3,
	"torus":4, "plane":5, "loft":6, "union":7, "smooth_union":8,
	"difference":9, "intersection":10, "sweep":11, "cylinder":12, "eye_lens":13, "heightfield":14}

static func available() -> bool:
	return Zig.supports(&"sdf_surface")

static func generate(field: Dictionary, bounds: AABB, step: float) -> Array:
	if not available(): return []
	var nodes := PackedInt32Array()
	var parameters := PackedFloat32Array()
	if not _compile(field, nodes, parameters): return []
	return ClassDB.class_call_static(Zig.KERNEL, &"sdf_surface", nodes, parameters,
		PackedFloat32Array([bounds.position.x, bounds.position.y, bounds.position.z, bounds.size.x, bounds.size.y, bounds.size.z, step]))

static func _compile(field: Dictionary, nodes: PackedInt32Array, parameters: PackedFloat32Array) -> bool:
	var op := str(field.get("op", "sphere"))
	if not OPS.has(op): return false
	var index := nodes.size()
	nodes.append_array(PackedInt32Array([OPS[op], parameters.size(), 0]))
	var inverse := Basis(Vector3.BACK, -float(field.get("rotation_z", 0.0))) * Basis(Vector3.RIGHT, -float(field.get("rotation_x", 0.0))) * Basis(Vector3.UP, -float(field.get("rotation_y", 0.0)))
	var size: Vector3 = field.get("scale", Vector3.ONE)
	inverse = Basis.from_scale(Vector3(1.0 / maxf(absf(size.x), 0.0001), 1.0 / maxf(absf(size.y), 0.0001), 1.0 / maxf(absf(size.z), 0.0001))) * inverse
	var offset: Vector3 = -(inverse * Vector3(field.get("offset", Vector3.ZERO)))
	parameters.append_array(PackedFloat32Array([inverse.x.x, inverse.y.x, inverse.z.x, offset.x,
		inverse.x.y, inverse.y.y, inverse.z.y, offset.y, inverse.x.z, inverse.y.z, inverse.z.z, offset.z]))
	match op:
		"sphere": parameters.append(float(field.get("radius", 0.5)))
		"ellipsoid": _vector(parameters, field.get("radii", Vector3.ONE))
		"heightfield":
			if not Terrain.valid(field): return false
			parameters.append_array(PackedFloat32Array([field.grid_size.x, field.grid_size.y, field.spacing]))
			parameters.append_array(field.samples)
		"eye_lens":
			_vector(parameters,field.radii)
			parameters.append(float(field.get("lower_ratio",0.66)))
		"segment":
			_vector(parameters, field.start)
			_vector(parameters, field.end)
			parameters.append_array(PackedFloat32Array([field.radius, field.get("tip_radius", field.radius)]))
		"box", "rounded_box":
			_vector(parameters, field.get("size", Vector3.ONE))
			parameters.append(float(field.get("rounding", 0.0)) if op == "rounded_box" else 0.0)
		"torus": parameters.append_array(PackedFloat32Array([field.get("major_radius", 0.5), field.get("minor_radius", 0.05)]))
		"plane":
			_vector(parameters, Vector3(field.get("normal", Vector3.UP)).normalized())
			parameters.append(float(field.get("height", 0.0)))
		"loft":
			var sections: Array = field.sections
			parameters.append_array(PackedFloat32Array([sections.size(), field.get("fold_strength", 0.0)]))
			for section: Vector4 in sections:
				parameters.append_array(PackedFloat32Array([section.x, section.y, section.z, section.w]))
		"sweep":
			parameters.append(field.spine.size())
			for i in field.spine.size():
				_vector(parameters, field.spine[i])
				_vector(parameters, field.width_axes[i])
				_vector(parameters, field.depth_axes[i])
				parameters.append_array(PackedFloat32Array([field.radii[i].x, field.radii[i].y]))
		"cylinder": parameters.append_array(PackedFloat32Array([field.get("radius", 0.5), field.get("half_height", 0.5)]))
		_:
			parameters.append(float(field.get("smoothness", 0.2)))
			for child: Dictionary in field.get("children", []):
				if not _compile(child, nodes, parameters): return false
	nodes[index + 2] = nodes.size() / 3
	return true

static func _vector(target: PackedFloat32Array, value: Vector3) -> void:
	target.append_array(PackedFloat32Array([value.x, value.y, value.z]))
