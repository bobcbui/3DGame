extends SceneTree
## Run with --headless --script res://tests/estate_land_protection_checks.gd

const Geo := preload("res://games/princess/estate_survey.gd")
const Atlas := Geo.Atlas

var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _check_margin(point: Vector2, label: String) -> void:
	_check(Geo.land_protection(point,.72).is_empty(), label+" should allow a small dig")
	_check(not Geo.land_protection(point,2.12).is_empty(), label+" should reject an overlapping house")


func _initialize() -> void:
	Geo.generate_world(Geo.SEED)
	var villages := Geo.world_plan.villages
	_check(villages.size() > 1, "Expected seeded villages beyond the hunting area")
	for village: Dictionary in villages:
		for plot: Dictionary in village.plots:
			_check(not Geo.land_protection(plot.center,.72).is_empty(), "Unprotected lot in "+village.name)
		for path: PackedVector2Array in village.paths:
			for i in range(1,path.size()):
				var mid := path[i-1].lerp(path[i],.5)
				_check(not Geo.land_protection(mid,.72).is_empty(), "Unprotected street in "+village.name)
	if not villages.is_empty():
		var plot: Dictionary = villages[0].plots[0]
		_check_margin(plot.center+Vector2(plot.half.x+1.,0).rotated(-plot.yaw), "Seeded lot")
	for site: Array in Geo.Foundations.SITES:
		var center: Vector2 = Atlas.position_of(site[0])+site[1]
		_check(not Geo.land_protection(center,.72).is_empty(), "Unprotected foundation %d" % site[0])
		if site[0] == 81:
			_check_margin(center+Vector2(site[3].x+1.,0).rotated(-site[2]), "Rotated foundation")
	# The road ends six metres west of a 128 m bin boundary. Its five-metre
	# verge ends in the previous bin, outside the centre query for a house.
	var end := Vector2(-6278,794)
	var adjacent := end+Vector2.RIGHT*6.
	_check(Atlas.road_at(end) > .99 and is_zero_approx(Atlas.road_at(adjacent)), "Unexpected road mask")
	_check(not Geo.land_protection(end,.72).is_empty(), "Unprotected main road")
	_check_margin(adjacent, "Road across bin boundary")
	for p: Vector2 in [Vector2(-147.5,185.5), Vector2(42,45), Vector2(-55,-725)]:
		_check(Geo.land_protection(p,2.12).is_empty(), "Blocked open land at %s" % p)
	if failures == 0:
		print("ESTATE_LAND_PROTECTION_OK villages=",villages.size()," sites=",Geo.Foundations.SITES.size())
	quit(0 if failures == 0 else 1)
