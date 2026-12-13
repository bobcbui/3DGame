extends RefCounted
## The coast plan is authored in metres. The atlas pixels span a much larger
## distance and cannot describe individual treads or a narrow inlet.

const PLAN := preload("res://games/princess/assets/estate_coast_plan.json")
const BANK := 12.0
const APRON := 8.0

var center: Vector2
var bounds: Rect2
var radius: float
var length: float
var top: float
var slope: float
var aspect: float
var _reach: float
var _mouth: float


func _init(landing: Vector2, pixel_size: float) -> void:
	center = landing
	var settings: Array = PLAN.data.stairs
	radius = settings[2]
	length = settings[3]
	top = settings[4]
	slope = settings[5]
	aspect = settings[6]
	# Join the mapped lake four atlas cells west of the landing.
	_reach = maxf(length + APRON, 4.0 * pixel_size)
	_mouth = (length + APRON) / aspect
	var width := _mouth * 1.55 + BANK * 1.5
	bounds = Rect2(center - Vector2(_reach + BANK, width),
			Vector2(_reach + BANK + radius + APRON, 2.0 * width))


func point(depth: float, angle := 0.0) -> Vector2:
	return center + Vector2(radius - cos(angle) * (radius + depth), sin(angle) * (radius + depth) / aspect)


func level(depth: float) -> float:
	return top - slope * depth


func _cross_section(offset: Vector2) -> float:
	# Widen and bend the little bay towards open water. The landing itself
	# stays aligned with the surveyed stairs and the neighbouring pavilion.
	var along := smoothstep(length, _reach, -offset.x)
	var bend := sin(along * TAU) * 5.0
	return absf(offset.y - bend) - _mouth * (1.0 + .55 * along)


func channel(p: Vector2) -> bool:
	# Terrain clips this surface along the curved shore. Extend it slightly
	# inland so even the outer edge of the water grid ends below the terrain.
	var offset := p - center
	return offset.x < -length * .25 and _cross_section(offset) < BANK


func grade(p: Vector2, ground: float) -> float:
	var offset := p - center
	var local := Vector2(radius - offset.x, offset.y * aspect)
	var depth := local.length() - radius
	# Keep the first and last interpolated triangles on the same slope as
	# the stonework. Beyond the last tread the inlet has a shallow bed.
	var bed := level(clampf(depth, -1.8, length + .65))
	var edge := _cross_section(offset)
	var shore := maxf(maxf(offset.x, -offset.x - _reach), edge)
	var inlet := 1.0 - smoothstep(0.0, BANK, shore)
	# A wedge around the arc blends back into the upper garden on both sides.
	var shoulder := absf(local.y) - local.x * 1.12
	var steps := 1.0 - smoothstep(1.5, BANK, shoulder)
	var reach := smoothstep(length * .55, length + APRON, -offset.x)
	return lerpf(ground, bed, inlet * maxf(steps, reach))
