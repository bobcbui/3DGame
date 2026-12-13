extends Control

const World := preload("res://games/princess/princess_world.gd")
const Style := preload("res://games/princess/estate_ui_style.gd")
const Fauna := preload("res://games/princess/estate_fauna.gd")
const Geo := World.Geo
const FONT := preload("res://assets/ui_font.ttc")
const SHADOW := Color("14231c")
const SEA := Color("365d63")
const Atlas := World.Geo.Atlas
const Harbor := World.Geo.Harbor
const Caves := World.Underground.Plan
const Views := preload("res://games/princess/estate_scene_views.gd")
const ATLAS_CHART_PATH := "res://games/princess/assets/estate_atlas_chart.png"
const ATLAS_SIZE := Vector2(Atlas.SIZE - Vector2i.ONE)
const WATER_TINTS := [SEA,Color("376d81"),Color("448b8b"),Color("6abdb1"),Color("678c75"),Color("85c8d7")]
const INDOOR_SITE := Rect2(World.CASTLE_SITE-Vector2(21,12),Vector2(42,52))
const OUTDOOR_SITE := World.Geo.BOUNDS
const INDOOR_PINS := {"客厅":Vector2.ZERO,"卧室":Vector2(12,-3),"书房":Vector2(-12,-3),"衣帽间":Vector2(-12,3),"庭院":Vector2(0,6),"楼梯":Vector2(4.8,2.8),"藏书大厅":Vector2(0,-15)}
static var _relief: Texture2D
static var _yunlan_relief: Texture2D
static var _atlas_chart: Texture2D
static var _chart_loaded := false
static var _cave_relief: Texture2D
static var _race_path := World.race_curve()
static var _headland_path := World.Geo.route_points(World.Geo.HEADLAND_GRADE)
static var _island_path := World.Geo.route_points(World.Geo.ISLAND_GRADE)
static var _dock_approach := World.Geo.route_points(Harbor.island_approach)
static var _country_dock := World.Geo.route_points(Atlas.country_dock_grade())
static var _winter_dock := World.Geo.route_points(Atlas.winter_dock_grade())
static var _gondola_stations := World.Frontier.Gondola.map_stations()
static var _outdoor_pins := Views.outdoor_pins()
signal waypoint_changed(point: Vector2)
signal scene_selected(id: int)
signal region_selected(id: int)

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
var view_region := -1
var selected_view := 0
var interior_map := ""
var local_position := Vector2.ZERO
var local_marks := PackedVector2Array()
var _wildlife := PackedVector3Array()
var _chart_seed := -1
var _local_chart: ImageTexture
var _local_bounds := Rect2()
var _local_samples: Dictionary[Vector2i,Vector4] = {}

func set_wildlife(live: Dictionary) -> void:
	# Keep only a snapshot, so unloading a herd leaves no references to actors.
	var next := PackedVector3Array()
	if not overview and not inside and not underground and interior_map.is_empty():
		for id: int in live:
			var beast = live[id]
			if not is_instance_valid(beast) or beast.health<=0 or not beast.visible: continue
			var pos: Vector3 = beast.position
			var point := Vector2(pos.x,pos.z)
			if point.distance_squared_to(at)>40.*40.: continue
			point = point.snapped(Vector2.ONE*.2)
			next.append(Vector3(point.x,point.y,Fauna.tier(beast.kind)))
	if next!=_wildlife:
		_wildlife = next
		queue_redraw()

func show_interior(kind: String, foot: Vector3, marks: PackedVector2Array) -> void:
	if interior_map==kind and kind.is_empty(): return
	interior_map=kind
	local_position=Vector2(foot.x,foot.z)
	local_marks=marks
	queue_redraw()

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

func select_scene_view(id: int,focus := true) -> void:
	selected_view = id
	if focus and id>0:
		var view: Dictionary = Views.travel_entries()[id]
		var stand := _map_coordinate(Views.view_point(view,underground))
		var place := _map_coordinate(_scene_marker(view))
		var separation := place.distance_to(stand)
		var fit := _frame().size/_site().size
		var close_up := minf(fit.x,fit.y)*maxf(150.0,separation*2.25)
		_zoom = 110.0 if id in [Views.YUNLAN_ID,Views.CASTLE_ID] else clampf(_frame().size.x/maxf(1.0,close_up),2.1,27.0)
		_map_pan = place.lerp(stand,.48)-_site().get_center()
	queue_redraw()

func set_scene_region(region: int) -> void:
	view_region = region
	queue_redraw()

func focus_region(region: int) -> void:
	if region<0 or region>=Atlas.DATA.data.regions.size():
		reset_view()
		return
	var row: Dictionary = Atlas.DATA.data.regions[region]
	var point := Atlas.to_world(Vector2(row.x,row.y))
	_map_pan = _map_coordinate(point)-_site().get_center()
	_zoom = 1.72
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
	if _atlas_overview(): return Rect2(Vector2.ZERO,ATLAS_SIZE)
	return INDOOR_SITE if inside else Atlas.BOUNDS

func _atlas_overview() -> bool:
	return overview and not inside and not underground

func _map_coordinate(point: Vector2) -> Vector2:
	if not _atlas_overview(): return point
	return Atlas.to_pixel(point)

func _map_world_coordinate(point: Vector2) -> Vector2:
	return Atlas.to_world(point) if _atlas_overview() else point

func _project_coordinate(point: Vector2) -> Vector2:
	return _frame().get_center()+(point-_center())*_scale()

func project(point: Vector2) -> Vector2:
	return _project_coordinate(_map_coordinate(point))

func _world_point(pixel: Vector2) -> Vector2:
	return _map_world_coordinate(_center() + (pixel - _frame().get_center()) / _scale())

func _draw() -> void:
	var frame := _frame()
	if frame.size.x < 20.0 or frame.size.y < 20.0:
		return
	if not interior_map.is_empty():
		_draw_interior(frame)
		return
	if underground:
		_draw_underground(frame)
		return
	draw_rect(frame, Color("253b32") if inside else SEA)
	if not inside:
		_draw_surface(frame)
		_draw_yunlan(frame)
	if not _atlas_overview(): _draw_grid(frame)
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
		_draw_villages(frame)
	if inside: _draw_floor(frame,World.Villa.stair,Color("936c48"))
	if _atlas_overview() and _scale()<1.0:
		_draw_atlas_regions(frame)
	if not inside and (not overview or _scale()>.10):
		for portal: Dictionary in Caves.Layout.data.portals:
			_draw_portal(frame,Caves.surface_at(portal),Caves.room_name(int(portal.room)))
	var pins := _map_pins()
	for title: String in pins:
		if overview and title in ["漂游岛","湖畔城堡"]:
			if title=="漂游岛" and _scale()<17.0: continue
			if selected_view in [Views.YUNLAN_ID,Views.CASTLE_ID] and title==Views.travel_entries()[selected_view].name: continue
		if not inside and overview and Harbor.places.has(title) and _scale()<1.18: continue
		if _atlas_overview() and _scale()<1.0 and title not in ["湖畔城堡","风铃草原","深林河谷","赤岩峡谷","群峰巢穴","白石崖",Harbor.PORT_NAME,"湖港城镇"]: continue
		var region:=World.Geo.NAMES.find(title) if not inside else -1
		var caption: String=World.Geo.region_title(region) if overview and region>=0 else str(title)
		if title=="白石崖": caption="白石崖 · 白虎 Lv.18"
		var pin: Vector2 = pins[title]
		_draw_pin(frame,pin,caption)
	if overview and not inside: _draw_scenes(frame)
	if not overview and not inside: _draw_wildlife(frame)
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

# The illustrated world chart is for the overview. A single atlas pixel
# covers 37.5 metres, nearly the entire width of the live minimap.
static func _chart_texture() -> Texture2D:
	if not _chart_loaded:
		_chart_loaded = true
		if ResourceLoader.exists(ATLAS_CHART_PATH, "Texture2D"):
			_atlas_chart = load(ATLAS_CHART_PATH) as Texture2D
		elif FileAccess.file_exists(ATLAS_CHART_PATH):
			var image := Image.load_from_file(ATLAS_CHART_PATH)
			if image != null and not image.is_empty():
				_atlas_chart = ImageTexture.create_from_image(image)
	return _atlas_chart


func _draw_villages(frame: Rect2) -> void:
	var pixels_per_metre := _scale() / Atlas.METRES_PER_PIXEL if _atlas_overview() else _scale()
	var visible_sites := frame.grow(pixels_per_metre * 60.0)
	for village in Geo.world_plan.villages:
		var center: Vector2 = village.center
		var pos := project(center)
		if not visible_sites.has_point(pos): continue
		if pixels_per_metre >= .36:
			for index in village.paths.size():
				var path: PackedVector2Array = village.paths[index]
				var width := maxf(1.3, 2. * Geo.Villages.road_half_width(index) * pixels_per_metre)
				for i in range(1, path.size()):
					_draw_line(frame, path[i-1], path[i], Color("efd099"), width)
			for plot: Dictionary in village.plots:
				_draw_plot(frame, plot)
		if pixels_per_metre >= .12:
			_draw_pin(frame, center, village.name)
		elif frame.grow(-5).has_point(pos):
			draw_circle(pos, 3.5, SHADOW)
			draw_circle(pos, 2.3, Color("f1c486"))


func _draw_plot(frame: Rect2, plot: Dictionary) -> void:
	var roof := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]:
		roof.append(project(plot.center + (corner * Vector2(plot.half)).rotated(-plot.yaw)))
	# A footprint may straddle the minimap's edge. Clip before drawing it.
	var clip := PackedVector2Array([frame.position, Vector2(frame.end.x,frame.position.y),
		frame.end, Vector2(frame.position.x,frame.end.y)])
	for polygon in Geometry2D.intersect_polygons(roof, clip):
		draw_colored_polygon(polygon, Color("985c40"))
		polygon.append(polygon[0])
		draw_polyline(polygon, Color("ffd999"), 1.0, true)


func _draw_surface(frame: Rect2) -> void:
	if _chart_seed != Geo.world_plan.world_seed:
		_chart_seed = Geo.world_plan.world_seed
		_local_bounds = Rect2()
		_local_samples.clear()
		_relief = null
	if not overview:
		_update_local_chart(frame)
		_draw_chart(frame,_local_chart,_local_bounds)
		return
	var texture := _chart_texture()
	if texture != null:
		_draw_chart(frame, texture, Atlas.BOUNDS)
		return
	# Retain terrain sampling when the chart cannot be decoded.
	var chart := Atlas.BOUNDS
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
	_draw_chart(frame, _relief, chart)


func _update_local_chart(frame: Rect2) -> void:
	# Sample the same vertices as the streamed terrain. Reuse the overlapping
	# rows and columns after a move. Panning within the margin costs no samples.
	var span := frame.size/_scale()
	var visible_area := Rect2(at-span*.5,span)
	if _local_bounds.encloses(visible_area.grow(Geo.CELL)): return
	var half := Vector2i((span*.5/Geo.CELL).ceil())+Vector2i(3,3)
	var origin := Vector2i((at/Geo.CELL).round())-half
	var pixels := half*2+Vector2i.ONE
	var image := Image.create_empty(pixels.x,pixels.y,false,Image.FORMAT_RGB8)
	var samples: Dictionary[Vector2i,Vector4] = {}
	for y in range(-1,pixels.y):
		for x in range(-1,pixels.x):
			var cell := origin+Vector2i(x,y)
			var sample := _local_samples[cell] if _local_samples.has(cell) else _sample_surface(Vector2(cell)*Geo.CELL)
			samples[cell] = sample
			if x<0 or y<0: continue
			var rise := sample.w - (samples[cell+Vector2i.LEFT].w+samples[cell+Vector2i.UP].w)*.5
			var shade := clampf(rise*.11,-.23,.18)
			var tint := Color(sample.x,sample.y,sample.z)
			image.set_pixel(x,y,tint.darkened(.06-shade))
	_local_samples = samples
	_local_bounds = Rect2((Vector2(origin)-Vector2.ONE*.5)*Geo.CELL,Vector2(pixels)*Geo.CELL)
	if _local_chart==null or _local_chart.get_size()!=Vector2(pixels):
		_local_chart = ImageTexture.create_from_image(image)
	else:
		_local_chart.update(image)

static func _sample_surface(point: Vector2) -> Vector4:
	var h := Geo.grid_height(point)
	var water := Atlas.water_kind(point)
	var level := Atlas.water_level(point) if water!=Atlas.WATER_NONE else -INF
	if Atlas.ORIGINAL_WATER.has_point(point) or Geo.TARN.grow(10.).has_point(point):
		water = Atlas.WATER_LAKE
		level = Geo.LAKE_LEVEL
	elif Geo.river_surface_contains(point):
		water = Atlas.WATER_RIVER
		level = Geo.river_level(point.y)
	elif Rect2(Geo.DRINK-Vector2(20.,15.5),Vector2(40.,31.)).has_point(point):
		water = Atlas.WATER_LAKE
		level = 2.50
	var tint: Color
	if h<level:
		tint = WATER_TINTS[water].lerp(Color("81d5c8"),.45*(1.-smoothstep(0.,2.,level-h)))
		h = level
	else:
		tint = Geo.plant_tint(point,h)
		# Vertex alpha stores the atlas blend weight, not transparency.
		if tint.a>.001: tint = tint.lerp(Color("ebcb96"),Atlas.road_at(point)*tint.a)
	return Vector4(tint.r,tint.g,tint.b,h)

static func _nearby_marker(center: Vector2, point: Vector2, used: PackedVector2Array) -> Vector2:
	# Move point-blank warnings just outside the player arrow. A crowded
	# approach fans around the same bearing instead of hiding several actors.
	var offset := point-center
	if offset.length_squared()>=24.*24.: return point
	var direction := offset.normalized() if offset.length_squared()>.01 else Vector2.UP
	var arm := direction*maxf(18.,offset.length())
	var p := center+arm
	for i in 9:
		var free := true
		for other in used:
			if p.distance_squared_to(other)<10.*10.:
				free = false
				break
		if free: return p
		p = center+arm.rotated((1+i/2)*(.62 if i%2==0 else -.62))
	return p

func _draw_wildlife(frame: Rect2) -> void:
	var safe := frame.grow(-7.)
	var center := project(at)
	var used := PackedVector2Array()
	for marker in _wildlife:
		var point := project(Vector2(marker.x,marker.y))
		if not safe.has_point(point): continue
		var p := _nearby_marker(center,point,used)
		if not safe.has_point(p): continue
		used.append(p)
		if p.distance_squared_to(point)>5.*5.:
			draw_line(point,p,Style.INK,1.4,true)
		var tier := int(marker.z)
		if tier==Fauna.Tier.COMMON:
			draw_circle(p,4.,Style.INK,true,-1,true)
			draw_circle(p,2.8,Color("ff937e"),true,-1,true)
		else:
			var boss := tier==Fauna.Tier.BOSS
			var size_px := 5.5 if boss else 4.
			draw_circle(p,size_px+1.25,Style.INK,true,-1,true)
			draw_colored_polygon(PackedVector2Array([p+Vector2.UP*size_px,p+Vector2.RIGHT*size_px,
				p+Vector2.DOWN*size_px,p+Vector2.LEFT*size_px]),Color("ff4a69") if boss else Color("ffb456"))
			if boss: draw_circle(p,1.9,Style.PAPER,true,-1,true)

func _draw_chart(frame: Rect2, texture: Texture2D, bounds: Rect2) -> void:
	var origin := project(bounds.position)
	var extent := Rect2(origin, project(bounds.end) - origin)
	var visible_area := frame.intersection(extent)
	if not visible_area.has_area():
		return
	var density := Vector2(texture.get_size()) / extent.size
	draw_texture_rect_region(texture, visible_area,
		Rect2((visible_area.position - origin) * density, visible_area.size * density))


func _draw_yunlan(frame: Rect2) -> void:
	# The atlas samples a 60 m island at less than two pixels. Overlay the
	# walkable coastline, approach and courtyard at local map scales.
	var bounds := World.Geo.YUNLAN_BOUNDS
	var extent := Rect2(project(bounds.position),project(bounds.end)-project(bounds.position))
	if extent.size.x<14.0: return
	var clipped := extent.intersection(frame)
	if not clipped.has_area(): return
	if _yunlan_relief==null: _yunlan_relief = _bake_yunlan()
	var density := Vector2(_yunlan_relief.get_size())/extent.size
	draw_texture_rect_region(_yunlan_relief,clipped,Rect2((clipped.position-extent.position)*density,clipped.size*density))

static func _bake_yunlan() -> ImageTexture:
	var terrain := World.Geo.yunlan_terrain()
	var img := Image.create_empty(120,120,false,Image.FORMAT_RGBA8)
	var bounds := World.Geo.YUNLAN_BOUNDS
	for row in img.get_height():
		for col in img.get_width():
			var p := bounds.position+bounds.size*Vector2(col+.5,row+.5)/Vector2(img.get_size())
			var local := p-World.Geo.YUNLAN_CENTER
			var h := terrain.height_at(local.x,local.y)-terrain.sea_level
			if h < -1.0: continue
			var tint := Color("548d94") if h < 0.0 else Color("d9c891")
			if h > .42:
				var light := terrain.normal_at(local.x,local.y).dot(Vector3(-.48,.80,-.36))
				tint = Color("486745").lerp(Color("a1b96c"),clampf(light,0.0,1.0))
				if World.Geo.YunlanTerrain.path_distance(local.x,local.y)<0.0: tint = Color("efd19c")
				if World.Geo.YUNLAN_COURT.has_point(p): tint = _yunlan_home_tint(local)
			img.set_pixel(col,row,tint)
	return ImageTexture.create_from_image(img)

static func _yunlan_home_tint(local: Vector2) -> Color:
	# Both maps use this north-up plan. Leave a clear walk from the south
	# gate to the central doorway, even at the half-metre texture spacing.
	const HOUSE := World.Geo.YunlanTerrain.HOUSE
	const GATE_Z := World.Geo.YunlanTerrain.GATE_Z
	var side := absf(local.x)
	if HOUSE.has_point(local):
		var ridge := local.x - HOUSE.get_center().x
		if side > HOUSE.end.x - .5 or local.y < HOUSE.position.y + .5: return Color("71452e")
		if local.y > HOUSE.end.y - .5: return Color("684632") if side < 1.1 else Color("f6dfb2")
		if absf(ridge) < .25: return Color("f5ad69")
		return Color("a4523e") if ridge < 0.0 else Color("d7794a")
	if local.y > GATE_Z - .85 and side < 1.95:
		return Color("f2cf95") if side < 1.30 else Color("784a30")
	if side > World.Geo.YUNLAN_COURT.size.x * .5 - .5 or local.y > GATE_Z - .3 or local.y < HOUSE.position.y + .5:
		return Color("8b7653")
	if side < 1.30 or local.y < HOUSE.end.y + .85: return Color("efd19c")
	return Color("91a663")

func _draw_atlas_regions(frame: Rect2) -> void:
	for region: Dictionary in Atlas.DATA.data.regions:
		if int(region.id)==6: continue
		var caption: String = region.short
		var screen := project(Atlas.to_world(Vector2(region.x,region.y)))
		var text_width := FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var label := screen-Vector2(text_width*.5,-5)
		if not frame.grow(-22.0).has_point(screen): continue
		_draw_text(label,caption,Style.HUD_LIGHT if int(region.id)==view_region else Color(region.color).lightened(.24),14)

func _draw_atlas_roads(frame: Rect2) -> void:
	var chart_start := _world_point(frame.position)
	var chart_end := _world_point(frame.end)
	var chart := Rect2(chart_start,chart_end-chart_start)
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
	var sections := maxi(2, ceili(project(start).distance_to(project(end)) / 10.0))
	for i in sections:
		_draw_line(frame,start.lerp(end,float(i)/sections),start.lerp(end,(float(i)+.66)/sections),Color("e6b27f"),1.7)

func _draw_harbor_route(frame: Rect2) -> void:
	var tint := Color("9ee2dd")
	for i in range(1,Harbor.channel.size()):
		var a := Harbor.channel[i-1]
		var b := Harbor.channel[i]
		var segments := maxi(1,ceili(project(a).distance_to(project(b))/13.0))
		for j in segments:
			_draw_line(frame,a.lerp(b,float(j)/segments),a.lerp(b,(float(j)+.63)/segments),tint,1.4)
	if (_scale()<1.0 if _atlas_overview() else _scale()<.36): return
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
	if overview: _draw_scenes(frame)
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
	if not title.is_empty() and _scale()>(.82 if _atlas_overview() else .48):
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

func _scene_marker(view: Dictionary) -> Vector2:
	if underground:
		return Caves.world_xz(Caves.point(Caves.rooms[view.id].point))
	return view.landmark


func _scene_shown(view: Dictionary) -> bool:
	return (not underground or view.below) and (view_region<0 or view.region==view_region)


func _draw_scenes(frame: Rect2) -> void:
	var entries := Views.travel_entries()
	for view: Dictionary in entries.values():
		if not _scene_shown(view): continue
		var position := project(_scene_marker(view))
		if not frame.grow(-9.0).has_point(position): continue
		var tint := Color(Atlas.DATA.data.regions[view.region].color).lightened(.15)
		draw_circle(position,4.1,SHADOW)
		draw_circle(position,2.6,tint)
	if not entries.has(selected_view): return
	var active: Dictionary = entries[selected_view]
	if not _scene_shown(active): return
	var landmark := _scene_marker(active)
	var station := Views.view_point(active,underground)
	_draw_line(frame,landmark,station,Color("e3f1ea9c"),1.25)
	_draw_pin(frame,landmark,("%03d  %s" % [selected_view,active.name]) if Views.entries().has(selected_view) else active.name)
	var icon := project(station)
	if not frame.grow(-14.0).has_point(icon): return
	draw_circle(icon,8.5,SHADOW,true,-1,true)
	if active.below and not underground:
		draw_colored_polygon(PackedVector2Array([icon+Vector2.UP*6,icon+Vector2.RIGHT*5,
			icon+Vector2.DOWN*6,icon+Vector2.LEFT*5]),Color("dcbdfd"))
		_draw_text(icon+Vector2(11,5),"洞口",Color("dcbdfd"),12)
		return
	var forward := Vector2.UP.rotated(deg_to_rad(active.yaw))
	var side := forward.orthogonal()
	draw_colored_polygon(PackedVector2Array([icon+forward*10,icon-forward*5+side*5,
		icon-forward*3,icon-forward*5-side*5]),Color("b5ffde"))


func _pick_scene(pixel: Vector2) -> int:
	if inside: return 0
	var best := 8.0
	var result := 0
	for view: Dictionary in Views.travel_entries().values():
		if not _scene_shown(view): continue
		var distance := project(_scene_marker(view)).distance_to(pixel)
		if distance>=best: continue
		best = distance
		result = view.id
	return result

func _pick_region(pixel: Vector2) -> int:
	if not _atlas_overview(): return -1
	var best := 46.0
	var result := -1
	for region: Dictionary in Atlas.DATA.data.regions:
		if int(region.id)==6: continue
		var anchor := Atlas.to_world(Vector2(region.x,region.y))
		var distance := project(anchor).distance_to(pixel)
		if distance>=best: continue
		best=distance
		result=int(region.id)
	return result

func _draw_atlas_crossings(frame: Rect2) -> void:
	var chart_start := _world_point(frame.position)
	var chart_end := _world_point(frame.end)
	var world_frame := Rect2(chart_start,chart_end-chart_start)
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
		if overview and _scale()>(1.1 if _atlas_overview() else .32):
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
	var top_left := project(origin)
	var rect := Rect2(top_left, project(origin+room.size)-top_left).intersection(frame)
	if rect.has_area():
		draw_rect(rect, tint)
		draw_rect(rect, Style.GOLD.darkened(.25), false, 1.1)

func _draw_line(frame: Rect2, first: Vector2, last: Vector2, tint: Color, width: float) -> void:
	var a := project(first)
	var b := project(last)
	var lo := a.min(b)
	var hi := a.max(b)
	if hi.x<frame.position.x or lo.x>frame.end.x or hi.y<frame.position.y or lo.y>frame.end.y: return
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

func _draw_interior(frame: Rect2) -> void:
	var combat:=interior_map=="vault"
	var middle:=frame.get_center()
	var bounds:=Vector2(29,29) if combat else Vector2(10,14)
	var scale_px:=minf((frame.size.y-18)/bounds.y,(frame.size.x-78)/bounds.x)
	var floor_plan:=Rect2(middle-bounds*scale_px*.5,bounds*scale_px)
	draw_rect(frame,Color("18353a"))
	draw_rect(floor_plan,Color("465566") if combat else Color("827159"))
	draw_rect(floor_plan,Style.HUD_LIGHT,false,1.4)
	if combat:
		for radius: float in [6.1,11.55]:
			draw_arc(middle,radius*scale_px,0,TAU,48,Color("9ebab4"),1,true)
	else:
		for sign_x: float in [-1,1]:
			var axis:=Vector2.RIGHT*sign_x*scale_px
			var offset:=middle+Vector2.UP*1.35*scale_px
			draw_line(offset+axis,offset+axis*5,Style.PAPER,2)
		_draw_text(floor_plan.position+Vector2(-33,20),"里间",Style.PAPER,12)
	for mark in local_marks:
		draw_circle(middle+mark*scale_px,4.8,SHADOW)
		draw_circle(middle+mark*scale_px,3.6,Color("ff836d") if combat else Style.HUD_LIGHT)
	var gate:=middle+Vector2.DOWN*(12.0 if combat else 6.73)*scale_px
	draw_line(gate-Vector2(8,0),gate+Vector2(8,0),Style.JADE,4.0)
	_draw_text(Vector2(floor_plan.end.x+6,gate.y+3),"出口",Style.JADE,12)
	_draw_text(frame.position+Vector2(7,17),"北",Style.PAPER,13)
	_draw_player(middle+local_position*scale_px)
	draw_rect(frame,Color("c9bc888f"),false,1)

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
					var anchor := _map_coordinate(_world_point(event.position))
					var factor := 1.23 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.23
					_zoom = clampf(_zoom * factor, .70, 125.0)
					_map_pan += anchor - _map_coordinate(_world_point(event.position))
			MOUSE_BUTTON_LEFT:
				if event.pressed: _drag_distance = 0.0
				elif _drag and _drag_distance < 5.0:
					var id := _pick_scene(event.position)
					if id>0: scene_selected.emit(id)
					else:
						var region := _pick_region(event.position)
						if region>=0: region_selected.emit(region)
						else: waypoint_changed.emit(_select_point(event.position))
				_drag = event.pressed
			MOUSE_BUTTON_RIGHT:
				if event.pressed: waypoint_changed.emit(Vector2.INF)
			_: return
	elif event is InputEventMouseMotion and _drag:
		_map_pan -= event.relative / _scale()
		_drag_distance += event.relative.length()
	else:
		return
	var limit := _site().size if inside or underground or _atlas_overview() else OUTDOOR_SITE.size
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
