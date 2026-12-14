extends RefCounted
## Indexed mesh primitives for vertex-painted props. Callers own materials, placement and caching.

class Builder extends RefCounted:
	var surface := SurfaceTool.new()
	var vertex_count := 0

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vertex(point: Vector3, normal: Vector3, color: Color, uv := Vector2.ZERO) -> int:
		surface.set_color(color)
		surface.set_normal(normal)
		surface.set_uv(uv)
		surface.add_vertex(point)
		vertex_count += 1
		return vertex_count - 1

	func triangle(a: int, b: int, c: int) -> void:
		surface.add_index(a)
		surface.add_index(b)
		surface.add_index(c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		triangle(a, b, c)
		triangle(a, c, d)

	func face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var n := (c - a).cross(b - a).normalized()
		triangle(vertex(a, n, color), vertex(b, n, color), vertex(c, n, color))

	func finish(material: Material) -> ArrayMesh:
		surface.set_material(material)
		return surface.commit()

static func _box(g: Builder, center: Vector3, size: Vector3, color: Color) -> void:
	var half := size * 0.5
	for normal: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var u := normal.cross(Vector3.UP if absf(normal.y) < 0.5 else Vector3.FORWARD)
		var v := u.cross(normal)
		var origin := center + normal * half
		var du := u * half
		var dv := v * half
		var paint := color * (0.93 + 0.08 * normal.y + 0.05 * normal.x)
		g.face(origin - du - dv, origin + du - dv, origin + du + dv, paint)
		g.face(origin - du - dv, origin + du + dv, origin - du + dv, paint)

static func _join_rings(g: Builder, start: int, sides: int) -> void:
	for side in sides:
		var a := start + side
		var b := start + (side + 1) % sides
		g.quad(a, b, b + sides, a + sides)

static func _tube(g: Builder, points: Array, radii: Array, sides: int, bark: Color) -> void:
	var first := g.vertex_count
	for row in points.size():
		var point: Vector3 = points[row]
		var axis: Vector3 = (points[mini(row + 1, points.size() - 1)] - points[maxi(row - 1, 0)]).normalized()
		var tangent := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.91 else Vector3.RIGHT).normalized()
		var cross := tangent.cross(axis)
		for side in sides:
			var angle := TAU * float(side) / float(sides)
			var normal := tangent * cos(angle) + cross * sin(angle)
			var grain := 0.84 + 0.11 * sin(angle * 3.0 + row * 0.17) + 0.09 * cos(angle)
			g.vertex(point + normal * float(radii[row]), normal, bark * grain)
		if row > 0:
			_join_rings(g, first + (row - 1) * sides, sides)

# Rows use radius and height. Smoothed normals follow the slope of the turned profile.
static func _lathe(g: Builder, origin: Vector3, rows: Array, color: Color, slices: int) -> void:
	var start := g.vertex_count
	for i in rows.size():
		var row: Vector2 = rows[i]
		var slope: Vector2 = (rows[mini(i + 1, rows.size() - 1)] - rows[maxi(i - 1, 0)]).normalized()
		for slice in slices:
			var angle := TAU * slice / slices
			var radial := Vector3(cos(angle), 0, sin(angle))
			var n := (radial * slope.y - Vector3.UP * slope.x).normalized()
			g.vertex(origin + radial * row.x + Vector3.UP * row.y, n, color * (0.89 + 0.11 * cos(angle * 2.0 + row.y)))
		if i > 0:
			_join_rings(g, start + (i - 1) * slices, slices)

static func _gem(g: Builder, center: Vector3, radius: float, height: float, color: Color) -> void:
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var u := Vector3(cos(a) * radius, height * 0.14, sin(a) * radius)
		var v := Vector3(cos(b) * radius, height * 0.14, sin(b) * radius)
		var tone := color * (0.72 + 0.10 * (i % 4))
		g.face(center + u, center + Vector3.UP * (height * 0.48), center + v, tone.lightened(0.19))
		g.face(center + v, center - Vector3.UP * height * 0.49, center + u, tone)

static func _leaf(g: Builder, base: Vector3, tip: Vector3, width: float, body: Color, edge: Color) -> void:
	var side := (tip - base).cross(Vector3.UP).normalized()
	var first := g.vertex_count
	var normal := side.cross(tip-base).normalized()
	for j in 7:
		var t := j/6.0
		var span := pow(sin(PI*t),.85) if j in range(1,6) else .015
		var center := base.lerp(tip,t)+Vector3.UP*(width*.72*span)
		var tone := body.lerp(edge,.20+.40*t)
		g.vertex(center-side*width*span-Vector3.UP*width*.34*span,normal-side*.18,tone.darkened(.11))
		g.vertex(center-side*width*.07*span,normal,tone)
		g.vertex(center+Vector3.UP*.002,normal,edge)
		g.vertex(center+side*width*.07*span,normal,tone)
		g.vertex(center+side*width*span-Vector3.UP*width*.40*span,normal+side*.18,tone.lightened(.09))
		if j>0:
			var row := first+(j-1)*5
			for k in 4:
				g.quad(row+k,row+k+1,row+k+6,row+k+5)

static func _stone(g: Builder, center: Vector3, size: Vector3, rng: RandomNumberGenerator, kind: int) -> void:
	var sides: int = [9, 10, 12][kind]
	var rock: Color = [Color("7b837d"), Color("617379"), Color("788583")][kind]
	rock = rock.lerp(Color("9c937f"), rng.randf_range(0.0, 0.24))
	var profile: Array = [
		[Vector2(-0.30, 0.82), Vector2(0.12, 1.0), Vector2(0.61, 0.89), Vector2(0.88, 0.70), Vector2(1.04, 0.35)],
		[Vector2(-0.27, 0.79), Vector2(0.14, 1.0), Vector2(0.39, 0.92), Vector2(0.46, 1.02), Vector2(0.78, 0.90), Vector2(0.89, 0.60)],
		[Vector2(-0.32, 0.66), Vector2(0.04, 0.94), Vector2(0.32, 1.0), Vector2(0.65, 0.86), Vector2(0.89, 0.59), Vector2(1.0, 0.24)]
	][kind]
	var rings: Array[PackedVector3Array] = []
	var phase := rng.randf() * TAU
	var tilt := rng.randf_range(0.09, 0.26)
	for level: Vector2 in profile:
		var ring := PackedVector3Array()
		for side in sides:
			var a := phase + TAU * side / sides
			var radius := level.y * (1.0 + 0.12 * sin(3.0 * a + phase) + 0.07 * cos(5.0 * a - level.x))
			var offset := Vector3(cos(a) * radius + 0.12 * level.x, level.x + tilt * cos(a) * radius, sin(a) * radius)
			ring.append(center + size * offset)
		rings.append(ring)
	for layer in range(1, rings.size()):
		for side in sides:
			var next := (side + 1) % sides
			var a := rings[layer - 1][side]
			var b := rings[layer - 1][next]
			var c := rings[layer][next]
			var d := rings[layer][side]
			var upper := float(layer) / (rings.size() - 1)
			var tone := rock.darkened(0.22 * (1.0 - upper)).lightened(0.06 * upper)
			if kind == 1 and layer == 3:
				tone = tone.lerp(Color("afad96"), 0.66)
			if kind == 0 and upper > 0.65:
				tone = tone.lerp(Color("9caa75"), maxf(0.0, sin(phase + side * 0.73)) * 0.56)
			var normal := (c - a).cross(b - a).normalized()
			var indices := PackedInt32Array()
			for p: Vector3 in [a, b, c, d]:
				var n := normal
				if kind == 2:
					var local := (p - center) / size
					n = normal.lerp((Vector3(local.x, (local.y - 0.27) * 2.0, local.z) / size).normalized(), 0.80).normalized()
				indices.append(g.vertex(p, n, tone))
			g.quad(indices[0], indices[1], indices[2], indices[3])
	var cap := center + size * Vector3(0.12, profile[-1].x + 0.04, 0.0)
	for side in sides:
		var next := (side + 1) % sides
		var top_color := rock.lerp(Color("a9af87"), 0.44 if kind == 0 else 0.16)
		g.face(cap, rings[-1][side], rings[-1][next], top_color)
		g.face(center - Vector3.UP * size.y * 0.34, rings[0][next], rings[0][side], rock.darkened(0.22))
