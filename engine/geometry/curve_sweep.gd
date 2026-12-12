extends RefCounted
## Catmull-Rom centreline and transported elliptical sections shared by
## SDF sweep sampling and indexed meshes. Lengths are in local metres.

static func field(path: Array, radii_at: Callable, reference: Vector3, segments := 24) -> Dictionary:
	if path.size() < 2 or segments < 1 or not radii_at.is_valid(): return {}
	var spine := PackedVector3Array()
	var widths := PackedVector3Array()
	var depths := PackedVector3Array()
	var radii := PackedVector2Array()
	var bounds := AABB()
	var previous_width := Vector3.ZERO
	for i in segments + 1:
		var t := float(i) / segments
		var center := _curve(path, t)
		var tangent := (_curve(path, minf(1.0, t + 0.004)) - _curve(path, maxf(0.0, t - 0.004))).normalized()
		var outward := (center - reference).normalized()
		var width := tangent.cross(outward).normalized()
		if i > 0:
			width = (previous_width - tangent * previous_width.dot(tangent)).normalized()
		if tangent.is_zero_approx(): return {}
		if width.length_squared() < 0.5:
			var axis := Vector3.RIGHT if absf(tangent.x) < .9 else Vector3.UP
			width = (axis - tangent * axis.dot(tangent)).normalized()
		if i > 0 and width.dot(previous_width) < 0.0: width = -width
		previous_width = width
		var depth := width.cross(tangent).normalized()
		spine.append(center)
		widths.append(width)
		depths.append(depth)
		var radius: Vector2 = radii_at.call(t)
		if not radius.is_finite() or radius.x <= 0 or radius.y <= 0: return {}
		radii.append(radius)
		var extent := width.abs() * radius.x + depth.abs() * radius.y + tangent.abs() * minf(radius.x,radius.y)
		bounds = AABB(center - extent,extent * 2.0) if i == 0 else bounds.expand(center - extent).expand(center + extent)
	return {"op":"sweep", "spine":spine, "width_axes":widths, "depth_axes":depths, "radii":radii, "bounds":bounds.grow(0.005)}


static func _curve(points: Array, amount: float) -> Vector3:
	var scaled := amount * float(points.size() - 1)
	var i := mini(int(scaled), points.size() - 2)
	var t := scaled - float(i)
	var a: Vector3 = points[maxi(i - 1, 0)]
	var b: Vector3 = points[i]
	var c: Vector3 = points[i + 1]
	var d: Vector3 = points[mini(i + 2, points.size() - 1)]
	return 0.5 * (2.0 * b + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (-a + 3.0 * b - 3.0 * c + d) * t * t * t)
