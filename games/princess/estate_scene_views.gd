extends RefCounted
## Surveyed views are stored in metres relative to the live landmark.
## Each row contains the reference ID, feet offset, aim offset, time and description.
## Optional lens values are eye height, aim height and vertical field of view.

const World := preload("res://games/princess/princess_world.gd")
const Atlas := World.Geo.Atlas
const Harbor := World.Geo.Harbor
const Caves := World.Underground.Plan
const Survey := preload("res://games/princess/assets/estate_scene_views.json")
const DEFAULT_LENS := Vector3(2.15, 1.30, 60.0)

static var _surface_pins := _outdoor_map_pins()
static var _views := _build()


static func entries() -> Dictionary:
	return _views


static func outdoor_pins() -> Dictionary:
	return _surface_pins


static func view_point(view: Dictionary, below: bool) -> Vector2:
	if view.below and not below:
		return view.entry
	return Vector2(view.stand.x,view.stand.z)


static func _build() -> Dictionary:
	var result := {}
	for row: Array in Survey.data.views:
		var id := int(row[0])
		var source := Atlas.source_point(id)
		var below := Caves.rooms.has(id)
		var landmark: Vector2 = _surface_pins.get(source.name, Atlas.position_of(id))
		var anchor := Harbor.moon_street if id==50 else landmark
		if below: anchor = Caves.world_xz(Caves.point(Caves.rooms[id].point))
		var site := anchor+Vector2(row[1][0],row[1][1])
		var look := anchor+Vector2(row[2][0],row[2][1])
		var lens := DEFAULT_LENS
		if row.size()>=6: lens = Vector3(row[5][0],row[5][1],row[5][2])
		var stand := _floor(site,below)
		var eye := stand+Vector3.UP*lens.x
		var aim := _floor(look,below)+Vector3.UP*lens.y
		if id==50:
			eye.y = 7.786893
			aim.y = 6.800328
		var delta := aim-eye
		if id!=50 and delta.length()>0.0:
			var flat := Vector2(delta.x,delta.z).length()
			aim.y = clampf(aim.y,eye.y-flat*.36,eye.y+flat*.27)
		var yaw := fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.0)
		result[id] = {"id":id,"name":source.name,"region":int(source.region),"source":source.src,
			"context":source.position,"note":row[4],"landmark":landmark,"stand":stand,"eye":eye,
			"aim":aim,"yaw":yaw,"time":float(row[3]),"fov":lens.z,"below":below,
			"entry":_surface_entry(stand) if below else site}
	return result


static func _floor(site: Vector2,below: bool) -> Vector3:
	if below: return Caves.ground(site-Vector2(Caves.origin.x,Caves.origin.z))
	var h := World.Geo.floor_at(site)
	for surface: float in [Atlas.deck_at(site),Atlas.country_dock_at(site),Atlas.winter_dock_at(site)]:
		if is_finite(surface): h = maxf(h,surface)
	return Vector3(site.x,h,site.y)


static func _surface_entry(stand: Vector3) -> Vector2:
	var distance := INF
	var result := Vector2.ZERO
	var local := Caves.local_xz(stand)
	for portal: Dictionary in Caves.Layout.data.portals:
		var gap := local.distance_squared_to(Caves.arrival_at(portal))
		if gap>=distance: continue
		distance = gap
		result = Caves.surface_at(portal)
	return result


static func _outdoor_map_pins() -> Dictionary:
	var result := World.PINS.duplicate()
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
	result[Atlas.source_point(50).name] = Atlas.position_of(50)
	result[Harbor.PORT_NAME] = Harbor.port_board
	result[Harbor.ISLAND_NAME] = Harbor.ISLAND_BOARD
	result["湖港城镇"] = Harbor.town
	return result
