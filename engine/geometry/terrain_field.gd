extends RefCounted
## Row-major XZ samples. The vertical signed field y - h(x,z) has the same zero
## surface as the walkable mesh. It is not a Euclidean sphere-tracing step.

static func field(samples: PackedFloat32Array, size: Vector2i, spacing: float,
		origin := Vector3.ZERO) -> Dictionary:
	var result := {"op":"heightfield", "samples":samples, "grid_size":size,
		"spacing":spacing, "offset":origin}
	return result if valid(result) else {}


static func valid(data: Dictionary) -> bool:
	if not data.get("grid_size") is Vector2i or not data.get("samples") is PackedFloat32Array:
		return false
	var size: Vector2i = data.grid_size
	var spacing := float(data.get("spacing", 0.0))
	if size.x < 2 or size.y < 2 or size.x * size.y != data.samples.size(): return false
	if not is_finite(spacing) or spacing < .00001: return false
	for value: float in data.samples:
		if not is_finite(value): return false
	return true


## The diagonal joins east and south. Only read the third sample of the
## selected triangle, which may be an expensive procedural elevation query.
static func triangle(u: float, v: float, outer: float, east: float, south: float) -> float:
	if u + v <= 1.0:
		return outer * (1.0 - u - v) + east * u + south * v
	return outer * (u + v - 1.0) + east * (1.0 - v) + south * (1.0 - u)


## Coordinates in grid units. Adjacent tiles share their last/first samples.
static func height(samples: PackedFloat32Array, size: Vector2i, u: float, v: float) -> float:
	u = clampf(u, 0, size.x - 1)
	v = clampf(v, 0, size.y - 1)
	var col := mini(floori(u), size.x - 2)
	var row := mini(floori(v), size.y - 2)
	var i := row * size.x + col
	u -= col
	v -= row
	var outer := samples[i] if u + v <= 1.0 else samples[i + size.x + 1]
	return triangle(u, v, outer, samples[i + 1], samples[i + size.x])


## Negative inside the air volume to subtract from solid ground.
static func cavity(y: float, floor_y: float, roof_y: float, side_clearance: float) -> float:
	return maxf(-side_clearance, maxf(floor_y - y, y - roof_y))
