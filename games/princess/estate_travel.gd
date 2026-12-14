extends RefCounted
## Surface destinations and save compatibility, independent of HUD and loading screens.

const Views := preload("res://games/princess/estate_scene_views.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Geo := Views.World.Geo
const Atlas := Views.Atlas
const SAVE_KEY := "last_map_teleport"
const CLEARANCE := .10
const MAX_PLATFORM_HEIGHT := 4.5


class Destination:
	var position: Vector3
	var region: int
	var yaw: float
	var title: String

	func _init(location: Vector3, area: int, facing: float, label := "") -> void:
		position = location
		region = area
		yaw = facing
		title = label

	func site() -> Vector2:
		return Vector2(position.x, position.z)


static func _safe(point: Vector2) -> bool:
	if not Geo.can_explore(point): return false
	var water:=Geo.surface_water(point)
	if not is_finite(water) or water-Geo.floor_at(point)<.18: return true
	# Preserve the original raised landings and bridge approaches. An
	# underwater bed is never a safe spawn just because we can swim there.
	return Geo.playable(point) and Geo.wading_depth(point)<.18 and (
		is_finite(Atlas.deck_at(point)) or is_finite(Atlas.country_dock_at(point))
		or is_finite(Atlas.winter_dock_at(point)) or Geo.Harbor.within_pier(point)
		or Geo.Harbor.on_moon_landing_steps(point) or Geo.PIER.has_point(point)
		or Geo.on_road(point,Geo.LAKE_BRIDGE_PATH,Geo.BRIDGE_HALF_WIDTH))


static func _region(point: Vector2, requested: int) -> int:
	if requested >= 0 and requested < Atlas.DATA.data.regions.size():
		return requested
	var nearest := INF
	var result := -1
	for row: Dictionary in Atlas.DATA.data.regions:
		var gap := point.distance_squared_to(Atlas.to_world(Vector2(row.x, row.y)))
		if gap < nearest:
			nearest = gap
			result = int(row.id)
	return result


static func restore(inventory: Inventory, facing: float) -> Destination:
	var saved: Variant = inventory.preference(SAVE_KEY, {})
	if not saved is Dictionary: return null
	var point := Vector2(float(saved.get("x", INF)), float(saved.get("z", INF)))
	if not _safe(point): return null
	var floor_y := Geo.floor_at(point)
	var height := float(saved.get("y", INF))
	if not is_finite(height) or height < floor_y or height > floor_y + MAX_PLATFORM_HEIGHT:
		height = floor_y + CLEARANCE
	var yaw := float(saved.get("yaw", facing))
	var region := _region(point, int(saved.get("region", -1)))
	return Destination.new(Vector3(point.x, height, point.y), region, yaw if is_finite(yaw) else facing)


static func save(inventory: Inventory, position: Vector3, facing: float, region := -1) -> bool:
	var point := Vector2(position.x, position.z)
	if not position.is_finite() or not is_finite(facing) or not _safe(point): return false
	return inventory.set_preference(SAVE_KEY, {
		"x": position.x, "y": position.y, "z": position.z,
		"yaw": facing, "region": _region(point, region)})


static func resolve(view_id: int, region: int, facing: float) -> Destination:
	var entries := Views.travel_entries()
	var chosen: Dictionary = entries.get(view_id, {})
	if not chosen.is_empty() and region >= 0 and int(chosen.region) != region:
		chosen = {}
	var anchor := Vector2.ZERO
	if not chosen.is_empty():
		anchor = Views.view_point(chosen, false)
	elif region >= 0 and region < Atlas.DATA.data.regions.size():
		var row: Dictionary = Atlas.DATA.data.regions[region]
		anchor = Atlas.to_world(Vector2(row.x, row.y))
	if chosen.is_empty() or not _safe(anchor):
		var nearest := INF
		chosen = {}
		for candidate: Dictionary in entries.values():
			if region >= 0 and int(candidate.region) != region: continue
			var site := Views.view_point(candidate, false)
			var gap := site.distance_squared_to(anchor)
			if gap < nearest and _safe(site):
				nearest = gap
				chosen = candidate
	if chosen.is_empty(): return null
	var point := Views.view_point(chosen, false)
	var height := Geo.floor_at(point)
	if not chosen.below:
		var platform: float = chosen.stand.y
		if platform >= height and platform <= height + MAX_PLATFORM_HEIGHT:
			height = platform
		facing = deg_to_rad(float(chosen.yaw))
	return Destination.new(Vector3(point.x, height + CLEARANCE, point.y),
		int(chosen.region), facing, str(chosen.name))


## Call after streaming the target and waiting for a physics frame.
static func find_landing(player: CharacterBody3D, trip: Destination) -> Vector3:
	var collision := player.get_child(0) as CollisionShape3D
	if collision == null or collision.shape == null: return Vector3.INF
	var space := player.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.exclude = [player.get_rid()]
	query.collision_mask = player.collision_mask
	query.margin = .02
	for ring in 9:
		for spoke in (1 if ring == 0 else 12):
			var position := trip.position
			if ring > 0:
				var point := trip.site() + Vector2.from_angle(TAU * spoke / 12.0) * (.65 * ring)
				if not _safe(point): continue
				position = Vector3(point.x, Geo.floor_at(point) + CLEARANCE, point.y)
			query.transform = Transform3D(Basis.IDENTITY, position + collision.position)
			if space.intersect_shape(query, 1).is_empty(): return position
	return Vector3.INF
