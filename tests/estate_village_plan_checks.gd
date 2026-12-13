extends SceneTree
## Run with --headless --script res://tests/estate_village_plan_checks.gd

const Geo := preload("res://games/princess/estate_survey.gd")
const Plan := preload("res://games/princess/estate_village_plan.gd")
const Landmark := preload("res://games/princess/estate_landmark.gd")
const Threshold := preload("res://games/princess/estate_threshold.gd")
const Atlas := Geo.Atlas
const SEEDS := [79483, 1, 753264, 0x7fffffff]


func _initialize() -> void:
	create_timer(15.0).timeout.connect(func(): quit(1))
	_verify.call_deferred()


func _verify() -> void:
	var first: Array[Dictionary] = []
	var total := 0
	for value: int in SEEDS:
		Geo.generate_world(value)
		var villages := Geo.world_plan.villages
		assert(villages.size() >= 10 and villages[0].name == "铃风村")
		if first.is_empty(): first = villages
		else: assert(first[0].center != villages[0].center)
		var names := {}
		var models := {}
		for index in villages.size():
			var village := villages[index]
			assert(not names.has(village.name))
			names[village.name] = true
			assert(village.plots.size() >= 3 and village.plots.size() <= 5)
			assert(village.paths.size() == village.plots.size() + 2)
			var link: PackedVector2Array = village.paths[0]
			var main: PackedVector2Array = village.paths[1]
			assert(link[-1] == village.center and main.has(link[-1]))
			if index == 0:
				var approach := Geometry2D.get_closest_point_to_segment(link[0], Geo.HUNT_ROAD[1], Geo.HUNT_ROAD[2])
				assert(approach.distance_to(link[0]) < .01 and Geo.CAMPS[0].distance_to(village.center) < 190.)
			else:
				assert(Atlas.road_at(link[0]) > .99 and not Geo.HUNT.has_point(village.center))
			for path: PackedVector2Array in village.paths:
				for i in range(1,path.size()):
					var steps := ceili(path[i-1].distance_to(path[i])/2.)
					var last := Geo.floor_at(path[i-1])
					for j in range(1,steps+1):
						var p := path[i-1].lerp(path[i],float(j)/steps)
						assert(Geo.playable(p) and Atlas.water_kind(p) == Atlas.WATER_NONE)
						assert(Geo.world_plan.road_at(p) > .99 and not is_finite(Atlas.deck_at(p)))
						var h := Geo.floor_at(p)
						assert(absf(h-last)*steps <= path[i-1].distance_to(path[i])*.46)
						last = h
			for i in village.plots.size():
				var plot: Dictionary = village.plots[i]
				var center: Vector2 = plot.center
				var path: PackedVector2Array = village.paths[2+i]
				var walls: Vector3 = Landmark.SHELLS[plot.model]
				var sill: Array = Threshold.LOTS[String(plot.model).trim_prefix("atlas_")]
				var front := Vector2(sin(plot.yaw), cos(plot.yaw))
				assert(plot.half.x*2. >= walls.x*Plan.HOUSE_SCALE and plot.half.y*2. >= walls.z*Plan.HOUSE_SCALE)
				assert(main.has(path[0]) and front.dot(center.direction_to(path[0])) > .999)
				assert(path[-1].distance_to(center+front*float(sill[3])*Plan.HOUSE_SCALE) < .01)
				for j in i:
					assert(center.distance_to(village.plots[j].center) >= Plan.MIN_PLOT_GAP)
				for wildlife: Vector2 in [Vector2(24,-657),Vector2(85,-711),Geo.TIGER_TRAIL[0]]:
					assert(center.distance_to(wildlife) > 32.)
				var base := Geo.floor_at(center)
				for x in [-1,0,1]:
					for z in [-1,0,1]:
						var p := center + (Vector2(plot.half)*Vector2(x,z)).rotated(-plot.yaw)
						assert(Atlas.water_kind(p) == Atlas.WATER_NONE and Atlas.road_at(p) == 0.)
						assert(Geo.playable(p) and Geo.world_plan.occupied(p,.01))
						assert(absf(Geo.floor_at(p)-base) < .05)
				models[plot.model] = true
				total += 1
		assert(models.size() == Landmark.SHELLS.size())
	# Regenerating after visiting other worlds must preserve all door addresses.
	Geo.generate_world(SEEDS[0])
	assert(first == Geo.world_plan.villages)
	assert(Plan.generate(1,func(_p: Vector2): return -2., Geo.HUNT_ROAD).is_empty())
	assert(Plan.generate(1,func(p: Vector2): return 50000.+p.x+p.y, Geo.HUNT_ROAD).is_empty())
	print("ESTATE_VILLAGE_PLAN_OK %d seeds, %d plots, connected lanes and stable door positions" % [SEEDS.size(),total])
	quit()
