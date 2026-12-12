extends SceneTree

const Town := preload("res://games/princess/estate_harbor_town.gd")
const Geo := preload("res://games/princess/estate_survey.gd")
const Plan := Geo.Harbor
var failures := 0
var buildings := 0
var worst := 0.0

func _initialize() -> void:
	for lot: Array in Town.LOTS:
		var size: Vector2 = Town.HOUSE_SIZE[int(lot[2])]*float(lot[4])
		check_plot(Plan.town_point(lot),size,float(lot[3]))
	check_plot(Plan.garden_site("shop"),Vector2(7.24,6.35),PI*.5)
	check_plot(Plan.garden_site("house"),Vector2(7.56,6.16),-PI*.5)
	check_plot(Plan.workshop_site("forge"),Vector2(10.08,5.24),PI)
	check_plot(Plan.workshop_site("lumber"),Vector2(8.56,4.27),.018)
	check_plot(Plan.workshop_site("mill"),Vector2(5.25,5.85),PI*.5)
	check_plot(Plan.market_site("gallery"),Vector2(28.08,5.6),PI)
	check_plot(Plan.market_site("belfry"),Vector2(6.35,6.35),.08)
	for i in 3:
		var workshop := Plan.town+Vector2(-46.3-i*7.6,50.65+i*.24)
		check_plot(workshop,Vector2(7.25,7.30)*(.81+.035*i),PI+(i-1)*.06)
	check_plot(Plan.town+Vector2(-4.06,-36.62),Vector2(7.64,6.12),PI)
	check_plot(Plan.town+Vector2(13,-51),Vector2(49,6),0.0)
	check_plot(Plan.town+Vector2(11,-43.1),Vector2(48,5.63),0.0)
	check_plot(Plan.inn_site("inn"),Vector2(10.1,7.7),-.43)
	check_plot(Plan.inn_site("gallery"),Vector2(20.19,3.44),PI)
	check_plot(Plan.town+Vector2(-4.61,-6.55),Vector2(8,6.6),.057)
	check_plot(Plan.town+Vector2(-5.27,7.51),Vector2(8,6.6),PI-.06)
	check_plot(Plan.town+Vector2(9.73,-6.66),Vector2(7.65,6.2)*.95,-.095)
	check_plot(Plan.town+Vector2(15.61,18.08),Vector2(7.65,6.2)*.91,PI+.21)
	check_plot(Plan.moon_street+Vector2(-17.33,-10.46),Vector2(8.16,6.2),.12)
	check_plot(Plan.moon_street+Vector2(-32.45,-15.01),Vector2(7.65,6.2)*.91,.44)
	check_plot(Plan.moon_street+Vector2(24.7,-12.35),Vector2(7.65,6.2)*.92,-.28)
	check_plot(Plan.moon_street+Vector2(37.16,-18.38),Vector2(7.65,6.2)*.91,-.25)
	check_plot(Plan.moon_street+Vector2(25.75,20.8),Vector2(6.77,5.54),-1.53)
	var steps := Plan.market_site("terrace")
	check(Geo.floor_at(steps+Vector2(4.22,0))-Geo.floor_at(steps-Vector2(4.12,0))>.86,"Market steps")
	var garden: Array = Plan.Layout.data.garden.steps
	var high := Plan.town+Vector2(garden[1],garden[2])
	var low := Plan.town+Vector2(garden[0],garden[2])
	check(Geo.floor_at(high)>Geo.floor_at(low)+.5,"Garden steps")
	check(Geo.floor_at(Plan.hillside_lane[-2])-Geo.floor_at(Plan.hillside_lane[0])>3.5,"Old town stairs")
	check(Geo.floor_at(Plan.moon_street)<Plan.Atlas.water_level(Plan.moon_street)-1.0,"Moon channel")
	var tree := Plan.moon_street+Vector2(7.65,-8.94)
	check(Geo.floor_at(tree)>Plan.Atlas.water_level(tree)+.5,"Tree at the bend")
	for side in [-1,1]:
		for d in range(16,140,4):
			var at := Plan.moon_street+Vector2(side*d,-5)
			if Geo.floor_at(at)<float(Plan.Layout.data.moon_street.water)+.25:
				check(false,"Moon bank detached at %s" % (at-Plan.moon_street))
				break
	check(Geo.floor_at(Plan.warehouse_site("quay"))<float(Plan.Layout.data.warehouse.quay[2]),"Quay floor")
	print("HARBOR_FOUNDATIONS plots=",buildings," max_delta=",worst," failures=",failures)
	quit(1 if failures else 0)

func check_plot(center: Vector2,size: Vector2,yaw: float) -> void:
	buildings += 1
	var level := Geo.floor_at(center)
	var delta := 0.0
	for x in range(-2,3):
		for z in range(-2,3):
			var point := center+(Vector2(x,z)*size*.25).rotated(-yaw)
			delta = maxf(delta,absf(Geo.floor_at(point)-level))
	var door := center+Vector2(0,size.y*.5+.8).rotated(-yaw)
	delta = maxf(delta,absf(Geo.floor_at(door)-level))
	worst = maxf(worst,delta)
	var ref := Plan.town if center.distance_to(Plan.town)<200 else Plan.moon_street
	check(delta<.01 and Geo.playable(door),"Plot %s at %.2f delta %.3f" % [center-ref,level,delta])

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
