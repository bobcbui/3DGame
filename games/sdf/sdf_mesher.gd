extends RefCounted
## Bounded SDF extraction for island scenery and procedural character parts.

const Native := preload("res://games/sdf/sdf_native_mesher.gd")

const CUBE_CORNERS := [
	Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(0, 1, 0),
	Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(0, 1, 1),
]
const TETRAHEDRA := [
	[0, 5, 1, 6], [0, 1, 2, 6], [0, 2, 3, 6],
	[0, 3, 7, 6], [0, 7, 4, 6], [0, 4, 5, 6],
]

static func distance(field: Dictionary, point: Vector3) -> float:
	var local := point - Vector3(field.get("offset", Vector3.ZERO))
	local = local.rotated(Vector3.UP, -float(field.get("rotation_y", 0.0)))
	local = local.rotated(Vector3.RIGHT, -float(field.get("rotation_x", 0.0)))
	local = local.rotated(Vector3.BACK, -float(field.get("rotation_z", 0.0)))
	var scale: Vector3 = field.get("scale", Vector3.ONE)
	local = Vector3(local.x / maxf(absf(scale.x), 0.0001),
		local.y / maxf(absf(scale.y), 0.0001), local.z / maxf(absf(scale.z), 0.0001))
	match str(field.get("op", "sphere")):
		"eye_lens":
			var radii: Vector3 = field.radii
			var edge := eye_profile(field,local.x)
			var half_height := maxf((edge.x-edge.y)*0.5,0.0005)
			var center := (edge.x+edge.y)*0.5
			var radial := Vector2((local.y-center)/half_height,local.z/maxf(radii.z,0.0005)).length()-1.0
			return maxf(radial*minf(half_height,radii.z),absf(local.x)-radii.x)
		"sweep":
			var best := 100000.0
			for i in range(field.spine.size() - 1):
				var a: Vector3 = field.spine[i]
				var ab: Vector3 = field.spine[i + 1] - a
				var t := clampf((local - a).dot(ab) / maxf(ab.length_squared(), 0.0000000001), 0, 1)
				var delta := local - a - ab * t
				var width: Vector3 = field.width_axes[i].lerp(field.width_axes[i + 1], t).normalized()
				var depth: Vector3 = field.depth_axes[i].lerp(field.depth_axes[i + 1], t).normalized()
				var radii: Vector2 = field.radii[i].lerp(field.radii[i + 1], t)
				var q := Vector3(delta.dot(width), delta.dot(depth), delta.dot(ab.normalized()))
				var r := Vector3(maxf(radii.x, 0.0001), maxf(radii.y, 0.0001), maxf(minf(radii.x, radii.y), 0.0001))
				var k0 := (q / r).length()
				var k1 := (q / (r * r)).length()
				best = minf(best, -minf(r.x, r.y) if k0 < 0.0001 else k0 * (k0 - 1.0) / maxf(k1, 0.0001))
			return best
		"loft":
			# Authored cross-sections make waists, joints and jaws continuous.
			# Sections are (height, half width, half depth, depth offset).
			var sections: Array = field.sections
			var section := _loft_section(sections, local.y)
			var radial := Vector2(local.x / maxf(section.y, 0.001), (local.z - section.w) / maxf(section.z, 0.001)).length() - 1.0
			var cap := maxf(float(sections[0].x) - local.y, local.y - float(sections[-1].x))
			var fold := float(field.get("fold_strength", 0.0))
			if fold != 0.0:
				fold *= sin(local.y * 65.0 + absf(local.x) * 35.0) * exp(-pow((local.y - 1.05) / 0.08, 2.0)) * smoothstep(0.02, 0.12, absf(local.x))
			return maxf(radial * minf(section.y, section.z) - fold, cap)
		"segment":
			var a: Vector3 = field.start
			var b: Vector3 = field.end
			var ab := b - a
			var t := clampf((local - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
			return (local - a - ab * t).length() - lerpf(float(field.radius), float(field.get("tip_radius", field.radius)), t)
		"sphere":
			return local.length() - float(field.get("radius", 0.5))
		"ellipsoid":
			var radii: Vector3 = field.get("radii", Vector3.ONE)
			var safe := Vector3(maxf(radii.x, 0.001), maxf(radii.y, 0.001), maxf(radii.z, 0.001))
			var q := local / safe
			var k0 := q.length()
			var k1 := (q / safe).length()
			return -minf(safe.x, minf(safe.y, safe.z)) if k0 < 0.0001 else k0 * (k0 - 1.0) / maxf(k1, 0.0001)
		"torus":
			var q := Vector2(Vector2(local.x, local.z).length() - float(field.get("major_radius", 0.5)), local.y)
			return q.length() - float(field.get("minor_radius", 0.05))
		"box", "rounded_box":
			var size: Vector3 = field.get("size", Vector3.ONE)
			var rounding := float(field.get("rounding", 0.0)) if str(field.get("op")) == "rounded_box" else 0.0
			var q := local.abs() - size * 0.5 + Vector3.ONE * rounding
			return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() \
				+ minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - rounding
		"repeated_box":
			var repeat_count := maxi(1, int(field.get("repeat_count", 1)))
			var repeat_spacing := maxf(float(field.get("repeat_spacing", 1.0)), 0.001)
			var repeat_limit := float(repeat_count - 1) * 0.5
			if str(field.get("repeat_axis", "x")) == "z":
				local.z -= clampf(roundf(local.z / repeat_spacing), -repeat_limit, repeat_limit) * repeat_spacing
			else:
				local.x -= clampf(roundf(local.x / repeat_spacing), -repeat_limit, repeat_limit) * repeat_spacing
			var repeated_size: Vector3 = field.get("size", Vector3.ONE)
			var repeated_rounding := float(field.get("rounding", 0.0))
			var repeated_q := local.abs() - repeated_size * 0.5 + Vector3.ONE * repeated_rounding
			return Vector3(maxf(repeated_q.x, 0.0), maxf(repeated_q.y, 0.0), maxf(repeated_q.z, 0.0)).length() \
				+ minf(maxf(repeated_q.x, maxf(repeated_q.y, repeated_q.z)), 0.0) - repeated_rounding
		"capsule":
			var radius := float(field.get("radius", 0.3))
			var half_segment := float(field.get("half_segment", 0.5))
			var segment := Vector3.UP * (2.0 * half_segment)
			var start := Vector3.DOWN * half_segment
			var h := clampf((local - start).dot(segment) / maxf(segment.length_squared(), 0.0001), 0.0, 1.0)
			return (local - start - segment * h).length() - radius
		"cylinder":
			var radius := float(field.get("radius", 0.5))
			var half_height := float(field.get("half_height", 0.5))
			var d := Vector2(Vector2(local.x, local.z).length() - radius, absf(local.y) - half_height)
			return minf(maxf(d.x, d.y), 0.0) + Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length()
		"gable":
			var width := maxf(float(field.get("half_width", 2.0)), 0.01)
			var depth := maxf(float(field.get("half_depth", 2.0)), 0.01)
			var rise := maxf(float(field.get("rise", 1.0)), 0.01)
			var x := absf(local.x)
			var roof_line := rise * (1.0 - x / width)
			var profile := maxf(x - width, maxf(-local.y, local.y - roof_line))
			return maxf(profile, absf(local.z) - depth)
		"union", "smooth_union", "difference", "intersection":
			var children: Array = field.get("children", [])
			if children.is_empty():
				return 100000.0
			var result := distance(children[0], local)
			if str(field.get("op")) == "union" and result < -0.5:
				return result
			for child_index in range(1, children.size()):
				var child: Dictionary = children[child_index]
				if str(field.get("op")) == "union" and _outside_child_bounds(child, local) > result:
					continue
				var child_distance := distance(child, local)
				match str(field.get("op")):
					"union": result = minf(result, child_distance)
					"smooth_union": result = _smooth_min(result, child_distance, float(field.get("smoothness", 0.2)))
					"difference": result = maxf(result, -child_distance)
					"intersection": result = maxf(result, child_distance)
				if str(field.get("op")) == "union" and result < -0.5:
					return result
			return result
		"plane":
			var normal: Vector3 = field.get("normal", Vector3.UP)
			return local.dot(normal.normalized()) - float(field.get("height", 0.0))
		"island":
			var height := island_height(local.x, local.z)
			var rx := float(field.get("radius_x", 25.0))
			var rz := float(field.get("radius_z", 25.0))
			var edge := (Vector2(local.x / rx, local.z / rz).length() - 1.0) * minf(rx, rz)
			return maxf(maxf(local.y - height, float(field.get("bottom", -2.5)) - local.y), edge)
		"road":
			var route: Array = field.get("points", [])
			var horizontal := 100000.0
			for i in range(route.size() - 1):
				var a: Vector2 = route[i]
				var b: Vector2 = route[i + 1]
				var ab := b - a
				var t := clampf((Vector2(local.x, local.z) - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				var closest := a + ab * t
				var d := Vector2(local.x, local.z).distance_to(closest)
				if d < horizontal:
					horizontal = d
			var road_y := island_height(local.x, local.z) + float(field.get("lift", 0.10))
			return maxf(horizontal - float(field.get("width", 1.6)) * 0.5,
				absf(local.y - road_y) - float(field.get("thickness", 0.10)) * 0.5)
	return 100000.0

static func eye_profile(field: Dictionary, x: float) -> Vector2:
	var radii: Vector3 = field.radii
	var section := maxf(0.0,1.0-pow(x/maxf(radii.x,0.0005),2.0))
	return Vector2(radii.y*pow(section,0.72),-radii.y*float(field.get("lower_ratio",0.66))*pow(section,0.60))

static func _loft_section(sections: Array, height: float) -> Vector4:
	if height <= float(sections[0].x): return sections[0]
	if height >= float(sections[-1].x): return sections[-1]
	for i in range(sections.size() - 1):
		var a: Vector4 = sections[i]
		var b: Vector4 = sections[i + 1]
		if height > b.x: continue
		var previous: Vector4 = sections[maxi(0, i - 1)]
		var following: Vector4 = sections[mini(sections.size() - 1, i + 2)]
		var span := b.x - a.x
		var slope := (b - a) / span
		var m0 := (b - previous) / (b.x - previous.x)
		var m1 := (following - a) / (following.x - a.x)
		# Limit the tangents so shoulders and cheeks stay inside authored radii.
		for channel in range(1, 4):
			if absf(slope[channel]) < 0.000001:
				m0[channel] = 0.0
				m1[channel] = 0.0
			else:
				var limit := 3.0 * absf(slope[channel])
				m0[channel] = signf(slope[channel]) * clampf(m0[channel] * signf(slope[channel]), 0.0, limit)
				m1[channel] = signf(slope[channel]) * clampf(m1[channel] * signf(slope[channel]), 0.0, limit)
				if i > 0 and (a[channel] - previous[channel]) * slope[channel] <= 0.0: m0[channel] = 0.0
				if i + 2 < sections.size() and (following[channel] - b[channel]) * slope[channel] <= 0.0: m1[channel] = 0.0
		var t := (height - a.x) / span
		var t2 := t * t
		var t3 := t2 * t
		return a * (2.0 * t3 - 3.0 * t2 + 1.0) + m0 * span * (t3 - 2.0 * t2 + t) + b * (-2.0 * t3 + 3.0 * t2) + m1 * span * (t3 - t2)
	return sections[-1]

static func island_height(x: float, z: float) -> float:
	var radius := Vector2(x / 25.0, z / 24.0).length()
	var plateau := 1.0 - smoothstep(0.16, 0.39, radius)
	var coast_hill := 0.28 + 2.0 * (1.0 - smoothstep(0.32, 1.0, radius))
	var ridges := 2.8 * exp(-pow((x + 11.0) / 7.4, 2.0) - pow((z + 7.0) / 10.0, 2.0)) \
		+ 4.2 * exp(-pow((x - 12.0) / 6.6, 2.0) - pow((z + 3.0) / 8.0, 2.0)) \
		+ 2.5 * exp(-pow((x + 4.0) / 8.0, 2.0) - pow((z - 13.0) / 5.4, 2.0))
	var undulation := sin(x * 0.24 + sin(z * 0.16)) * 0.34 + cos(z * 0.28 - x * 0.11) * 0.20
	return lerpf(coast_hill + ridges + undulation, 2.85 + undulation * 0.20, plateau)

static func build_mesh(field: Dictionary, bounds: AABB, requested_step := 0.35, use_native := true) -> ArrayMesh:
	var step := clampf(requested_step, 0.00075, 2.0)
	if str(field.get("op")) == "strand_group":
		return _build_strands(field, step, use_native)
	if use_native:
		var generated := Native.generate(field, bounds, step)
		if generated.size() == 3 and not generated[0].is_empty():
			var arrays: Array = []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = generated[0]
			arrays[Mesh.ARRAY_NORMAL] = generated[1]
			arrays[Mesh.ARRAY_TEX_UV] = generated[2]
			var colors := PackedColorArray()
			colors.resize(generated[0].size())
			var base: Color = field.get("color", Color.WHITE)
			var palette := str(field.get("palette", "solid"))
			if palette == "solid": colors.fill(base)
			else:
				for i in colors.size(): colors[i] = _vertex_color(palette, generated[0][i], generated[1][i], base, field)
			arrays[Mesh.ARRAY_COLOR] = colors
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			return mesh
	var nx := maxi(2, ceili(bounds.size.x / step) + 1)
	var ny := maxi(2, ceili(bounds.size.y / step) + 1)
	var nz := maxi(2, ceili(bounds.size.z / step) + 1)
	var dx := bounds.size.x / float(nx - 1)
	var dy := bounds.size.y / float(ny - 1)
	var dz := bounds.size.z / float(nz - 1)
	var count := nx * ny * nz
	var values := PackedFloat32Array()
	values.resize(count)
	for z in range(nz):
		for y in range(ny):
			for x in range(nx):
				var point := bounds.position + Vector3(x * dx, y * dy, z * dz)
				values[_index(x, y, z, nx, ny)] = distance(field, point)
	var gradients := PackedVector3Array()
	gradients.resize(count)
	for z in range(nz):
		var z0 := maxi(z - 1, 0)
		var z1 := mini(z + 1, nz - 1)
		for y in range(ny):
			var y0 := maxi(y - 1, 0)
			var y1 := mini(y + 1, ny - 1)
			for x in range(nx):
				var x0 := maxi(x - 1, 0)
				var x1 := mini(x + 1, nx - 1)
				var gx := (values[_index(x1, y, z, nx, ny)] - values[_index(x0, y, z, nx, ny)]) / maxf((x1 - x0) * dx, 0.0001)
				var gy := (values[_index(x, y1, z, nx, ny)] - values[_index(x, y0, z, nx, ny)]) / maxf((y1 - y0) * dy, 0.0001)
				var gz := (values[_index(x, y, z1, nx, ny)] - values[_index(x, y, z0, nx, ny)]) / maxf((z1 - z0) * dz, 0.0001)
				gradients[_index(x, y, z, nx, ny)] = Vector3(gx, gy, gz).normalized()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color: Color = field.get("color", Color.WHITE)
	var cell_positions := PackedVector3Array()
	cell_positions.resize(8)
	var cell_values := PackedFloat32Array()
	cell_values.resize(8)
	var cell_normals := PackedVector3Array()
	cell_normals.resize(8)
	var inside := PackedInt32Array()
	var outside := PackedInt32Array()
	for z in range(nz - 1):
		for y in range(ny - 1):
			for x in range(nx - 1):
				var minimum := INF
				var maximum := -INF
				for corner_index in 8:
					var corner: Vector3i = CUBE_CORNERS[corner_index]
					var cx := x + corner.x
					var cy := y + corner.y
					var cz := z + corner.z
					var sample := values[_index(cx, cy, cz, nx, ny)]
					cell_values[corner_index] = sample
					minimum = minf(minimum, sample)
					maximum = maxf(maximum, sample)
				if minimum >= 0.0 or maximum < 0.0:
					continue
				for corner_index in 8:
					var corner: Vector3i = CUBE_CORNERS[corner_index]
					var cx := x + corner.x
					var cy := y + corner.y
					var cz := z + corner.z
					var grid_index := _index(cx, cy, cz, nx, ny)
					cell_positions[corner_index] = bounds.position + Vector3(cx * dx, cy * dy, cz * dz)
					cell_normals[corner_index] = gradients[grid_index]
				for tetra: Array in TETRAHEDRA:
					_emit_tetra(surface, tetra, cell_positions, cell_values, cell_normals, inside, outside, field, color)
	return surface.commit()

static func _build_strands(group: Dictionary, step: float, use_native: bool) -> ArrayMesh:
	# Sample a straight SDF in strand coordinates, then transport its zero
	# surface along each spine. World-space sampling used to lose the last
	# few millimetres of every tapered tip between adjacent grid planes.
	const HALF_LENGTH := 4.75
	var field := {"op":"cylinder", "radius":1.0, "half_height":HALF_LENGTH}
	var box := AABB(Vector3(-1.5,-5.25,-1.5),Vector3(3.0,10.5,3.0))
	var shape := build_mesh(field, box, clampf(step * 211.0, 0.25, 0.57), use_native)
	var source: PackedVector3Array = shape.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var remap := PackedInt32Array()
	var indices := {}
	var coords := PackedVector3Array()
	for p in source:
		if not indices.has(p):
			indices[p] = coords.size()
			# Project the cylinder wall back onto the exact circular cross-section.
			var v := Vector2(p.x, p.z)
			if absf(p.y) < HALF_LENGTH - 0.01 or v.length_squared() > 0.88: v = v.normalized()
			coords.append(Vector3(v.x, clampf((p.y + HALF_LENGTH) / (2.0 * HALF_LENGTH), 0.0, 1.0), v.y))
		remap.append(indices[p])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var points := PackedVector3Array()
	var directions := PackedVector3Array()
	points.resize(coords.size())
	directions.resize(coords.size())
	var clip: float = group.get("clip", INF)
	# Additional locks on hybrid heads use the cylinder's topology intact.
	# Preserve triangle soup for clipped hair and SDF reference consumers.
	var indexed: bool = group.get("indexed", false) and is_inf(clip)
	var surface_indices := PackedInt32Array()
	for strand: Dictionary in group.children:
		if strand.bounds.position.y >= clip: continue
		var spine: PackedVector3Array = strand.spine
		var widths: PackedVector3Array = strand.width_axes
		var depths: PackedVector3Array = strand.depth_axes
		var radii: PackedVector2Array = strand.radii
		var shade := Color.WHITE.darkened(strand.shade)
		for i in coords.size():
			var p := coords[i]
			var along := p.y * (spine.size() - 1)
			var j := mini(int(along), spine.size() - 2)
			var t := along - j
			var w := widths[j].lerp(widths[j+1], t).normalized()
			var d := depths[j].lerp(depths[j+1], t).normalized()
			var r := radii[j].lerp(radii[j+1], t)
			var point := spine[j].lerp(spine[j+1], t) + w * (p.x * r.x) + d * (p.z * r.y)
			# Gradient of the elliptical section with the slope of the taper.
			var tangent := spine[j+1] - spine[j]
			var slope := (radii[j+1] - radii[j]) / r
			var grad := w * (p.x / r.x) + d * (p.z / r.y)
			grad -= tangent * (slope.dot(Vector2(p.x*p.x, p.z*p.z)) / maxf(tangent.length_squared(), 0.0000001))
			points[i] = Vector3(point.x, minf(clip, point.y), point.z)
			directions[i] = grad.normalized()
		if indexed:
			var start := vertices.size()
			vertices.append_array(points)
			normals.append_array(directions)
			for p in coords:
				colors.append(shade)
				uvs.append(Vector2(p.x, p.y))
			for id in remap:
				surface_indices.append(start + id)
			continue
		for triangle in range(0, remap.size(), 3):
			if points[remap[triangle]].y >= clip and points[remap[triangle+1]].y >= clip and points[remap[triangle+2]].y >= clip: continue
			for corner in 3:
				var id := remap[triangle + corner]
				vertices.append(points[id])
				normals.append(directions[id])
				colors.append(shade)
				uvs.append(Vector2(coords[id].x, coords[id].y))
	var combined := ArrayMesh.new()
	if vertices.is_empty(): return combined
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if indexed: arrays[Mesh.ARRAY_INDEX] = surface_indices
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return combined

static func _emit_tetra(surface: SurfaceTool, tetra: Array, positions: PackedVector3Array,
		values: PackedFloat32Array, normals: PackedVector3Array, inside: PackedInt32Array,
		outside: PackedInt32Array, field: Dictionary, base_color: Color) -> void:
	inside.clear()
	outside.clear()
	for corner: int in tetra:
		if values[corner] < 0.0:
			inside.append(corner)
		else:
			outside.append(corner)
	if inside.is_empty() or outside.is_empty():
		return
	if inside.size() == 1:
		var a: int = inside[0]
		var b: int = outside[0]
		var c: int = outside[1]
		var d: int = outside[2]
		var t0 := _edge_amount(a, b, values)
		var t1 := _edge_amount(a, c, values)
		var t2 := _edge_amount(a, d, values)
		_emit_triangle(surface, _edge_position(a, b, positions, t0), _edge_position(a, c, positions, t1),
			_edge_position(a, d, positions, t2), _edge_normal(a, b, normals, t0), _edge_normal(a, c, normals, t1),
			_edge_normal(a, d, normals, t2), field, base_color)
	elif outside.size() == 1:
		var a: int = outside[0]
		var b: int = inside[0]
		var c: int = inside[1]
		var d: int = inside[2]
		var t0 := _edge_amount(a, b, values)
		var t1 := _edge_amount(a, c, values)
		var t2 := _edge_amount(a, d, values)
		_emit_triangle(surface, _edge_position(a, b, positions, t0), _edge_position(a, c, positions, t1),
			_edge_position(a, d, positions, t2), _edge_normal(a, b, normals, t0), _edge_normal(a, c, normals, t1),
			_edge_normal(a, d, normals, t2), field, base_color)
	else:
		var a: int = inside[0]
		var b: int = inside[1]
		var c: int = outside[0]
		var d: int = outside[1]
		var t_ac := _edge_amount(a, c, values)
		var t_ad := _edge_amount(a, d, values)
		var t_bc := _edge_amount(b, c, values)
		var t_bd := _edge_amount(b, d, values)
		var ac := _edge_position(a, c, positions, t_ac)
		var ad := _edge_position(a, d, positions, t_ad)
		var bc := _edge_position(b, c, positions, t_bc)
		var bd := _edge_position(b, d, positions, t_bd)
		var nac := _edge_normal(a, c, normals, t_ac)
		var nad := _edge_normal(a, d, normals, t_ad)
		var nbc := _edge_normal(b, c, normals, t_bc)
		var nbd := _edge_normal(b, d, normals, t_bd)
		_emit_triangle(surface, ac, ad, bd, nac, nad, nbd, field, base_color)
		_emit_triangle(surface, ac, bd, bc, nac, nbd, nbc, field, base_color)

static func _edge_amount(a: int, b: int, values: PackedFloat32Array) -> float:
	return clampf(values[a] / (values[a] - values[b]), 0.0, 1.0)

static func _edge_position(a: int, b: int, positions: PackedVector3Array, amount: float) -> Vector3:
	return positions[a].lerp(positions[b], amount)

static func _edge_normal(a: int, b: int, normals: PackedVector3Array, amount: float) -> Vector3:
	return normals[a].lerp(normals[b], amount).normalized()

static func _emit_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, field: Dictionary, base_color: Color) -> void:
	var average := (na + nb + nc).normalized()
	var face := (b - a).cross(c - a)
	# Face is an area vector, so its squared length scales with the fourth
	# power of mesh size. Small facial features need a much smaller cutoff.
	if face.length_squared() < 0.0000000000000001:
		return
	# Godot treats clockwise triangles as front-facing. Keep the interpolated
	# normals outward while making the rendered front face point outward too.
	if face.dot(average) > 0.0:
		var old_b := b
		b = c
		c = old_b
		var old_nb := nb
		nb = nc
		nc = old_nb
		face = -face
	_add_vertex(surface, a, na, face, field, base_color)
	_add_vertex(surface, b, nb, face, field, base_color)
	_add_vertex(surface, c, nc, face, field, base_color)

static func _add_vertex(surface: SurfaceTool, point: Vector3, source_normal: Vector3, face: Vector3,
		field: Dictionary, base_color: Color) -> void:
	var normal := source_normal.normalized()
	surface.set_normal(normal if normal.length_squared() > 0.5 else face.normalized())
	surface.set_color(_vertex_color(str(field.get("palette", "solid")), point, normal, base_color, field))
	surface.add_vertex(point)

static func _vertex_color(palette: String, point: Vector3, normal: Vector3, base: Color, field := {}) -> Color:
	match palette:
		"land":
			if normal.y < 0.67:
				return Color("#72818b").lightened(clampf(0.07 * sin(point.x * 1.9 + point.z * 1.3), -0.04, 0.06))
			if point.y < 1.04:
				return Color("#c9b58f").lightened(0.04 * sin(point.x * 0.7 + point.z))
			return Color("#78a76f").lightened(0.05 * sin(point.x * 1.1) * cos(point.z * 0.8))
		"water":
			return Color("#45b8bb").lightened(0.08 * sin(point.x * 0.33 + point.z * 0.21))
		"leaves":
			return base.lightened(0.10 * sin(point.x * 6.2 + point.y * 4.8 + point.z * 5.4))
		"stone":
			return base.lightened(0.06 * sin(point.x * 4.6 + point.y * 2.7 + point.z * 3.8))
	return base

static func _index(x: int, y: int, z: int, nx: int, ny: int) -> int:
	return (z * ny + y) * nx + x

static func _smooth_min(a: float, b: float, k: float) -> float:
	if k <= 0.0001:
		return minf(a, b)
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25

static func _outside_child_bounds(field: Dictionary, point: Vector3) -> float:
	if not field.has("bounds_size"):
		return -INF
	var size: Vector3 = field.bounds_size
	var q := (point - Vector3(field.get("offset", Vector3.ZERO))).abs() - size * 0.5
	if q.x <= 0.0 and q.y <= 0.0 and q.z <= 0.0:
		return -INF
	return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length()
