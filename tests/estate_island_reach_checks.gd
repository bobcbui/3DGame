extends SceneTree
## Exercise the outdoor traversal rules, without a viewport, streaming or bodies.
## The connected sweep checks horizontal access. It does not imply that a player
## can walk through a building or climb every triangle along a straight line.
const Geo:=preload("res://games/princess/estate_survey.gd")
const Gondola:=preload("res://games/princess/estate_gondola.gd")
const Atlas:=Geo.Atlas
const MAP:=Atlas.BOUNDS
const SEED:=2013534544
var samples:=0
var gaps:=0
var deepest:=0.
var low_dry:=INF
var low_site:=Vector2.ZERO

func _initialize() -> void:
	create_timer(30.,true,false,true).timeout.connect(func(): quit(1))
	check.call_deferred()

func probe(p:Vector2) -> float:
	var y:=Geo.floor_at(p)
	var water:=Geo.surface_water(p)
	if not Geo.can_explore(p) or not is_finite(y) or (water!=-INF and not is_finite(water)):
		gaps+=1
		if gaps<=3: push_error("Blocked or undefined outdoor sample %s" % p)
	samples+=1
	deepest=maxf(deepest,water-y)
	if water<=y and y<low_dry:
		low_dry=y
		low_site=p
	return y

func survey_chart() -> bool:
	# Walk a single continuous serpentine path through every map cell centre.
	# Each successive pair, including each turn, shares a cell side.
	var size:=Atlas.SIZE-Vector2i.ONE
	var counts:=[0,0,0,0,0,0]
	for row in size.y:
		for i in size.x:
			var col:=i if row%2==0 else size.x-1-i
			var p:=Atlas.to_world(Vector2(col+.5,row+.5))
			assert(Geo.can_explore(p),"Closed atlas cell %s" % p)
		if row%16!=0: continue
		# Reference the hydrology texel at its exact centre, away from shore
		# interpolation. Local water meshes have separate checks below.
		for col in range(0,size.x,16):
			var p:=Atlas.to_world(Vector2(col,row))
			var bed:=probe(p)
			if Atlas.terrain_weight(p)<1. or Atlas.ORIGINAL_WATER.has_point(p) or Geo.TARN.grow(10.).has_point(p): continue
			var kind:=Atlas.water_kind(p)
			counts[kind]+=1
			if kind==Atlas.WATER_NONE:
				assert(Geo.surface_water(p)==-INF,"Unexpected water %s" % p)
			elif bed<Atlas.water_level(p):
				assert(is_equal_approx(Geo.surface_water(p),Atlas.water_level(p)),"Missing atlas water %s" % p)
	for count:int in counts: assert(count>0)
	print("Atlas cells=",size.x*size.y," samples per water kind=",counts)
	return true

func check_perimeter() -> bool:
	var lo:=MAP.position
	var hi:=MAP.end
	for p:Vector2 in [hi,Vector2(hi.x,lo.y),Vector2(lo.x,hi.y),lo-Vector2.RIGHT,lo-Vector2.DOWN,
			Vector2.INF,Vector2(NAN,0),Vector2(0,NAN)]:
		assert(not Geo.can_explore(p) and Geo.surface_water(p)==-INF)
	for z:float in [lo.y,hi.y-.125]:
		for x:float in [lo.x,hi.x-.125]: probe(Vector2(x,z))
	# Check the first metre against the next terrain cell on all four sides.
	# A clipped plain atlas previously lost 17.64 m of relief on the north edge.
	var land:=0
	var sea:=0
	var max_land:=0.
	var max_bed:=0.
	var max_sea:=0.
	for side:Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		for i in 129:
			var p:=MAP.get_center()+(MAP.size*.5-Vector2.ONE*.125)*(side+side.orthogonal()*(i/64.-1.))
			var next:=p-side*Geo.CELL
			var a:=probe(p)
			var b:=probe(next)
			var wa:=Geo.surface_water(p)
			var wb:=Geo.surface_water(next)
			if Atlas.water_kind(p)==Atlas.WATER_SEA and Atlas.water_kind(next)==Atlas.WATER_SEA:
				assert(is_finite(wa) and is_finite(wb))
				assert(is_equal_approx(wa,Atlas.water_level(p)) and is_equal_approx(wb,Atlas.water_level(next)))
				max_bed=maxf(max_bed,absf(a-b))
				max_sea=maxf(max_sea,absf(wa-wb))
				sea+=1
			elif wa<=a and wb<=b:
				max_land=maxf(max_land,absf(a-b))
				land+=1
	print("Edge land=",land," max step=",max_land," sea=",sea," surface step=",max_sea," bed step=",max_bed)
	assert(land>0 and sea>0 and max_land<2. and max_bed<2. and max_sea<.01)
	return true

func check_landings() -> bool:
	for row:Dictionary in Atlas.DATA.data.points:
		probe(Atlas.position_of(int(row.id)))
	for crossing:Atlas.Crossing in Atlas.crossings():
		var center:=crossing.grade[crossing.grade.size()/2]
		var site:=Vector2(center.x,center.z)
		probe(site)
		assert(absf(Atlas.deck_at(site)-center.y)<.08)
	# Cross both old estate limits, the submerged channel, castle and floating
	# island. Probe the two formerly unwalkable cutouts in the hunting map.
	var max_grade:=0.
	var steepest:=Vector2.ZERO
	for segment:Array in [[Vector2(-700,-200),Vector2(300,-200)],
			[Vector2(-128,10),Vector2(-128,370)],[Vector2(55,10),Vector2(55,370)],
			[Geo.LAKE_BRIDGE_WEST,Geo.LAKE_BRIDGE_EAST],[Geo.TARN.position,Geo.TARN.end],
			[Geo.CLIFF.position,Geo.CLIFF.end]]:
		var start:Vector2=segment[0]
		var end:Vector2=segment[1]
		var steps:=ceili(start.distance_to(end))
		var previous:=0.
		for i in steps+1:
			var p:=start.lerp(end,float(i)/steps)
			var surface:=maxf(probe(p),Geo.surface_water(p))
			if i>0:
				var grade:=absf(surface-previous)*steps/start.distance_to(end)
				if grade>max_grade:
					max_grade=grade
					steepest=p
			previous=surface
	print("Steepest land/water transect=",rad_to_deg(atan(max_grade))," degrees at ",steepest)
	assert(max_grade<tan(deg_to_rad(72.)))
	for p:Vector2 in [Vector2(-560,-200),Vector2(180,-200)]:
		assert(not Geo.playable(p) and Geo.can_explore(p))
	assert(Geo.surface_water(Geo.GATE)==-INF)
	for p:Vector2 in [Geo.LAKE_COVE,Geo.YUNLAN_CENTER,Geo.TARN.get_center(),Geo.LAKE_BRIDGE_WEST]:
		assert(Geo.surface_water(p)==Geo.LAKE_LEVEL)
	assert(Geo.surface_water(Geo.DRINK)==2.5)
	assert(Geo.surface_water(Atlas.tide_inlet)==Atlas.TIDE_LEVEL)
	assert(Geo.surface_water(Atlas.canal_bounds.get_center())==Atlas.canal_level)
	for z in range(-2040,-1410,15):
		var mid:=Vector2(Geo.river_x(z),z)
		probe(mid)
		assert(is_equal_approx(Geo.surface_water(mid),Geo.river_level(z)))
	return true

func check_shores() -> bool:
	# Probe the transition from the local landscape to the wider lake. When
	# the water mask ended too early this left several metres of exposed bed.
	for bounds:Rect2 in [Atlas.CASTLE_CLEARANCE,Atlas.HUNT_CLEARANCE,Atlas.WEST_INLET]:
		var worst:=0.
		var site:=Vector2.ZERO
		for side:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			for i in 25:
				var anchor:=bounds.get_center()+bounds.size*.5*(side+side.orthogonal()*(i/12.-1.))
				var previous:=0.
				var wet:=false
				for t in range(-4,80,2):
					var p:=anchor+side*t
					var floor_height:=probe(p)
					var water:=Geo.surface_water(p)
					var surface:=maxf(floor_height,water)
					if t>-4 and wet!=(water>floor_height):
						# A high bank is legitimate. Dry land lower than the
						# adjacent water indicates a gap in the surface.
						var gap:=previous-surface if wet else surface-previous
						if gap>worst:
							worst=gap
							site=p
					previous=surface
					wet=water>floor_height
		assert(worst<.5,"Shore at %s ends %.3f m above the adjacent bed" % [site,worst])
	return true

func check_river() -> bool:
	var peak:=0.
	var edge:=Vector2.ZERO
	var mouth:=Vector2(Geo.river_x(Geo.RIVER_MOUTH),Geo.RIVER_MOUTH)
	assert(is_equal_approx(Geo.surface_water(mouth),Geo.LAKE_LEVEL))
	assert(is_equal_approx(Geo.surface_water(mouth+Vector2.UP*.125),Geo.LAKE_LEVEL))
	# The graded reach to the lake must preserve the old crossing heights.
	assert(is_equal_approx(Geo.river_level(Geo.FORD.y),8.816))
	assert(is_equal_approx(Geo.river_level(Geo.BRIDGE.y),8.696))
	var rows:=ceili((Geo.RIVER_SOURCE-Geo.RIVER_MOUTH)/Geo.RIVER_SHORE_SAMPLE_STEP)
	for i in rows+1:
		var z:=Geo.RIVER_MOUTH+Geo.RIVER_SHORE_SAMPLE_STEP*i
		var widths:=Geo.river_surface_bounds(z)
		for offset:float in [-widths.x-.06,widths.y+.06]:
			var p:=Vector2(Geo.river_x(z)+offset,z)
			var inner:=p-Vector2(signf(offset)*.12,0)
			var fall:=Geo.surface_water(inner)-maxf(probe(p),Geo.surface_water(p))
			if fall>peak:
				peak=fall
				edge=p
	print("River rows=",rows+1," max drop=",peak," at ",edge)
	assert(peak<.5)
	return true

func check_stations() -> bool:
	# This save pushed the island bed 84 cm through the fixed deck. Check
	# the actual disembarkation point and both shoulders of each platform.
	Geo.generate_world(1811577248)
	var clearance:=INF
	for bank in 2:
		var along:=Gondola.forward(bank)
		var side:=along.cross(Vector3.UP)
		for offset:float in [-3.4,-1.49,0.,2.7]:
			for across:float in [-1.25,0.,1.25]:
				var p:=Gondola.board(bank)+along*offset+side*across
				clearance=minf(clearance,p.y-probe(Vector2(p.x,p.z)))
	print("Gondola minimum deck clearance=",clearance)
	return clearance>.4

func check() -> void:
	Geo.generate_world(SEED)
	assert(check_shores())
	assert(check_river())
	assert(check_perimeter())
	assert(survey_chart())
	assert(check_landings())
	assert(check_stations())
	print("Samples=",samples," deep water=",deepest," min dry=",low_dry," at ",low_site)
	assert(gaps==0 and deepest>80.)
	print("ESTATE_ISLAND_REACH_OK landmarks=",Atlas.DATA.data.points.size()," bridges=",Atlas.crossings().size())
	quit()
