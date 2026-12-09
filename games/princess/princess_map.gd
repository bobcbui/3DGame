extends Control

const World := preload("res://games/princess/princess_world.gd")
const Style := preload("res://games/cultivation/cultivation_ui_style.gd")
const FONT := preload("res://assets/ui_font.ttc")
const SHADOW := Color("14231c")
const SEA := Color("365d63")
const Atlas := World.Geo.Atlas
const Harbor := World.Geo.Harbor
const Caves := World.Underground.Plan
const WATER_TINTS := [SEA,Color("376d81"),Color("448b8b"),Color("6abdb1"),Color("678c75"),Color("85c8d7")]
const INDOOR_SITE := Rect2(World.CASTLE_SITE-Vector2(21,12),Vector2(42,52))
const OUTDOOR_SITE := World.Geo.BOUNDS
const OUTDOOR_PINS := World.PINS
const INDOOR_PINS := {"客厅":Vector2.ZERO,"卧室":Vector2(12,-3),"书房":Vector2(-12,-3),"衣帽间":Vector2(-12,3),"庭院":Vector2(0,6),"楼梯":Vector2(4.8,2.8),"藏书大厅":Vector2(0,-15)}
static var _relief: Texture2D
static var _cave_relief: Texture2D
static var _race_path := World.race_curve()
static var _headland_path := World.Geo.route_points(World.Geo.HEADLAND_GRADE)
static var _island_path := World.Geo.route_points(World.Geo.ISLAND_GRADE)
static var _dock_approach := World.Geo.route_points(Harbor.island_approach)
static var _country_dock := World.Geo.route_points(Atlas.country_dock_grade())
static var _winter_dock := World.Geo.route_points(Atlas.winter_dock_grade())
static var _gondola_stations := World.Frontier.Gondola.map_stations()
static var _outdoor_pins := _outdoor_map_pins()
signal waypoint_changed(point: Vector2)

var at := Vector2.ZERO
var inside := false
var underground := false
var upper_floor := false
var heading := 0.0
var overview := false
var waypoint := Vector2.INF
var party_marks := {}
var _map_pan := Vector2.ZERO
var _zoom := 1.0
var _drag := false
var _drag_distance := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP if overview else MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_DRAG if overview else CURSOR_ARROW
	resized.connect(queue_redraw)

func locate(world_point: Vector3, room: bool, yaw: float, upper := false, below := false) -> void:
	var next := Vector2(world_point.x, world_point.z)
	if room != inside or upper != upper_floor or below!=underground:
		underground = below
		upper_floor = upper
		inside = room
		reset_view()
	elif next.distance_squared_to(at) < .025 and absf(angle_difference(heading, yaw)) < .028:
		return
	at = next
	heading = yaw
	queue_redraw()

func set_waypoint(point: Vector2) -> void:
	if waypoint != point:
		waypoint = point
		queue_redraw()

func reset_view() -> void:
	_map_pan = Vector2.ZERO
	_zoom = 1.0
	_drag = false
	queue_redraw()

func _frame() -> Rect2:
	var inset := 4.0 if overview else 0.0
	return Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2.0)

func _scale() -> float:
	if overview or inside:
		var rect := _site()
		var fit := _frame().size / rect.size
		return maxf(.01, minf(fit.x, fit.y)) * _zoom
	return maxf(.01, _frame().size.x / 52.0)

func _center() -> Vector2:
	if overview:
		return _site().get_center() + _map_pan
	return at

func _site() -> Rect2:
	if underground: return Rect2(Caves.world_xz(Caves.bounds.position),Caves.bounds.size)
	return INDOOR_SITE if inside else OUTDOOR_SITE

func project(point: Vector2) -> Vector2:
	return _frame().get_center() + (point - _center()) * _scale()

func _world_point(pixel: Vector2) -> Vector2:
	return _center() + (pixel - _frame().get_center()) / _scale()

func _draw() -> void:
	var frame := _frame()
	if frame.size.x < 20.0 or frame.size.y < 20.0:
		return
	if underground:
		_draw_underground(frame)
		return
	draw_rect(frame, Color("253b32") if inside else SEA)
	if not inside:
		_draw_surface(frame)
	_draw_grid(frame)
	if inside:
		for rect: Rect2 in ([World.Villa.hall,World.Villa.balcony,World.Villa.rear_hall] if upper_floor else [World.HALL_FLOOR,World.ROOM_FLOOR,World.WEST_FLOOR,World.Villa.rear_hall]):
			_draw_floor(frame,rect,Color("aca689"))
		if not upper_floor:
			for i in World.Courtyard.rooms.size():
				var color := Color("718b65") if i == 3 else Color("9f8f76")
				_draw_floor(frame,World.Courtyard.rooms[i],color)
			_draw_court_doors(frame)
	else:
		_draw_floor(frame,World.Geo.RACE,Color("85998b"))
		for road: Array in [World.STABLE_PATH,World.RANGE_PATH,World.FIELD_LINK,World.HUNT_PATH,World.RACE_PATH,World.CART_ROAD,World.CART_SHORTCUT,World.Geo.HUNT_ROAD,World.Geo.FORD_ROAD,World.Lakefront.OVERLOOK_PATH,World.Lakefront.COVE_PATH,_headland_path,World.Geo.LAKE_BRIDGE_PATH,_island_path,_dock_approach,_country_dock,_winter_dock,_race_path]:
			for i in range(1,road.size()): _draw_line(frame,road[i-1],road[i],Color("ebcb96"),1.7)
		if overview:
			_draw_atlas_roads(frame)
			_draw_harbor_route(frame)
			_draw_gondola_route(frame)
		_draw_atlas_crossings(frame)
	if inside: _draw_floor(frame,World.Villa.stair,Color("936c48"))
	if overview and not inside and _scale()<.36:
		_draw_atlas_regions(frame)
	if not inside and (not overview or _scale()>.10):
		for portal: Dictionary in Caves.Layout.data.portals:
			_draw_portal(frame,Caves.surface_at(portal),Caves.room_name(int(portal.room)))
	var pins := _map_pins()
	for title: String in pins:
		if not inside and overview and Harbor.places.has(title) and _scale()<1.18: continue
		if not inside and overview and _scale()<.36 and title not in ["湖畔城堡","风铃草原","深林河谷","赤岩峡谷","群峰巢穴","白石崖",Harbor.PORT_NAME,"湖港城镇"]: continue
		var region:=World.Geo.NAMES.find(title) if not inside else -1
		var caption: String=World.Geo.region_title(region) if overview and region>=0 else str(title)
		if title=="白石崖": caption="白石崖 · 白虎 Lv.18"
		var pin: Vector2 = pins[title]
		_draw_pin(frame,pin,caption)
	if waypoint.is_finite():
		_draw_waypoint(frame)
	if not inside:
		for mark: Dictionary in party_marks.values():
			var screen:=project(mark.point).clamp(frame.position+Vector2(6,7),frame.end-Vector2(6,7))
			draw_circle(screen,5,SHADOW)
			draw_circle(screen,3.5,Color("85f1dc"))
			if overview: _draw_text(screen+Vector2(7,-5),str(mark.title),Color("d7fff3"),12)
	var player := project(at)
	if frame.grow(-9.0).has_point(player):
		_draw_player(player)
	_draw_text(frame.position + Vector2(8, 19), "北", Style.PAPER, 14)
	draw_rect(frame, Color("c9bc888f"), false, 1.0)

func _draw_surface(frame: Rect2) -> void:
	var chart := World.Geo.BOUNDS
	var extent := Rect2(project(chart.position), chart.size * _scale())
	var clipped := extent.intersection(frame)
	if clipped.has_area():
		if _relief == null:
			var img := Image.create_empty(240,272,false,Image.FORMAT_RGB8)
			for y in img.get_height():
				for x in img.get_width():
					var p := chart.position + chart.size * Vector2(x+.5,y+.5)/Vector2(img.get_size())
					var h := World.Geo.elevation(p)
					var shade := clampf((h-World.Geo.elevation(p-Vector2(20,10)))*.019,-.22,.21)
					var water := Atlas.water_kind(p)
					var land := Atlas.terrain_weight(p)>.65 or World.Geo.playable(p)
					var tint := World.Geo.plant_tint(p,h).darkened(.08-shade) if land else SEA
					if water != Atlas.WATER_NONE and h < Atlas.water_level(p):
						tint = WATER_TINTS[water]
					elif Atlas.terrain_weight(p)>.32:
						tint = tint.lerp(Color("c3a674"),Atlas.road_at(p)*.8)
					img.set_pixel(x,y,tint)
			_relief = ImageTexture.create_from_image(img)
		var relief := _relief
		var density := Vector2(relief.get_size()) / extent.size
		draw_texture_rect_region(relief, clipped, Rect2((clipped.position - extent.position) * density, clipped.size * density))

func _draw_atlas_regions(frame: Rect2) -> void:
	for region: Dictionary in Atlas.DATA.data.regions:
		if int(region.id)==6: continue
		var caption: String = region.short
		var screen := project(Atlas.to_world(Vector2(region.x,region.y)))
		var text_width := FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var label := screen-Vector2(text_width*.5,-5)
		if not frame.grow(-22.0).has_point(screen): continue
		_draw_text(label,caption,Color(region.color).lightened(.24),14)

func _draw_atlas_roads(frame: Rect2) -> void:
	var chart := Rect2(_world_point(frame.position),frame.size/_scale())
	for trace: PackedVector2Array in Atlas.road_traces():
		for i in range(0,trace.size(),2):
			var first := trace[i]
			var last := trace[i+1]
			if chart.grow(26.0).has_point(first): _draw_line(frame,first,last,Color("c6ab7bcd"),1.15)
	var ford := World.Wetlands.ford_points()
	for i in range(1,ford.size()):
		if chart.grow(26.0).has_point(ford[i-1]): _draw_line(frame,ford[i-1],ford[i],Color("9ddbd0"),1.45)

func _draw_gondola_route(frame: Rect2) -> void:
	var start := _gondola_stations[0]
	var end := _gondola_stations[1]
	var sections := maxi(2,ceili(start.distance_to(end)*_scale()/10.0))
	for i in sections:
		_draw_line(frame,start.lerp(end,float(i)/sections),start.lerp(end,(float(i)+.66)/sections),Color("e6b27f"),1.7)

func _draw_harbor_route(frame: Rect2) -> void:
	var tint := Color("9ee2dd")
	for i in range(1,Harbor.channel.size()):
		var a := Harbor.channel[i-1]
		var b := Harbor.channel[i]
		var segments := maxi(1,ceili(a.distance_to(b)*_scale()/13.0))
		for j in segments:
			_draw_line(frame,a.lerp(b,float(j)/segments),a.lerp(b,(float(j)+.63)/segments),tint,1.4)
	if _scale()<.36: return
	for road: Array in Harbor.STREETS:
		for i in range(1,road.size()):
			_draw_line(frame,Harbor.town+road[i-1],Harbor.town+road[i],Color("d1c4a3"),1.15)
	for lane: PackedVector2Array in [Harbor.hillside_lane,Harbor.canal_walk,Harbor.warehouse_walk]:
		for i in range(1,lane.size()):
			_draw_line(frame,lane[i-1],lane[i],Color("e3d3b3"),1.24)

func _draw_underground(frame: Rect2) -> void:
	draw_rect(frame,Color("1c2930"))
	if _cave_relief==null: _cave_relief = _bake_cave_chart()
	var rect := _site()
	var extent := Rect2(project(rect.position),rect.size*_scale())
	var visible := extent.intersection(frame)
	if visible.has_area():
		var density := Vector2(_cave_relief.get_size())/extent.size
		draw_texture_rect_region(_cave_relief,visible,Rect2((visible.position-extent.position)*density,visible.size*density))
	for id: int in Caves.rooms:
		var room: Dictionary = Caves.rooms[id]
		_draw_pin(frame,Caves.world_xz(Caves.point(room.point)),Caves.room_name(id))
	for portal: Dictionary in Caves.Layout.data.portals:
		_draw_portal(frame,Caves.world_xz(Caves.arrival_at(portal)),"出洞 · "+Caves.Atlas.source_point(int(portal.place)).name if _scale()>2.75 else "")
	if waypoint.is_finite(): _draw_waypoint(frame)
	var marker := project(at)
	if frame.grow(-10).has_point(marker): _draw_player(marker)
	_draw_text(frame.position+Vector2(8,19),"北",Style.PAPER,14)
	draw_rect(frame,Color("b6c7bd88"),false,1.0)

func _draw_portal(frame: Rect2,at_world: Vector2,title: String) -> void:
	var p := project(at_world)
	if not frame.grow(-7.0).has_point(p): return
	var ink := Color("c3bdda") if not underground else Color("efd198")
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*5,p+Vector2.RIGHT*5,p+Vector2.DOWN*5,p+Vector2.LEFT*5]),ink)
	if not title.is_empty() and _scale()>.48:
		_draw_pin(frame,at_world,title)

static func _bake_cave_chart() -> ImageTexture:
	var dimensions := Caves.size
	var chart := Image.create_empty(dimensions.x,dimensions.y,false,Image.FORMAT_RGB8)
	for y in dimensions.y:
		for x in dimensions.x:
			var p := Caves.field_origin+Vector2(x,y)*Caves.grid
			var cleared := Caves.clearance(p)
			var tint := Color("23333c")
			if cleared>=-.19:
				tint = Color("716d58").lerp(Color("a7ad90"),smoothstep(-.19,4.5,cleared))
				if Caves.basin_surface(p)>Caves.floor_height(p)+.16:
					tint = Color("448682")
			chart.set_pixel(x,y,tint)
	return ImageTexture.create_from_image(chart)

static func _outdoor_map_pins() -> Dictionary:
	var result := OUTDOOR_PINS.duplicate()
	result.merge(Harbor.places)
	result.merge(World.Highlands.pins())
	result.merge(World.Ruins.pins())
	result.merge(World.Riverside.pins())
	result.merge(World.Woodland.pins())
	result.merge(World.Country.pins())
	result.merge(World.Wetlands.pins())
	result.merge(World.Coast.pins())
	result.merge(World.Winter.pins())
	result.merge(World.Frontier.pins())
	var causeway := World.Geo.LAKE_BRIDGE_PATH
	result[Atlas.source_point(12).name] = causeway[causeway.size()/2]
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.title!=Atlas.source_point(50).name: continue
		var center := bridge.grade[bridge.grade.size()/2]
		result[bridge.title] = Vector2(center.x,center.z)
		break
	result[Harbor.PORT_NAME] = Harbor.port_board
	result[Harbor.ISLAND_NAME] = Harbor.ISLAND_BOARD
	result["湖港城镇"] = Harbor.town
	return result

func _draw_atlas_crossings(frame: Rect2) -> void:
	var world_frame := Rect2(_world_point(frame.position),frame.size/_scale())
	var stride := maxi(1,roundi(3.0/maxf(.01,_scale())/3.0))
	for bridge: Atlas.Crossing in Atlas.crossings():
		if not world_frame.intersects(bridge.bounds): continue
		var grade := bridge.grade
		var start := 0
		while start < grade.size()-1:
			var i := mini(start+stride,grade.size()-1)
			var a := grade[start]
			var b := grade[i]
			_draw_line(frame,Vector2(a.x,a.z),Vector2(b.x,b.z),Color("ead6ae"),1.7)
			start = i
		if overview and _scale()>.32:
			var middle := grade[grade.size()/2]
			_draw_pin(frame,Vector2(middle.x,middle.z),bridge.title)

func _map_pins() -> Dictionary:
	if underground:
		var result := {}
		for id: int in Caves.rooms:
			result[Caves.room_name(id)] = Caves.world_xz(Caves.point(Caves.rooms[id].point))
		return result
	if not inside: return _outdoor_pins
	var local := INDOOR_PINS.duplicate()
	if upper_floor:
		local = {"二楼起居厅":Vector2(-7,0), "观湖阳台":Vector2(0,8.6), "楼梯":World.Villa.stair.get_center(), "城堡长廊":Vector2(0,-15)}
	else:
		for i in World.Courtyard.TITLES.size():
			local[World.Courtyard.TITLES[i]] = World.Courtyard.map_arrival(i)
	for name: String in local:
		local[name] = World.CASTLE_SITE-local[name]
	return local

func _draw_court_doors(frame: Rect2) -> void:
	const Court := World.Courtyard
	var ink := Color("f4db9c")
	var half_entry := float(Court.PLAN.data.district.library_door_width)*.5
	var entry := World.CASTLE_SITE-Vector2(0,Court.front)
	_draw_line(frame,entry-Vector2(half_entry,0),entry+Vector2(half_entry,0),ink,2.4)
	var half_shop := float(Court.PLAN.data.district.door_width)*.5
	var doors: Array = Court.PLAN.data.district.doorways
	for i in doors.size():
		var center := World.CASTLE_SITE-Vector2(Court.garden_half*(-1.0 if i==0 else 1.0),doors[i])
		_draw_line(frame,center-Vector2(0,half_shop),center+Vector2(0,half_shop),ink,2.4)

func _draw_grid(frame: Rect2) -> void:
	var step := 5.0 if inside else (500.0 if _scale()<.6 else 20.0)
	var first := (_world_point(frame.position) / step).ceil() * step
	var origin := project(first)
	var pixels := step * _scale()
	var ink := Color("bdcf9660") if inside else Color("63795876")
	for i in range(ceili((frame.end.x - origin.x) / pixels)):
		var x := origin.x + i * pixels
		draw_line(Vector2(x, frame.position.y), Vector2(x, frame.end.y), ink)
	for i in range(ceili((frame.end.y - origin.y) / pixels)):
		var y := origin.y + i * pixels
		draw_line(Vector2(frame.position.x, y), Vector2(frame.end.x, y), ink)

func _draw_floor(frame: Rect2, room: Rect2, tint := Color("475e48")) -> void:
	var origin := World.CASTLE_SITE-room.end if inside else room.position
	var rect := Rect2(project(origin), room.size * _scale()).intersection(frame)
	if rect.has_area():
		draw_rect(rect, tint)
		draw_rect(rect, Style.GOLD.darkened(.25), false, 1.1)

func _draw_line(frame: Rect2, first: Vector2, last: Vector2, tint: Color, width: float) -> void:
	var a := project(first)
	var b := project(last)
	var points := PackedVector2Array()
	if frame.has_point(a): points.append(a)
	if frame.has_point(b): points.append(b)
	var corners := [frame.position, Vector2(frame.end.x, frame.position.y), frame.end, Vector2(frame.position.x, frame.end.y)]
	for i in 4:
		var crossing: Variant = Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i+1) % 4])
		if crossing != null and not points.has(crossing):
			points.append(crossing)
	if points.size() >= 2:
		draw_line(points[0], points[1], tint, width, true)

func _draw_pin(frame: Rect2, spot: Vector2, caption: String) -> void:
	var p := project(spot)
	if not frame.grow(-7).has_point(p):
		return
	var radius := 4.4 if overview else 3.4
	draw_circle(p, radius + 1, SHADOW, true, -1, true)
	draw_circle(p, radius, Style.GOLD, true, -1, true)
	if not overview and caption == "正门":
		return
	var points := 15 if overview else 12
	var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var x := p.x + 8 if p.x + 8 + width < frame.end.x - 4 else p.x - 8 - width
	if x >= frame.position.x + 4:
		var baseline := maxf(p.y + 4, frame.position.y + 16)
		if overview:
			draw_rect(Rect2(x - 3, baseline - points + 2, width + 6, points + 3), Color("263a30d9"))
		_draw_text(Vector2(x, baseline), caption, Style.PAPER, points)

func _draw_player(p: Vector2) -> void:
	draw_circle(p, 9, SHADOW, true, -1, true)
	draw_arc(p, 9, 0, TAU, 32, Color("e4f6cfc7"), 1.0, true)
	var forward := Vector2(-sin(heading), -cos(heading))
	var wing := forward.orthogonal() * 4.0
	draw_colored_polygon(PackedVector2Array([p+forward*6.3, p-forward*4.0+wing, p-forward*1.6, p-forward*4.0-wing]), Color("e4f6cf"))

func _draw_waypoint(frame: Rect2) -> void:
	var space := frame.grow(-10.0)
	var p := project(waypoint)
	var delta := p - space.get_center()
	var ratio := delta.abs() / (space.size * .5)
	p = space.get_center() + delta / maxf(1.0, maxf(ratio.x, ratio.y))
	draw_circle(p, 7, SHADOW, true, -1, true)
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*6, p+Vector2.RIGHT*5, p+Vector2.DOWN*6, p+Vector2.LEFT*5]), Style.JADE)

func _draw_text(p: Vector2, caption: String, tint: Color, points: int) -> void:
	draw_string_outline(FONT, p, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 3, SHADOW)
	draw_string(FONT, p, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points, tint)

func _gui_input(event: InputEvent) -> void:
	if not overview:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var anchor := _world_point(event.position)
					var factor := 1.23 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.23
					_zoom = clampf(_zoom * factor, .70, 125.0)
					_map_pan += anchor - _world_point(event.position)
			MOUSE_BUTTON_LEFT:
				if event.pressed: _drag_distance = 0.0
				elif _drag and _drag_distance < 5.0:
					waypoint_changed.emit(_select_point(event.position))
				_drag = event.pressed
			MOUSE_BUTTON_RIGHT:
				if event.pressed: waypoint_changed.emit(Vector2.INF)
			_: return
	elif event is InputEventMouseMotion and _drag:
		_map_pan -= event.relative / _scale()
		_drag_distance += event.relative.length()
	else:
		return
	var limit := _site().size
	_map_pan = _map_pan.clamp(-limit, limit)
	queue_redraw()
	accept_event()

func _select_point(pixel: Vector2) -> Vector2:
	var pins := _map_pins()
	var point := _world_point(pixel)
	var threshold := 12.0
	for title: String in pins:
		if not inside and overview and Harbor.places.has(title) and _scale()<1.18: continue
		var spot: Vector2 = pins[title]
		var gap := pixel.distance_to(project(spot))
		if gap < threshold:
			point = spot
			threshold = gap
	if not inside:
		for portal: Dictionary in Caves.Layout.data.portals:
			var spot := Caves.world_xz(Caves.arrival_at(portal)) if underground else Caves.surface_at(portal)
			var gap := pixel.distance_to(project(spot))
			if gap<threshold:
				point=spot
				threshold=gap
	if not underground and not inside and _scale()>.32:
		for bridge: Atlas.Crossing in Atlas.crossings():
			var middle := bridge.grade[bridge.grade.size()/2]
			var spot := Vector2(middle.x,middle.z)
			var gap := pixel.distance_to(project(spot))
			if gap < threshold:
				point = spot
				threshold = gap
	return point
