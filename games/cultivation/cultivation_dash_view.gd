extends RefCounted
## A short wind wake along movement segments that actually completed.

const LAYER_NAME := "CultivationDashTrails"
const FADE_TIME := 0.21
const MAX_MARKS := 32
const MIN_DISTANCE := 0.035
const POSITIONS := [0.0, 0.24, 0.64, 1.0]
const WIDTHS := [0.0, 0.52, 1.0, 0.0]
const OPACITIES := [0.12, 0.65, 1.0, 0.25]

static var _wind_mesh: ImmediateMesh

static func show_step(world: Node3D, start: Vector3, end: Vector3, tint: Color) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(world) or not world.is_inside_tree():
		return
	if not start.is_finite() or not end.is_finite():
		return
	var segment := end - start
	if Vector2(segment.x, segment.z).length_squared() < MIN_DISTANCE * MIN_DISTANCE:
		return

	var layer := world.get_node_or_null(LAYER_NAME) as Node3D
	if layer == null:
		layer = Node3D.new()
		layer.name = LAYER_NAME
		world.add_child(layer)
	if layer.get_child_count() >= MAX_MARKS:
		var oldest := layer.get_child(0)
		layer.remove_child(oldest)
		oldest.queue_free()

	var trace := MeshInstance3D.new()
	trace.mesh = _mesh()
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.albedo_color = Color(tint, tint.a * 0.76)
	trace.material_override = paint
	layer.add_child(trace)
	var direction := segment.normalized()
	var across := Vector3.UP.cross(direction).normalized()
	var up := direction.cross(across)
	trace.global_transform = Transform3D(Basis(across, up, segment), (start + end) * 0.5)
	var fade := trace.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_property(paint, "albedo_color:a", 0.0, FADE_TIME)
	fade.tween_callback(trace.queue_free)

static func _mesh() -> ImmediateMesh:
	if is_instance_valid(_wind_mesh):
		return _wind_mesh
	_wind_mesh = ImmediateMesh.new()
	_wind_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(-0.24, 0.43, 0.16, 0.88, Vector2(0.0, 1.0))
	_ribbon(0.20, 0.24, -0.17, 0.62, Vector2(0.10, 0.78))
	_ribbon(0.32, 0.70, 0.11, 0.44, Vector2(0.27, 0.94))
	_wind_mesh.surface_end()
	return _wind_mesh

static func _ribbon(offset: float, height: float, bend: float, opacity: float, span: Vector2) -> void:
	for index in POSITIONS.size() - 1:
		for corner: int in [0, 1, 2, 2, 1, 3]:
			var sample := index + (0 if corner < 2 else 1)
			var position: float = POSITIONS[sample]
			var width := float(WIDTHS[sample]) * 0.07
			var side := -width if corner % 2 == 0 else width
			var x := offset + bend * position * position + side
			var y := height + (1.0 - position) * 0.10 + side * 0.35
			_wind_mesh.surface_set_color(Color(1.0, 1.0, 1.0, float(OPACITIES[sample]) * opacity))
			_wind_mesh.surface_add_vertex(Vector3(x, y, lerpf(span.x, span.y, position) - 0.5))
