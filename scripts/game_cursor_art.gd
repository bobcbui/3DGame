extends RefCounted
## Cursor artwork and click points share a logical 32-pixel grid.

const CURSOR_SIZE := 32
const SUPERSAMPLE := 3
const RAW_SIZE := CURSOR_SIZE * SUPERSAMPLE
const CENTER := Vector2(16, 16)
const SHADE := Color("152724")
const IVORY := Color("fff0d0")
const JADE := Color("9bd6b5")
const DEEP_JADE := Color("4c947b")
const GOLD := Color("eab579")
const BLOCKED := Color("eeaa91")

static func make_image(shape: int) -> Image:
	if shape < Input.CURSOR_ARROW or shape > Input.CURSOR_HELP:
		shape = Input.CURSOR_ARROW
	var ink := Ink.new()
	_draw(ink, shape)
	ink.image.resize(CURSOR_SIZE, CURSOR_SIZE, Image.INTERPOLATE_LANCZOS)
	return ink.image

static func hotspot(shape: int) -> Vector2:
	if shape < Input.CURSOR_ARROW or shape > Input.CURSOR_HELP:
		return Vector2(3, 3)
	match shape:
		Input.CURSOR_ARROW, Input.CURSOR_BUSY:
			return Vector2(3, 3)
		Input.CURSOR_POINTING_HAND:
			return Vector2(11, 4)
		_:
			return CENTER

static func _draw(ink: Ink, shape: int) -> void:
	match shape:
		Input.CURSOR_IBEAM:
			ink.mark([16, 5, 16, 27])
			ink.mark([11, 5, 21, 5], IVORY)
			ink.mark([11, 27, 21, 27], IVORY)
		Input.CURSOR_POINTING_HAND:
			ink.seal([9, 17, 9, 6, 10.5, 4, 12, 4, 13.5, 6, 13.5, 13,
				16, 12.4, 18.5, 14, 21, 13.6, 24, 16, 24, 20, 20.5, 25.5,
				12, 25.5, 6, 18, 6.5, 16], IVORY)
			ink.path([12, 22, 14.5, 24, 20.7, 24, 22.3, 21.5], 1.65, DEEP_JADE)
			ink.path([11.2, 7, 11.2, 12], 1.35, GOLD)
		Input.CURSOR_CROSS:
			ink.mark([16, 3.8, 16, 11])
			ink.mark([16, 21, 16, 28.2])
			ink.mark([3.8, 16, 11, 16])
			ink.mark([21, 16, 28.2, 16])
			ink.seal([16, 14.2, 17.8, 16, 16, 17.8, 14.2, 16], GOLD, 1.25)
		Input.CURSOR_WAIT:
			_hourglass(ink)
		Input.CURSOR_BUSY:
			_arrow(ink, 0.62)
			_hourglass(ink, Vector2(23, 23), 0.57)
		Input.CURSOR_DRAG:
			ink.seal([7, 19, 5, 14, 6.6, 12.2, 9, 13.6, 10, 16.5, 9, 8, 10.6, 6.4,
				12.6, 7.3, 14, 12, 13.7, 5.8, 15.4, 4.3, 17.1, 5.5, 17.9, 11.5,
				19, 6.1, 20.8, 6, 22.1, 7.7, 21.8, 13.6, 23.6, 10.3, 25.3, 11.3, 25.5, 15,
				24, 21.5, 20.5, 26, 12.4, 26], IVORY)
			ink.path([12.3, 22.7, 15, 24.2, 20.7, 24.2, 22.1, 22.4], 1.7, DEEP_JADE)
		Input.CURSOR_CAN_DROP:
			ink.mark([5, 16, 5, 23, 27, 23, 27, 16])
			ink.mark([16, 5, 16, 18], IVORY)
			ink.seal([11, 13, 21, 13, 16, 19.5], GOLD, 1.5)
		Input.CURSOR_FORBIDDEN:
			var ring := PackedFloat32Array()
			for index in 21:
				var point := CENTER + Vector2.from_angle(TAU * index / 20.0) * 9.6
				ring.append_array([point.x, point.y])
			ink.mark(ring, BLOCKED, 2.55)
			ink.mark([9.1, 9.1, 22.9, 22.9], BLOCKED, 2.5)
		Input.CURSOR_VSIZE:
			_resize(ink, Vector2.DOWN)
		Input.CURSOR_HSIZE:
			_resize(ink, Vector2.RIGHT)
		Input.CURSOR_BDIAGSIZE:
			_resize(ink, Vector2(1, -1).normalized())
		Input.CURSOR_FDIAGSIZE:
			_resize(ink, Vector2(1, 1).normalized())
		Input.CURSOR_MOVE:
			_resize(ink, Vector2.RIGHT, 0.9)
			_resize(ink, Vector2.DOWN, 0.9)
			ink.seal([16, 13.8, 18.2, 16, 16, 18.2, 13.8, 16], GOLD, 1.1)
		Input.CURSOR_VSPLIT:
			_split(ink, false)
		Input.CURSOR_HSPLIT:
			_split(ink, true)
		Input.CURSOR_HELP:
			ink.seal([10, 5, 22, 5, 27, 10, 27, 22, 22, 27, 10, 27, 5, 22, 5, 10], SHADE)
			ink.path([10, 5, 22, 5, 27, 10, 27, 22, 22, 27, 10, 27, 5, 22, 5, 10], 1.9, JADE, true)
			ink.path([12, 12, 12.2, 10.8, 14, 9.5, 18.5, 9.5, 20.2, 11.4,
				19.5, 14.3, 16, 16, 16, 18.4], 2.15, IVORY)
			ink.face([16, 20.1, 17.8, 21.9, 16, 23.7, 14.2, 21.9], GOLD)
		_:
			_arrow(ink)

static func _arrow(ink: Ink, scale := 1.0) -> void:
	var origin := Vector2(3, 3)
	ink.seal(_translated([0, 0, 15.8, 5.8, 18.5, 11.2, 11.2, 18.5, 5.8, 15.8], origin, scale), JADE, 3.2)
	ink.face(_translated([0, 0, 15.8, 5.8, 18.5, 11.2, 10.0, 9.5], origin, scale), IVORY)
	ink.face(_translated([0, 0, 10.0, 9.5, 11.2, 18.5, 5.8, 15.8], origin, scale), DEEP_JADE)
	ink.mark(_translated([11.0, 19.2, 19.2, 11.0], origin, scale), GOLD, 2.7)
	ink.seal(_translated([16.8, 16.8, 21.0, 17.7, 23.8, 21.6, 21.6, 23.8, 17.7, 21.0], origin, scale), GOLD, 2.5)

static func _hourglass(ink: Ink, center := CENTER, scale := 1.0) -> void:
	var outline := [-6.5, -9, 6.5, -9, 5, -4, 1.3, 0, 5, 4, 6.5, 9, -6.5, 9, -5, 4, -1.3, 0, -5, -4]
	ink.seal(_translated(outline, center, scale), IVORY)
	ink.face(_translated([-4.5, 7.5, 0, 2.5, 4.5, 7.5], center, scale), GOLD)
	ink.path(_translated([-7.5, -9, 7.5, -9], center, scale), 1.75, JADE)
	ink.path(_translated([-7.5, 9, 7.5, 9], center, scale), 1.75, JADE)

static func _resize(ink: Ink, axis: Vector2, span := 1.0) -> void:
	var across := axis.orthogonal()
	var reach := 11.2 * span
	ink.mark(_coords([CENTER - axis * (reach - 3), CENTER + axis * (reach - 3)]), JADE)
	for side: float in [-1.0, 1.0]:
		var tip := CENTER + axis * reach * side
		var base := tip - axis * 6.2 * side
		ink.seal(_coords([tip, base + across * 3.8, base - across * 3.8]), IVORY, 2.1)

static func _split(ink: Ink, horizontal: bool) -> void:
	var direction := Vector2.RIGHT if horizontal else Vector2.DOWN
	var across := direction.orthogonal()
	for side: float in [-1.0, 1.0]:
		var tip := CENTER + direction * side * 11.4
		var base := tip - direction * side * 5.3
		ink.seal(_coords([tip, base + across * 4.0, base - across * 4.0]), IVORY, 2.1)
		var divider := CENTER + direction * side * 1.8
		ink.mark(_coords([divider + across * 6.8, divider - across * 6.8]), GOLD, 1.65)

static func _translated(coords: Array, origin: Vector2, scale: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for index in range(0, coords.size(), 2):
		result.append(origin.x + float(coords[index]) * scale)
		result.append(origin.y + float(coords[index + 1]) * scale)
	return result

static func _coords(points: Array[Vector2]) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for point in points:
		result.append(point.x)
		result.append(point.y)
	return result

class Ink:
	var image := Image.create_empty(RAW_SIZE, RAW_SIZE, false, Image.FORMAT_RGBA8)

	func _init() -> void:
		image.fill(Color(SHADE, 0))

	func mark(coords: PackedFloat32Array, tint := JADE, width := 2.25) -> void:
		path(coords, width + 2.2, SHADE)
		path(coords, width, tint)

	func seal(coords: PackedFloat32Array, tint: Color, weight := 2.8) -> void:
		path(coords, weight, SHADE, true)
		face(coords, tint)

	func path(coords: PackedFloat32Array, width: float, tint: Color, closed := false) -> void:
		var points := _points(coords)
		var hops := points.size() if closed else points.size() - 1
		for index in hops:
			var start := points[index]
			var end := points[(index + 1) % points.size()]
			var side := (end - start).orthogonal().normalized() * width * 0.5
			_fill(PackedVector2Array([start + side, end + side, end - side, start - side]), tint)
		for point in points:
			var corner := PackedVector2Array()
			for index in 8:
				corner.append(point + Vector2.from_angle(index * TAU / 8.0) * width * 0.5)
			_fill(corner, tint)

	func face(coords: PackedFloat32Array, tint: Color) -> void:
		_fill(_points(coords), tint)

	func _fill(points: PackedVector2Array, tint: Color) -> void:
		var top := points[0].y
		var bottom := top
		for point in points:
			top = minf(top, point.y)
			bottom = maxf(bottom, point.y)
		var first := clampi(ceili(top * SUPERSAMPLE - 0.5), 0, RAW_SIZE)
		var last := clampi(ceili(bottom * SUPERSAMPLE - 0.5), 0, RAW_SIZE)
		for row in range(first, last):
			var y := (float(row) + 0.5) / SUPERSAMPLE
			var crossings: Array[float] = []
			var previous := points[-1]
			for point in points:
				if (previous.y > y) != (point.y > y):
					var ratio := (y - previous.y) / (point.y - previous.y)
					crossings.append(lerpf(previous.x, point.x, ratio))
				previous = point
			crossings.sort()
			for joint in range(0, crossings.size() - 1, 2):
				var left := clampi(ceili(crossings[joint] * SUPERSAMPLE - 0.5), 0, RAW_SIZE)
				var right := clampi(ceili(crossings[joint + 1] * SUPERSAMPLE - 0.5), 0, RAW_SIZE)
				image.fill_rect(Rect2i(left, row, right - left, 1), tint)

	static func _points(coords: PackedFloat32Array) -> PackedVector2Array:
		var result := PackedVector2Array()
		for index in range(0, coords.size(), 2):
			result.append(Vector2(coords[index], coords[index + 1]))
		return result
