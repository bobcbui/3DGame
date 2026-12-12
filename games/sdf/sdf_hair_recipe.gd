extends RefCounted
## Swept, flattened locks following authored scalp curves. No model assets.

const SCALP := Vector3(0, 0.217, 0.022)

static func create(male: bool, settings: Dictionary, wardrobe: Dictionary) -> Array:
	var locks: Array = []
	var style := int(settings.bangs)
	var volume := lerpf(0.96, 1.06, float(settings.hair_volume) / 100.0)
	var short := style == 1 if male else style == 2
	var part := 0.44 if style == 2 and male else -0.46 if male else -0.17
	# Start each lock on its own meridian. Rotating every root through a single
	# angle left the rear of the crown bare when viewed from above.
	var whorl := Vector3(part * 0.074, 0, -0.023 if male else 0.007)
	for i in 30:
		var angle := -PI + (float(i) + 0.4) * TAU / 30.0
		var back := smoothstep(0.56, 2.65, absf(angle))
		var end := lerpf(1.25, 2.63, back) + 0.09 * sin(i * 2.72)
		var path: Array[Vector3] = []
		for t: float in [0.025, 0.25, 0.49, 0.74, 1.0]:
			var direction := angle + 0.24 * (1.0 - t) + 0.06 * sin(i * 1.37 + t * PI)
			var lift := 0.006 + (0.012 if male else 0.007) * sin(t * PI)
			var point := _scalp(direction, end * t, lift, volume)
			point += whorl * (1.0 - t) * (1.0 - t)
			point.y += (0.014 if male else 0.009) * (1.0 - t)
			path.append(point)
		locks.append(curve_lock(path, (0.023 if short else 0.027) * volume, 0.010, i))
	# Sculpt the part and flyaways independently of the underlying crown.
	var tips := [-0.140,-0.120,-0.094,-0.079,-0.048,-0.018,-0.006,0.028,0.045,0.074,0.102,0.123,0.140]
	if male: tips = [-0.135, -0.106, -0.095, -0.041, -0.015, 0.023, 0.082, 0.117, 0.137]
	for i in tips.size():
		var x: float = tips[i]
		var variation := sin(i * 2.37 + style * 0.9)
		var direction := signf(x - part * 0.145)
		var height := (0.186 if short else 0.177) + 0.012 * variation
		if male: height += 0.049 * exp(-pow((x - part * 0.16) / 0.065, 2.0))
		height -= 0.061 * smoothstep(0.088, 0.151, absf(x))
		var sweep := direction * ((0.035 if male else 0.013) + variation * 0.009)
		var angle := asin(clampf(x / 0.155, -0.96, 0.96))
		var root := _scalp(angle, 0.16, 0.004, volume) + whorl
		var arch := _scalp(angle * 0.86 + part * 0.22, 0.76, 0.017, volume)
		var bend := _scalp(angle, 1.24, 0.019, volume)
		arch.y += 0.026 if male and not short else 0.009
		bend.x += sweep * 0.65
		bend.y += 0.018 * variation
		if male and not short: bend.y += 0.031
		var tip := Vector3(x, height, -0.144 + x*x * 3.33)
		var width := (0.032 if male else 0.024) + 0.004 * variation
		locks.append(curve_lock([root, arch, bend, tip], width, 0.011, i + 31))
		if not male or absf(x) > 0.082:
			# Shorter underlayer fills the hairline without a visible straight cap.
			var inner := tip + Vector3(0.012, 0.009 + 0.009 * cos(i), 0.006)
			locks.append(curve_lock([root, arch * 0.975, bend + Vector3(0.006,0.004,0.012), inner],
				width * 0.87, 0.007, i + 87))
		if i % 4 == 1:
			locks.append(curve_lock([root, arch * 1.02, bend + Vector3(-0.009,0,-0.010),
				tip + Vector3(-0.010,-0.008,-0.008)], 0.0068, 0.0035, i + 61))
	for side: float in [-1.0, 1.0]:
		# Overlap the temples and ears with strands draping from the part.
		var layers := 5 if male else 8
		for layer in layers:
			var f := float(layer) / (layers - 1)
			var angle := side * lerpf(0.85, 2.04, f)
			var height := 0.033 * sin(layer * 1.97 + side)
			var tip := Vector3(side * (0.130 + 0.041 * sin(f * PI)), height, lerpf(-0.10, 0.115, f))
			if male:
				tip.y += 0.081 + 0.052 * sin(f * PI)
				tip.x -= side * (0.014 if short else 0.006)
			elif short:
				tip.y += 0.012
				tip.x -= side * 0.013
			else:
				tip.y -= 0.056
				if f < 0.42:
					tip.y -= float(settings.hair_length) * 0.0015
					tip.z -= 0.070
					tip.x += side * 0.018 * sin(layer + side)
			var root := _scalp(angle, 0.24, 0.006, volume) + whorl
			var mid := _scalp(angle, 0.87, 0.020 + 0.005 * cos(layer * 2.1), volume)
			var drape := _scalp(angle, 1.61, 0.008 + 0.007 * sin(layer), volume)
			var turn := drape.lerp(tip, 0.54) + Vector3(side * 0.007, 0, -0.015 if f < 0.4 else 0.004)
			locks.append(curve_lock([root, mid, drape, turn, tip], 0.023, 0.009, 72 + layer + int(side)))
	# Long back layers use curved paths and keep their lower ends outside clothes.
	var length := lerpf(0.16, 0.55, float(settings.hair_length) / 100.0) if not male else lerpf(0.075, 0.22, float(settings.hair_length) / 100.0)
	if short: length = 0.13 if male else 0.21
	var pack := wardrobe.has("backpack") and length > 0.34
	var long_back := length > 0.30
	for i in 15:
		var f := float(i) / 14.0
		var x := lerpf(-0.132, 0.132, f)
		var wave := sin(f * TAU * 2.2 + 0.4) * (0.028 if style == 0 else 0.004)
		var tip := Vector3(x * 1.16 + wave, 0.18 - length + 0.025 * cos(f * 11.0), (0.38 if pack else 0.205 if long_back else 0.125) + 0.009 * sin(f * 7.0))
		var root := Vector3(x * 0.40, 0.367 - absf(x) * 0.22, 0.044)
		var arch := Vector3(x * 0.94, 0.303 - absf(x) * 0.18, 0.173 - x*x * 2.82)
		arch.z += 0.004 * sin(i * 1.3)
		var middle := Vector3(x * 1.07, 0.17, 0.193 - x*x * 2.0)
		var lower := Vector3(x * 1.22 - wave * 0.56, lerpf(0.17,tip.y,0.66), 0.32 if pack else 0.205 if long_back else 0.145)
		locks.append(curve_lock([root, arch, middle, lower, tip], 0.022, 0.009, i + 67))
	return locks

static func _scalp(angle: float, slope: float, lift: float, volume: float) -> Vector3:
	var p := Vector3(sin(angle) * sin(slope) * 0.151 * volume, cos(slope) * 0.146, -cos(angle) * sin(slope) * 0.151)
	return SCALP + p + p.normalized() * lift

static func curve_lock(path: Array, breadth: float, thickness: float, index: int, scalp := SCALP) -> Dictionary:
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
		var outward := (center - scalp).normalized()
		var width := tangent.cross(outward).normalized()
		if i > 0:
			width = (previous_width - tangent * previous_width.dot(tangent)).normalized()
		if width.length_squared() < 0.5: width = Vector3.RIGHT
		if i > 0 and width.dot(previous_width) < 0.0: width = -width
		previous_width = width
		var depth := width.cross(tangent).normalized()
		var taper := maxf(0.012, (0.55 + 0.45 * sin(t * PI)) * pow(1.0 - smoothstep(0.61, 1.0, t), 0.52))
		spine.append(center)
		widths.append(width)
		depths.append(depth)
		var radius := Vector2(breadth, thickness) * taper
		radii.append(radius)
		var extent := width.abs() * radius.x + depth.abs() * radius.y + tangent.abs() * minf(radius.x,radius.y)
		bounds = AABB(center - extent,extent * 2.0) if i == 0 else bounds.expand(center - extent).expand(center + extent)
	var result := {"spine":spine, "width_axes":widths, "depth_axes":depths, "radii":radii, "bounds":bounds.grow(0.005)}
	result.shade = 0.018 + 0.125 * (float((index * 17) % 13) / 12.0)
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
