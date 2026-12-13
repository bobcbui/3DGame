extends SceneTree
## The same local metric survey must shape the tiles, walking surface and lake.
const Geo := preload("res://games/princess/estate_survey.gd")
const Atlas := Geo.Atlas
const Coast := preload("res://games/princess/estate_coast.gd")


func _initialize() -> void:
	var landing := Atlas.position_of(18)
	var steps := Atlas.lake_steps
	var settings: Array = Coast.Plan.data.stairs
	assert(landing == Atlas.to_world(Vector2(settings[0], settings[1])))
	var peak_error := 0.0
	var count := 0
	for seed_value in [0, 9473, 2013534544]:
		if seed_value: Geo.generate_world(seed_value)
		for angle in [-.7, -.4, 0., .4, .7]:
			var last := INF
			for i in 31:
				var depth := steps.length * float(i) / 30.0
				var p := Coast.stair_point(landing, depth, angle)
				var h := Geo.floor_at(p)
				peak_error = maxf(peak_error, absf(h - steps.level(depth)))
				assert(h < last, "Reversed slope at %s in seed %s" % [p, seed_value])
				assert(Geo.floor_normal(p).y > .93)
				last = h
				count += 1
			var toe := steps.point(steps.length, angle)
			assert(Geo.wading_depth(toe) > .1 and Geo.wading_depth(toe) < .8)
		assert(Geo.wading_depth(landing) == 0.0)
		for i in range(17, 155, 2):
			var p := landing - Vector2(i, 0)
			assert(Atlas.water_kind(p) == Atlas.WATER_LAKE and Geo.floor_at(p) < Atlas.water_level(p), str(p))
	assert(peak_error < .16, str(peak_error))
	print("ESTATE_LAKE_STEPS_OK samples=", count, " max_error_m=", peak_error)
	quit()
