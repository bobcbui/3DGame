extends Node3D
## Persistent ward and guard visuals. Combat remains owned by the session.

const WARD_COLOR := Color("efce8a")
const GUARD_COLOR := Color("a6ebc0")

static var _ward_mesh: ImmediateMesh
static var _guard_mesh: ImmediateMesh

var predict_expiry := false
var _ward_health := 0.0
var _ward_left := 0.0
var _guard_left := 0.0
var _ward_peak := 0.0
var _clock := 0.0
var _ward: MeshInstance3D
var _guard: MeshInstance3D
var _ward_paint: StandardMaterial3D
var _guard_paint: StandardMaterial3D

func _ready() -> void:
	_build()
	_update_visibility()

func sync(ward_health: float, ward_left: float, guard_left: float) -> void:
	_build()
	_ward_health = _positive(ward_health)
	var remaining := _positive(ward_left)
	if _ward_health <= 0.0 or remaining <= 0.0:
		_ward_peak = 0.0
	elif remaining > _ward_left + 0.24:
		_ward_peak = _ward_health
	else:
		_ward_peak = maxf(_ward_peak, _ward_health)
	_ward_left = remaining
	_guard_left = _positive(guard_left)
	_update_visibility()
	_update_appearance()

func ward_active() -> bool:
	return _ward_health > 0.0 and _ward_left > 0.0

func guard_active() -> bool:
	return _guard_left > 0.0

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, TAU * 20.0)
	if predict_expiry:
		_ward_left = maxf(0.0, _ward_left - delta)
		_guard_left = maxf(0.0, _guard_left - delta)
		_update_visibility()
	_update_appearance()

func _update_visibility() -> void:
	_ward.visible = ward_active()
	_guard.visible = guard_active()
	visible = _ward.visible or _guard.visible
	set_process(visible)

func _update_appearance() -> void:
	if _ward.visible:
		var fullness := _ward_health / maxf(_ward_peak, _ward_health)
		var fade := lerpf(0.38, 1.0, smoothstep(0.0, 0.52, _ward_left))
		_ward_paint.albedo_color = Color(WARD_COLOR, fade * lerpf(0.53, 0.89, fullness))
		_ward.rotation.y = _clock * 0.40
	if _guard.visible:
		var fade := lerpf(0.40, 1.0, smoothstep(0.0, 0.37, _guard_left))
		_guard_paint.albedo_color = Color(GUARD_COLOR, fade * (0.78 + 0.08 * sin(_clock * 4.0)))
		_guard.rotation.y = -_clock * 0.55

func _build() -> void:
	if _ward != null:
		return
	if _ward_mesh == null:
		_ward_mesh = _make_ward()
		_guard_mesh = _make_guard()
	_ward_paint = _paint()
	_guard_paint = _paint()
	_ward = _attach_effect("WardShell", _ward_mesh, _ward_paint)
	_guard = _attach_effect("GuardRing", _guard_mesh, _guard_paint)

func _attach_effect(label: String, mesh: ImmediateMesh, paint: Material) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = mesh
	view.material_override = paint
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.hide()
	add_child(view)
	return view

static func _paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	return paint

static func _make_ward() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_arc(mesh, 0.93, 0.075, 0.022, 0.0, TAU, 52, 0.34)
	for i in 6:
		var angle := TAU * i / 6.0
		_arc(mesh, 0.99, 0.097, 0.048, angle - 0.32, 0.64, 7, 0.83)
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var edge := radial.cross(Vector3.UP)
		var foot := radial * 0.93 + Vector3.UP * 0.11
		var peak := radial * 0.75 + Vector3.UP * 0.64
		for side: float in [-1.0, 1.0]:
			var bottom := foot + edge * side * 0.092
			var corner := radial * 0.86 + Vector3.UP * 0.40 + edge * side * 0.22
			_triangle(mesh, foot, corner, peak, 0.14)
			_triangle(mesh, corner, bottom, foot, 0.18)
			_triangle(mesh, bottom, corner, corner - edge * side * 0.024, 0.84)
			_triangle(mesh, corner, peak, peak - Vector3.UP * 0.072, 0.72)
	mesh.surface_end()
	return mesh

static func _make_guard() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_arc(mesh, 0.46, 0.085, 0.024, 0.0, TAU, 40, 0.51)
	for i in 3:
		var angle := TAU * i / 3.0
		_arc(mesh, 0.63, 0.108, 0.060, angle - 0.68, 1.36, 11, 0.89)
		_arc(mesh, 0.64, 0.58, 0.038, angle - 0.46, 0.92, 9, 0.61)
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var edge := radial.cross(Vector3.UP)
		var tip := radial * 0.57 + Vector3.UP * 0.80
		var foot := radial * 0.65 + Vector3.UP * 0.35
		_triangle(mesh, foot + edge * 0.076, foot - edge * 0.076, tip, 0.77)
	mesh.surface_end()
	return mesh

static func _arc(mesh: ImmediateMesh, radius: float, height: float, width: float, start: float,
		span: float, steps: int, alpha: float) -> void:
	for i in steps:
		var a := start + span * i / steps
		var b := start + span * (i + 1) / steps
		var first := Vector3(cos(a), 0.0, sin(a))
		var last := Vector3(cos(b), 0.0, sin(b))
		var lift := Vector3.UP * height
		var inner_a := first * (radius - width * 0.5) + lift
		var inner_b := last * (radius - width * 0.5) + lift
		var outer_a := first * (radius + width * 0.5) + lift
		var outer_b := last * (radius + width * 0.5) + lift
		_triangle(mesh, inner_a, inner_b, outer_a, alpha)
		_triangle(mesh, outer_a, inner_b, outer_b, alpha)

static func _triangle(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, alpha: float) -> void:
	for point: Vector3 in [a, b, c]:
		mesh.surface_set_color(Color(1.0, 1.0, 1.0, alpha))
		mesh.surface_add_vertex(point)

static func _positive(value: float) -> float:
	return maxf(0.0, value) if is_finite(value) else 0.0
