extends Button

signal map_requested

const Data := preload("res://games/cultivation/cultivation_data.gd")
const UiStyle := preload("res://games/cultivation/cultivation_ui_style.gd")
const Journey := Data.Journey
const FONT := preload("res://assets/ui_font.ttc")

const VIEW_WIDTH := 54.0
const GRID_SPACING := 10.0
const FRAME_INSET := 4.0
const FOOTER_HEIGHT := 33.0
const MAP_INK := Color("355740")
const MAP_GRID := Color("63795876")
const PLAYER := Color("e4f6cf")
const PARTY := Color("9dd8e9")
const ROAD := Color("c5a676")
const RIVER := Color("3d7474")
const RIVER_BANK := Color("719f92")
const SEA := Color("2d6681")
const SHORE := Color("b6ad89")
const SITE := Color("b7c8a9")
const REALM := Color("c4b8de")
const SHADOW := Color("101a16")

var player_point := Vector2.ZERO
var player_facing := 0.0
var waypoint := Vector2.INF
var party_points: Array[Vector2] = []

var _region := ""
var _sites: Dictionary
var _roads: Array[PackedVector2Array] = []
var _road_bounds: Array[Rect2] = []
var _river := Journey.river_outline(Journey.RIVER_LEFT, Journey.RIVER_RIGHT)
var _river_bounds: Rect2
var _coast := Journey.coast_outline()
var _lake := Journey.lake_outline()
var _normal_style: StyleBoxFlat
var _hover_style: StyleBoxFlat
var _key_style: StyleBoxFlat

func _init() -> void:
	custom_minimum_size = Vector2(142.0, 110.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "打开舆图 · M"
	var transparent := StyleBoxEmpty.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, transparent)
	_normal_style = UiStyle.hud_panel(Vector2.ZERO)
	_hover_style = UiStyle.hud_panel(Vector2.ZERO)
	_hover_style.bg_color = UiStyle.HUD_GLASS.lightened(0.17)
	_hover_style.border_color = UiStyle.HUD_LIGHT
	_key_style = UiStyle.surface(Color("14271ff0"), Color("a9956c"), 5, Vector2.ZERO)
	configure(Data.atlas_sites(), Data.Waypoints.routes())
	_river_bounds.position = _river[0]
	for point: Vector2 in _river:
		_river_bounds = _river_bounds.expand(point)
	pressed.connect(map_requested.emit)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)

func configure(sites: Dictionary, roads: Array) -> void:
	_sites = sites
	_roads.clear()
	_road_bounds.clear()
	for pair: Array in roads:
		var first: Dictionary = sites.get(pair[0], {})
		var last: Dictionary = sites.get(pair[1], {})
		if first.is_empty() or last.is_empty():
			continue
		_cache_road(Journey.road_path(first.point, last.point, pair[0]))
	queue_redraw()

func set_region(title: String) -> void:
	if title != _region:
		_region = title
		queue_redraw()

func update_travel(point: Vector2, facing: float, marker: Vector2, peers: Array[Vector2]) -> void:
	if point == player_point and facing == player_facing and marker == waypoint and peers == party_points:
		return
	player_point = point
	player_facing = facing
	waypoint = marker
	party_points = peers.duplicate()
	queue_redraw()

func project(point: Vector2) -> Vector2:
	var plot := _plot()
	return plot.get_center() + (point - player_point) * (plot.size.x / VIEW_WIDTH)

func waypoint_in_bounds() -> bool:
	return waypoint.is_finite() and _plot().grow(-9.0).has_point(project(waypoint))

func waypoint_pixel() -> Vector2:
	if not waypoint.is_finite():
		return Vector2.INF
	var pos := project(waypoint)
	var safe := _plot().grow(-9.0)
	if safe.has_point(pos):
		return pos
	var offset := pos - safe.get_center()
	var scale := offset.abs() / (safe.size * 0.5).max(Vector2.ONE)
	return safe.get_center() + offset / maxf(1.0, maxf(scale.x, scale.y))

func waypoint_distance() -> float:
	return player_point.distance_to(waypoint) if waypoint.is_finite() else INF

func _plot() -> Rect2:
	return Rect2(Vector2.ONE * FRAME_INSET, size - Vector2(FRAME_INSET * 2.0, FOOTER_HEIGHT))

func _draw() -> void:
	var plot := _plot()
	if plot.size.x < 30.0 or plot.size.y < 30.0:
		return
	draw_style_box(_hover_style if is_hovered() else _normal_style, Rect2(Vector2.ZERO, size))
	draw_rect(plot, MAP_INK)
	if Journey.coast_distance(player_point) > -VIEW_WIDTH:
		draw_rect(plot, SEA)
		_draw_water_polygon(_coast, plot, MAP_INK)
		var previous := project(_coast[-1])
		for world_point: Vector2 in _coast:
			var pixel := project(world_point)
			_draw_clipped_line(plot, previous, pixel, SHORE, 2.0)
			previous = pixel
	_draw_grid(plot)
	_draw_roads(plot)
	_draw_river(plot)
	if player_point.distance_squared_to(Journey.LAKE_CENTER) < VIEW_WIDTH * VIEW_WIDTH:
		_draw_water_polygon(_lake, plot, RIVER)
	_draw_bridges(plot)
	var compass := _compass_position(plot)
	_draw_sites(plot, compass)
	_draw_party(plot)
	_draw_player(plot.get_center())
	_draw_waypoint(plot)
	_draw_compass(compass)
	_draw_footer(plot)
	UiStyle.draw_hud_corners(self, size)

func _draw_water_polygon(outline: PackedVector2Array, plot: Rect2, color: Color) -> void:
	var border := PackedVector2Array([plot.position, Vector2(plot.end.x, plot.position.y),
		plot.end, Vector2(plot.position.x, plot.end.y)])
	var polygon := PackedVector2Array()
	for point: Vector2 in outline:
		polygon.append(project(point))
	for visible: PackedVector2Array in Geometry2D.intersect_polygons(polygon, border):
		draw_colored_polygon(visible, color)

func _draw_grid(plot: Rect2) -> void:
	var scale := plot.size.x / VIEW_WIDTH
	var span := plot.size / scale * 0.5
	var first := ((player_point - span) / GRID_SPACING).ceil() * GRID_SPACING
	var start := project(first)
	var step := GRID_SPACING * scale
	for x: int in range(ceili((plot.end.x - start.x) / step)):
		var column := start.x + x * step
		draw_line(Vector2(column, plot.position.y), Vector2(column, plot.end.y), MAP_GRID)
	for y: int in range(ceili((plot.end.y - start.y) / step)):
		var row := start.y + y * step
		draw_line(Vector2(plot.position.x, row), Vector2(plot.end.x, row), MAP_GRID)

func _draw_river(plot: Rect2) -> void:
	var a := project(_river_bounds.position)
	var b := project(_river_bounds.end)
	if not plot.intersects(Rect2(a, b - a)):
		return
	var intervals := (_river.size() >> 1) - 1
	var rate := intervals / (Journey.RIVER_RIGHT - Journey.RIVER_LEFT)
	var relative_x := player_point.x - Journey.RIVER_LEFT
	var margin := VIEW_WIDTH * 0.5 + 1.0
	var start := clampi(floori((relative_x - margin) * rate), 0, intervals)
	var finish := clampi(ceili((relative_x + margin) * rate), 0, intervals)
	var river := PackedVector2Array()
	for index in range(start, finish + 1):
		river.append(project(_river[index]))
	for index in range(finish, start - 1, -1):
		river.append(project(_river[_river.size() - 1 - index]))
	var border := PackedVector2Array([plot.position, Vector2(plot.end.x, plot.position.y),
		plot.end, Vector2(plot.position.x, plot.end.y)])
	for polygon: PackedVector2Array in Geometry2D.intersect_polygons(river, border):
		draw_colored_polygon(polygon, RIVER)
	for i: int in range(river.size() - 1):
		_draw_clipped_line(plot, river[i], river[i + 1], RIVER_BANK, 0.7)

func _cache_road(road: PackedVector2Array) -> void:
	var bounds := Rect2(road[0], Vector2.ZERO)
	for point: Vector2 in road:
		bounds = bounds.expand(point)
	_roads.append(road)
	_road_bounds.append(bounds.grow(0.25))

func _draw_roads(plot: Rect2) -> void:
	var scale := plot.size.x / VIEW_WIDTH
	var span := plot.size / scale
	var visible_area := Rect2(player_point - span * 0.5, span)
	for i: int in _roads.size():
		if not visible_area.intersects(_road_bounds[i]):
			continue
		var road := _roads[i]
		var previous := project(road[0])
		for j: int in range(1, road.size()):
			var pixel := project(road[j])
			_draw_clipped_line(plot, previous, pixel, ROAD, 1.15)
			previous = pixel

func _draw_bridges(plot: Rect2) -> void:
	var inside := plot.grow(-3.0)
	for bridge: Dictionary in Journey.BRIDGES:
		var bridge_start := project(Vector2(bridge.x, bridge.south_z))
		var bridge_end := project(Vector2(bridge.x, bridge.north_z))
		_draw_clipped_line(inside, bridge_start, bridge_end, SHADOW, 4.1)
		_draw_clipped_line(inside, bridge_start, bridge_end, UiStyle.GOLD, 2.25)

func _draw_clipped_line(plot: Rect2, start: Vector2, finish: Vector2, color: Color, width: float) -> void:
	var direction := finish - start
	var low := 0.0
	var high := 1.0
	for axis: int in 2:
		if is_zero_approx(direction[axis]):
			if start[axis] < plot.position[axis] or start[axis] > plot.end[axis]:
				return
			continue
		var lo := (plot.position[axis] - start[axis]) / direction[axis]
		var hi := (plot.end[axis] - start[axis]) / direction[axis]
		low = maxf(low, minf(lo, hi))
		high = minf(high, maxf(lo, hi))
		if low > high:
			return
	draw_line(start + direction * low, start + direction * high, color, width, true)

func _draw_sites(plot: Rect2, compass: Vector2) -> void:
	var interior := plot.grow(-7.0)
	var labeled: Array[Dictionary] = []
	for id: String in _sites:
		var site: Dictionary = _sites[id]
		var pixel := project(site.point)
		if not interior.has_point(pixel):
			continue
		var tint := REALM if id in Data.REALM_REWARD_ORDER else (UiStyle.GOLD if Data.Cities.SITES.has(id) else SITE)
		draw_circle(pixel, 3.75, SHADOW, true, -1.0, true)
		if tint == REALM:
			_diamond(pixel, 3.1, tint)
		else:
			draw_circle(pixel, 2.55, tint, true, -1.0, true)
		labeled.append({"name": site.title, "pixel": pixel, "tint": tint, "distance": site.point.distance_squared_to(player_point)})
	labeled.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	var center := plot.get_center()
	var used: Array[Rect2] = [Rect2(center - Vector2.ONE * 10.0, Vector2.ONE * 20.0),
		Rect2(compass - Vector2(10.0, 12.0), Vector2(20.0, 24.0))]
	if waypoint.is_finite():
		used.append(Rect2(waypoint_pixel() - Vector2.ONE * 9.0, Vector2.ONE * 18.0))
	var placed := 0
	for site: Dictionary in labeled:
		if _label_site(site, plot.grow(-3.0), used):
			placed += 1
			if placed >= (2 if size.x >= 162.0 else 1):
				break

func _label_site(site: Dictionary, interior: Rect2, used: Array[Rect2]) -> bool:
	const POINT_SIZE := 12
	var title: String = site.name
	var width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, POINT_SIZE).x
	var pixel: Vector2 = site.pixel
	var preferred := 1.0 if pixel.x >= interior.get_center().x else -1.0
	for side: float in [preferred, -preferred]:
		var left := pixel.x + 6.0 if side > 0.0 else pixel.x - width - 6.0
		var bounds := Rect2(Vector2(left, pixel.y - 7.0), Vector2(width, 15.0))
		if not interior.encloses(bounds):
			continue
		if used.any(func(other: Rect2) -> bool: return other.grow(1.0).intersects(bounds)):
			continue
		var baseline := bounds.position + Vector2(0, 12.0)
		draw_string_outline(FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, POINT_SIZE, 3, SHADOW)
		draw_string(FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, POINT_SIZE, site.tint)
		used.append(bounds)
		return true
	return false

func _draw_waypoint(plot: Rect2) -> void:
	if not waypoint.is_finite():
		return
	var pos := waypoint_pixel()
	var center := plot.get_center()
	if pos.distance_squared_to(center) < 11.0 * 11.0:
		draw_arc(center, 10.6, 0.0, TAU, 32, UiStyle.GOLD, 1.4, true)
		return
	draw_circle(pos, 6.8, SHADOW, true, -1.0, true)
	if waypoint_in_bounds():
		_diamond(pos, 5.1, UiStyle.GOLD)
	else:
		_arrow(pos, (pos - plot.get_center()).normalized(), UiStyle.GOLD)

func _draw_party(plot: Rect2) -> void:
	var interior := plot.grow(-5.0)
	for player: Vector2 in party_points:
		var pos := project(player)
		if interior.has_point(pos):
			draw_circle(pos, 4.0, SHADOW, true, -1.0, true)
			draw_circle(pos, 2.8, PARTY, false, 1.35, true)

func _draw_player(pos: Vector2) -> void:
	draw_circle(pos, 9.1, SHADOW, true, -1.0, true)
	draw_arc(pos, 9.1, 0.0, TAU, 32, Color(PLAYER, 0.78), 1.0, true)
	_arrow(pos, Vector2(sin(player_facing), cos(player_facing)), PLAYER)

func _arrow(pos: Vector2, step: Vector2, color: Color) -> void:
	var wing := step.orthogonal() * 4.25
	draw_colored_polygon(PackedVector2Array([pos + step * 6.3, pos - step * 4.1 + wing,
		pos - step * 1.6, pos - step * 4.1 - wing]), color)

func _diamond(pos: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([pos + Vector2.UP * radius, pos + Vector2.RIGHT * radius,
		pos + Vector2.DOWN * radius, pos + Vector2.LEFT * radius]), color)

func _compass_position(plot: Rect2) -> Vector2:
	var left := plot.position + Vector2(11.0, 12.0)
	var marker := waypoint_pixel()
	if marker.distance_squared_to(left) < 21.0 * 21.0:
		return Vector2(plot.end.x - 11.0, left.y)
	return left

func _draw_compass(pos: Vector2) -> void:
	draw_string_outline(FONT, pos + Vector2(-6.0, 4.0), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, SHADOW)
	draw_string(FONT, pos + Vector2(-6.0, 4.0), "北", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiStyle.PAPER)

func _draw_footer(plot: Rect2) -> void:
	draw_line(Vector2(2, plot.end.y), Vector2(size.x - 2, plot.end.y), Color("d1c18d94"), 1.0)
	var baseline := size.y - 11.0
	var key := Rect2(Vector2(size.x - 34.0, size.y - 28.0), Vector2(23.0, 21.0))
	draw_style_box(_key_style, key)
	draw_string(FONT, key.position + Vector2(6.0, 15.0), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiStyle.PAPER)
	var place := "舆图" if _region.is_empty() else _region
	if waypoint.is_finite():
		var distance := "途标 %d 米" % roundi(waypoint_distance())
		var width := FONT.get_string_size(distance, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var x := key.position.x - width - 8.0
		draw_string(FONT, Vector2(x, baseline), distance, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiStyle.HUD_LIGHT)
		if x >= 43.0:
			draw_string(FONT, Vector2(12.0, baseline), place, HORIZONTAL_ALIGNMENT_LEFT, x - 16.0, 13, UiStyle.PAPER)
	else:
		var caption := "舆图 · " + _region if not _region.is_empty() else place
		draw_string(FONT, Vector2(14.0, baseline), caption, HORIZONTAL_ALIGNMENT_LEFT, key.position.x - 19.0, 14, UiStyle.PAPER)
