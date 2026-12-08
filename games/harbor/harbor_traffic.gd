extends Node

const Car := preload("res://games/harbor/harbor_car.gd")
const World := preload("res://games/harbor/harbor_world.gd")

const ROUTE: Array[Vector2] = [
	Vector2(0, -94), Vector2(47, -94), Vector2(47, -60), Vector2(47, -24),
	Vector2(0, -24), Vector2(-51, -24), Vector2(-51, -60), Vector2(-35, -100),
]
const PAINTS := [Color("#d97749"), Color("#708a91"), Color("#c6a45f"), Color("#e7e1d2"),
	Color("#658c78"), Color("#9c6a83"), Color("#c87855"), Color("#677b9a"),
	Color("#bda36f"), Color("#4e7f88"), Color("#a45c55"), Color("#d0d1ca"),
	Color("#788265"), Color("#8f7770")]
const ROUTE_SPEEDS := [7.7, 8.5, 6.8, 9.1, 7.2, 8.0, 6.9, 8.8, 7.5, 8.2, 6.7, 8.4, 7.0, 8.6]

var vehicles: Array[Car] = []
var _owned_vehicles: Array[Car] = []
var _targets: Array[int] = []
var _signal_lights: Array[Dictionary] = []
var _clock := 0.0

func setup() -> void:
	_build_signals()
	var segment_lengths: Array[float] = []
	var route_length := 0.0
	for i in ROUTE.size():
		var span := ROUTE[i].distance_to(ROUTE[(i + 1) % ROUTE.size()])
		segment_lengths.append(span)
		route_length += span
	for i in PAINTS.size():
		var distance := route_length * float(i) / PAINTS.size()
		var segment := 0
		while segment < segment_lengths.size() - 1 and distance > segment_lengths[segment]:
			distance -= segment_lengths[segment]
			segment += 1
		var start: Vector2 = ROUTE[segment]
		var finish: Vector2 = ROUTE[(segment + 1) % ROUTE.size()]
		var t := distance / segment_lengths[segment]
		var point := start.lerp(finish, t)
		var car := Car.new()
		car.name = "HarborTraffic%d" % (i + 1)
		car.position = Vector3(point.x, World.Map.road_height(point) + 0.025, point.y)
		car.rotation.y = _heading(point, finish)
		add_child(car)
		car.build(PAINTS[i])
		vehicles.append(car)
		_targets.append((segment + 1) % ROUTE.size())
	_update_signals()

func step(delta: float) -> void:
	_clock = fposmod(_clock + delta, 46.0)
	_update_signals()
	var obstacles: Array[Car] = []
	obstacles.append_array(vehicles)
	obstacles.append_array(_owned_vehicles)
	for i in vehicles.size():
		var car := vehicles[i]
		var target_index := _targets[i]
		var target: Vector2 = ROUTE[target_index]
		var offset := target - Vector2(car.position.x, car.position.z)
		var at_central_red := target_index == 4 and car.position.x > 4.0
		var at_station_red := target_index == 0 and car.position.x < -4.0
		var at_red_light := (at_central_red or at_station_red) and offset.length() < 11.0 and _horizontal_red()
		if offset.length() < 5.0 and not at_red_light:
			target_index = (target_index + 1) % ROUTE.size()
			_targets[i] = target_index
			target = ROUTE[target_index]
			offset = target - Vector2(car.position.x, car.position.z)
		if offset.is_zero_approx():
			car.drive(delta, 0.0, 0.0, false)
			continue
		var desired_yaw := _heading(Vector2(car.position.x, car.position.z), target)
		var yaw_error := wrapf(desired_yaw - car.rotation.y, -PI, PI)
		var steering := clampf(yaw_error * 1.9, -1.0, 1.0)
		if at_red_light:
			car.drive(delta, 0.0, steering, true)
			continue
		var speed_limit: float = minf(ROUTE_SPEEDS[i], lerpf(8.0, 4.6, clampf(absf(yaw_error) / 1.15, 0.0, 1.0)))
		var forward := Vector2(-sin(car.rotation.y), -cos(car.rotation.y))
		var lateral := Vector2(forward.y, -forward.x)
		var must_brake := false
		for other in obstacles:
			if other == car:
				continue
			var separation := Vector2(other.position.x - car.position.x, other.position.z - car.position.z)
			var ahead := separation.dot(forward)
			var side := absf(separation.dot(lateral))
			if ahead > 0.0 and side < 2.7:
				if ahead < 5.0:
					must_brake = true
				elif ahead < 18.0:
					speed_limit = minf(speed_limit, maxf(0.0, other.speed + (ahead - 5.0) * .55))
		car.drive(delta, 0.0 if must_brake else (1.0 if car.speed < speed_limit else 0.0), steering, must_brake)

func nearest_stopped_vehicle(point: Vector3, max_distance: float = 4.2) -> Car:
	var nearest := max_distance
	var result: Car
	for car in vehicles:
		if absf(car.speed) >= 0.08:
			continue
		var offset := car.position - point
		var distance := Vector2(offset.x, offset.z).length()
		if distance < nearest and absf(offset.y) < 1.05:
			nearest = distance
			result = car
	return result

func release_vehicle(car: Car) -> bool:
	var index := vehicles.find(car)
	if index < 0:
		return false
	vehicles.remove_at(index)
	_targets.remove_at(index)
	register_owned_vehicle(car)
	return true

func register_owned_vehicle(car: Car) -> void:
	if is_instance_valid(car) and not _owned_vehicles.has(car):
		_owned_vehicles.append(car)

func discard_vehicle(id: String) -> void:
	for index in range(vehicles.size() - 1, -1, -1):
		if String(vehicles[index].name) != id:
			continue
		var car := vehicles[index]
		vehicles.remove_at(index)
		_targets.remove_at(index)
		car.queue_free()
		return

func _build_signals() -> void:
	var crossings := [Vector2(0,-24), Vector2(0,-94)]
	for center: Vector2 in crossings:
		for corner: Vector2 in [Vector2(-7,-7), Vector2(7,-7), Vector2(-7,7), Vector2(7,7)]:
			var base := center + corner
			var axis := "east_west" if corner.x * corner.y > 0.0 else "north_south"
			var signal_node := Node3D.new()
			signal_node.name = "TrafficSignal_%d_%d" % [roundi(base.x), roundi(base.y)]
			signal_node.position = Vector3(base.x, World.Map.ground(base), base.y)
			add_child(signal_node)
			var pole_mesh := CylinderMesh.new()
			pole_mesh.top_radius = .075
			pole_mesh.bottom_radius = .12
			pole_mesh.height = 4.3
			var pole := MeshInstance3D.new()
			pole.mesh = pole_mesh
			pole.position.y = 2.15
			pole.material_override = _signal_material(Color("#586b67"), Color("#18201e"), 0.0)
			signal_node.add_child(pole)
			var head_mesh := BoxMesh.new()
			head_mesh.size = Vector3(.55, 1.40, .40)
			var head := MeshInstance3D.new()
			head.mesh = head_mesh
			head.position = Vector3(0, 4.35, -.16)
			if axis == "east_west":
				head.rotation.y = PI * .5 if corner.x > 0 else -PI * .5
			else:
				head.rotation.y = 0.0 if corner.y > 0 else PI
			head.material_override = _signal_material(Color("#18201e"), Color("#18201e"), 0.0)
			signal_node.add_child(head)
			var lamps := {}
			var lamp_colors := {"red":Color("#df5946"), "yellow":Color("#efc45f"), "green":Color("#65c994")}
			for lamp_index in 3:
				var lamp_name: String = ["red", "yellow", "green"][lamp_index]
				var tint: Color = lamp_colors[lamp_name]
				var ball := SphereMesh.new()
				ball.radius = .145
				ball.height = .29
				var lamp := MeshInstance3D.new()
				lamp.mesh = ball
				lamp.position = Vector3(0, 4.81 - lamp_index * .45, .067)
				lamp.material_override = _signal_material(tint.darkened(.72), tint, .03)
				signal_node.add_child(lamp)
				lamps[lamp_name] = lamp.material_override
			_signal_lights.append({"axis":axis, "materials":lamps, "colors":lamp_colors})

func _signal_material(tint: Color, glow: Color, energy: float) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = .36
	surface.metallic = .12
	surface.emission_enabled = true
	surface.emission = glow
	surface.emission_energy_multiplier = energy
	return surface

func _update_signals() -> void:
	var vertical_go := _clock < 20.0
	var vertical_yellow := _clock >= 20.0 and _clock < 22.0
	var horizontal_go := _clock >= 22.0 and _clock < 42.0
	var horizontal_yellow := _clock >= 42.0 and _clock < 44.0
	for signal_state: Dictionary in _signal_lights:
		var axis: String = signal_state["axis"]
		var green := vertical_go if axis == "north_south" else horizontal_go
		var yellow := vertical_yellow if axis == "north_south" else horizontal_yellow
		var materials: Dictionary = signal_state["materials"]
		var colors: Dictionary = signal_state["colors"]
		_set_lamp(materials["red"], colors["red"], not green and not yellow, 1.35)
		_set_lamp(materials["yellow"], colors["yellow"], yellow, 1.4)
		_set_lamp(materials["green"], colors["green"], green, 1.2)

func _set_lamp(material: StandardMaterial3D, tint: Color, active: bool, energy: float) -> void:
	material.albedo_color = tint if active else tint.darkened(.72)
	material.emission_energy_multiplier = energy if active else .03

func _horizontal_red() -> bool:
	return not (_clock >= 22.0 and _clock < 42.0)

func _heading(from: Vector2, to: Vector2) -> float:
	var direction := (to - from).normalized()
	return atan2(-direction.x, -direction.y)
