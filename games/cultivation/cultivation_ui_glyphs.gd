extends RefCounted
## White masks on a shared 28-point grid. HUD controls set the semantic tint.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const ICON_SIZE := 56
const GRID_SCALE := 4.0
const GRID_SIZE := 112
const WEIGHT := 1.75

const ALIASES := {
	"quest": "journal", "chapters": "journal", "commissions": "journal",
	"inventory": "bag", "wardrobe": "bag", "controls": "help",
	"city_travel": "map",
}

static var _icons: Dictionary[String, Texture2D] = {}

static func get_icon(id: String) -> Texture2D:
	var key := str(Data.SKILLS[id].effect) if Data.SKILLS.has(id) else str(ALIASES.get(id, id))
	if id in ["ember_shot", "scatter_shot", "wisp_orb", "flare_burst", "astral_burst"]:
		key = id
	if key.is_empty():
		key = "empty"
	if _icons.has(key):
		return _icons[key]
	var ink := Ink.new()
	_draw(ink, key)
	var image := ink.render()
	image.resize(ICON_SIZE, ICON_SIZE, Image.INTERPOLATE_LANCZOS)
	var texture := ImageTexture.create_from_image(image)
	_icons[key] = texture
	return texture

static func _draw(ink: Ink, key: String) -> void:
	match key:
		"farm_bow":
			ink.path([5,5, 11,5, 18,10, 22,17, 23,23],2.2)
			ink.path([5,5, 10,18, 23,23],1.15)
			ink.path([6,22, 21,7],1.65)
			ink.face([18,7, 24,4, 21,10])
		"farm_staff":
			ink.path([8,24, 16,11, 15,8, 18,4, 23,7, 22,11, 18,13, 16,11],1.9)
			ink.star(19,8.5,2.6,1.1)
		"farm_tower":
			ink.path([3,11, 9,9, 14,4, 19,9, 25,11, 21,13, 7,13, 3,11],1.6)
			ink.path([9,13, 8,22, 20,22, 19,13],1.9)
			ink.path([6,24, 22,24],1.8)
			ink.path([14,15, 14,19],2.0)
		"farm_factory":
			ink.path([3,13, 11,7, 20,13, 18,15, 5,15, 3,13],1.65)
			ink.path([7,15, 7,23, 22,23, 22,5, 19,5, 19,11],1.7)
			ink.path([10,22, 10,18, 14,18, 14,22],1.6)
		"ember_shot", "scatter_shot":
			ink.face([5, 21, 16, 9, 22, 6, 19, 12])
			if key == "scatter_shot":
				ink.path([5, 17, 13, 5], 1.8)
				ink.path([11, 23, 24, 16], 1.8)
			else:
				ink.path([5, 14, 10, 9], 1.6)
		"wisp_orb", "astral_burst":
			ink.arc(14, 14, 8, 0, TAU, 1.6)
			ink.star(14, 14, 6, 2.2)
			if key == "astral_burst":
				ink.star(23, 6, 3, 1.2)
				ink.star(5, 22, 2.5, 1.0)
		"flare_burst":
			ink.face([5, 20, 9, 12, 11, 15, 16, 4, 17, 12, 22, 9, 21, 18, 15, 24])
		"dash":
			ink.face([4, 18, 13, 8, 23, 8, 19, 12, 14, 12, 8, 18])
			ink.path([8, 21, 15, 15, 22, 15])
			ink.path([16, 21, 19, 18, 24, 18], 1.35)
		"ward":
			ink.path([14, 4, 23, 8, 22, 17, 19, 21, 14, 24, 9, 21, 6, 17, 5, 8], WEIGHT, true)
			ink.star(14, 13.5, 5.8, 2.2)
		"bolt":
			ink.star(14, 14, 9.2, 3.1)
			ink.star(22, 6, 2.5, 0.9)
			ink.star(5.5, 20.5, 2.15, 0.85)
		"heal":
			_lotus(ink)
		"burst":
			ink.face([14, 7, 21, 14, 14, 21, 7, 14])
			ink.path([14, 3, 16, 5])
			ink.path([23, 12, 25, 14, 23, 16])
			ink.path([16, 23, 14, 25, 12, 23])
			ink.path([5, 16, 3, 14, 5, 12])
		"chain":
			ink.face([14, 4, 22, 4, 16, 11, 21, 11, 9, 24, 13, 14, 8, 14])
			ink.path([5, 11, 8, 7], 1.45)
			ink.path([19, 21, 23, 16], 1.45)
		"fold":
			ink.star(6, 18, 3.4, 1.35)
			ink.star(14, 11, 3.8, 1.45)
			ink.star(22, 7, 2.8, 1.05)
			ink.path([8, 16, 9, 12, 12, 14, 14, 11, 18, 12, 18, 8, 20, 8], 1.6)
		"fan":
			ink.face([13, 21, 12, 11, 14, 4, 16, 11, 15, 21])
			ink.face([9, 22, 5, 15, 4, 9, 9, 13, 11, 21])
			ink.face([17, 21, 19, 13, 24, 9, 23, 15, 19, 22])
		"shadowstep":
			ink.arc(8.7, 15.7, 5.0, 0.7, 5.75, 1.75, 0.8)
			ink.arc(20.0, 11.7, 5.0, 0.9, 5.65, 1.75, 0.8)
			ink.path([9, 11, 13, 8, 13, 13, 19, 9], 1.65)
			ink.path([5, 22, 11, 22], 1.2)
			ink.path([17, 18, 24, 18], 1.2)
		"frost":
			ink.path([14, 4, 14, 24], 1.65)
			ink.path([5, 9, 23, 19], 1.65)
			ink.path([5, 19, 23, 9], 1.65)
			ink.path([11, 7, 14, 9, 17, 7], 1.4)
			ink.path([11, 21, 14, 19, 17, 21], 1.4)
			ink.face([14, 10, 17, 14, 14, 18, 11, 14])
		"wave":
			ink.path([4, 18, 8, 19, 12, 16, 14, 10, 18, 7, 22, 8, 24, 12, 20, 10, 17, 12, 17, 16, 22, 18, 25, 17], 1.65)
			_ripple(ink, 22)
		"springwell":
			ink.arc(14, 17, 9.7, 0.0, TAU, 1.55, 0.63)
			_lotus(ink, -3)
			_ripple(ink, 21, 0.55)
		"guard":
			ink.path([14, 4, 23, 8, 21, 18, 14, 24, 7, 18, 5, 8], WEIGHT, true)
			ink.path([14, 9, 14, 18], 1.8)
			ink.path([9.5, 13.5, 18.5, 13.5], 1.8)
		"pierce":
			ink.path([9, 11, 14, 6, 19, 11], 1.7)
			ink.path([9, 17, 14, 22, 19, 17], 1.7)
			ink.face([3, 14, 8, 12.7, 20, 12.7, 20, 10.5, 25, 14, 20, 17.5, 20, 15.3, 8, 15.3])
		"line", "weapon":
			_sword(ink)
			if key == "line":
				ink.path([6, 12, 13, 5], 1.35)
				ink.path([16, 22, 23, 15], 1.35)
		"nova":
			ink.arc(14, 17.5, 10.4, 0.18, 2.95, 1.9, 0.57)
			ink.arc(14, 17.5, 10.4, 3.23, 3.94, 1.65, 0.57)
			ink.arc(14, 17.5, 10.4, 5.49, 6.17, 1.65, 0.57)
			ink.path([6, 15.7, 10.5, 14.3, 12.7, 5.0, 15, 13.2, 17.9, 9.8, 20.3, 15.6, 22.4, 15.9], 1.9)
		"ring":
			ink.arc(14, 14, 9.1, 0.42, 5.66, 2.1)
			ink.face([22.1, 9, 25, 8.4, 22.5, 15.4, 19.6, 10.7])
			ink.arc(14, 14, 5, 2.85, 4.8, 1.4)
		"root":
			ink.path([14, 4, 14, 15, 10, 18, 8, 24])
			ink.path([14, 15, 18, 18, 20, 24])
			ink.path([6, 21, 6, 17, 14, 13, 22, 17, 22, 21], 1.6)
			ink.face([14, 11, 8, 10, 5, 5, 11, 6])
			ink.face([14, 11, 20, 10, 23, 5, 17, 6])
		"waves":
			_ripple(ink, 8)
			_ripple(ink, 14)
			_ripple(ink, 20)
		"counter":
			ink.arc(14, 14, 8.6, -1.25, 3.4, 2.05)
			ink.face([4.5, 8.7, 10, 8.9, 5.2, 16.1, 2.6, 11.1])
			ink.star(14, 13.8, 4.4, 1.6)
		"reactive_counter":
			ink.arc(14, 14, 9.3, -2.72, -0.45, 1.72)
			ink.arc(14, 14, 9.3, 0.42, 2.69, 1.72)
			ink.path([20.1, 8.0, 22.9, 10.5, 24.1, 7.2], 1.85)
			ink.path([7.9, 20.0, 5.1, 17.5, 3.9, 20.8], 1.85)
			ink.face([16.1, 7.2, 10.6, 13.3, 14.5, 14.1, 11.8, 20.8, 18.1, 13.9, 14.4, 13.0])
		"drain":
			ink.arc(14, 14, 9, 0.3, 2.65, 1.55)
			ink.arc(14, 14, 9, 3.45, 5.7, 1.55)
			ink.face([14, 7, 18.1, 13.6, 18.2, 17, 16, 19.5, 12, 19.5, 9.8, 17, 9.9, 13.6])
			ink.face([23.9, 14, 24.1, 19.5, 19.2, 16.5])
		"healing_field":
			_lotus(ink, -2)
			ink.arc(14, 15.2, 9.6, 0.25, 2.89, 1.6, 0.72)
		"starfall":
			ink.star(14.5, 16.5, 6.6, 2.35)
			ink.path([5, 14, 13, 6], 1.4)
			ink.path([18, 10, 23.5, 4.5], 1.7)
			ink.star(22, 20.5, 3.0, 1.05)
		"tide_pool":
			ink.arc(14, 16.5, 10.3, 0.0, TAU, 1.8, 0.53)
			_ripple(ink, 15.7, 0.63)
			ink.path([14, 4.3, 12, 7.8, 12.7, 9.7, 15.3, 9.7, 16, 7.8], 1.45, true)
		"willow_flurry":
			ink.face([5, 20, 8, 13, 21, 4, 16, 13])
			ink.face([9, 24, 12, 17, 25, 9, 20, 17])
			ink.path([4, 14, 11, 7], 1.4)
		"willow_retreat":
			ink.face([9, 18, 12, 11, 24, 4, 19, 13])
			ink.path([21, 16, 20, 22, 6, 22], 1.8)
			ink.path([8, 19, 4, 22, 8, 25], 1.8)
		"mountain_quake":
			ink.path([4, 16, 10, 8, 13, 12, 17.7, 5, 24, 16], 1.95)
			ink.path([4, 19, 12, 19, 16, 15, 14, 21, 19, 22, 24, 19], 1.6)
		"mountain_cleave":
			ink.face([5, 23, 9, 15, 17, 5, 24, 5, 22, 10, 17, 15])
			ink.path([4, 17, 5, 10, 11, 6], 1.6)
			ink.path([17, 21, 23, 15], 1.6)
		"spear_hook":
			ink.path([5, 23, 20, 8, 21, 5, 18, 5, 14, 9, 14, 12], 1.9)
			ink.face([11, 9, 17, 9, 14, 15])
			ink.path([8, 19, 13, 24], 1.7)
		"spear_thrust":
			ink.path([4, 23, 20, 7], 2.15)
			ink.face([16, 10, 17, 6, 25, 3, 22, 11, 18, 12])
			ink.path([4, 17, 11, 10], 1.45)
			ink.path([11, 23, 17, 17], 1.45)
		"tide_blade":
			ink.face([20, 3.5, 11, 9, 7, 15.5, 8, 20, 13, 23.5, 19, 22, 25, 17, 18, 20, 13, 18.5, 12, 14, 14, 9])
			ink.path([4, 9, 7, 7, 10, 7], 1.4)
		"storm_canon":
			ink.path([7.2, 6, 5.3, 10, 8.4, 10, 6.2, 14.5], 1.55)
			ink.face([14.6, 3.4, 11, 10.5, 14.4, 10.5, 12.8, 16, 18.3, 8, 14.7, 8])
			ink.path([22.3, 6, 20.2, 10, 23, 10, 21, 14.5], 1.55)
			ink.path([4, 21, 7, 18.5, 21, 18.5, 24, 21, 21, 23, 7, 23], 1.7, true)
		"bamboo_gale":
			ink.face([7, 20.5, 10, 13.6, 24.4, 4.8, 22.2, 11.1, 15.2, 16.8])
			ink.path([4, 23.6, 13.2, 21.5, 22.7, 15.2], 1.7)
			ink.path([4.5, 15.7, 10.5, 10.1], 1.5)
			ink.path([9.4, 7.9, 14.6, 5.5], 1.4)
		"earth_verdict":
			for radius: float in [3.4, 6.9, 10.4]:
				ink.arc(14, 14, radius, 0.0, TAU, 1.6)
			ink.spot(14, 14, 1.2)
		"sun_lance":
			ink.path([4.3, 14, 21.2, 14], 2.05)
			ink.path([5.5, 9.6, 12, 9.6], 1.5)
			ink.path([5.5, 18.4, 12, 18.4], 1.5)
			ink.star(21.4, 14, 5.5, 1.65)
		"moon_confluence":
			ink.path([11, 6, 7, 7, 4.6, 10, 5, 14, 8, 16.6, 12.5, 16.4], 1.7)
			ink.path([17, 6, 21, 7, 23.4, 10, 23, 14, 20, 16.6, 15.5, 16.4], 1.7)
			ink.spot(14, 11.2, 1.65)
			_ripple(ink, 21, 0.88)
		"passive":
			ink.path([14, 4, 22, 13, 14, 22, 6, 13], WEIGHT, true)
			ink.face([14, 8, 17.6, 13, 14, 18, 10.4, 13])
			ink.path([9, 24, 19, 24], 1.35)
		"map":
			ink.path([4, 7, 10.5, 5, 17.5, 8, 24, 5.5, 24, 21, 17.5, 23, 10.5, 20, 4, 22.5], WEIGHT, true)
			ink.path([10.5, 5.5, 10.5, 19.5], 1.35)
			ink.path([17.5, 8.5, 17.5, 22.5], 1.35)
			ink.face([20.7, 11, 23, 13.3, 20.7, 15.6, 18.4, 13.3])
		"bag":
			ink.path([10, 9, 7, 14, 6, 20, 9, 23, 19, 23, 22, 20, 21, 14, 18, 9], 1.9)
			ink.path([10, 9, 8.5, 5, 14, 6, 19.5, 5, 18, 9], 1.7)
			ink.path([9, 10, 19, 10])
			ink.path([14, 10, 12, 14, 14, 16, 16, 14], 1.45)
		"journal":
			ink.path([7, 4, 20, 4, 23, 7, 23, 22, 7, 22, 5, 20, 5, 6], WEIGHT, true)
			ink.path([8, 4.5, 8, 21.5], 1.55)
			ink.path([12, 9, 19, 9], 1.5)
			ink.path([12, 13, 17, 13], 1.5)
			ink.face([16.5, 18, 20.5, 18, 20.5, 25, 18.5, 23.4, 16.5, 25])
		"skills":
			ink.path([14, 4, 24, 14, 14, 24, 4, 14], 1.65, true)
			ink.star(14, 14, 6.1, 2.25)
		"help":
			ink.arc(14, 14, 10, 0.0, TAU, 1.6)
			ink.path([10, 10, 10.5, 8.4, 13.5, 7.2, 16.8, 7.9, 18, 10, 17.2, 12.3, 14.4, 14.2, 14, 16.1], 1.85)
			ink.spot(14, 19.9, 1.16)
		"medicine":
			ink.path([11, 7, 11, 11, 8, 15, 7, 18.5, 9, 22.5, 19, 22.5, 21, 18.5, 20, 15, 17, 11, 17, 7], 1.8, true)
			ink.path([10.5, 5, 17.5, 5], 2)
			ink.path([10.5, 15.8, 17.5, 15.8], 1.5)
			ink.spot(14, 19, 1.1)
		"party":
			ink.spot(14, 7.3, 3.0)
			ink.spot(6.3, 11.5, 2.05)
			ink.spot(21.7, 11.5, 2.05)
			ink.path([9, 22, 9, 16.5, 11.5, 13.8, 16.5, 13.8, 19, 16.5, 19, 22], 1.9, true)
			ink.path([7, 16, 4.4, 16.6, 3, 19, 3, 21, 6, 21], 1.55)
			ink.path([21, 16, 23.6, 16.6, 25, 19, 25, 21, 22, 21], 1.55)
		"ferry":
			ink.path([4, 16, 24, 16, 20, 21, 8, 21], 1.8, true)
			ink.path([14, 16, 14, 4], 1.65)
			ink.face([16, 5, 22, 13, 16, 13])
			ink.path([6, 24, 12, 24, 15, 23.5, 22, 24], 1.35)
		"interact":
			ink.arc(14, 14, 9.5, 0.3, 1.3, 1.65)
			ink.arc(14, 14, 9.5, 1.85, 2.85, 1.65)
			ink.arc(14, 14, 9.5, 3.44, 4.44, 1.65)
			ink.arc(14, 14, 9.5, 4.99, 5.99, 1.65)
			ink.star(14, 14, 5.0, 2.0)
		_:
			ink.path([14, 8, 20, 14, 14, 20, 8, 14], 1.45, true)
			ink.spot(14, 14, 0.9)

static func _sword(ink: Ink) -> void:
	ink.face([10, 15, 19, 5.5, 24, 4, 22.4, 9, 13, 18])
	ink.path([8, 14.5, 14.5, 21], 1.8)
	ink.path([10.8, 17.8, 5.2, 23.4], 1.85)

static func _lotus(ink: Ink, lift := 0.0) -> void:
	ink.path([14, 21 + lift, 10, 14 + lift, 10.5, 10 + lift, 14, 5 + lift,
		17.5, 10 + lift, 18, 14 + lift], 1.6, true)
	ink.path([14, 21 + lift, 8, 20 + lift, 5, 17 + lift, 4, 11 + lift,
		9, 13 + lift, 11.2, 16 + lift], 1.6)
	ink.path([14, 21 + lift, 20, 20 + lift, 23, 17 + lift, 24, 11 + lift,
		19, 13 + lift, 16.8, 16 + lift], 1.6)

static func _ripple(ink: Ink, y: float, width_scale := 1.0) -> void:
	ink.path([14 - 10 * width_scale, y + 1, 14 - 6 * width_scale, y + 1,
		14 - 2 * width_scale, y - 1, 14 + 2 * width_scale, y - 1,
		14 + 6 * width_scale, y + 1, 14 + 10 * width_scale, y + 1], 1.62)

class Ink:
	var _vertices := PackedVector2Array()
	var _ends := PackedInt32Array()

	func face(coordinates: Array) -> void:
		_fill(_points(coordinates))

	func path(coordinates: Array, width := WEIGHT, closed := false) -> void:
		_stroke(_points(coordinates), width, closed)

	func arc(x: float, y: float, radius: float, first: float, last: float, width: float, aspect := 1.0) -> void:
		var points := PackedVector2Array()
		var steps := maxi(4, ceili((last - first) * 3.5))
		for index in steps + 1:
			var angle := lerpf(first, last, float(index) / float(steps))
			var direction := Vector2(cos(angle), sin(angle) * aspect)
			points.append(Vector2(x, y) + direction * radius)
		_stroke(points, width, false)

	func spot(x: float, y: float, radius: float) -> void:
		var points := PackedVector2Array()
		for index in 10:
			points.append(Vector2(x, y) + Vector2.from_angle(index * TAU / 10.0) * radius)
		_fill(points)

	func star(x: float, y: float, length: float, waist: float) -> void:
		face([x, y - length, x + waist, y - waist, x + length, y, x + waist, y + waist,
			x, y + length, x - waist, y + waist, x - length, y, x - waist, y - waist])

	func _stroke(points: PackedVector2Array, width: float, closed: bool) -> void:
		var hops := points.size() if closed else points.size() - 1
		for index in hops:
			var start := points[index]
			var finish := points[(index + 1) % points.size()]
			var across := (finish - start).orthogonal().normalized() * width * 0.5
			_fill(PackedVector2Array([start + across, finish + across, finish - across, start - across]))
		for point in points:
			spot(point.x, point.y, width * 0.5)

	func _fill(points: PackedVector2Array) -> void:
		_vertices.append_array(points)
		_ends.append(_vertices.size())

	func render(use_native := true) -> Image:
		const KERNEL := &"MorphClothKernel"
		if use_native and ClassDB.class_exists(KERNEL) and ClassDB.class_has_method(KERNEL, &"glyph_rgba"):
			var result: Array = ClassDB.class_call_static(KERNEL, &"glyph_rgba",
				_vertices, _ends, GRID_SIZE, int(GRID_SCALE))
			if result.size() == 1:
				return Image.create_from_data(GRID_SIZE, GRID_SIZE, false, Image.FORMAT_RGBA8, result[0])
		var image := Image.create_empty(GRID_SIZE, GRID_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(Color(1, 1, 1, 0))
		var start := 0
		for end in _ends:
			_paint_polygon(image, _vertices.slice(start, end))
			start = end
		return image

	static func _paint_polygon(image: Image, points: PackedVector2Array) -> void:
		var top := points[0].y
		var bottom := top
		for vertex in points:
			top = minf(top, vertex.y)
			bottom = maxf(bottom, vertex.y)
		var first_row := clampi(ceili(top * GRID_SCALE - 0.5), 0, GRID_SIZE)
		var end_row := clampi(ceili(bottom * GRID_SCALE - 0.5), 0, GRID_SIZE)
		for row in range(first_row, end_row):
			var y := (float(row) + 0.5) / GRID_SCALE
			var crosses: Array[float] = []
			var previous := points[-1]
			for current in points:
				if (previous.y > y) != (current.y > y):
					var ratio := (y - previous.y) / (current.y - previous.y)
					crosses.append(lerpf(previous.x, current.x, ratio))
				previous = current
			crosses.sort()
			for index in range(0, crosses.size() - 1, 2):
				var left := clampi(ceili(crosses[index] * GRID_SCALE - 0.5), 0, GRID_SIZE)
				var right := clampi(ceili(crosses[index + 1] * GRID_SCALE - 0.5), 0, GRID_SIZE)
				image.fill_rect(Rect2i(left, row, right - left, 1), Color.WHITE)

	static func _points(coordinates: Array) -> PackedVector2Array:
		var result := PackedVector2Array()
		for index in range(0, coordinates.size(), 2):
			result.append(Vector2(coordinates[index], coordinates[index + 1]))
		return result
