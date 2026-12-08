extends Node

const Car := preload("res://games/harbor/harbor_car.gd")
const World := preload("res://games/harbor/harbor_world.gd")

const ROUTE: Array[Vector2] = [
	Vector2(0, -94), Vector2(47, -94), Vector2(47, -60), Vector2(47, -24),
	Vector2(0, -24), Vector2(-51, -24), Vector2(-51, -60), Vector2(-35, -100),
]
const PAINTS := [Color("#d97749"), Color("#708a91"), Color("#c6a45f")]

var vehicles: Array[Car] = []
var _targets: Array[int] = []

func setup() -> void:
	for i in PAINTS.size():
		var start := i * 3
		var car := Car.new()
		car.name = "HarborTraffic%d" % (i + 1)
		var point: Vector2 = ROUTE[start]
		car.position = Vector3(point.x, World.Map.road_height(point) + 0.025, point.y)
		car.rotation.y = _heading(point, ROUTE[(start + 1) % ROUTE.size()])
		add_child(car)
		car.build(PAINTS[i])
		vehicles.append(car)
		_targets.append((start + 1) % ROUTE.size())

func step(delta: float) -> void:
	for i in vehicles.size():
		var car := vehicles[i]
		var target: Vector2 = ROUTE[_targets[i]]
		var offset := target - Vector2(car.position.x, car.position.z)
		if offset.length() < 5.0:
			_targets[i] = (_targets[i] + 1) % ROUTE.size()
			target = ROUTE[_targets[i]]
			offset = target - Vector2(car.position.x, car.position.z)
		if offset.is_zero_approx():
			car.drive(delta, 0.0, 0.0, false)
			continue
		var desired_yaw := _heading(Vector2(car.position.x, car.position.z), target)
		var yaw_error := wrapf(desired_yaw - car.rotation.y, -PI, PI)
		var steering := clampf(yaw_error * 1.9, -1.0, 1.0)
		var speed_limit := lerpf(8.0, 4.6, clampf(absf(yaw_error) / 1.15, 0.0, 1.0))
		var pedal := 1.0 if car.speed < speed_limit else 0.0
		car.drive(delta, pedal, steering, false)

func _heading(from: Vector2, to: Vector2) -> float:
	var direction := (to - from).normalized()
	return atan2(-direction.x, -direction.y)
