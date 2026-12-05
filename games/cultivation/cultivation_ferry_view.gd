extends RefCounted

const Joinery := preload("res://games/cultivation/cultivation_joinery.gd")
## Water, shore access, the west bridge, and the lantern skiff.

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const FONT := preload("res://assets/ui_font.ttc")
const BOAT_DECK_HEIGHT := 0.49
const REGIONAL_APPROACH := 0.52
# Leave clearance for the gunwales even when two boats are at different points in the crossing.
const LANE_OFFSETS := [0.0, -2.55, 2.55, -5.10]
const RIDE_META := &"ferry_passengers"
const BERTH_META := &"ferry_parked_side"
const LEGACY_META := &"ferry_legacy_departure"

static func build(parent: Node3D, ground_height: Callable) -> Node3D:
	var root := _part(parent, "FerryCrossing", Vector3.ZERO)
	var wood := _paint("6f5140")
	var boards := [_paint("956b47"), _paint("a47b53"), _paint("8f694c")]
	var beams := _paint("654e43")
	var bronze := _paint("bd955f")
	var flame := _paint("ffce7e", true)
	_build_bridge(root, ground_height, boards, beams, bronze, flame)
	var timber := _paint("ffffff")
	timber.vertex_color_use_as_albedo = true
	for bridge: Dictionary in Journey.BRIDGES:
		if bridge.id != "west":
			_build_regional_bridge(root, bridge, ground_height, timber, boards, beams, bronze, flame)
	for side: int in [-1, 1]:
		_build_dock(root, side, ground_height, boards, wood, bronze, flame)
	_build_boat(root, wood, boards[1], bronze, flame)
	var boat := root.get_node("Boat") as Node3D
	for side: int in [-1, 1]:
		var idle := _duplicate_boat(root, boat, _mooring_name(side))
		_put_boat(idle, ferry_pose(side, 0.0), false)
	_part(root, "PassengerBoats", Vector3.ZERO)
	root.set_meta(RIDE_META, {})
	root.set_meta(BERTH_META, 1)
	root.set_meta(LEGACY_META, 0)
	var mooring := berth(1)
	move_boat(root, Vector3(mooring.x, Journey.WATER_Y, mooring.y), Vector2.UP, false)
	return root

static func berth(side: int) -> Vector2:
	var shore := Journey.landing(side)
	var balance := Journey.river_center(shore.x)
	var offset := Journey.river_half_width(shore.x) * 0.53
	return Vector2(shore.x, balance + offset * signi(side))

static func move_boat(root: Node3D, at: Vector3, direction: Vector2, moving: bool) -> void:
	var boat := root.get_node("Boat") as Node3D
	_put_boat(boat, {"hull": at, "facing": boat.rotation.y if direction.is_zero_approx() else atan2(direction.x, direction.y)}, moving)
	var departure := 0
	if moving:
		departure = int(root.get_meta(BERTH_META)) if is_zero_approx(direction.y) else -int(signf(direction.y))
	root.set_meta(LEGACY_META, departure)
	if not moving:
		var rides: Dictionary = root.get_meta(RIDE_META)
		for id in rides.keys():
			if rides[id].local:
				rides.erase(id)
		root.set_meta(BERTH_META, 1 if at.z >= Journey.river_center(at.x) else -1)
	_sync_moorings(root)

static func ferry_pose(side: int, elapsed: float, lane := 0) -> Dictionary:
	if side not in [-1, 1] or not is_finite(elapsed):
		return {}
	var track := clampi(lane, 0, LANE_OFFSETS.size() - 1)
	var fraction := clampf(elapsed / Journey.FERRY_SECONDS, 0.0, 1.0)
	var start := berth(side)
	var finish := berth(-side)
	var direction := start.direction_to(finish)
	var point := start.lerp(finish, smoothstep(0.0, 1.0, fraction))
	point.x += float(LANE_OFFSETS[track]) + 0.80 * sin(PI * fraction)
	var hull := Vector3(point.x, Journey.WATER_Y, point.y)
	return {"hull": hull, "deck": hull + Vector3.UP * BOAT_DECK_HEIGHT,
		"direction": direction, "facing": atan2(direction.x, direction.y), "lane": track}

static func set_passenger(root: Node3D, peer_id: int, side: int, elapsed: float, local := false, lane := -1) -> Dictionary:
	if not is_instance_valid(root) or side not in [-1, 1] or not is_finite(elapsed):
		return {}
	var rides: Dictionary = root.get_meta(RIDE_META)
	var ride: Dictionary = rides.get(peer_id, {})
	if not ride.is_empty() and bool(ride.local) != local:
		clear_passenger(root, peer_id, side)
		ride = {}
	var assigned := lane >= 0 and lane < LANE_OFFSETS.size()
	if ride.is_empty():
		if local:
			for id in rides.keys():
				if rides[id].local:
					rides.erase(id)
		var track := lane if assigned else _free_lane(rides, local)
		if track < 0:
			return {}
		var boat := root.get_node("Boat") as Node3D
		if not local:
			boat = _duplicate_boat(root.get_node("PassengerBoats"), boat, "FerryPeer%d" % peer_id)
		ride = {"boat": boat, "side": side, "lane": track, "local": local, "suppressed": false}
		rides[peer_id] = ride
	elif not assigned and ride.suppressed:
		var track := _free_lane(rides, local)
		if track < 0:
			return {}
		ride.lane = track
	if assigned:
		ride.lane = lane
		# Authority can reuse a lane before this view receives the earlier rider's removal.
		for id in rides:
			if id != peer_id and int(rides[id].lane) == lane:
				rides[id].suppressed = true
				(rides[id].boat as Node3D).hide()
	if local:
		root.set_meta(LEGACY_META, 0)
	ride.side = side
	ride.suppressed = false
	var frame := ferry_pose(side, elapsed, ride.lane)
	var vessel: Node3D = ride.boat
	_put_boat(vessel, frame, true)
	(vessel.get_node("Wake") as Node3D).position.y = float(ride.lane) * 0.004
	vessel.show()
	_sync_moorings(root)
	return frame

static func get_passenger_boat(root: Node3D, peer_id: int) -> Node3D:
	if not is_instance_valid(root):
		return null
	var rides: Dictionary = root.get_meta(RIDE_META, {})
	var ride: Dictionary = rides.get(peer_id, {})
	return ride.get("boat") as Node3D

static func clear_passenger(root: Node3D, peer_id: int, mooring_side := 0) -> void:
	if not is_instance_valid(root):
		return
	var rides: Dictionary = root.get_meta(RIDE_META)
	if not rides.has(peer_id):
		return
	var ride: Dictionary = rides[peer_id]
	rides.erase(peer_id)
	var vessel: Node3D = ride.boat
	if ride.local:
		var dock := mooring_side if mooring_side in [-1, 1] else -int(ride.side)
		root.set_meta(BERTH_META, dock)
		_put_boat(vessel, ferry_pose(dock, 0.0), false)
	else:
		vessel.hide()
		vessel.queue_free()
	_sync_moorings(root)

static func _free_lane(rides: Dictionary, local: bool) -> int:
	var occupied: Array[int] = []
	for ride in rides.values():
		if not ride.suppressed:
			occupied.append(ride.lane)
	if local and 0 not in occupied:
		return 0
	for lane in range(1, LANE_OFFSETS.size()):
		if lane not in occupied:
			return lane
	return 0 if 0 not in occupied else -1

static func _sync_moorings(root: Node3D) -> void:
	var local_boat := root.get_node("Boat") as Node3D
	var rides: Dictionary = root.get_meta(RIDE_META)
	var departure: int = root.get_meta(LEGACY_META)
	var parked: int = root.get_meta(BERTH_META)
	var local_sailing := departure != 0
	var local_assigned := local_sailing
	var busy := {}
	for ride in rides.values():
		local_assigned = local_assigned or bool(ride.local)
		if ride.suppressed:
			continue
		var boat: Node3D = ride.boat
		local_sailing = local_sailing or bool(ride.local)
		_note_boat_proximity(busy, boat.position, ride.side)
	if departure != 0:
		_note_boat_proximity(busy, local_boat.position, departure)
	local_boat.visible = local_sailing or (not local_assigned and not busy.has(parked))
	for side: int in [-1, 1]:
		var moored := root.get_node(_mooring_name(side)) as Node3D
		moored.visible = not busy.has(side) and (local_assigned or side != parked)

static func _note_boat_proximity(busy: Dictionary, position: Vector3, departure: int) -> void:
	busy[departure] = true
	# Clear the idle berth as a hull approaches so docking never draws overlapping planks.
	var approach := berth(-departure)
	if absf(position.x - approach.x) < 1.82 and absf(position.z - approach.y) < 3.58:
		busy[-departure] = true

static func _put_boat(boat: Node3D, frame: Dictionary, moving: bool) -> void:
	boat.position = frame.hull
	boat.rotation.y = frame.facing
	(boat.get_node("Wake") as Node3D).visible = moving

static func _mooring_name(side: int) -> String:
	return "SouthMooring" if side > 0 else "NorthMooring"

static func _duplicate_boat(parent: Node3D, template: Node3D, label: String) -> Node3D:
	var boat := template.duplicate(0) as Node3D
	boat.name = label
	for child in boat.get_children():
		if child is OmniLight3D:
			child.hide()
	parent.add_child(boat)
	return boat

static func _build_bridge(root: Node3D, ground_height: Callable, boards: Array, beams: Material, bronze: Material, flame: Material) -> void:
	var bridge := _part(root, "WestBridge", Vector3.ZERO)
	var x: float = Journey.BRIDGE_X
	var rise := Vector2(Journey.BRIDGE_NORTH_Y, Journey.BRIDGE_SOUTH_Y)
	var points := _span_points(x, Journey.BRIDGE_NORTH_Z, Journey.BRIDGE_SOUTH_Z, rise, 36)
	var width := Journey.BRIDGE_HALF_WIDTH * 2.0 + 0.40
	_build_planks(bridge, points, width, boards)
	for side: int in [-1, 1]:
		var edge: Vector3 = points[0] if side < 0 else points[-1]
		var shore := edge.z + side * 0.62
		var join := Vector2(edge.y, float(ground_height.call(x, shore)) + 0.015)
		_build_planks(bridge, _span_points(x, edge.z, shore, join, 2), width, boards)
	for step in [3, 12, 23, 32]:
		var deck: Vector3 = points[step]
		for side in [-1.0, 1.0]:
			var bottom := Journey.WATER_Y - 0.52
			var post_height := deck.y - bottom + 0.66
			_box(bridge, Vector3(x + side * 1.16, bottom + post_height * 0.5, deck.z), Vector3(0.17, post_height, 0.19), beams)
	for side in [-1.0, 1.0]:
		for offset in [0.32, 0.61]:
			var rail_shift := Vector3(side * 1.20, offset, 0.0)
			for rail in [[3, 12], [12, 23], [23, 32]]:
				_beam(bridge, points[rail[0]] + rail_shift, points[rail[1]] + rail_shift, 0.10, beams)
		# Low guards run above the deck without obstructing its walking surface.
		var guard := SurfaceTool.new()
		guard.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shift := Vector3(side * 1.19, 0, 0)
		for i in range(3, 32):
			var start: Vector3 = points[i] + shift
			var end: Vector3 = points[i + 1] + shift
			_quad(guard, start, end, start + Vector3.UP * 0.65, end + Vector3.UP * 0.65)
		_add_collider(bridge, guard.commit().create_trimesh_shape())
	_lamp_post(bridge, points[2] + Vector3(-1.13, 0.0, 0.0), beams, bronze, flame, 1.03)
	_lamp_post(bridge, points[33] + Vector3(1.13, 0.0, 0.0), beams, bronze, flame, 1.03)
	_sign(bridge, "西桥", points[35] + Vector3(1.81, 0.0, 0.0), beams, bronze)

static func _build_regional_bridge(root: Node3D, data: Dictionary, ground_height: Callable, timber: Material,
		boards: Array, beams: Material, bronze: Material, flame: Material) -> void:
	var bridge := _part(root, "Bridge_" + str(data.id), Vector3.ZERO)
	var x: float = data.x
	var north: float = data.north_z
	var south: float = data.south_z
	var half_width: float = data.half_width
	var height := Vector2(Journey.bridge_floor(data, north, ground_height), Journey.bridge_floor(data, south, ground_height))
	var sections := maxi(8, ceili((south - north) / 0.34))
	var points := _span_points(x, north, south, height, sections)
	var north_shore := north - REGIONAL_APPROACH
	var south_shore := south + REGIONAL_APPROACH
	points.insert(0, Vector3(x, float(ground_height.call(x, north_shore)) + 0.015, north_shore))
	points.append(Vector3(x, float(ground_height.call(x, south_shore)) + 0.015, south_shore))
	_build_regional_planks(bridge, points, half_width + 0.20, timber, boards)
	var posts := PackedInt32Array([2, roundi(sections / 3.0), roundi(sections * 2.0 / 3.0), sections])
	for side: int in [-1, 1]:
		var rail := float(side) * (half_width + 0.12)
		var guard := SurfaceTool.new()
		guard.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(posts[0], posts[-1]):
			var start := points[i] + Vector3(rail, 0.0, 0.0)
			var end := points[i + 1] + Vector3(rail, 0.0, 0.0)
			_quad(guard, start, end, start + Vector3.UP * 0.68, end + Vector3.UP * 0.68)
		_add_collider(bridge, guard.commit().create_trimesh_shape(), "WestRailCollision" if side < 0 else "EastRailCollision")
		for post in posts:
			var pier := points[post] + Vector3(rail, 0.0, 0.0)
			var bottom := Journey.WATER_Y - 0.47
			var length := pier.y + 0.70 - bottom
			_box(bridge, Vector3(pier.x, bottom + length * 0.5, pier.z), Vector3(0.19, length, 0.22), beams)
		for offset: float in [0.32, 0.62]:
			var shift := Vector3(rail, offset, 0.0)
			_beam(bridge, points[posts[0]] + shift, points[posts[-1]] + shift, 0.095, beams)
		var strut := Vector3(rail * 0.91, -0.20, 0.0)
		_beam(bridge, points[1] + strut, points[-2] + strut, 0.17, beams)
	_lamp_post(bridge, points[1] + Vector3(-half_width - 0.22, 0, 0), beams, bronze, flame, 0.89)
	_lamp_post(bridge, points[-2] + Vector3(half_width + 0.22, 0, 0), beams, bronze, flame, 0.89)
	_sign(bridge, data.title, points[-2] + Vector3(half_width + 0.81, 0, 0), beams, bronze)

static func _build_regional_planks(bridge: Node3D, points: PackedVector3Array, half_width: float,
		timber: Material, boards: Array) -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.RIGHT * half_width
	var planks := MultiMesh.new()
	planks.transform_format = MultiMesh.TRANSFORM_3D
	planks.use_colors = true
	planks.mesh = BoxMesh.new()
	planks.instance_count = points.size() - 1
	for i in planks.instance_count:
		var start := points[i]
		var end := points[i + 1]
		var midpoint := (start + end) * 0.5 - Vector3.UP * 0.075
		var tilt := atan2(start.y - end.y, end.z - start.z)
		var extent := Vector3(half_width * 2.0, 0.15, start.distance_to(end) - 0.020)
		var basis := Basis(Vector3.RIGHT, tilt).scaled_local(extent)
		planks.set_instance_transform(i, Transform3D(basis, midpoint))
		planks.set_instance_color(i, boards[i % boards.size()].albedo_color)
		_quad(top, start - side, end - side, start + side, end + side)
	var surface := MultiMeshInstance3D.new()
	surface.name = "DeckPlanks"
	surface.multimesh = planks
	surface.material_override = timber
	bridge.add_child(surface)
	_add_collider(bridge, top.commit().create_trimesh_shape(), "DeckCollision")

static func _build_dock(root: Node3D, side: int, ground_height: Callable, boards: Array, wood: Material, bronze: Material, flame: Material) -> void:
	var dock := _part(root, "SouthDock" if side > 0 else "NorthDock", Vector3.ZERO)
	var shore := Journey.landing(side)
	var start := shore.y + float(side) * 0.32
	var slip := berth(side).y + float(side) * 1.36
	var shore_y := float(ground_height.call(shore.x, start)) + 0.10
	var points := _span_points(shore.x, start, slip, Vector2(shore_y, Journey.WATER_Y + 0.84), 12)
	_keep_dock_above_bank(points, ground_height)
	var approach_z := start + float(side) * 0.82
	var approach_y := float(ground_height.call(shore.x, approach_z))
	for edge: float in [-1.06, 1.06]:
		approach_y = minf(approach_y, float(ground_height.call(shore.x + edge, approach_z)))
	var walking_deck := points.duplicate()
	walking_deck.insert(0, Vector3(shore.x, approach_y - 0.015, approach_z))
	_build_planks(dock, walking_deck, 2.12, boards)
	for step in [2, 6, 10]:
		var top: Vector3 = points[step]
		for direction in [-1.0, 1.0]:
			var bottom := Journey.WATER_Y - 0.41
			var post_height := top.y - bottom + 0.34
			_box(dock, Vector3(top.x + direction * 0.82, bottom + post_height * 0.5, top.z), Vector3(0.12, post_height, 0.13), wood)
			_box(dock, top + Vector3(direction * 0.82, 0.30, 0), Vector3(0.17, 0.075, 0.18), bronze)
	_lamp_post(dock, points[1] + Vector3(-0.80, 0.0, 0.0), wood, bronze, flame, 1.24)
	_lamp_post(dock, points[10] + Vector3(0.81, 0.0, 0.0), wood, bronze, flame, 1.06)
	_sign(dock, "南岸渡口" if side > 0 else "北岸渡口", points[0] + Vector3(1.64, 0.0, side * 0.16), wood, bronze)
	var pier: Vector3 = points[-1]
	var lower := Journey.WATER_Y + 0.10
	for x in [-0.26, 0.26]:
		_beam(dock, pier + Vector3(x, 0.22, 0.0), Vector3(pier.x + x, lower, pier.z - side * 0.14), 0.072, wood)
	for rung in range(ceili((pier.y - lower) / 0.26)):
		_box(dock, Vector3(pier.x, pier.y - 0.15 - rung * 0.26, pier.z - side * 0.10), Vector3(0.50, 0.047, 0.078), bronze)

static func _keep_dock_above_bank(points: PackedVector3Array, ground_height: Callable) -> void:
	for i in points.size():
		var point := points[i]
		for side in [-1.05, 0.0, 1.05]:
			point.y = maxf(point.y, float(ground_height.call(point.x + side, point.z)) + 0.09)
		points[i] = point
	# Raise low boards enough to keep the bank approach walkable.
	for order in [range(1, points.size()), range(points.size() - 2, -1, -1)]:
		var adjacent := 0 if order[0] == 1 else points.size() - 1
		for i in order:
			var point := points[i]
			var other := points[adjacent]
			point.y = maxf(point.y, other.y - absf(point.z - other.z) * 0.68)
			points[i] = point
			adjacent = i

static func _span_points(x: float, start: float, end: float, heights: Vector2, segments: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in range(segments + 1):
		var t := float(i) / segments
		points.append(Vector3(x, lerpf(heights.x, heights.y, t), lerpf(start, end, t)))
	return points

static func _build_planks(parent: Node3D, points: PackedVector3Array, width: float, boards: Array) -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Vector3.RIGHT * width * 0.5
	for i in range(points.size() - 1):
		var start := points[i]
		var end := points[i + 1]
		var midpoint := (start + end) * 0.5
		var plank := _box(parent, midpoint + Vector3.DOWN * 0.075, Vector3(width, 0.15, start.distance_to(end) - 0.022), boards[i % boards.size()])
		plank.rotation.x = atan2(start.y - end.y, end.z - start.z)
		_quad(top, start - side, end - side, start + side, end + side)
	_add_collider(parent, top.commit().create_trimesh_shape())

static func _build_boat(root: Node3D, wood: Material, plank: Material, bronze: Material, flame: Material) -> void:
	var boat := _part(root, "Boat", Vector3.ZERO)
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gunwale: Array[Vector3] = []
	var sections := [Vector2(-1.72, 0.12), Vector2(-1.34, 0.60), Vector2(-0.64, 0.81), Vector2(0.62, 0.79), Vector2(1.29, 0.59), Vector2(1.83, 0.06)]
	for section: Vector2 in sections:
		var rim_height := 0.52 + maxf(absf(section.x) - 0.7, 0.0) * 0.20
		gunwale.append(Vector3(section.y, rim_height, section.x))
	for i in range(gunwale.size() - 1):
		var from := gunwale[i]
		var to := gunwale[i + 1]
		var from_bottom := Vector3(from.x * 0.64, -0.27 + absf(from.z) * 0.065, from.z * 0.92)
		var to_bottom := Vector3(to.x * 0.64, -0.27 + absf(to.z) * 0.065, to.z * 0.92)
		for side in [-1.0, 1.0]:
			var mirror := Vector3(side, 1, 1)
			_quad(hull, from * mirror, to * mirror, from_bottom * mirror, to_bottom * mirror)
			_beam(boat, from * mirror, to * mirror, 0.087, bronze)
		_quad(hull, from_bottom, to_bottom, from_bottom * Vector3(-1, 1, 1), to_bottom * Vector3(-1, 1, 1))
	var hull_paint := wood.duplicate() as StandardMaterial3D
	hull_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(boat, hull.commit(), Vector3.ZERO, hull_paint)
	for index in range(-5, 6):
		var z := index * 0.251
		var width := 1.47 - pow(absf(z) / 1.55, 2.8) * 0.48
		_box(boat, Vector3(0.0, BOAT_DECK_HEIGHT - 0.046, z), Vector3(width, 0.09, 0.241), plank)
	_box(boat, Vector3(0, 0.52, -1.02), Vector3(1.33, 0.11, 0.30), wood)
	_box(boat, Vector3(0, 0.52, 1.04), Vector3(1.23, 0.11, 0.30), wood)
	_lamp_post(boat, Vector3(-0.43, 0.54, 1.18), wood, bronze, flame, 0.91)
	_lamp_post(boat, Vector3(0.47, 0.54, -1.20), wood, bronze, flame, 0.66)
	var light := OmniLight3D.new()
	light.light_color = Color("ffd08b")
	light.light_energy = 0.45
	light.omni_range = 2.8
	light.position = Vector3(-0.43, 1.25, 1.18)
	boat.add_child(light)
	var wake := _part(boat, "Wake", Vector3.ZERO)
	var foam := _paint("87bcb4", true)
	for side in [-1.0, 1.0]:
		_beam(wake, Vector3(0.52 * side, 0.021, -1.15), Vector3(1.04 * side, 0.021, -2.32), 0.028, foam)
		_beam(wake, Vector3(1.13 * side, 0.019, -2.48), Vector3(1.48 * side, 0.019, -3.11), 0.024, foam)
	wake.hide()

static func _lamp_post(parent: Node3D, base: Vector3, wood: Material, bronze: Material, flame: Material, height: float) -> void:
	_box(parent, base + Vector3.UP * height * 0.5, Vector3(0.092, height, 0.092), wood)
	var lamp := base + Vector3.UP * (height + 0.055)
	_box(parent, lamp, Vector3(0.23, 0.29, 0.20), flame)
	for offset in [-0.17, 0.17]:
		_box(parent, lamp + Vector3.UP * offset, Vector3(0.28, 0.06, 0.25), bronze)
	for side in [-1.0, 1.0]:
		for front in [-1.0, 1.0]:
			_box(parent, lamp + Vector3(side * 0.106, 0, front * 0.095), Vector3(0.027, 0.34, 0.023), wood)

static func _sign(parent: Node3D, caption: String, position: Vector3, wood: Material, bronze: Material) -> void:
	var root := _part(parent, caption, position)
	_box(root, Vector3.UP * 0.66, Vector3(0.105, 1.32, 0.13), wood)
	var label := CultivationNearbyCaption.new()
	label.text = caption
	label.font = FONT
	label.font_size = 44
	label.pixel_size = 0.0068
	label.outline_size = 10
	label.modulate = Color("ffe1a1")
	label.outline_modulate = Color("564939")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.45
	root.add_child(label)
	_box(root, Vector3.UP * 1.27, Vector3(0.16, 0.15, 0.18), bronze)

static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point in [a, b, c, c, b, d]:
		surface.set_normal(normal)
		surface.add_vertex(point)

static func _add_collider(parent: Node3D, shape: ConcavePolygonShape3D, id := "") -> void:
	shape.backface_collision = true
	var body := StaticBody3D.new()
	if not id.is_empty():
		body.name = id
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)

static func _paint(color: String, luminous := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(color)
	paint.roughness = 0.90
	if luminous:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint

static func _part(parent: Node3D, id: String, position: Vector3) -> Node3D:
	var part := Node3D.new()
	part.name = id
	part.position = position
	parent.add_child(part)
	return part

static func _beam(parent: Node3D, start: Vector3, end: Vector3, width: float, paint: Material) -> void:
	var delta := end - start
	if delta.is_zero_approx():
		return
	var beam := _box(parent, (start + end) * 0.5, Vector3(width, width, delta.length()), paint)
	beam.basis = Basis.looking_at(delta.normalized())

static func _box(parent: Node3D, position: Vector3, extent: Vector3, paint: Material) -> MeshInstance3D:
	return _mesh(parent, Joinery.block(extent), position, paint)

static func _mesh(parent: Node3D, shape: Mesh, position: Vector3, paint: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = paint
	instance.position = position
	parent.add_child(instance)
	return instance
