extends Node3D
## Orthographic riverfront diorama. Each lot is drawn as one vertex-colored mesh.

const Sim := preload("res://games/town/town_sim.gd")
const TILE := 2.6
const WIDTH := Sim.SIZE.x * TILE
const DEPTH := Sim.SIZE.y * TILE
const CENTER := Vector3(WIDTH * .66, 0.0, DEPTH * .51)
const ROAD := Color("#596776")
const WALK := Color("#dadbd0")
const CREAM := Color("#f5ecdb")
const GLASS := Color("#517888")
const LEAF := Color("#7da66a")
const LOT_TINTS := [Color.TRANSPARENT, ROAD, Color("#5ca06c"), Color("#4b91b8"),
	Color("#deaa55"), Color("#68a58d"), Color("#9d8cbb"), Color("#cf7466")]

class Builder:
	var surface := SurfaceTool.new()

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
		var normal := (c - a).cross(b - a).normalized()
		for p: Vector3 in [a, b, c]:
			surface.set_normal(normal)
			surface.set_color(tint)
			surface.add_vertex(p)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
		tri(a, b, c, tint)
		tri(a, c, d, tint)

	func slab(position: Vector3, size: Vector3, tint: Color) -> void:
		var low := position - size * .5
		var high := position + size * .5
		var a := Vector3(low.x, high.y, low.z)
		var b := Vector3(high.x, high.y, low.z)
		var c := Vector3(high.x, high.y, high.z)
		var d := Vector3(low.x, high.y, high.z)
		var down := Vector3.DOWN * size.y
		quad(a, b, c, d, tint)
		quad(d, c, c + down, d + down, tint)
		quad(b, a, a + down, b + down, tint)
		quad(a, d, d + down, a + down, tint)
		quad(c, b, b + down, c + down, tint)

	func roof(at: Vector3, width: float, length: float, rise: float, tint: Color, gable: Color) -> void:
		var a := at + Vector3(-width * .5, 0, -length * .5)
		var b := at + Vector3(width * .5, 0, -length * .5)
		var c := at + Vector3(width * .5, 0, length * .5)
		var d := at + Vector3(-width * .5, 0, length * .5)
		var back := at + Vector3(0, rise, -length * .5)
		var front := at + Vector3(0, rise, length * .5)
		quad(a, back, front, d, tint)
		quad(back, b, c, front, tint.lightened(.08))
		tri(a, b, back, gable)
		tri(c, d, front, gable)

	func tree(at: Vector3, height: float, tint: Color) -> void:
		slab(at + Vector3.UP * height * .27, Vector3(.11, height * .54, .11), Color("#89694c"))
		var center := at + Vector3.UP * (height * .65)
		for row in 5:
			var a := -PI * .5 + PI * row / 5.0
			var b := a + PI / 5.0
			for col in 8:
				var x := TAU * col / 8.0
				var y := x + TAU / 8.0
				var p := leaf_point(center, height, a, x)
				var q := leaf_point(center, height, a, y)
				var r := leaf_point(center, height, b, y)
				var s := leaf_point(center, height, b, x)
				quad(p, s, r, q, tint.lerp(Color("#cadd94"), row * .055))

	func leaf_point(center: Vector3, height: float, latitude: float, angle: float) -> Vector3:
		var radius := cos(latitude) * height * .34
		return center + Vector3(cos(angle) * radius, sin(latitude) * height * .40, sin(angle) * radius)

var camera: Camera3D
var focus := CENTER
var angle := 0.61
var zoom := 37.0
var sim: Sim
var _material := StandardMaterial3D.new()
var _lots: Dictionary[Vector2i, MeshInstance3D] = {}
var _grid: MeshInstance3D
var _brush: MeshInstance3D
var _brush_material := StandardMaterial3D.new()
var _cars: Array[Node3D] = []
var _car_tiles: Array[Vector2i] = []
var _car_next: Array[Vector2i] = []
var _car_progress := PackedFloat32Array()

func build(city: Sim) -> void:
	sim = city
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = .9
	# Tile crowns, trim and shoreline use the same matte lighting.
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var atmosphere := WorldEnvironment.new()
	atmosphere.environment = Environment.new()
	atmosphere.environment.background_mode = Environment.BG_COLOR
	atmosphere.environment.background_color = Color("#a4d3cb")
	atmosphere.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.environment.ambient_light_color = Color("#e9f1e6")
	atmosphere.environment.ambient_light_energy = .35
	add_child(atmosphere)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -38, 0)
	sun.light_color = Color("#fff1d3")
	sun.light_energy = .64
	sun.shadow_enabled = true
	sun.shadow_opacity = .58
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	_landscape()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 260
	camera.current = true
	add_child(camera)
	_update_camera()
	_make_overlays()
	for i in city.lots.size():
		if city.lots[i] != Sim.Lot.EMPTY or _has_grove(Sim.cell_at(i)):
			_draw_lot(Sim.cell_at(i))
	_create_cars()

static func lot_center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + .5) * TILE, 0, (cell.y + .5) * TILE)

func cell_from_screen(point: Vector2) -> Vector2i:
	var direction := camera.project_ray_normal(point)
	var origin := camera.project_ray_origin(point)
	var ground := origin - direction * (origin.y / direction.y)
	return Vector2i(floori(ground.x / TILE), floori(ground.z / TILE))

func change_view(motion: Vector2, scale_factor := 1.0, turn := 0.0) -> void:
	zoom = clampf(zoom * scale_factor, 18.0, 78.0)
	angle = wrapf(angle + turn, 0, TAU)
	var right := Vector3(cos(angle), 0, -sin(angle))
	var forward := Vector3(sin(angle), 0, cos(angle))
	focus += right * motion.x + forward * motion.y
	focus.x = clampf(focus.x, 0.0, WIDTH)
	focus.z = clampf(focus.z, 0.0, DEPTH)
	_update_camera()

func _update_camera() -> void:
	camera.size = zoom
	camera.position = focus + Vector3(sin(angle) * 43.0, 46.0, cos(angle) * 43.0)
	camera.look_at(focus)

func show_brush(cells: Array[Vector2i], tint: Color, show_grid: bool) -> void:
	_grid.visible = show_grid
	_brush.visible = not cells.is_empty()
	_brush_material.albedo_color = Color(tint, .57)
	if cells.is_empty():
		return
	var builder := Builder.new()
	for point in cells:
		builder.slab(lot_center(point) + Vector3.UP * .059, Vector3(TILE - .12, .018, TILE - .12), Color.WHITE)
	_brush.mesh = builder.surface.commit()

func redraw(cells: Array[Vector2i], include_neighbors: bool) -> void:
	var updated := {}
	for cell in cells:
		updated[cell] = true
		if include_neighbors:
			for offset: Vector2i in Sim.CARDINAL:
				if Sim.inside(cell + offset):
					updated[cell + offset] = true
	for cell: Vector2i in updated:
		_draw_lot(cell)

func _mesh(builder: Builder, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = builder.surface.commit()
	node.material_override = _material
	parent.add_child(node)
	return node

func _landscape() -> void:
	var river := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(210, 185)
	river.mesh = plane
	river.position = Vector3(WIDTH * .4, -.42, DEPTH * .5)
	var water := ShaderMaterial.new()
	water.shader = preload("res://games/town/river.gdshader")
	river.material_override = water
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)

	var ground := Builder.new()
	var rim := Builder.new()
	const LAND := Color("#91ae79")
	for row in range(-15, Sim.SIZE.y * 2 + 16):
		var z0 := row * TILE * .5
		var z1 := z0 + TILE * .5
		var x0 := Sim.river_bank(z0 / TILE) * TILE
		var x1 := Sim.river_bank(z1 / TILE) * TILE
		for column in 35:
			var a := float(column) / 35.0
			var b := float(column + 1) / 35.0
			var tint := LAND.lerp(Color("#adc589"), .26 + .18 * sin(row * .47 + column * .28) + .13 * cos(column * .91 - row * .1))
			ground.quad(Vector3(lerpf(x0, WIDTH + 30, a), 0, z0), Vector3(lerpf(x0, WIDTH + 30, b), 0, z0),
				Vector3(lerpf(x1, WIDTH + 30, b), 0, z1), Vector3(lerpf(x1, WIDTH + 30, a), 0, z1), tint)
		rim.quad(Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x1 - .58, -.415, z1),
			Vector3(x0 - .58, -.415, z0), Color("#d2ba8e").lerp(Color("#f4deb2"), .3 + .19 * sin(row * .75)))
		x0 -= 16.0
		x1 -= 16.0
		ground.quad(Vector3(-38, 0, z0), Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(-38, 0, z1), LAND)
		rim.quad(Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x0 + .56, -.415, z0),
			Vector3(x1 + .56, -.415, z1), Color("#cfb990"))
	_mesh(ground, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(rim, self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var scenery := Builder.new()
	var random := RandomNumberGenerator.new()
	random.seed = 18049
	for i in 55:
		var z := random.randf_range(.7, DEPTH - .7)
		var x := Sim.river_bank(z / TILE) * TILE + random.randf_range(.12, .34)
		if i % 3 == 0:
			scenery.tree(Vector3(x, 0, z), random.randf_range(.52, .98), LEAF)
		else:
			scenery.slab(Vector3(x, .027, z), Vector3(.20, .077, .32), Color("#d4cfad"))
	for i in 76:
		var z := random.randf_range(-13.0, DEPTH + 13.0)
		var x := Sim.river_bank(z / TILE) * TILE - random.randf_range(17.3, 27.0)
		scenery.tree(Vector3(x, 0, z), random.randf_range(1.1, 2.7), LEAF.lerp(Color("#477762"), random.randf() * .49))
	for i in 40:
		var z := random.randf_range(1.0, 16.0) * (-1 if i % 2 == 0 else 1) + (0.0 if i % 2 == 0 else DEPTH)
		scenery.tree(Vector3(random.randf_range(17.0, WIDTH + 13.0), 0, z), random.randf_range(1.0, 2.25), LEAF)
	# Connect the visible border lane to the fixed external-road tile.
	var entry := lot_center(Sim.ENTRY)
	scenery.slab(Vector3(WIDTH + 15, .018, entry.z), Vector3(30, .036, TILE), WALK)
	scenery.slab(Vector3(WIDTH + 15, .036, entry.z), Vector3(30, .023, 1.75), ROAD)
	for i in 12:
		scenery.slab(Vector3(WIDTH + (i + .5) * TILE, .052, entry.z), Vector3(.60, .009, .035), CREAM)
	_mesh(scenery, self)

func _make_overlays() -> void:
	var lines := ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color("#245f5766")
	lines.surface_begin(Mesh.PRIMITIVE_LINES, paint)
	for row in Sim.SIZE.y:
		for column in Sim.SIZE.x:
			if Sim.is_water(Vector2i(column, row)):
				continue
			var p := Vector3(column * TILE, .031, row * TILE)
			for offset: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				lines.surface_add_vertex(p)
				lines.surface_add_vertex(p + offset * TILE)
			if column == Sim.SIZE.x - 1:
				lines.surface_add_vertex(p + Vector3.RIGHT * TILE)
				lines.surface_add_vertex(p + (Vector3.RIGHT + Vector3.BACK) * TILE)
			if row == Sim.SIZE.y - 1:
				lines.surface_add_vertex(p + Vector3.BACK * TILE)
				lines.surface_add_vertex(p + (Vector3.RIGHT + Vector3.BACK) * TILE)
	lines.surface_end()
	_grid = MeshInstance3D.new()
	_grid.mesh = lines
	_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid.hide()
	add_child(_grid)
	_brush = MeshInstance3D.new()
	_brush_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brush_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brush.material_override = _brush_material
	_brush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brush.hide()
	add_child(_brush)

func _draw_lot(cell: Vector2i) -> void:
	if _lots.has(cell):
		_lots[cell].queue_free()
		_lots.erase(cell)
	var kind := sim.lot_at(cell)
	var art := Builder.new()
	var level := sim.development[Sim.index(cell)]
	if kind == Sim.Lot.EMPTY:
		if not _has_grove(cell):
			return
		art.tree(Vector3(-.46, 0, .17), 1.28, LEAF)
		art.tree(Vector3(.52, 0, -.38), .83, LEAF.lightened(.07))
	elif kind == Sim.Lot.ROAD:
		_draw_road(art, cell)
	else:
		var tint: Color = LOT_TINTS[kind]
		art.slab(Vector3.UP * .027, Vector3(TILE - .14, .052, TILE - .14), tint.lerp(Color("#d0d5ac"), .39))
		match kind:
			Sim.Lot.PARK: _park(art)
			Sim.Lot.SERVICES: _services(art)
			_:
				if level > 0:
					_building(art, cell, kind, level)
				else:
					art.slab(Vector3.UP * .052, Vector3(1.58, .052, 1.58), tint.lerp(CREAM, .55))
					for x in [-.80, .80]:
						for z in [-.80, .80]:
							art.slab(Vector3(x, .15, z), Vector3(.12, .23, .12), tint.darkened(.23))
	var node := _mesh(art, self)
	node.position = lot_center(cell)
	_lots[cell] = node

func _has_grove(cell: Vector2i) -> bool:
	if Sim.is_water(cell):
		return false
	var grove := cell.x <= 10 or cell.y <= 3 or cell.y >= 16
	return grove and (cell.x * 71 + cell.y * 37) % 13 < 3

func _draw_road(art: Builder, cell: Vector2i) -> void:
	art.slab(Vector3.UP * .018, Vector3(TILE, .036, TILE), WALK)
	art.slab(Vector3.UP * .036, Vector3(1.75, .023, 1.75), ROAD)
	var exits: Array[Vector2i] = []
	for offset: Vector2i in Sim.CARDINAL:
		if sim.lot_at(cell + offset) == Sim.Lot.ROAD or (cell == Sim.ENTRY and offset == Vector2i.RIGHT):
			exits.append(offset)
			var side := Vector3(offset.x, 0, offset.y)
			var size := Vector3(.46, .023, 1.75) if offset.x != 0 else Vector3(1.75, .023, .46)
			art.slab(side * 1.076 + Vector3.UP * .036, size, ROAD)
			var stripe := Vector3(.34, .009, .035) if offset.x != 0 else Vector3(.035, .009, .34)
			art.slab(side * .99 + Vector3.UP * .052, stripe, Color("#f1da91"))
	if exits.size() == 2 and exits[0] == -exits[1]:
		var stripe := Vector3(.47, .009, .035) if exits[0].x != 0 else Vector3(.035, .009, .47)
		art.slab(Vector3.UP * .052, stripe, Color("#f1da91"))
	elif exits.size() >= 3:
		for offset in exits:
			for offset_across: float in [-.42, -.14, .14, .42]:
				var center := Vector3(offset.x, 0, offset.y) * .64 + Vector3(-offset.y, 0, offset.x) * offset_across
				var stripe := Vector3(.18, .01, .15) if offset.x != 0 else Vector3(.15, .01, .18)
				art.slab(center + Vector3.UP * .055, stripe, CREAM)

func _building(art: Builder, cell: Vector2i, kind: int, level: int) -> void:
	var c := Color("#eac7a6")
	var roof := Color("#ba7362")
	var width := 1.59
	var depth := 1.53
	var height := .98 + (level - 1) * .77
	if kind == Sim.Lot.HOME:
		var colors := [Color("#f0dcc5"), Color("#f5e9d1"), Color("#d6e0b9"), Color("#ebc4ae")]
		c = colors[posmod(cell.x + cell.y * 3, colors.size())]
		var tiles := [Color("#bd6959"), Color("#6e8898"), Color("#a98772")]
		roof = tiles[posmod(cell.x * 5 + cell.y, tiles.size())]
	elif kind == Sim.Lot.SHOP:
		width = 1.94
		c = Color("#dbe7db")
		roof = Color("#628d99")
		height += .30
	else:
		width = 1.99
		depth = 1.78
		c = Color("#dcc4a7")
		roof = Color("#7e8590")
		height = .95 + (level - 1) * .48
	var foundation := .115
	var top := foundation + height
	art.slab(Vector3.UP * .085, Vector3(width + .18, .11, depth + .17), Color("#e8e1cd"))
	art.slab(Vector3.UP * (foundation + height * .5), Vector3(width, height, depth), c)
	if kind == Sim.Lot.HOME:
		art.roof(Vector3.UP * top, width + .25, depth + .20, .47, roof, c)
		art.slab(Vector3(-.45, top + .29, -.24), Vector3(.16, .40, .18), roof.darkened(.20))
	elif kind == Sim.Lot.SHOP:
		art.slab(Vector3.UP * top, Vector3(width + .13, .14, depth + .12), roof)
		art.slab(Vector3(-.35, top + .14, -.23), Vector3(.59, .18, .45), Color("#d1d9d0"))
		for stripe in 7:
			var ink := Color("#e5aa73") if stripe % 2 == 0 else CREAM
			art.slab(Vector3(-.81 + stripe * .27, .87, depth * .5 + .16), Vector3(.269, .09, .41), ink)
	else:
		art.roof(Vector3.UP * top, width + .17, depth + .12, .29, roof, c)
		art.slab(Vector3(.73, top + .29, -.42), Vector3(.24, .96, .24), Color("#af816d"))
		art.slab(Vector3(.73, top + .79, -.42), Vector3(.32, .11, .32), Color("#d5b095"))
	var floors := level if kind != Sim.Lot.WORKSHOP else mini(level, 2)
	for floor in floors:
		var y := .59 + floor * .72
		for x in [-width * .26, width * .26]:
			art.slab(Vector3(x, y, depth * .5 + .012), Vector3(.31, .38, .046), CREAM)
			art.slab(Vector3(x, y, depth * .5 + .041), Vector3(.23, .29, .024), GLASS)
		for z in [-depth * .25, depth * .25]:
			art.slab(Vector3(width * .5 + .014, y, z), Vector3(.05, .37, .35), CREAM)
			art.slab(Vector3(width * .5 + .043, y, z), Vector3(.023, .28, .26), GLASS.lightened(.07))
		art.slab(Vector3(0, y - .32, 0), Vector3(width + .07, .06, depth + .07), c.darkened(.10))
	art.slab(Vector3(0, .36, depth * .50 + .027), Vector3(.32, .53, .071), roof.darkened(.18))
	art.slab(Vector3(0, .055, 1.04), Vector3(.45, .064, .44), WALK)
	if kind == Sim.Lot.HOME:
		art.tree(Vector3(-.98, .06, .92), .52, LEAF)
	elif kind == Sim.Lot.SHOP:
		for x in [-.86, .86]:
			art.slab(Vector3(x, .13, 1.06), Vector3(.22, .23, .23), LEAF)

func _park(art: Builder) -> void:
	art.slab(Vector3.UP * .057, Vector3(.37, .03, 2.42), Color("#e7d6b3"))
	art.slab(Vector3.UP * .060, Vector3(2.42, .03, .42), Color("#e7d6b3"))
	art.slab(Vector3.UP * .101, Vector3(.72, .13, .72), CREAM)
	art.slab(Vector3.UP * .17, Vector3(.59, .018, .59), Color("#68aeb0"))
	art.slab(Vector3.UP * .23, Vector3(.10, .13, .10), Color("#dcefe6"))
	for x in [-.83, .83]:
		for z in [-.82, .82]:
			art.tree(Vector3(x, .05, z), 1.06, LEAF.lightened(.05 if x == z else 0.0))
			art.slab(Vector3(x, .16, z * .44), Vector3(.46, .08, .18), Color("#9d7864"))

func _services(art: Builder) -> void:
	art.slab(Vector3(-.39, .62, .02), Vector3(1.24, 1.15, 1.42), Color("#eae4d5"))
	art.slab(Vector3(-.39, 1.23, .02), Vector3(1.42, .18, 1.59), Color("#637c91"))
	for x in [-.71, -.33]:
		var panel := Color("#51828f")
		art.slab(Vector3(x, 1.37, -.18), Vector3(.29, .058, .68), panel)
		art.slab(Vector3(x, .69, .75), Vector3(.23, .35, .05), GLASS)
	for x in [.45, .98]:
		for z in [-.46, .08]:
			art.slab(Vector3(x, .60, z), Vector3(.10, 1.15, .10), Color("#758c89"))
	art.slab(Vector3(.72, 1.32, -.20), Vector3(.71, .45, .74), Color("#83b9bc"))
	art.slab(Vector3(.72, 1.56, -.20), Vector3(.76, .10, .79), Color("#c5e0cf"))
	art.slab(Vector3(.68, .14, .87), Vector3(.58, .22, .47), Color("#7c8f9b"))

func _create_cars() -> void:
	for i in 6:
		var art := Builder.new()
		var color: Color = [Color("#ecad6e"), Color("#def0ee"), Color("#80b1be"), Color("#d18f86")][i % 4]
		art.slab(Vector3(0, .215, 0), Vector3(.38, .22, .68), color)
		art.slab(Vector3(0, .34, .01), Vector3(.30, .15, .35), GLASS)
		art.slab(Vector3(0, .423, .02), Vector3(.28, .029, .28), color.lightened(.10))
		for x in [-.19, .19]:
			for z in [-.20, .20]:
				art.slab(Vector3(x, .12, z), Vector3(.09, .16, .16), ROAD.darkened(.55))
		var car := _mesh(art, self)
		_cars.append(car)
		_car_tiles.append(Sim.ENTRY - Vector2i(2 * i, 0))
		_car_next.append(_car_tiles[i] + Vector2i.LEFT)
		_car_progress.append(float(i % 3) * .28)
	advance_cars(0)

func advance_cars(delta: float) -> void:
	for i in _cars.size():
		var from := _car_tiles[i]
		var next := _car_next[i]
		if sim.lot_at(from) != Sim.Lot.ROAD or sim.connected[Sim.index(from)] == 0:
			from = Sim.ENTRY
			_car_tiles[i] = from
		var gap := (next - from).abs()
		if gap.x + gap.y != 1 or sim.lot_at(next) != Sim.Lot.ROAD or sim.connected[Sim.index(next)] == 0:
			next = _pick_turn(from, from, i)
			_car_next[i] = next
			_car_progress[i] = 0.0
		var car := _cars[i]
		car.visible = next != from
		if not car.visible:
			continue
		_car_progress[i] += delta * (.48 + .035 * i)
		var progress := minf(1.0, _car_progress[i])
		if progress >= 1.0:
			_car_tiles[i] = next
			_car_next[i] = _pick_turn(next, from, i)
			_car_progress[i] = fmod(_car_progress[i], 1.0)
		var direction := Vector3(next.x - from.x, 0, next.y - from.y)
		car.position = lot_center(from).lerp(lot_center(next), progress) + direction.cross(Vector3.UP) * .37
		car.rotation.y = atan2(direction.x, direction.z)

func _pick_turn(point: Vector2i, previous: Vector2i, car: int) -> Vector2i:
	for n in 4:
		var step: Vector2i = Sim.CARDINAL[(n + point.x * 7 + point.y * 3 + car) % 4]
		var neighbor := point + step
		if neighbor != previous and sim.lot_at(neighbor) == Sim.Lot.ROAD:
			return neighbor
	return previous
