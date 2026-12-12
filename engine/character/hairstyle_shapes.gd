extends RefCounted
## Additional hair in the head bone rest frame. Recipes use millimetres
## relative to the eye line, with positive Z towards the back of the head.

const Hair := preload("res://engine/character/sdf_hair_recipe.gd")
const SIDES := [-1.0, 1.0]
const TEMPLE_LENGTHS := [86, 126, 65, 132, 151, 86, 115, 138, 108, 73, 169, 155, 67, 167, 217, 105, 150]
const SECTION := [Vector2(1,0), Vector2(0.707107,0.707107), Vector2(0,1), Vector2(-0.707107,0.707107),
	Vector2(-1,0), Vector2(-0.707107,-0.707107), Vector2(0,-1), Vector2(0.707107,-0.707107)]

var _origin: Vector3
var _scale: Vector3
var _pack: AABB
var _rim: float
var _hat: bool
var _locks: Array[Dictionary] = []

static func generate(style: int, data: Dictionary, bounds: AABB, eye: float, rim: float, pack: AABB) -> ArrayMesh:
	if style < 3 or style > 19: return ArrayMesh.new()
	var shape := new()
	shape._origin = Vector3(0.0, eye, bounds.position.z + 0.119)
	shape._scale = Vector3(clampf(bounds.size.x / 0.215, 0.90, 1.08),
		clampf((bounds.end.y - eye) / 0.145, 0.89, 1.07), 0.94 if data.gender == "male" else 1.0) * 0.001
	shape._pack = pack
	shape._rim = rim / shape._scale.y
	shape._hat = rim > 0.0
	# Only the female half-up base includes a long loose underlayer.
	if style == 14 and data.gender == "male": shape._mane(style)
	shape._compose(style)
	if data.gender == "male":
		shape._nape()
	elif style not in [14, 19]:
		shape._side_layers()
	return shape._sweep()

func _compose(style: int) -> void:
	# Each gathering starts inside the cap. Lower high knots beneath a brim.
	match style:
		3, 4, 7, 14:
			_tail(1.0 if style == 7 else 0.0, style != 4, style == 14)
		5, 6:
			for side: float in SIDES:
				_tail(side, style == 5, false)
		8, 10, 18:
			_braid(-1.0 if style == 10 else 0.0, style == 18)
		9:
			for side: float in SIDES:
				_braid(side, false)
		11, 13:
			_bun(0.0, style == 11)
		12, 19:
			for side: float in SIDES:
				_bun(side, true)
				if style == 19: _tail(side, true, true)
		15, 16, 17:
			_mane(style)
	# Tapered strands in front of the ears frame the face in portrait view.
	for side: float in SIDES:
		if (style == 7 and side > 0.0) or (style == 10 and side < 0.0): continue
		var end := float(TEMPLE_LENGTHS[style - 3])
		_add([Vector3(80 * side, _rim - 5 if _hat else 72, -24), Vector3(side * 101, 8, -33),
			Vector3(side * 109, -end * 0.54, -46), Vector3(side * (95 if end > 125 else 105), -end, -75)], 12, 6)

func _add(path: Array, width: float, depth: float, stride := 1, side_tie := false) -> void:
	# Short layers stop above the shoulders and never need a pack contour.
	var draped: bool = _pack.has_volume() and path.back().y < -112.0
	for i in path.size():
		var point: Vector3 = _origin + path[i] * _scale
		var fall := _origin.y - point.y
		var shoulder := smoothstep(0.075, 0.195, fall)
		if point.z > _origin.z:
			# Ease over the shoulders, then guide the curtain over the fitted
			# pack. Preserve some depth variation between neighbouring locks.
			point.z += maxf(0.0, 0.155 - point.z) * shoulder * 0.83
			if draped:
				var drape := smoothstep(0.026, _origin.y - _pack.end.y + 0.079, fall)
				if side_tie:
					# Part twin tails and side plaits around the pack corners.
					var span := _pack.size.x * 0.5 + 0.056 + (absf(point.x) - 0.145) * 0.60
					point.x = lerpf(point.x, signf(point.x) * span, drape)
					point.z += drape * 0.051
				else:
					var outer := _pack.end.z + 0.026 + (point.z - 0.15) * 0.55
					point.z = lerpf(point.z, outer, drape)
		else:
			point.z -= shoulder * 0.052
		path[i] = point
	var lock := Hair.curve_lock(path, width * _scale.x, depth * _scale.z,
		_locks.size(), _origin + Vector3(0, 0.032, 0))
	lock.stride = stride
	_locks.append(lock)

func _nape() -> void:
	# The cropped male base leaves the back of the head open below the tie.
	# Overlap it with fans that turn in at the neck and taper behind the ears.
	for i in range(-7, 8):
		var angle := i * 0.209
		var x := sin(angle)
		var z := cos(angle)
		var edge := absf(x)
		var stagger := sin(2.38 * i + 0.9)
		var path := [
			Vector3(x * 80, _rim + 7, z * 81 + 5),
			Vector3(x * 100, _rim - 15, z * 108 + 7)] if _hat else [
			Vector3(x * 60, 134, z * 48 + 5),
			Vector3(x * 93 - z * 6, 112, z * 90 + 10),
			Vector3(x * 105 - z * 7, 79 + 8 * stagger, z * 110 + 8)]
		path.append_array([
			Vector3(x * 103, 35, z * 114 + 7),
			Vector3(x * 102, 4, z * 110 + 8),
			Vector3(x * 98 + stagger * 4, -23 + 14 * edge, z * 101 + 11),
			Vector3(x * 88 + stagger * 6, -52 + 25 * edge, z * 83 + 21),
			Vector3(x * 84 + stagger * 9, -86 + 37 * edge + 13 * stagger, z * 64 + 31)])
		# Twelve segments suffice for the short, nearly straight nape strands.
		_add(path, 20, 11 + stagger * 2, 2)

	# Blend the cropped scalp into the fringe above each ear.
	for side: float in SIDES:
		_add([Vector3(side * 64, _rim if _hat else 113, -28),
			Vector3(side * 96, _rim - 18 if _hat else 73, -34),
			Vector3(side * 103, 27, -24),
			Vector3(side * 99, -6, -9)], 19, 9, 2)

func _side_layers() -> void:
	# Five overlapping meridians replace the exposed side of the short base
	# when its original side ponytail is hidden. Keep the lower tips behind
	# the glasses arms and lift the central layers over the ear.
	for side: float in SIDES:
		if not _hat:
			# Tuck a bridge under the meeting point of the comb and fringe.
			_add([Vector3(0, 150, -45), Vector3(side * 26, 154, -54),
				Vector3(side * 58, 129, -60), Vector3(side * 82, 99, -49),
				Vector3(side * 93, 54, -42), Vector3(side * 94, 12, -43)], 20, 10, 2)
		for i in 4:
			var a := (i + 0.5) * 0.32
			var x := side * sin(a)
			var back := cos(a)
			_add([Vector3(x * 86, 47, back * 93),
				Vector3(x * 102, 16, back * 108 + 5),
				Vector3(x * 105, -15, back * 109 + 5),
				Vector3(x * 95, -43 + i * 4, back * 99 + 6),
				Vector3(x * 81, -85 + 8 * i, back * 79 + 12)], 22, 11, 2)
		for i in 5:
			var t := i * 0.25
			var z := lerpf(-35.0, 55.0, t)
			var fall := 1.0 - sin(PI * t)
			var path := []
			if _hat:
				path.append(Vector3(side * 79, _rim + 5, z))
			else:
				path.append(Vector3(side * 18, 133, z * 0.72 - 16))
				path.append(Vector3(side * 60, 141 - 10 * fall, z - 23))
				path.append(Vector3(side * 92, 109 - 14 * fall, z - 14))
				path.append(Vector3(side * (108 - 8 * fall), 61, z))
			path.append(Vector3(side * (108 - 9 * fall), 25, z + 7))
			path.append(Vector3(side * (111 - 12 * fall), 4 - 31 * fall, z + 15 * t))
			path.append(Vector3(side * (104 - 9 * t), -16 - 47 * fall, z + 31 * t - 9))
			_add(path, 20 - 2 * fall, 8 + sin(i * 2.5))

func _tail(side: float, high: bool, half: bool) -> void:
	var top := high and not _hat
	var single := side == 0.0
	var lift := _rim - 58.0 if _hat else 0.0
	var root := Vector3(side * 62, 78 if top else 18 + lift, 71 if single else 31)
	var tie := Vector3(side * 102, 100 if top else -12 + lift, 118 if single else 69)
	var drop := (394.0 if high else 300.0) * (0.66 if half else 1.0)
	var width := (48.0 if single else 36.0) * (0.72 if half else 1.0)
	var count := 7 if half else 9
	for i in count:
		var angle := (i - 1) * TAU / (count - 1)
		var ring := Vector2.from_angle(angle) * (0.0 if i == 0 else width * 0.72)
		var path := [root, tie + Vector3(ring.x, ring.y, 0) * 0.39]
		# Turn through an arch before the free fall. Radial layers flow over
		# the arch, so the underside never has to double back at the crest.
		for j in range(1, 5):
			var t := j / 4.0
			var bend := lerpf(-0.50 if top else 0.40, PI * 0.5, t)
			var arch := Vector3(side * 54, 0, 84 if single else 48)
			var progress := (sin(bend) + (0.48 if top else -0.39)) / (1.48 if top else 0.61)
			var point := tie + arch * progress
			point.y += (cos(bend) - (0.88 if top else 0.92)) * (58 if top else 80)
			point += Vector3(ring.x, cos(bend) * ring.y, sin(bend) * ring.y) * lerpf(0.39, 1.0, t)
			path.append(point)
		var flow := -1.0 if single else side
		var offset := Vector3(ring.x, 0, ring.y)
		var curl := cos(i * 1.82)
		var mid := Vector3(18 * flow if single else side * 172, -drop * 0.51, 192 if single else 135)
		path.append(mid + offset)
		path.append(Vector3(-13 * flow if single else side * 153, -drop * 0.76, 178 if single else 123) + offset * 1.18)
		path.append(Vector3(-32 * flow if single else (151 + 12 * curl) * side, -drop * 0.91 + 15 * sin(i * 2.4),
			191 if single else 135) + offset * 1.28)
		path.append(Vector3(-58 * flow if single else 169 * side, -drop + 28 * sin(i * 2.4),
			219 if single else 161) + offset * 1.40 + Vector3(23 * curl, 0, 21 * sin(3.4 * i)))
		var breadth := width * (0.76 if i == 0 else 0.47 + 0.08 * cos(i * 2.3))
		_add(path, breadth, breadth * 0.85, 1, not single)

func _braid(side: float, high: bool) -> void:
	var top := high and not _hat
	var lift := _rim - 58.0 if _hat else 0.0
	var at := Vector3(side * 66, 82 if top else 20 + lift, 67 if side == 0.0 else 29)
	var end := Vector3(side * 178, -362 if high else -294, 183 if side == 0.0 else 109)
	# Interleaving figure eights alternately take each plait over and under.
	for i in 3:
		var path := [at]
		for j in 23:
			var t := j / 22.0
			var phase := t * TAU * 1.65 + i * TAU / 3.0
			var axis := (at + Vector3(side * 28, -26, 44)).lerp(end, t)
			axis.z += (66 if top else 29) * sin(PI * pow(t, 0.66))
			axis.x += 9 * sin(t * TAU)
			path.append(axis + Vector3(22 * cos(phase), 0, 13 * sin(2 * phase)) * (1.0 - t * 0.75))
		_add(path, 18, 16, 1, side != 0.0)
		_add([end + Vector3(0, 24, 0), end, end + Vector3((i - 1) * 9, -38, 5),
			end + Vector3((i - 1) * 24 + 9, -84 + i * 6, 24)], 11, 9, 1, side != 0.0)

func _bun(side: float, high: bool) -> void:
	var top := high and not _hat
	var axis := Vector3(side * 0.72, 0.84 if top else -0.35, 0.57 if top else 1.0).normalized()
	var base := Vector3(side * 72, 113 if top else -5, 59 if side == 0.0 else 40)
	if _hat: base.y += _rim - 66.0
	var width := 60.0 if side == 0.0 else 47.0
	var u := Vector3.UP.cross(axis).normalized()
	var v := axis.cross(u)
	for i in 7:
		var path := [base - axis * 14 + Vector3.UP * (0 if top else 29)]
		for j in 10:
			var t := j / 9.0
			var phase := TAU * i / 7.0 + 3.3 * t
			var radius := width * (0.22 + 0.55 * sin(PI * t))
			path.append(base + axis * (width * 1.61 * t) + radius * (u * cos(phase) + v * sin(phase)))
		path.append(base + axis * width * 1.42)
		_add(path, width * 0.45, width * 0.38)

func _mane(style: int) -> void:
	var wolf := style == 15
	var wave := style == 17
	for i in 17:
		var x := (i - 8) / 8.0
		var spread := absf(x)
		var depth := 109 - 74 * spread * spread
		var length := (471 if wave else 398 if style == 14 else 260) - (158 if wolf else 36) * spread + 28 * cos(i * 2.47)
		# Grow the back curtain from the crown meridians and overlap the
		# shorter shell before it ends. Alternate the heights of the layers.
		var strand := sin(i * 2.4)
		var path := [Vector3(x * 67, _rim + 5 if _hat else 124, depth * 0.51)]
		if not _hat:
			path.append(Vector3(x * 98, 88 + 7 * strand, depth * 0.97))
		path.append(Vector3(111 * x, (_rim - 22 if _hat else 40) + strand * 9, depth + 12 + strand * 6))
		for j in 10:
			var t := j / 9.0
			var bend := sin(PI * (3.4 if wave else 1.3) * t + x * 1.22 + strand * 0.28)
			var span := (116 + t * (61 if wave else 35)) * x
			span += bend * (30 if wave else 9) * smoothstep(0.02, 0.42, t)
			if wolf: span += x * 29 * t * t
			var z := depth + 24 + 59 * t + strand * 10
			z += (22 if wave else 12) * cos(4 * PI * t + x) * t
			path.append(Vector3(span, -length * t, z))
		_add(path, 20, 12)

# Retain the recipe's transported frames and shader UVs, sharing an octagonal
# ring at each sample. This avoids tessellating a cylinder per added braid.
func _sweep() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var uvs := PackedVector2Array()
	var flex := PackedVector2Array()
	var indices := PackedInt32Array()
	var n := SECTION.size()
	for lock in _locks:
		var spine: PackedVector3Array = lock.spine
		var radii: PackedVector2Array = lock.radii
		var shade := Color.WHITE.darkened(lock.shade * 0.58)
		for j in range(0, spine.size(), lock.stride):
			var w: Vector3 = lock.width_axes[j]
			var d: Vector3 = lock.depth_axes[j]
			var r := radii[j]
			var v := float(j) / (spine.size() - 1)
			# Height keeps separate plait sections moving together at their join.
			# Anchor the crown and restrict face-framing locks to a gentle sway.
			var bend := smoothstep(0.042, 0.407, _origin.y - spine[j].y)
			bend *= lerpf(0.20, 1.0, smoothstep(0.0, 0.06, spine[j].z - _origin.z))
			var start := points.size()
			for k in n:
				var p: Vector2 = SECTION[k]
				points.append(spine[j] + w * (p.x * r.x) + d * (p.y * r.y))
				normals.append((w * (p.x / r.x) + d * (p.y / r.y)).normalized())
				uvs.append(Vector2(p.x, v))
				flex.append(Vector2(bend, 1.0))
				shades.append(shade)
				if j == 0: continue
				var a := start + k
				var b := start + (k + 1) % n
				indices.append(a - n)
				indices.append(b - n)
				indices.append(a)
				indices.append(a)
				indices.append(b - n)
				indices.append(b)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = flex
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
