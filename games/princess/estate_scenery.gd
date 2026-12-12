extends RefCounted
## Districts load once per world. Country plots stream individually at shorter range.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Country := preload("res://games/princess/estate_country.gd")
const DISTRICT_RADIUS := 1600.0
const CHECK_INTERVAL := 0.25

var _country: Country
var _pending: Dictionary[String, Dictionary] = {}
var _check_left := 0.0


func _init(country: Country) -> void:
	_country = country


func register(key: String, ids: Array, build: Callable, extra := PackedVector2Array()) -> void:
	var anchors := extra.duplicate()
	for id: int in ids:
		var point := Atlas.position_of(id)
		if point.is_finite():
			anchors.append(point)
	_pending[key] = {"key": key, "points": anchors, "build": build}


func pending_near(point: Vector2) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for district: Dictionary in _pending.values():
		for anchor: Vector2 in district.points:
			if point.distance_squared_to(anchor) <= DISTRICT_RADIUS * DISTRICT_RADIUS:
				jobs.append(district)
				break
	for plot in _country.pending_near(point):
		jobs.append({"country": plot})
	return jobs


func load_job(world: Node3D, job: Dictionary) -> void:
	if job.has("country"):
		_country.load_job(world, job.country)
	elif _pending.erase(job.key):
		# Remove before invoking the builder so nested requests cannot run it twice.
		(job.build as Callable).call(world)


func step(world: Node3D, point: Vector2, delta: float) -> void:
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = CHECK_INTERVAL
	var jobs := pending_near(point)
	if not jobs.is_empty():
		load_job(world, jobs[0])
