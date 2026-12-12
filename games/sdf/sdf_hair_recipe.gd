extends RefCounted
## Swept, flattened locks following authored scalp curves. No model assets.

const SCALP := Vector3(0, 0.217, 0.022)

static func create(male: bool, settings: Dictionary, wardrobe: Dictionary) -> Array:
	var locks: Array = []
	var style := int(settings.bangs)
	var volume := lerpf(0.96, 1.06, float(settings.hair_volume) / 100.0)
	var short := style == 1 if male else style == 2
	var part := 0.44 if style == 2 and male else -0.46 if male else -0.17
	# Overlapping crown layers radiate from a side part, not a horizontal fringe.
	for i in 26:
		var angle := -PI + (float(i) + 0.4) * TAU / 26.0
		var end := 1.15 + 0.94 * smoothstep(0.3, 2.6, absf(angle))
		var path: Array[Vector3] = []
		for s: float in [0.13, 0.58, 0.81, 1.0]:
			var direction := lerp_angle(part, angle, smoothstep(0.0, 1.0, s))
			path.append(_scalp(direction, end * s, 0.002 + 0.006 * sin(s * PI), volume))
		locks.append(_lock(path, (0.024 if short else 0.029) * volume, 0.008, i, wardrobe))
	# Diverging fringe paths sculpt a single hairline. Heights vary independently
	# of spacing so a style reads clearly without rows of equal triangular tips.
	var fringe_count := 8 if male else 12
	for i in fringe_count:
		var f := float(i) / float(fringe_count - 1)
		var variation := sin(float(i) * 2.37 + float(style) * 0.9)
		var angle := lerpf(-1.18, 1.18, f)
		var side_sweep := clampf((angle - part) * 0.045, -0.042, 0.042)
		var root := _scalp(lerpf(part, angle, 0.28), 0.26 + f * 0.10, 0.002, volume)
		var middle := _scalp(lerpf(part, angle, 0.75), 0.88, 0.010, volume)
		var end_height := (0.184 if short else 0.179) + 0.012 * variation
		if male:
			end_height += 0.034 * exp(-pow((f - (0.6 if style == 2 else 0.4)) / 0.19, 2))
		var tip := Vector3(lerpf(-0.131, 0.131, f) + side_sweep * 0.16,
			end_height, -0.139 + absf(f - 0.5) * 0.083)
		var bend := middle.lerp(tip, 0.55) + Vector3(side_sweep * 0.4, 0.003, -0.021)
		var width := lerpf(0.018, 0.025, 0.5 + 0.5 * variation)
		if male: width *= 1.35
		locks.append(_lock([root, middle, bend, tip], width, 0.010, i + 31, wardrobe))
	for side in [-1.0, 1.0]:
		locks.append(_lock([Vector3(side * 0.11, 0.29, -0.04), Vector3(side * 0.151, 0.20, -0.07), Vector3(side * 0.151, 0.07 if male else 0.018, -0.024)], 0.018, 0.006, 57 + int(side), wardrobe))
		if not male and not short:
			var end := -0.082 - float(settings.hair_length) * 0.0014
			for layer in 2:
				var depth := -0.066 + 0.025 * float(layer)
				var stem := Vector3(side * 0.137, 0.233, depth)
				var bend := Vector3(side * 0.159, 0.011, depth - 0.035)
				var tip := Vector3(side * (0.164 + float(layer) * 0.011), end + 0.037 * float(layer), -0.172 + float(layer) * 0.014)
				locks.append(_lock([stem, Vector3(side * 0.158, 0.139, depth), bend, tip], 0.019, 0.008, 78 + layer + int(side), wardrobe))
		for layer in 2:
			var z := 0.045 + float(layer) * 0.035
			locks.append(_lock([Vector3(side*0.115,0.27,z),Vector3(side*0.153,0.16,z+0.012),Vector3(side*0.155,0.065,z+0.022),Vector3(side*0.141,0.03 if male else -0.10,0.13 if male else 0.19)],0.025,0.008,61+layer+int(side),wardrobe))
	# Long back layers use curved paths and keep their lower ends outside clothes.
	var length := lerpf(0.16, 0.55, float(settings.hair_length) / 100.0) if not male else lerpf(0.075, 0.22, float(settings.hair_length) / 100.0)
	if short: length = 0.13 if male else 0.21
	var pack := wardrobe.has("backpack") and length > 0.34
	var long_back := length > 0.30
	for i in 15:
		var f := float(i) / 14.0
		var x := lerpf(-0.132, 0.132, f)
		var wave := sin(f * TAU * 2.2 + 0.4) * (0.028 if style == 0 else 0.004)
		var tip := Vector3(x * 1.13 + wave, 0.18 - length + 0.025 * cos(f * 11.0), (0.38 if pack else 0.205 if long_back else 0.125) + 0.009 * sin(f * 7.0))
		var root := Vector3(x * 0.64, 0.326 - absf(x) * 0.32, 0.10)
		var middle := Vector3(x, 0.17, 0.15)
		var lower := Vector3(x * 1.11 - wave * 0.32, lerpf(0.17,tip.y,0.66), 0.32 if pack else 0.205 if long_back else 0.145)
		locks.append(_lock([root, middle, lower, tip], 0.020, 0.0075, i + 67, wardrobe))
	return locks

static func _scalp(angle: float, slope: float, lift: float, volume: float) -> Vector3:
	var p := Vector3(sin(angle) * sin(slope) * 0.151 * volume, cos(slope) * 0.146, -cos(angle) * sin(slope) * 0.151)
	return SCALP + p + p.normalized() * lift

static func _lock(path: Array, breadth: float, thickness: float, index: int, wardrobe: Dictionary) -> Dictionary:
	var spine := PackedVector3Array()
	var widths := PackedVector3Array()
	var depths := PackedVector3Array()
	var radii := PackedVector2Array()
	var bounds := AABB()
	var previous_width := Vector3.ZERO
	for i in 25:
		var t := float(i) / 24.0
		var center := _curve(path, t)
		var tangent := (_curve(path, minf(1.0, t + 0.004)) - _curve(path, maxf(0.0, t - 0.004))).normalized()
		var outward := (center - SCALP).normalized()
		var width := tangent.cross(outward).normalized()
		if i > 0:
			width = (previous_width - tangent * previous_width.dot(tangent)).normalized()
		if width.length_squared() < 0.5: width = Vector3.RIGHT
		if i > 0 and width.dot(previous_width) < 0.0: width = -width
		previous_width = width
		var depth := width.cross(tangent).normalized()
		var taper := maxf(0.012, (0.64 + 0.36 * sin(t * PI)) * (1.0 - smoothstep(0.52, 1.0, t)))
		spine.append(center)
		widths.append(width)
		depths.append(depth)
		var radius := Vector2(breadth, thickness) * taper
		radii.append(radius)
		var extent := width.abs() * radius.x + depth.abs() * radius.y + tangent.abs() * minf(radius.x,radius.y)
		bounds = AABB(center - extent,extent * 2.0) if i == 0 else bounds.expand(center - extent).expand(center + extent)
	var field := {"op":"sweep", "spine":spine, "width_axes":widths, "depth_axes":depths, "radii":radii}
	bounds = bounds.grow(0.005)
	var result := field
	if wardrobe.has("hat"):
		result = {"op":"intersection", "children":[field, {"op":"plane", "height":0.291}]}
	result.bounds = bounds
	result.shade = 0.025 + 0.085 * (float((index * 17) % 13) / 12.0)
	return result

static func _curve(points: Array, amount: float) -> Vector3:
	var scaled := amount * float(points.size() - 1)
	var i := mini(int(scaled), points.size() - 2)
	var t := scaled - float(i)
	var a: Vector3 = points[maxi(i - 1, 0)]
	var b: Vector3 = points[i]
	var c: Vector3 = points[i + 1]
	var d: Vector3 = points[mini(i + 2, points.size() - 1)]
	return 0.5 * (2.0 * b + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (-a + 3.0 * b - 3.0 * c + d) * t * t * t)
