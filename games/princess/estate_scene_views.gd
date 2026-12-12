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
# The live travel network has its own IDs, separate from the reference image IDs.
const YUNLAN_ID := 1001
const CASTLE_ID := 1002

static var _surface_pins := _outdoor_map_pins()
static var _views := _build()
static var _travel_views: Dictionary = {}


static func entries() -> Dictionary:
	return _views


static func travel_entries() -> Dictionary:
	if _travel_views.is_empty():
		_travel_views = _views.duplicate()
		_add_gate(YUNLAN_ID,"云岚岛",World.Geo.YUNLAN_LANDING,"沿花径走到红瓦小院，按 F 推开院门或与居民交谈")
		_add_gate(CASTLE_ID,"湖畔城堡",World.GATE-Vector2(0,4),"从正门回到湖心岛的家")
	return _travel_views


static func _add_gate(id: int, title: String, site: Vector2, note: String) -> void:
	var landmark: Vector2 = World.PINS[title]
	var stand := _floor(site,false)
	var delta := landmark-site
	_travel_views[id] = {
		"id":id, "name":title, "region":int(Atlas.source_point(12).region), "below":false,
		"landmark":landmark, "entry":site, "stand":stand, "note":note,
		"yaw":fposmod(rad_to_deg(atan2(delta.x,-delta.y)),360.0)
	}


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
		if not below: site = _dry_stand_site(site)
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
		var flat := Vector2(delta.x,delta.z).length()
		if id!=50 and delta.length()>0.0:
			aim.y = clampf(aim.y,eye.y-flat*.36,eye.y+flat*.27)
		if id==20:
			# The sea arch is over tide water; terrain sampling at its map pin returns
			# the seabed, so aim above the waterline instead of under the surface.
			aim.y = maxf(aim.y,1.7)
		delta = aim-eye
		var yaw := fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.0)
		var pitch := rad_to_deg(atan2(delta.y,Vector2(delta.x,delta.z).length()))
		result[id] = {"id":id,"name":source.name,"region":int(source.region),"source":source.src,
			"context":source.position,"note":row[4],"landmark":landmark,"stand":stand,"eye":eye,
			"aim":aim,"yaw":yaw,"pitch":pitch,"standing_on":_standing_surface(site,stand,below),
			"time":float(row[3]),"fov":lens.z,"below":below,
			"entry":_surface_entry(stand) if below else site}
	return result


static func _floor(site: Vector2,below: bool) -> Vector3:
	if below: return Caves.ground(site-Vector2(Caves.origin.x,Caves.origin.z))
	var roof_walk: Dictionary = Harbor.Layout.data.roof_walk
	var roof_local := site-Harbor.town
	var roof_profile: Array = roof_walk.profile
	if absf(roof_local.y-float(roof_walk.z))<=float(roof_walk.half_width) \
			and roof_local.x>=float(roof_profile.front()[0]) and roof_local.x<=float(roof_profile.back()[0]):
		for index in range(1,roof_profile.size()):
			var first: Array = roof_profile[index-1]
			var last: Array = roof_profile[index]
			if roof_local.x>float(last[0]): continue
			var grade := lerpf(float(first[1]),float(last[1]),inverse_lerp(float(first[0]),float(last[0]),roof_local.x))
			return Vector3(site.x,grade,site.y)
	var h := World.Geo.floor_at(site)
	for surface: float in [Atlas.deck_at(site),Atlas.country_dock_at(site),Atlas.winter_dock_at(site)]:
		if is_finite(surface): h = maxf(h,surface)
	return Vector3(site.x,h,site.y)


static func _standing_surface(site: Vector2,stand: Vector3,below: bool) -> String:
	if below: return "洞内地面"
	var roof_walk: Dictionary = Harbor.Layout.data.roof_walk
	var roof_local := site-Harbor.town
	var roof_profile: Array = roof_walk.profile
	if absf(roof_local.y-float(roof_walk.z))<=float(roof_walk.half_width) \
			and roof_local.x>=float(roof_profile.front()[0]) and roof_local.x<=float(roof_profile.back()[0]):
		return "坡城屋顶石阶"
	for bridge: Atlas.Crossing in Atlas.crossings():
		if bridge.bounds.has_point(site) and absf(stand.y-Atlas.deck_at(site))<.4:
			return bridge.title
	if absf(stand.y-Atlas.country_dock_at(site))<.4: return "乡野栈桥"
	if absf(stand.y-Atlas.winter_dock_at(site))<.4: return "雪谷木桥"
	if stand.y-World.Geo.floor_at(site)>1.0: return "抬高的平台或山脊"
	return "自然地面"


static func _dry_stand_site(site: Vector2) -> Vector2:
	if _stand_site_is_dry(site): return site
	var best := site
	var nearest := INF
	for step in range(1,49):
		var radius := float(step)*.5*(Atlas.MAP_METRES_PER_PIXEL/Atlas.DETAIL_METRES_PER_PIXEL)
		for spoke in 24:
			var candidate := site+Vector2.from_angle(TAU*float(spoke)/24.0)*radius
			if not _stand_site_is_dry(candidate): continue
			var score := site.distance_squared_to(candidate)
			if score>=nearest: continue
			nearest = score
			best = candidate
		if nearest<INF: break
	return best


static func _stand_site_is_dry(site: Vector2) -> bool:
	if not Atlas.BOUNDS.has_point(site): return false
	var ground := _floor(site,false).y
	if Atlas.water_kind(site)!=Atlas.WATER_NONE and ground<Atlas.water_level(site)-.33: return false
	return true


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
