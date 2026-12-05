extends Node3D
## Short world-space captions anchored to resolved combat events.

const FONT := preload("res://assets/ui_font.ttc")
const MAX_MARKS := 24
const OUTLINE := Color("16201c")
const NEARBY_SQUARED := 0.85 * 0.85
const PLAYER_LABEL_HEIGHT := 2.48
const LANES := [Vector2(0, 0), Vector2(-0.48, 0.18), Vector2(0.48, 0.16),
	Vector2(-0.73, 0.43), Vector2(0.73, 0.51)]
const STYLES := {
	"enemy_damage": {"tint": Color("f4d68a"), "height": 2.66, "lifetime": 0.78, "pattern": "%d"},
	"player_damage": {"tint": Color("ffa59a"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.80, "pattern": "−%d"},
	"heal": {"tint": Color("a5ecc0"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.86, "pattern": "+%d"},
	"absorb": {"tint": Color("9ee7e6"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.86, "pattern": "吸收 %d"},
	"shield_break": {"tint": Color("b9e2ec"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.94, "caption": "护印破裂", "broken": true},
	"interrupt": {"tint": Color("b5e6b8"), "height": 2.5, "lifetime": 0.86, "caption": "识破 · 破招"},
	"talisman": {"tint": Color("ffe0a0"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.94, "caption": "护符触发"},
	"lantern_out": {"tint": Color("e2bae8"), "height": PLAYER_LABEL_HEIGHT, "lifetime": 0.94, "caption": "护灯熄灭", "broken": true},
}

static var _cracks: ImmediateMesh
static var _runes: ImmediateMesh

var _serial := 0

func active_count() -> int:
	return get_child_count()

func clear() -> void:
	for mark in get_children():
		remove_child(mark)
		mark.queue_free()

func show_feedback(kind: String, point: Vector3, amount: int = 0) -> void:
	if not is_inside_tree() or not point.is_finite() or not STYLES.has(kind):
		return
	var style: Dictionary = STYLES[kind]
	var special := style.has("caption")
	if not special and amount <= 0:
		return
	if active_count() >= MAX_MARKS:
		var oldest := get_child(0)
		remove_child(oldest)
		oldest.queue_free()
	var lane_index := _find_lane(point)
	var lane: Vector2 = LANES[lane_index]
	_serial += 1
	var mark := Node3D.new()
	mark.name = "Feedback_%s_%d" % [kind, _serial]
	mark.set_meta("kind", kind)
	mark.set_meta("amount", amount)
	mark.set_meta("anchor", point)
	mark.set_meta("lane", lane_index)
	add_child(mark)
	mark.global_position = point

	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x.normalized() if camera != null else Vector3.RIGHT
	var distance := camera.global_position.distance_to(point) if camera != null else 6.0
	var caption: String = style.caption if special else style.pattern % amount
	var color: Color = style.tint
	var label := _caption(caption, color, kind, distance)
	mark.add_child(label)
	label.global_position = point + Vector3.UP * (float(style.height) + lane.y) + right * lane.x

	var lifetime: float = style.lifetime
	var rise := right * (lane.x * 0.23) + Vector3.UP * 0.48
	var fade := mark.create_tween().set_parallel()
	fade.tween_property(label, "global_position", label.global_position + rise, lifetime) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fade.tween_property(label, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_property(label, "modulate:a", 0.0, lifetime - 0.29).set_delay(0.29)
	fade.tween_property(label, "outline_modulate:a", 0.0, lifetime - 0.29).set_delay(0.29)
	if special:
		_add_ward_flare(mark, color, bool(style.get("broken", false)))
	fade.chain().tween_callback(mark.queue_free)

func _find_lane(point: Vector3) -> int:
	var occupied := 0
	for mark in get_children():
		var anchor: Vector3 = mark.get_meta("anchor")
		if point.distance_squared_to(anchor) < NEARBY_SQUARED:
			occupied |= 1 << int(mark.get_meta("lane"))
	for i: int in LANES.size():
		if (occupied & (1 << i)) == 0:
			return i
	return _serial % LANES.size()

func _caption(caption: String, color: Color, kind: String, distance: float) -> Label3D:
	var label := Label3D.new()
	label.name = "Label"
	label.text = caption
	label.font = FONT
	label.font_size = 36 if kind in ["enemy_damage", "player_damage", "heal"] else 30
	label.pixel_size = 0.0058 * clampf(distance / 6.0, 0.75, 2.2)
	label.modulate = color
	label.outline_size = 9
	label.outline_modulate = OUTLINE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.render_priority = 2
	label.outline_render_priority = 1
	label.scale = Vector3.ONE * 0.84
	return label

func _add_ward_flare(mark: Node3D, color: Color, broken: bool) -> void:
	var flare := MeshInstance3D.new()
	flare.name = "WardFlare"
	flare.mesh = _ward_mesh(broken)
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.position.y = 1.04
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Color(color, 0.76)
	flare.material_override = paint
	mark.add_child(flare)
	flare.scale = Vector3.ONE * 0.82
	var vanish := flare.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	vanish.tween_property(flare, "scale", Vector3.ONE * (1.67 if broken else 1.40), 0.36)
	vanish.tween_property(flare, "position:y", 1.14 if broken else 1.31, 0.36)
	vanish.tween_property(paint, "albedo_color:a", 0.0, 0.37).set_ease(Tween.EASE_IN)
	vanish.chain().tween_callback(flare.queue_free)

static func _ward_mesh(broken: bool) -> ImmediateMesh:
	var mesh := _cracks if broken else _runes
	if mesh != null:
		return mesh
	mesh = ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 8:
		var angle := TAU * float(i) / 8.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var tangent := direction.cross(Vector3.UP)
		var tilt := 0.10 if i % 2 == 0 else -0.08
		var center := direction * 0.55 + Vector3.UP * tilt
		if broken:
			mesh.surface_add_vertex(center - tangent * 0.08)
			mesh.surface_add_vertex(center + tangent * 0.065 + Vector3.UP * 0.025)
			mesh.surface_add_vertex(center + direction * 0.17 + Vector3.UP * (0.12 + tilt))
		else:
			var outer := center + direction * 0.12 + Vector3.UP * 0.027
			var inner := center - direction * 0.025
			for point: Vector3 in [inner, center - tangent * 0.13, outer,
					outer, center + tangent * 0.13, inner]:
				mesh.surface_add_vertex(point)
	mesh.surface_end()
	if broken:
		_cracks = mesh
	else:
		_runes = mesh
	return mesh
