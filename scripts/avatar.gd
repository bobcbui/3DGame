class_name MorphAvatar
extends Node3D
## Self-contained, editable anime bust. All geometry is native Godot ArrayMesh.

var model: Node3D
var head: Node3D
var settings: Dictionary
var skin: StandardMaterial3D
var hair: StandardMaterial3D
var hair_light: StandardMaterial3D
var ink: StandardMaterial3D
var cloth: StandardMaterial3D
var gold: StandardMaterial3D
var rx := 0.68
var ry := 0.84
var cy := 2.83
var rz := 0.56
var lower_ry := 0.84

static func defaults() -> Dictionary:
	return {
		"face_width": 50.0, "face_length": 50.0, "jaw": 42.0, "chin": 45.0,
		"eye_size": 55.0, "eye_space": 50.0, "eye_tilt": 55.0, "eye_height": 50.0,
		"nose_height": 45.0, "nose_size": 40.0, "mouth_width": 45.0, "smile": 60.0,
		"hair_length": 65.0, "hair_volume": 50.0, "bangs": 0,
		"blush": 45.0, "brow": 50.0,
		"skin_color": "#f9dacb", "hair_color": "#b1a1c6", "eye_color": "#6a9d91",
		"outfit_color": "#443e59", "name": "未命名角色", "preset": 0
	}

func mat(color: Color, roughness: float = 0.8, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func build(data: Dictionary) -> void:
	settings = data.duplicate(true)
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	model = Node3D.new()
	add_child(model)
	skin = mat(Color(data.skin_color))
	hair = mat(Color(data.hair_color))
	hair_light = mat(Color(data.hair_color).lightened(0.18))
	ink = mat(Color("463a51"), 1.0, true)
	cloth = mat(Color(data.outfit_color))
	gold = mat(Color("d7b785"), 0.45)
	rx = 0.68 * lerpf(0.88, 1.12, data.face_width / 100.0)
	ry = 0.84 * lerpf(0.9, 1.1, data.face_length / 100.0)
	lower_ry = ry * lerpf(0.91, 1.10, data.chin / 100.0)
	_build_body()
	head = Node3D.new()
	model.add_child(head)
	_build_head()
	_build_hair()
	_build_face()
	_build_accessories()

func mesh_node(mesh: Mesh, material: Material, parent: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	parent.add_child(n)
	return n

func ball(pos: Vector3, dimensions: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 40
	sphere.rings = 24
	var n := mesh_node(sphere, material, parent)
	n.position = pos
	n.scale = dimensions
	return n

func surface(vertices: PackedVector3Array, indices: PackedInt32Array, material: Material, parent: Node3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		st.add_vertex(vertices[index])
	st.generate_normals()
	st.index()
	return mesh_node(st.commit(), material, parent)

func tube(points: PackedVector3Array, radius: float, material: Material, parent: Node3D) -> MeshInstance3D:
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	for i in points.size():
		var tangent := points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]
		var side := tangent.cross(Vector3.FORWARD).normalized()
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		var other := tangent.normalized().cross(side)
		for j in 8:
			var angle := TAU * j / 8.0
			v.append(points[i] + radius * (cos(angle) * side + sin(angle) * other))
			if i > 0:
				var a := (i - 1) * 8 + j
				var b := (i - 1) * 8 + (j + 1) % 8
				var c := i * 8 + j
				var d := i * 8 + (j + 1) % 8
				ids.append_array([a, c, b, b, c, d])
	return surface(v, ids, material, parent)

func _head_ring(y: float) -> Vector2:
	var t := clampf((y - cy) / (lower_ry if y < cy else ry), -1.0, 1.0)
	var ring := sqrt(maxf(0.0, 1.0 - t * t))
	var jaw_factor := lerpf(0.72, 1.0, smoothstep(-0.9, -0.15, t))
	jaw_factor = lerpf(jaw_factor, 1.0, float(settings.jaw) / 170.0)
	return Vector2(rx * ring * jaw_factor, rz * pow(ring, 0.8))

func face_z(x: float, y: float) -> float:
	var ring := _head_ring(y)
	return ring.y * pow(maxf(0.001, 1.0 - pow(x / maxf(0.01, ring.x), 2)), 0.38)

func _build_head() -> void:
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	for i in 49:
		var latitude := cos(PI * i / 48.0)
		var y := cy + (lower_ry if latitude < 0 else ry) * latitude
		var ring := _head_ring(y)
		for j in 65:
			var a := TAU * j / 64.0
			var z := ring.y * signf(cos(a)) * pow(absf(cos(a)), 0.76)
			v.append(Vector3(ring.x * sin(a), y, z))
			if i < 48 and j < 64:
				var k := i * 65 + j
				ids.append_array([k, k + 1, k + 65, k + 1, k + 66, k + 65])
	surface(v, ids, skin, head)
	for side: int in [-1, 1]:
		ball(Vector3(side * rx * 0.95, 2.73, 0.0), Vector3(0.22, 0.31, 0.22), skin, head)
		ball(Vector3(side * rx * 1.01, 2.73, 0.085), Vector3(0.10, 0.19, 0.10), mat(Color(settings.skin_color).darkened(0.12)), head)

func _build_body() -> void:
	# Tailored high collar uniform with rounded shoulder silhouette.
	ball(Vector3(0, 1.90, 0), Vector3(0.38, 0.75, 0.37), skin, model)
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	var rings := [Vector3(0.63, 0.55, 0.31), Vector3(0.66, 0.78, 0.33), Vector3(0.81, 1.17, 0.40), Vector3(0.94, 1.48, 0.31), Vector3(0.73, 1.68, 0.28), Vector3(0.24, 1.82, 0.22)]
	for i in rings.size():
		for j in 65:
			var a := j * TAU / 64.0
			v.append(Vector3(rings[i].x * sin(a), rings[i].y, rings[i].z * cos(a)))
			if i > 0 and j < 64:
				var k := (i - 1) * 65 + j
				ids.append_array([k, k + 65, k + 1, k + 1, k + 65, k + 66])
	surface(v, ids, cloth, model)
	var ivory := mat(Color("f2e9e0"))
	for side: int in [-1, 1]:
		var shoulder := ball(Vector3(side * 0.84, 1.27, -0.015), Vector3(0.53, 0.83, 0.59), cloth, model)
		shoulder.rotation.z = side * 0.22
		var lapel := PackedVector3Array([Vector3(side * 0.20, 1.88, 0.20), Vector3(side * 0.57, 1.71, 0.22), Vector3(side * 0.31, 1.28, 0.41), Vector3(side * 0.075, 1.58, 0.38)])
		surface(lapel, PackedInt32Array([0, 1, 2, 0, 2, 3]), ivory, model)
		tube(PackedVector3Array([lapel[0], lapel[1], lapel[2]]), 0.014, gold, model)
		# Fine gold epaulet seam.
		tube(PackedVector3Array([Vector3(side * 0.60, 1.65, 0.25), Vector3(side * 0.83, 1.58, 0.29), Vector3(side * 1.0, 1.43, 0.25)]), 0.012, gold, model)
	tube(PackedVector3Array([Vector3(0, 1.40, 0.406), Vector3(0, 0.60, 0.325)]), 0.010, gold, model)
	for y in [1.12, 0.90, 0.68]:
		ball(Vector3(0.085, y, 0.40 if y > 1 else 0.35), Vector3(0.055, 0.055, 0.025), gold, model)
	var ribbon := mat(Color("a6b8ad"))
	for side: int in [-1, 1]:
		surface(PackedVector3Array([Vector3(0, 1.62, 0.44), Vector3(side * 0.26, 1.70, 0.40), Vector3(side * 0.24, 1.47, 0.44)]), PackedInt32Array([0, 1, 2]), ribbon, model)
	ball(Vector3(0, 1.61, 0.47), Vector3(0.13, 0.17, 0.07), gold, model)
	ball(Vector3(0, 1.61, 0.51), Vector3(0.085, 0.115, 0.03), mat(Color(settings.eye_color), 0.25), model)

func _build_hair() -> void:
	var volume := lerpf(0.95, 1.10, float(settings.hair_volume) / 100.0)
	var length := lerpf(0.65, 1.65, float(settings.hair_length) / 100.0)
	# Hair cap: an open shell, with a higher hairline at the forehead.
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	for i in 33:
		for j in 81:
			var a := TAU * j / 80.0
			var front := smoothstep(-0.15, 0.60, cos(a))
			var max_theta := lerpf(2.42, 1.10, front)
			var theta := max_theta * i / 32.0
			v.append(Vector3((rx + 0.08) * sin(theta) * sin(a) * volume, cy + (ry + 0.07) * cos(theta), (rz + 0.09) * sin(theta) * cos(a)))
			if i > 0 and j < 80:
				var k := (i - 1) * 81 + j
				ids.append_array([k, k + 1, k + 81, k + 1, k + 82, k + 81])
	surface(v, ids, hair, head)
	# Layered locks form a complete silhouette around the head, including the back.
	for i in 17:
		var a := 0.83 + (TAU - 1.66) * i / 16.0
		var p := Vector3(sin(a) * (rx + 0.03) * volume, 3.18, cos(a) * (rz + 0.075))
		var end := Vector3(sin(a) * (rx + 0.09) * volume, 2.65 - length + 0.13 * sin(i * 2.4), cos(a) * (rz + 0.15))
		_lock(p + Vector3(-0.07 * sin(a), 0.22, -0.05 * cos(a)), p.lerp(end, 0.38) + Vector3(sin(a) * 0.11, 0, cos(a) * 0.1), end, 0.15 + 0.025 * sin(i), hair_light if i % 4 == 1 else hair)
	# Swept fringe: overlapping tapered sculpted ribbons rather than flat triangles.
	var style := int(settings.bangs)
	if style == 0:
		_lock(Vector3(-0.23, 3.58, 0.40), Vector3(-0.34, 3.35, 0.61), Vector3(-0.53, 3.02, 0.48), 0.17, hair)
		_lock(Vector3(-0.10, 3.64, 0.35), Vector3(0.02, 3.41, 0.64), Vector3(0.30, 3.13, 0.58), 0.23, hair_light)
		_lock(Vector3(0.03, 3.62, 0.31), Vector3(0.33, 3.43, 0.61), Vector3(0.58, 3.02, 0.43), 0.17, hair)
		_lock(Vector3(-0.40, 3.45, 0.43), Vector3(-0.61, 3.09, 0.39), Vector3(-0.64, 2.61, 0.25), 0.10, hair_light)
	else:
		for i in 7:
			var x := (i - 3) * 0.155
			var end_y := 3.08 + (0.05 * absf(i - 3) if style == 1 else -0.09 * sin(i * 1.7))
			_lock(Vector3(x * 0.6, 3.59, 0.40), Vector3(x, 3.36, 0.63), Vector3(x + 0.045, end_y, face_z(x, end_y) + 0.085), 0.145, hair_light if i % 3 == 0 else hair)
	# Long face-framing pieces.
	for side: int in [-1, 1]:
		_lock(Vector3(side * 0.62, 3.38, 0.27), Vector3(side * (rx + 0.07), 2.80, 0.23), Vector3(side * (rx + 0.035), 2.50 - length * 0.54, 0.31), 0.12, hair_light)
		_lock(Vector3(side * 0.62, 3.30, 0.14), Vector3(side * (rx + 0.16), 2.55, 0.12), Vector3(side * (rx + 0.10), 2.40 - length * 0.68, 0.18), 0.16, hair)

func _lock(start: Vector3, middle: Vector3, end: Vector3, width: float, material: Material) -> void:
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	for i in 25:
		var t := i / 24.0
		var p := (1.0 - t) * (1.0 - t) * start + 2.0 * (1.0 - t) * t * middle + t * t * end
		var tangent := (2.0 * (1 - t) * (middle - start) + 2.0 * t * (end - middle)).normalized()
		var side := tangent.cross(Vector3.FORWARD).normalized()
		var w := width * pow(maxf(0.006, sin(PI * (0.12 + t * 0.88))), 0.65)
		for j in 9:
			var a := TAU * j / 8.0
			v.append(p + side * cos(a) * w + Vector3(0, 0, 1) * sin(a) * w * 0.35)
			if i > 0 and j < 8:
				var k := (i - 1) * 9 + j
				ids.append_array([k, k + 1, k + 9, k + 1, k + 10, k + 9])
	surface(v, ids, material, head)
	# A thin luminous streak follows the shape of each lock.
	var streak := PackedVector3Array()
	for i in 13:
		var t := 0.18 + i / 12.0 * 0.55
		var p := (1.0 - t) * (1.0 - t) * start + 2.0 * (1.0 - t) * t * middle + t * t * end
		p.z += width * 0.34 + 0.005
		streak.append(p)
	tube(streak, 0.006, hair_light, head)

func _patch(cx: float, yy: float, width: float, height: float, material: Material, offset: float = 0.02, angle: float = 0.0) -> void:
	var v := PackedVector3Array([Vector3(cx, yy, face_z(cx, yy) + offset)])
	var ids := PackedInt32Array()
	for i in 49:
		var a := TAU * i / 48.0
		var x := width * cos(a)
		var y := height * sin(a)
		var xx := cx + x * cos(angle) - y * sin(angle)
		var y2 := yy + x * sin(angle) + y * cos(angle)
		v.append(Vector3(xx, y2, face_z(xx, y2) + offset))
		if i > 0:
			ids.append_array([0, i, i + 1])
	surface(v, ids, material, head)

func _build_face() -> void:
	var eye_scale := lerpf(0.78, 1.24, float(settings.eye_size) / 100.0)
	var eye_y := 2.82 + (float(settings.eye_height) - 50) * 0.0018
	var spacing := lerpf(0.25, 0.34, float(settings.eye_space) / 100.0) * rx / 0.68
	var iris_color := Color(settings.eye_color)
	var white := mat(Color("fff8f3"), 0.8, true)
	var dark_iris := mat(iris_color.darkened(0.50), 0.6, true)
	var iris_mat := mat(iris_color, 0.6, true)
	var pupil := mat(iris_color.darkened(0.78), 0.6, true)
	var highlight := mat(Color.WHITE, 0.4, true)
	for side: int in [-1, 1]:
		var cx := side * spacing
		var w := 0.215 * eye_scale * rx / 0.68
		var h := 0.132 * eye_scale
		var tilt := side * lerpf(-0.10, 0.18, float(settings.eye_tilt) / 100.0)
		var v := PackedVector3Array([Vector3(cx, eye_y, face_z(cx, eye_y) + 0.020)])
		var ids := PackedInt32Array()
		var upper := PackedVector3Array()
		var lower := PackedVector3Array()
		for i in 49:
			var a := TAU * i / 48.0
			var xx := w * cos(a)
			var yy := h * sin(a) * pow(absf(sin(a)), 0.30)
			var x := cx + xx
			var y := eye_y + yy + xx * tilt
			v.append(Vector3(x, y, face_z(x, y) + 0.024))
			if i > 0:
				ids.append_array([0, i, i + 1])
		for i in 25:
			var t := i / 24.0
			var x := cx + lerpf(-w, w, t)
			var y_top := eye_y + h * pow(sin(t * PI), 0.80) + (x - cx) * tilt
			var y_bot := eye_y - h * 0.88 * pow(sin(t * PI), 0.80) + (x - cx) * tilt
			upper.append(Vector3(x, y_top, face_z(x, y_top) + 0.047))
			lower.append(Vector3(x, y_bot, face_z(x, y_bot) + 0.040))
		surface(v, ids, white, head)
		_patch(cx, eye_y - 0.007, 0.095 * eye_scale, 0.122 * eye_scale, dark_iris, 0.033)
		_patch(cx, eye_y - 0.025, 0.080 * eye_scale, 0.098 * eye_scale, iris_mat, 0.037)
		_patch(cx, eye_y + 0.009, 0.040 * eye_scale, 0.080 * eye_scale, pupil, 0.041)
		_patch(cx, eye_y - 0.073, 0.046 * eye_scale, 0.021 * eye_scale, mat(iris_color.lightened(0.45), 1.0, true), 0.044)
		_patch(cx - 0.030, eye_y + 0.047, 0.026 * eye_scale, 0.032 * eye_scale, highlight, 0.048)
		_patch(cx + 0.040, eye_y - 0.035, 0.012 * eye_scale, 0.015 * eye_scale, highlight, 0.048)
		tube(upper, 0.016, ink, head)
		tube(lower, 0.007, mat(Color("a37179"), 1.0, true), head)
		var outer := cx + side * w
		var oy := eye_y + side * w * tilt
		tube(PackedVector3Array([Vector3(outer - side * 0.04, oy + 0.055, face_z(outer - side * 0.04, oy + 0.055) + 0.05), Vector3(outer, oy, face_z(outer, oy) + 0.05), Vector3(outer + side * 0.06, oy + 0.05, face_z(outer + side * 0.06, oy + 0.05) + 0.025)]), 0.013, ink, head)
		# Fine eyebrows sit above the large eyes.
		var brow_points := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			var x := cx + (t - 0.5) * 0.32
			var y := eye_y + 0.225 + 0.035 * sin(t * PI) + (float(settings.brow) - 50) * 0.001
			brow_points.append(Vector3(x, y, face_z(x, y) + 0.025))
		tube(brow_points, 0.010, mat(Color(settings.hair_color).darkened(0.38), 1, true), head)
		# Nested soft blush discs make a gentle painted gradient.
		for i in range(5, 0, -1):
			var strength := float(settings.blush) / 100.0 * (0.09 + (5 - i) * 0.012)
			var tint := Color(settings.skin_color).lerp(Color("e59b9d"), strength)
			_patch(side * 0.39, 2.59, 0.09 + i * 0.012, 0.025 + i * 0.008, mat(tint, 1), 0.009 + (5 - i) * 0.001)
	var nose_y := 2.59 + (float(settings.nose_height) - 50) * 0.0015
	var nose_size := lerpf(0.7, 1.4, float(settings.nose_size) / 100.0)
	ball(Vector3(0, nose_y, face_z(0, nose_y) - 0.012), Vector3(0.10 * nose_size, 0.15 * nose_size, 0.16 * nose_size), skin, head)
	var mouth := PackedVector3Array()
	var mouth_w := lerpf(0.07, 0.145, float(settings.mouth_width) / 100.0)
	for i in 21:
		var x := lerpf(-mouth_w, mouth_w, i / 20.0)
		var y := 2.365 + (pow(x / mouth_w, 2) - 0.5) * lerpf(-0.018, 0.037, float(settings.smile) / 100.0)
		mouth.append(Vector3(x, y, face_z(x, y) + 0.018))
	tube(mouth, 0.008, mat(Color("a96876"), 1.0, true), head)
	_patch(0, 2.335, 0.055, 0.012, mat(Color("edb6ae"), 1, true), 0.011)

func _build_accessories() -> void:
	# Small pearl earrings and a geometric hair pin.
	for side in [-1, 1]:
		ball(Vector3(side * (rx + 0.015), 2.57, 0.18), Vector3(0.055, 0.055, 0.055), gold, head)
		tube(PackedVector3Array([Vector3(side * (rx + 0.015), 2.56, 0.18), Vector3(side * (rx + 0.015), 2.43, 0.18)]), 0.009, gold, head)
		ball(Vector3(side * (rx + 0.015), 2.42, 0.18), Vector3(0.073, 0.10, 0.073), mat(Color("fff0da"), 0.3), head)
	var x := 0.56
	tube(PackedVector3Array([Vector3(x - 0.04, 3.27, 0.56), Vector3(x + 0.05, 3.18, 0.51)]), 0.017, gold, head)
	tube(PackedVector3Array([Vector3(x, 3.30, 0.55), Vector3(x + 0.09, 3.21, 0.49)]), 0.017, gold, head)
