extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")

const FONT := preload("res://assets/ui_font.ttc")
const FIRST_WAIT := 4.0
const WARNING_TIME := 1.15
const HOLD_TIME := 11.0
const REPEAT_WAIT := 10.0
const PRESS_COOLDOWN := 0.65
const BELL_RADIUS := 1.43
const FACE_STANCE_REACH := 0.40
const FACE_STANCE_OFFSET := 0.72
const FACE_DECK_MARGIN := 0.24
const TERRAIN_MASK := 1
const ESCAPE_ECHO := 0.95
const INNER_ECHO := 0.36
const ARENA_BOUNDS := Rect2(-8.45, -7.20, 16.90, 14.40)
const FACES := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
const FACE_NAMES := ["东", "南", "西", "北"]
const OLD_BRONZE := Color("a06b51")
const ALERT := Color("ffb678")
const RIM := Color("ffd895")
const CRACK := Color("a8f2e7")
const PROFILE := [Vector2(1.43, 0.22), Vector2(1.38, 0.39), Vector2(1.16, 0.65),
	Vector2(1.03, 1.28), Vector2(0.88, 1.86), Vector2(0.60, 2.19), Vector2(0.35, 2.33)]

var bell_wait := FIRST_WAIT
var bell_warning := 0.0
var bell_left := 0.0
var bell_center := Vector3.ZERO
var bell_count := 0
var bell_side := -1
var bell_marked := false
var inner_hits := 0
var inner_wait := 0.0
var wrong_side := -1
var wrong_flash := 0.0
var bell_echo := 0.0

var _origin := Vector3.ZERO
var _inner_echo := 0.0
var _view: Node3D
var _warning: Node3D
var _warning_trace: MeshInstance3D
var _cage: Node3D
var _hint: Label3D
var _private_crack_visible := true
var _walls: Array[MeshInstance3D] = []
var _plates: Array[MeshInstance3D] = []
var _cracks: Array[Node3D] = []
var _echo: Node3D
var _echo_shell: Node3D
var _echo_ring: MeshInstance3D
var _echo_light: StandardMaterial3D
var _plate_bronze: StandardMaterial3D
var _plate_cracked: StandardMaterial3D
var _plate_wrong: StandardMaterial3D

func bind(parent: Node3D, origin: Vector3) -> void:
	clear()
	_origin = origin
	bell_center = origin
	_view = _anchor(parent, "BellPrison", Vector3.ZERO)
	_build_warning()
	_build_cage()
	_build_echo()
	_sync_view()

func clear() -> void:
	_release()
	bell_count = 0
	bell_wait = FIRST_WAIT
	if is_instance_valid(_view):
		_view.hide()
		_view.queue_free()
	_view = null
	_private_crack_visible = true
	_walls.clear()
	_plates.clear()
	_cracks.clear()

func held() -> bool:
	return bell_left > 0.0

func guard_paused() -> bool:
	return bell_warning > 0.0 or held()

func face_position(side: int) -> Vector3:
	if side < 0 or side >= FACES.size():
		return bell_center
	return bell_center + FACES[side] * BELL_RADIUS

func face_stance(side: int) -> Vector3:
	if side < 0 or side >= FACES.size():
		return Vector3.INF
	var axis: Vector3 = FACES[side]
	var at := face_position(side) + axis * FACE_STANCE_OFFSET
	var deck := ARENA_BOUNDS.grow(-FACE_DECK_MARGIN)
	var local := Vector2(at.x - _origin.x, at.z - _origin.z).clamp(deck.position, deck.end)
	var point := _origin + Vector3(local.x, 0, local.y)
	return point if (point - bell_center).dot(axis) > BELL_RADIUS + 0.08 else Vector3.INF

func set_crack_visible(visible: bool) -> void:
	if visible == _private_crack_visible:
		return
	_private_crack_visible = visible
	_sync_view()

func pick_face(camera: Camera3D, pointer: Vector2, excluded: RID) -> int:
	if not held() or not is_instance_valid(_cage) or not _cage.is_visible_in_tree() or not is_instance_valid(camera):
		return -1
	if not camera.is_inside_tree() or _cage.get_world_3d() != camera.get_world_3d() or not pointer.is_finite():
		return -1
	if not camera.get_viewport().get_visible_rect().has_point(pointer):
		return -1
	var origin := camera.project_position(pointer, camera.near)
	var end := camera.project_position(pointer, camera.far)
	var direction := origin.direction_to(end)
	var query := PhysicsRayQueryParameters3D.create(origin, end, TERRAIN_MASK)
	if excluded.is_valid():
		query.exclude = [excluded]
	var blocker := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var closest := origin.distance_to(blocker.get("position", end))
	var selected := -1
	for side in FACES.size():
		for part: MeshInstance3D in [_walls[side], _plates[side]]:
			if not part.is_visible_in_tree() or (part.layers & camera.cull_mask) == 0:
				continue
			var contact := _face_hit(part, origin, direction, closest)
			if contact < closest:
				closest = contact
				selected = side
	return selected

func _face_hit(part: MeshInstance3D, origin: Vector3, direction: Vector3, limit: float) -> float:
	var transform := part.global_transform
	var inverse := transform.affine_inverse()
	var hull := part.mesh.generate_triangle_mesh()
	var contact := hull.intersect_segment(inverse * origin, inverse * (origin + direction * limit))
	if contact.is_empty():
		return limit
	var point: Vector3 = transform * contact.position
	var normal: Vector3 = transform.basis * contact.normal
	var radial := point - bell_center
	radial.y = 0.0
	if normal.dot(radial) < 0.0:
		normal = -normal
	# A panel on the far side can show through the narrow seams, but its inner surface is not a target.
	return origin.distance_to(point) if direction.dot(normal) < -0.00001 else limit

func replica_frame() -> Dictionary:
	return {"center": bell_center, "warning": bell_warning, "left": bell_left, "side": bell_side, "count": bell_count,
		"marked": bell_marked, "inner_hits": inner_hits, "inner_wait": inner_wait, "wrong_side": wrong_side,
		"wrong_flash": wrong_flash, "inner_echo": _inner_echo, "echo": bell_echo}

func apply_replica(state: Dictionary) -> void:
	if state.is_empty():
		return
	bell_center = state.center
	bell_warning = float(state.warning)
	bell_left = float(state.left)
	bell_side = int(state.side)
	bell_count = int(state.get("count", bell_count))
	bell_marked = bool(state.marked)
	inner_hits = int(state.inner_hits)
	inner_wait = float(state.inner_wait)
	wrong_side = int(state.wrong_side)
	wrong_flash = float(state.wrong_flash)
	_inner_echo = float(state.inner_echo)
	bell_echo = float(state.echo)
	_sync_view()

func tick(delta: float, player: Vector3, guardian_alive: bool) -> String:
	inner_wait = _remaining(inner_wait, delta)
	wrong_flash = _remaining(wrong_flash, delta)
	_inner_echo = _remaining(_inner_echo, delta)
	bell_echo = _remaining(bell_echo, delta)
	var notice := ""
	if not guardian_alive:
		if guard_paused():
			_release()
	elif held():
		bell_left = _remaining(bell_left, delta)
		if bell_left <= 0.0:
			_release()
			notice = "回声散尽，钟罩自行解开。"
	elif bell_warning > 0.0:
		_track(player)
		bell_warning = _remaining(bell_warning, delta)
		if bell_warning <= 0.0:
			bell_left = HOLD_TIME
			bell_side = _choose_crack()
			notice = "%s侧钟壁露出裂纹，按 F 两次内震破钟。" % FACE_NAMES[bell_side]
	else:
		bell_wait = _remaining(bell_wait, delta)
		if bell_wait <= 0.0:
			bell_count += 1
			bell_warning = WARNING_TIME
			_track(player)
			notice = "沉钟锁定了你，钟罩即将落下。"
	_sync_view()
	return notice

static func _remaining(time: float, delta: float) -> float:
	var left := time - delta
	return left if left > 0.000001 else 0.0

func inside_press() -> String:
	if not held() or inner_wait > 0.0:
		return ""
	bell_marked = true
	inner_wait = PRESS_COOLDOWN
	inner_hits += 1
	if inner_hits == 2:
		_release(true)
		_sync_view()
		return "两次内震击穿裂面，钟牢已破。"
	_inner_echo = INNER_ECHO
	_sync_view()
	return "第一记内震震松了钟壁。等回声散去，再按 F。"

func strike_face(side: int, requires_mark := true) -> String:
	if not held() or (requires_mark and not bell_marked) or side < 0 or side >= FACES.size():
		return ""
	if side == bell_side:
		_release(true)
		_sync_view()
		return "裂面应声而碎，钟牢已破。"
	wrong_side = side
	wrong_flash = 0.85
	_sync_view()
	return "%s侧钟壁完好，寻带裂纹的一面。" % FACE_NAMES[side]

func _track(player: Vector3) -> void:
	var local := Vector2(player.x - _origin.x, player.z - _origin.z)
	var edge := ARENA_BOUNDS.end
	local = local.clamp(ARENA_BOUNDS.position, edge)
	bell_center = _origin + Vector3(local.x, 0, local.y)

func _choose_crack() -> int:
	var local := Vector2(bell_center.x - _origin.x, bell_center.z - _origin.z)
	var access := ARENA_BOUNDS.grow(0.001)
	var candidates: Array[int] = []
	for index in FACES.size():
		var direction: Vector3 = FACES[index]
		if access.has_point(local + Vector2(direction.x, direction.z) * (BELL_RADIUS + 1.17)):
			candidates.append(index)
	if candidates.is_empty():
		return 0 if local.x < 0.0 else 2
	return candidates[randi_range(0, candidates.size() - 1)]

func _release(broken := false) -> void:
	bell_wait = REPEAT_WAIT
	bell_warning = 0.0
	bell_left = 0.0
	bell_side = -1
	bell_marked = false
	inner_hits = 0
	inner_wait = 0.0
	wrong_side = -1
	wrong_flash = 0.0
	_inner_echo = 0.0
	bell_echo = ESCAPE_ECHO if broken else 0.0

func _sync_view() -> void:
	if not is_instance_valid(_view):
		return
	var active := guard_paused() or bell_echo > 0.0
	_view.visible = active
	if not active:
		return
	if _view.is_inside_tree():
		_view.global_position = bell_center
	else:
		_view.position = bell_center
	_warning.visible = bell_warning > 0.0
	_cage.visible = held()
	if _warning.visible:
		var remaining := bell_warning / WARNING_TIME
		var radius := lerpf(0.22, 1.0, remaining)
		_warning_trace.scale = Vector3(radius, 1.0, radius)
	if _cage.visible:
		var text := "F  内震  %d / 2" % inner_hits if inner_wait <= 0.0 else "钟壁余震  %d / 2" % inner_hits
		if not _private_crack_visible:
			text = "左键点裂面 · F 敲击" if bell_marked else "左键选钟壁"
		if _hint.text != text:
			_hint.text = text
		for i in FACES.size():
			var weak := i == bell_side and (_private_crack_visible or bell_marked)
			_cracks[i].visible = weak
			_plates[i].material_override = _plate_cracked if weak else _plate_bronze
			if i == wrong_side and wrong_flash > 0.0:
				_plates[i].material_override = _plate_wrong
	_echo.visible = bell_echo > 0.0 or _inner_echo > 0.0
	if _echo.visible:
		var broken := bell_echo > 0.0
		var energy := bell_echo / ESCAPE_ECHO if broken else _inner_echo / INNER_ECHO
		var ripples := lerpf(1.74 if broken else 1.18, 0.80, energy)
		_echo_ring.scale = Vector3(ripples, 1.0, ripples)
		_echo_shell.visible = broken
		_echo_shell.scale = Vector3(ripples, 0.86 + energy * 0.14, ripples)
		_echo_light.albedo_color = Color(CRACK, energy * 0.88)

func _build_warning() -> void:
	_warning = _anchor(_view, "Warning", Vector3.ZERO)
	var edge := _paint(ALERT, true)
	_ring(_warning, BELL_RADIUS, 0.052, 0.19, edge)
	_warning_trace = _ring(_warning, BELL_RADIUS - 0.16, 0.025, 0.196, _paint(RIM, true))
	for index in 8:
		var angle := float(index) * TAU / 8.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var marker := _box(_warning, radial * (BELL_RADIUS + 0.14) + Vector3.UP * 0.18,
			Vector3(0.044, 0.035, 0.18), edge)
		marker.rotation.y = angle
	_label(_warning, "钟罩将落", Vector3.UP * 2.30, ALERT)

func _build_cage() -> void:
	_cage = _anchor(_view, "Cage", Vector3.ZERO)
	var rim_paint := _paint(RIM, true)
	var rib_paint := _paint(OLD_BRONZE.lightened(0.11), true)
	var wall_paint := _paint(Color(0.92, 0.47, 0.29, 0.125), true)
	wall_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plate_bronze = _paint(Color("8a5e4d"), true)
	_plate_cracked = _paint(Color("486765"), true)
	_plate_wrong = _paint(Color("ef776f"), true)
	var crack_paint := _paint(CRACK, true)
	_ring(_cage, BELL_RADIUS, 0.063, 0.23, rim_paint)
	_ring(_cage, 1.24, 0.034, 0.48, rib_paint)
	_ring(_cage, 0.67, 0.035, 2.13, rib_paint)
	_ring(_cage, 0.35, 0.049, 2.33, rim_paint)
	var finial := _ring(_cage, 0.17, 0.035, 2.51, rim_paint)
	finial.rotation.z = PI * 0.5
	_hint = _label(_cage, "F  内震  0 / 2", Vector3.UP * 2.84, RIM)
	var panel_mesh := _build_panel_mesh()
	for index in FACES.size():
		var normal: Vector3 = FACES[index]
		var face := _anchor(_cage, "%sPlate" % FACE_NAMES[index], Vector3.ZERO)
		face.rotation.y = atan2(normal.x, normal.z)
		var wall := _mesh(face, panel_mesh, Vector3.ZERO, wall_paint)
		wall.name = "Wall"
		_walls.append(wall)
		for i in range(1, PROFILE.size()):
			var top: Vector2 = PROFILE[i]
			var bottom: Vector2 = PROFILE[i - 1]
			_stroke(face, Vector3(0, bottom.y, bottom.x), Vector3(0, top.y, top.x), 0.025, rib_paint)
		var plate := _box(face, Vector3(0, 1.12, 1.14), Vector3(0.48, 0.48, 0.064), _plate_bronze)
		plate.rotation.z = PI * 0.25
		var frame := _box(face, Vector3(0, 1.12, 1.13), Vector3(0.53, 0.53, 0.039), rim_paint)
		frame.rotation.z = PI * 0.25
		_plates.append(plate)
		var crack := _anchor(face, "Crack", Vector3(0, 1.12, 1.14))
		for edge: float in [-0.043, 0.043]:
			_crack_mesh(crack, edge, crack_paint)
		_label(crack, "%s侧裂面" % FACE_NAMES[index], Vector3(0, 0.54, 0.05), CRACK)
		_cracks.append(crack)

func _build_echo() -> void:
	_echo = _anchor(_view, "ReleaseEcho", Vector3.ZERO)
	_echo_light = _paint(Color(CRACK, 0.88), true)
	_echo_ring = _ring(_echo, BELL_RADIUS, 0.061, 0.30, _echo_light)
	_echo_shell = _anchor(_echo, "Shards", Vector3.ZERO)
	for i in 12:
		var angle := float(i) * TAU / 12.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		var at := radial * lerpf(0.87, BELL_RADIUS, float(i % 4) / 3.0)
		at.y = 0.52 + float(i % 5) * 0.28
		var chip := _box(_echo_shell, at, Vector3(0.052, 0.17, 0.047), _echo_light)
		chip.rotation = Vector3(0.19 + i * 0.14, angle, -0.4 + i * 0.22)

static func _build_panel_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for section in 8:
		var heading := lerpf(-0.766, 0.766, float(section) / 8.0)
		var next := lerpf(-0.766, 0.766, float(section + 1) / 8.0)
		for index in range(1, PROFILE.size()):
			var lower: Vector2 = PROFILE[index - 1]
			var upper: Vector2 = PROFILE[index]
			var a := Vector3(sin(heading) * lower.x, lower.y, cos(heading) * lower.x)
			var b := Vector3(sin(next) * lower.x, lower.y, cos(next) * lower.x)
			var c := Vector3(sin(next) * upper.x, upper.y, cos(next) * upper.x)
			var d := Vector3(sin(heading) * upper.x, upper.y, cos(heading) * upper.x)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

static func _crack_mesh(parent: Node3D, depth: float, paint: Material) -> void:
	var start := Vector3(-0.078, 0.258, depth)
	var notch := Vector3(0.004, 0.112, depth)
	var turn := Vector3(-0.057, 0.044, depth)
	var join := Vector3(0.062, -0.024, depth)
	var heel := Vector3(0.013, -0.211, depth)
	_stroke(parent, start, notch, 0.023, paint)
	_stroke(parent, notch, turn, 0.023, paint)
	_stroke(parent, turn, join, 0.028, paint)
	_stroke(parent, join, heel, 0.025, paint)
	_stroke(parent, join, Vector3(0.19, -0.108, depth), 0.016, paint)
	_stroke(parent, turn, Vector3(-0.18, -0.007, depth), 0.016, paint)

static func _stroke(parent: Node3D, start: Vector3, end: Vector3, width: float, paint: Material) -> void:
	var axis := end - start
	var beam := _box(parent, start.lerp(end, 0.5), Vector3(width, axis.length(), width), paint)
	beam.quaternion = Quaternion(Vector3.UP, axis.normalized())

static func _label(parent: Node3D, title: String, at: Vector3, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.font = FONT
	label.font_size = 40
	label.pixel_size = 0.0058
	label.outline_size = 8
	label.modulate = tint
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	return label

static func _ring(parent: Node3D, radius: float, width: float, y: float, paint: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = radius - width
	torus.outer_radius = radius + width
	torus.rings = 48
	torus.ring_segments = 6
	return _mesh(parent, torus, Vector3.UP * y, paint)

static func _box(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(size), at, paint)

static func _mesh(parent: Node3D, geometry: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.position = at
	mesh.material_override = paint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

static func _paint(tint: Color, unlit: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	if unlit:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if tint.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint

static func _anchor(parent: Node3D, title: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = at
	parent.add_child(node)
	return node
