extends RefCounted

const Profile := preload("res://scripts/character_profile.gd")
const Map := preload("res://games/harbor/harbor_map.gd")
const FORMAT := "morph-harbor-progress"
const MAX_CREDITS := 99999999
const CAR_CLASS_IDS := ["compact", "sedan", "sports", "suv", "pickup", "delivery_van"]
const LEGACY_CAR_CLASS_IDS := {"city":"sedan", "sport":"sports", "touring":"suv"}
const CHALLENGES := {
	"bay_run": {"title":"海风公路计时", "mode":"car", "road":"bay_mid", "dock":"harbor", "gates":[
		Vector2(-132,-24), Vector2(-97,-24), Vector2(-51,-24), Vector2(0,-24), Vector2(47,-24),
		Vector2(67,-24), Vector2(67,11), Vector2(67,57), Vector2(67,105), Vector2(95,110)]},
	"port_run": {"title":"碧湾港区巡航", "mode":"car", "road":"cargo_yard", "dock":"cargo", "gates":[
		Vector2(-187,5), Vector2(-187,-12), Vector2(-175,-23), Vector2(-132,-24), Vector2(-97,-24),
		Vector2(-51,-24), Vector2(-51,-60), Vector2(0,-60), Vector2(0,-94), Vector2(0,-124)]},
	"tide_run": {"title":"潮汐快艇计时", "mode":"boat", "road":"e_coast", "dock":"harbor_exit", "gates":[
		Vector2(29.5,53), Vector2(34,61), Vector2(40,75), Vector2(43,89), Vector2(44,99)]},
	"east_channel_run": {"title":"东航道浮标绕岛挑战", "mode":"boat", "road":"e_coast", "dock":"offshore", "gates":[
		Vector2(42,81), Vector2(43,93), Vector2(34,112),
		Vector2(35,148), Vector2(96,184), Vector2(157,168), Vector2(178,145), Vector2(192,130)]},
	"cargo_sprint": {"title":"碧湾近海快艇赛", "mode":"boat", "road":"cargo_quay", "dock":"cargo", "gates":[
		Vector2(-187,45), Vector2(-155,65), Vector2(-110,77), Vector2(-63,79), Vector2(-15,74), Vector2(34,61), Vector2(29.5,53)]},
	"city_circuit": {"title":"潮汐港城际环线", "mode":"car", "road":"main", "dock":"harbor", "gates":[
		Vector2(0,-94), Vector2(0,-60), Vector2(47,-60), Vector2(47,-24), Vector2(0,-24),
		Vector2(-51,-24), Vector2(-51,-60), Vector2(-35,-100), Vector2(0,-94)]},
	"north_bay_skyloop": {"title":"北湾天际环游", "mode":"plane", "road":"airfield_apron", "dock":"harbor", "gates":[
		Vector2(146,-68), Vector2(146,-101), Vector2(176,-112), Vector2(180,-78), Vector2(146,-68)]},
	"neon_mile_dash": {"title":"霓光站步行冲刺", "mode":"foot", "road":"w_coast", "dock":"harbor", "gates":[
		Vector2(-51,11), Vector2(-51,-7), Vector2(-51,-24), Vector2(-30,-24), Vector2(-18,-42), Vector2(-9.5,-59)]},
	"island_skyway": {"title":"海岛跨湾航线", "mode":"plane", "road":"airfield_apron", "dock":"harbor", "gates":[
		Vector2(146,-68), Vector2(146,-103), Vector2(112,-77), Vector2(97,-10), Vector2(96,113),
		Vector2(116,152), Vector2(75,62), Vector2(146,-68)]},
}

var path := ""
var landmarks := {}
var best := {}
var vehicle_conditions := {}
var vehicle_classes := {}
var claimed_vehicles := {}
var safe := "port"
var coastal_patrol := 0
var streetcar_errand := 0
var lighthouse_visit := 0
var mountain_outlook := 0
var air_mail := 0
var freight_delivery := 0
var foot_trial_ready := false
var credits := 0
var player_health := 100.0
var _usable := true

func _init(profile_path: String) -> void:
	if profile_path.is_empty():
		return
	path = profile_path.get_basename() + ".harbor.json"
	if not FileAccess.file_exists(path):
		return
	var data := Profile.read_record(path)
	if data.get("format") != FORMAT or data.get("version") != 1:
		_usable = false
		return
	var flags: Variant = data.get("landmarks", [])
	if flags is Array:
		for id: Variant in flags:
			if id is String and Map.LANDMARKS.has(id):
				landmarks[id] = true
	var scores: Variant = data.get("best", {})
	if scores is Dictionary:
		for id: String in CHALLENGES:
			var elapsed: Variant = scores.get(id)
			if (elapsed is float or elapsed is int) and elapsed >= 1 and elapsed <= 7200000:
				best[id] = int(elapsed)
	var saved_vehicles: Variant = data.get("vehicles", {})
	if saved_vehicles is Dictionary:
		for id: String in saved_vehicles:
			var condition: Variant = saved_vehicles[id]
			if _valid_vehicle_id(id) and (condition is float or condition is int) and is_finite(float(condition)):
				vehicle_conditions[id] = clampf(float(condition), 0.0, 100.0)
	var saved_classes: Variant = data.get("vehicle_classes", {})
	if saved_classes is Dictionary:
		for id: String in saved_classes:
			var saved_class: Variant = saved_classes[id]
			if _valid_car_id(id) and saved_class in CAR_CLASS_IDS + LEGACY_CAR_CLASS_IDS.keys():
				var class_id := String(saved_class)
				vehicle_classes[id] = String(LEGACY_CAR_CLASS_IDS.get(class_id, class_id))
	var saved_claims: Variant = data.get("claimed_vehicles", {})
	if saved_claims is Dictionary:
		for id: String in saved_claims:
			var record: Variant = saved_claims[id]
			if _valid_traffic_vehicle_id(id) and _valid_claim_record(record):
				claimed_vehicles[id] = record.duplicate()
	var saved := str(data.get("safe", "port"))
	if Map.SAFE_POINTS.has(saved):
		safe = saved
	var patrol: Variant = data.get("coastal_patrol", 0)
	if (patrol is float or patrol is int) and is_finite(float(patrol)):
		coastal_patrol = clampi(int(patrol), 0, 3)
	var errand: Variant = data.get("streetcar_errand", 0)
	if (errand is float or errand is int) and is_finite(float(errand)):
		streetcar_errand = clampi(int(errand), 0, 2)
	var lighthouse: Variant = data.get("lighthouse_visit", 0)
	if (lighthouse is float or lighthouse is int) and is_finite(float(lighthouse)):
		lighthouse_visit = clampi(int(lighthouse), 0, 2)
	var outlook: Variant = data.get("mountain_outlook", 0)
	if (outlook is float or outlook is int) and is_finite(float(outlook)):
		mountain_outlook = clampi(int(outlook), 0, 2)
	var mail: Variant = data.get("air_mail", 0)
	if (mail is float or mail is int) and is_finite(float(mail)):
		air_mail = clampi(int(mail), 0, 3)
	var saved_credits: Variant = data.get("credits", 0)
	if (saved_credits is float or saved_credits is int) and is_finite(float(saved_credits)):
		credits = clampi(int(saved_credits), 0, MAX_CREDITS)
	var saved_health: Variant = data.get("health", 100.0)
	if (saved_health is float or saved_health is int) and is_finite(float(saved_health)):
		player_health = clampf(float(saved_health), 0.0, 100.0)
	var freight: Variant = data.get("freight_delivery", 0)
	if (freight is float or freight is int) and is_finite(float(freight)):
		freight_delivery = clampi(int(freight), 0, 2)
	var saved_foot_trial: Variant = data.get("foot_trial_ready", false)
	foot_trial_ready = saved_foot_trial is bool and saved_foot_trial

func save() -> Error:
	if path.is_empty():
		return OK
	if not _usable:
		return ERR_FILE_CORRUPT
	return Profile.write_record({"format":FORMAT, "version":1, "landmarks":landmarks.keys(), "best":best,
		"vehicles":vehicle_conditions, "vehicle_classes":vehicle_classes, "claimed_vehicles":claimed_vehicles,
		"safe":safe, "coastal_patrol":coastal_patrol,
		"streetcar_errand":streetcar_errand, "lighthouse_visit":lighthouse_visit,
		"mountain_outlook":mountain_outlook, "air_mail":air_mail, "foot_trial_ready":foot_trial_ready,
		"freight_delivery":freight_delivery, "credits":credits, "health":player_health}, path)

func grant_credits(amount: int) -> bool:
	if amount <= 0 or credits >= MAX_CREDITS:
		return false
	var previous := credits
	credits = mini(MAX_CREDITS, credits + amount)
	if save() != OK:
		credits = previous
		return false
	return credits > previous

func spend_credits(amount: int) -> bool:
	if amount <= 0 or credits < amount:
		return false
	var previous := credits
	credits -= amount
	if save() != OK:
		credits = previous
		return false
	return true

func set_player_health(value: float) -> bool:
	if not is_finite(value):
		return false
	var previous := player_health
	player_health = clampf(value, 0.0, 100.0)
	if save() != OK:
		player_health = previous
		return false
	return true

func purchase_health_kit(price: int) -> bool:
	if price <= 0 or player_health >= 100.0 or credits < price:
		return false
	var previous_credits := credits
	var previous_health := player_health
	credits -= price
	player_health = 100.0
	if save() != OK:
		credits = previous_credits
		player_health = previous_health
		return false
	return true

func condition_for(id: String) -> float:
	return float(vehicle_conditions.get(id, 100.0))

func vehicle_class_for(id: String) -> String:
	var default_class := String({
		"HarborCar2":"sports",
		"HarborCar3":"pickup",
		"HarborCar4":"compact",
	}.get(id, "sedan"))
	var saved_class := String(vehicle_classes.get(id, default_class))
	return String(LEGACY_CAR_CLASS_IDS.get(saved_class, saved_class))

func remember_vehicle_class(id: String, class_id: String) -> void:
	if not _valid_car_id(id) or class_id not in CAR_CLASS_IDS:
		return
	var previous: Variant = vehicle_classes.get(id)
	vehicle_classes[id] = class_id
	if save() != OK:
		if previous == null:
			vehicle_classes.erase(id)
		else:
			vehicle_classes[id] = previous

func remember_vehicle_condition(id: String, condition: float) -> void:
	if not _valid_vehicle_id(id) or not is_finite(condition):
		return
	var previous := condition_for(id)
	var next := clampf(condition, 0.0, 100.0)
	if absf(previous - next) < .1:
		return
	vehicle_conditions[id] = next
	if save() != OK:
		vehicle_conditions[id] = previous

func claimed_vehicle_ids() -> Array[String]:
	var result: Array[String] = []
	for id: String in claimed_vehicles:
		result.append(id)
	return result

func claimed_vehicle_for(id: String) -> Dictionary:
	var record: Variant = claimed_vehicles.get(id, {})
	return record.duplicate() if record is Dictionary else {}

func is_claimed_vehicle(id: String) -> bool:
	return claimed_vehicles.has(id)

func claim_vehicle(id: String, position: Vector3, heading: float) -> bool:
	if not _valid_traffic_vehicle_id(id) or not _valid_claim_position(position) or not is_finite(heading):
		return false
	var previous: Variant = claimed_vehicles.get(id)
	claimed_vehicles[id] = {"x":position.x, "z":position.z, "yaw":wrapf(heading, -PI, PI)}
	if save() != OK:
		if previous == null:
			claimed_vehicles.erase(id)
		else:
			claimed_vehicles[id] = previous
		return false
	return true

func remember_claimed_vehicle_states(states: Dictionary) -> void:
	var previous := claimed_vehicles.duplicate(true)
	for id: String in states:
		var record: Variant = states[id]
		if not _valid_traffic_vehicle_id(id) or not claimed_vehicles.has(id) or not _valid_claim_record(record):
			continue
		var point := Vector2(float(record.x), float(record.z))
		if not _is_safe_claim_point(point):
			continue
		claimed_vehicles[id] = {"x":point.x, "z":point.y, "yaw":wrapf(float(record.yaw), -PI, PI)}
	if claimed_vehicles != previous and save() != OK:
		claimed_vehicles = previous

func _valid_claim_record(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var x: Variant = value.get("x")
	var z: Variant = value.get("z")
	var heading: Variant = value.get("yaw")
	if not ((x is float or x is int) and (z is float or z is int) and (heading is float or heading is int)):
		return false
	if not is_finite(float(x)) or not is_finite(float(z)) or not is_finite(float(heading)):
		return false
	var point := Vector2(float(x), float(z))
	return _is_safe_claim_point(point)

func _valid_claim_position(position: Vector3) -> bool:
	if not position.is_finite():
		return false
	var point := Vector2(position.x, position.z)
	return _is_safe_claim_point(point)

func _is_safe_claim_point(point: Vector2) -> bool:
	return Map.BOUNDS.has_point(point) and (Map.ground(point) > Map.WATER_LEVEL + 0.25 or Map.on_bridge(point))

func _valid_vehicle_id(id: String) -> bool:
	return id == "Tidewing" or id in ["Tidefin_harbor", "Tidefin_cargo", "Tidefin_island"] \
		or _valid_car_id(id)

func _valid_car_id(id: String) -> bool:
	return id in ["HarborCar1", "HarborCar2", "HarborCar3", "HarborCar4"] or _valid_traffic_vehicle_id(id)

func _valid_traffic_vehicle_id(id: String) -> bool:
	if not id.begins_with("HarborTraffic"):
		return false
	var suffix := id.trim_prefix("HarborTraffic")
	if suffix.is_empty() or not suffix.is_valid_int():
		return false
	var index := suffix.to_int()
	return index >= 1 and index <= 14 and str(index) == suffix

func set_coastal_patrol(stage: int) -> bool:
	if stage <= coastal_patrol or stage > 3:
		return false
	var previous := coastal_patrol
	coastal_patrol = stage
	if save() != OK:
		coastal_patrol = previous
		return false
	return true

func set_streetcar_errand(stage: int) -> bool:
	if stage <= streetcar_errand or stage > 2:
		return false
	var previous := streetcar_errand
	streetcar_errand = stage
	if save() != OK:
		streetcar_errand = previous
		return false
	return true

func set_lighthouse_visit(stage: int) -> bool:
	if stage <= lighthouse_visit or stage > 2:
		return false
	var previous := lighthouse_visit
	lighthouse_visit = stage
	if save() != OK:
		lighthouse_visit = previous
		return false
	return true

func set_mountain_outlook(stage: int) -> bool:
	if stage <= mountain_outlook or stage > 2:
		return false
	var previous := mountain_outlook
	mountain_outlook = stage
	if save() != OK:
		mountain_outlook = previous
		return false
	return true

func set_air_mail(stage: int) -> bool:
	if stage <= air_mail or stage > 3:
		return false
	var previous := air_mail
	air_mail = stage
	if save() != OK:
		air_mail = previous
		return false
	return true

func set_freight_delivery(stage: int) -> bool:
	if stage <= freight_delivery or stage > 2:
		return false
	var previous := freight_delivery
	freight_delivery = stage
	if save() != OK:
		freight_delivery = previous
		return false
	return true

func unlock_foot_trial() -> bool:
	if foot_trial_ready:
		return true
	foot_trial_ready = true
	if save() != OK:
		foot_trial_ready = false
		return false
	return true

func discover(id: String) -> bool:
	if not Map.LANDMARKS.has(id) or landmarks.has(id):
		return false
	landmarks[id] = true
	if save() != OK:
		landmarks.erase(id)
		return false
	return true

func record(id: String, elapsed: int) -> bool:
	if not CHALLENGES.has(id) or elapsed < 1 or elapsed >= int(best.get(id, 7200001)):
		return false
	var before := int(best.get(id, 0))
	best[id] = elapsed
	if save() != OK:
		if before == 0:
			best.erase(id)
		else:
			best[id] = before
		return false
	return true

func remember(id: String) -> void:
	if id != safe and Map.SAFE_POINTS.has(id):
		var previous := safe
		safe = id
		if save() != OK:
			safe = previous
