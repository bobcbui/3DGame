extends MeshInstance3D
## Keep the footprint at the locked launch point, even while a visitor's
## displayed boss is still interpolating toward that point.
const Geo := preload("res://games/princess/estate_survey.gd")
const PAINT := preload("res://games/princess/assets/estate_pounce_preview.gdshader")
var _paint := ShaderMaterial.new()
var _length := -1.

func _init() -> void:
	name = "PouncePath"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = PAINT
	material_override = _paint
	hide()

func warn(start: Vector3, heading: float, reach: float, radius: float, rear: float, vault: bool, progress: float) -> void:
	var facing := Basis(Vector3.UP, heading)
	if not visible or not is_equal_approx(reach, _length) or not basis.is_equal_approx(facing) \
			or position.distance_squared_to(start) > .0025:
		transform = Transform3D(facing, start)
		_length = reach
		_paint.set_shader_parameter("lane", Vector3(reach, radius, rear))
		_build(reach, radius, rear, vault)
		show()
	_paint.set_shader_parameter("progress", clampf(progress, 0., 1.))

func _build(reach: float, radius: float, rear: float, vault: bool) -> void:
	# One terrain sample per shared vertex. None during the countdown.
	var width := 1 if vault else 6
	var depth := 1 if vault else ceili((reach + rear + radius) / .7)
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in depth + 1:
		var z := lerpf(-rear, reach + radius, float(row) / depth)
		for col in width + 1:
			var x := lerpf(-radius, radius, float(col) / width)
			var point := Vector3(x, .09, z)
			if not vault:
				var world := transform * point
				point.y = Geo.floor_at(Vector2(world.x, world.z)) - position.y + .18
			strip.add_vertex(point)
			if col > 0 and row > 0:
				var i := row * (width + 1) + col
				for corner in [i-width-2, i-1, i, i-width-2, i, i-width-1]:
					strip.add_index(corner)
	mesh = strip.commit()
