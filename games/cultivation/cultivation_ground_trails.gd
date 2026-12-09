extends RefCounted
## A single terrain mask controls both exposed ground and plant cover.

const ATLAS := "res://games/cultivation/assets/ground_trails.png"
const ORIGIN := -96.0
const SPAN := 192.0
const RESOLUTION := 576
const GATE_APPROACH: Array[Vector2] = [
	Vector2(2.7, 5.5), Vector2(2.8, 2.4), Vector2(2.3, -0.6), Vector2(1.2, -3.4),
	Vector2(0.18, -5.4), Vector2(0, -7.3), Vector2(-0.15, -9.4),
	Vector2(-1.45, -11.8), Vector2(-3.7, -14.1), Vector2(-5.0, -16.5),
]
const Yunling := preload("res://games/cultivation/cultivation_yunling.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
static var _mask_pixels: Image

static func apply(paint: ShaderMaterial, atlas: Texture2D) -> void:
	paint.set_shader_parameter("ground_trails", atlas)
	paint.set_shader_parameter("trail_origin", ORIGIN)
	paint.set_shader_parameter("trail_span", SPAN)
	paint.set_shader_parameter("has_ground_trails", true)

static func is_bare(point: Vector2, atlas: Texture2D, threshold := 0.56) -> bool:
	if _mask_pixels == null:
		_mask_pixels = atlas.get_image()
	var uv := (point - Vector2.ONE * ORIGIN) / SPAN
	if not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return false
	return _mask_pixels.get_pixelv(Vector2i(uv * Vector2(_mask_pixels.get_size()))).r > threshold

static func bake(sites: Dictionary, routes: Array[Array]) -> Image:
	var pixels := PackedByteArray()
	pixels.resize(RESOLUTION * RESOLUTION)
	for route in routes:
		var path := Journey.road_path(sites[route[0]].point, sites[route[1]].point, str(route[0]))
		for i in range(1, path.size()):
			_stamp_segment(pixels, path[i - 1], path[i])
	var north := Yunling.approach(sites)
	_stamp_segment(pixels, north[0], north[1])
	for i in range(1, GATE_APPROACH.size()):
		_stamp_segment(pixels, GATE_APPROACH[i - 1], GATE_APPROACH[i], 1.50)
	return Image.create_from_data(RESOLUTION, RESOLUTION, false, Image.FORMAT_L8, pixels)

static func _stamp_segment(pixels: PackedByteArray, start: Vector2, stop: Vector2, width := 1.35) -> void:
	var segment := stop - start
	var squared_length := segment.length_squared()
	if is_zero_approx(squared_length):
		return
	var scale := RESOLUTION / SPAN
	var margin := Vector2.ONE * (1.40 * width)
	var minimum := Vector2i(((start.min(stop) - margin - Vector2.ONE * ORIGIN) * scale).floor()).max(Vector2i.ZERO)
	var maximum := Vector2i(((start.max(stop) + margin - Vector2.ONE * ORIGIN) * scale).ceil()).min(Vector2i.ONE * (RESOLUTION - 1))
	for y in range(minimum.y, maximum.y + 1):
		for x in range(minimum.x, maximum.x + 1):
			var point := (Vector2(x, y) + Vector2.ONE * 0.5) / scale + Vector2.ONE * ORIGIN
			var t := clampf((point - start).dot(segment) / squared_length, 0.0, 1.0)
			var offset := point - (start + segment * t)
			var verge := 0.73 + 0.15 * sin(point.x * 0.52 + point.y * 0.79) + 0.12 * sin(point.x * 1.87 - point.y * 1.54)
			var weight := 1.0 - smoothstep(verge * 0.47, verge + 0.39, offset.length() / width)
			var index := x + y * RESOLUTION
			pixels[index] = maxi(pixels[index], roundi(weight * 255.0))
