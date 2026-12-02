extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const DELIVERY_XP := 18
const BOUNTY_XP := 24
const BOUNTY_STONES := 60
const PATROL_FOE_STONES := 8
const PATROL_FOE_XP := 6
const RUBBING_XP := 12
const RUBBING_STONES := 24
const CAMP_SIZE := 2
const ALL_MEMBERS := (1 << CAMP_SIZE) - 1

var visited: Array[String] = ["way_start"]
var delivery_origin := ""
var delivery_target := ""
var deliveries := 0
var bounty_station := ""
var bounty_camp := ""
var bounties := 0
var foes_defeated := 0
var _bounty_members := 0
var bounty_kills: int:
	get:
		return (_bounty_members & 1) + ((_bounty_members >> 1) & 1)

func visit(site: String) -> bool:
	if site not in Data.Stations.STATIONS or site in visited:
		return false
	visited.append(site)
	return true

func start_delivery(site: String) -> bool:
	if site not in Data.Stations.STATIONS or not delivery_target.is_empty():
		return false
	var point: Vector2 = Data.site(site).point
	var closest := INF
	delivery_origin = site
	if deliveries == 0 and site == "way_start":
		delivery_target = "forest"
		return true
	for id: String in Data.Stations.STATIONS:
		if id == site:
			continue
		var cost := point.distance_to(Data.site(id).point)
		if id in visited:
			cost += Data.MAP_LIMIT * 3.0
		if cost < closest:
			closest = cost
			delivery_target = id
	return not delivery_target.is_empty()

func deliver(site: String) -> int:
	if delivery_target.is_empty() or site != delivery_target:
		return 0
	delivery_origin = ""
	delivery_target = ""
	deliveries += 1
	return 45 if deliveries == 1 else 70

func start_bounty(site: String) -> bool:
	if site not in Data.Stations.STATIONS or not bounty_station.is_empty():
		return false
	bounty_camp = Data.Stations.nearest_camp(Data.site(site).point)
	if bounty_camp.is_empty():
		return false
	bounty_station = site
	_bounty_members = 0
	return true

func bounty_member_defeated(camp: String, index: int) -> bool:
	return camp == bounty_camp and not camp.is_empty() and (_bounty_members & (1 << index)) != 0

func record_defeat(camp: String, index: int) -> bool:
	if camp.is_empty() or camp != bounty_camp or index not in range(CAMP_SIZE) or bounty_member_defeated(camp, index):
		return false
	_bounty_members |= 1 << index
	return true

func claim_bounty(site: String) -> bool:
	if bounty_station.is_empty() or site != bounty_station or _bounty_members != ALL_MEMBERS:
		return false
	bounty_station = ""
	bounty_camp = ""
	_bounty_members = 0
	bounties += 1
	return true

func bounty_target() -> String:
	return bounty_station if bounty_kills == CAMP_SIZE else bounty_camp

func snapshot() -> Dictionary:
	return {"visited": visited.duplicate(), "delivery_origin": delivery_origin, "delivery_target": delivery_target,
		"deliveries": deliveries, "bounty_station": bounty_station, "bounty_camp": bounty_camp,
		"bounty_members": _bounty_members, "bounties": bounties, "foes_defeated": foes_defeated}

func restore(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var stops: Variant = raw.get("visited")
	if stops is Array:
		for stop: Variant in stops:
			if stop is String:
				visit(stop)
	var origin: Variant = raw.get("delivery_origin")
	var target: Variant = raw.get("delivery_target")
	if origin is String and target is String and origin in Data.Stations.STATIONS and target in Data.Stations.STATIONS and origin != target:
		delivery_origin = origin
		delivery_target = target
	var station: Variant = raw.get("bounty_station")
	var camp: Variant = raw.get("bounty_camp")
	if station is String and station in Data.Stations.STATIONS and camp is String and Data.Stations.CAMPS.has(camp):
		bounty_station = station
		bounty_camp = camp
		_bounty_members = clampi(_nonnegative_int(raw.get("bounty_members")), 0, ALL_MEMBERS)
	deliveries = _nonnegative_int(raw.get("deliveries"))
	bounties = _nonnegative_int(raw.get("bounties"))
	foes_defeated = _nonnegative_int(raw.get("foes_defeated"))

func _nonnegative_int(value: Variant) -> int:
	if (value is int or value is float) and is_finite(float(value)):
		return int(clampf(float(value), 0, 2147483647))
	return 0
