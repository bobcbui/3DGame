extends RefCounted
## Feet, bed and water share world Y. A deep channel under a dry deck must
## never pull someone off the deck, and a jump must finish before floating.

const Geo:=preload("res://games/princess/estate_survey.gd")
const Caves:=preload("res://games/princess/estate_cave_plan.gd")
const DRAFT:=1.34
const ENTER:=1.18
const LEAVE:=1.02
const CRUISE:=2.85
const FAST:=4.65

var active:=false
var level:=-INF
var bed:=-INF
var immersion:=0.
var depth:=0.
var phase:=0.

func reset() -> void:
	active=false
	level=-INF
	bed=-INF
	immersion=0.
	depth=0.
	phase=0.

func sample(feet:Vector3, underground:bool, scale:float) -> void:
	var at:=Vector2(feet.x,feet.z)
	if underground:
		at=Caves.local_xz(feet)
		level=Caves.origin.y+Caves.basin_surface(at)
	else:
		level=Geo.surface_water(at)
	if not is_finite(level):
		reset()
		return
	bed=Caves.origin.y+Caves.floor_height(at) if underground else Geo.floor_at(at)
	depth=maxf(0.,level-bed)
	immersion=clampf(level-feet.y,0.,depth)
	# Separate entry/exit thresholds prevent pose flicker on a rolling bank.
	active=depth>=(LEAVE if active else ENTER)*scale and immersion>=(.46 if active else .84)*scale
	if not active: phase=0.

func vertical_speed(feet_y:float, velocity:float, scale:float, delta:float) -> float:
	phase=fposmod(phase+delta*2.95,TAU)
	var surface:=level-DRAFT*scale+.028*sin(phase)
	var target:=maxf(bed+.045,surface)
	# Limit downward momentum on a high dive before the capsule can sink.
	var wanted:=clampf((target-feet_y)*8.5,-4.5,5.2)
	var speed:=lerpf(clampf(velocity,-5.,5.),wanted,1.-exp(-18.*delta))
	return maxf(speed,minf(5.2,(surface-.075-feet_y)/delta))
