extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Journey := Data.Journey
const CELL := 0.74
const STEP := 0.34
const SEARCH_MARGIN := 6.0
const MAX_EXPANSIONS := 720
const FLOOR_TOLERANCE := 0.65
const DOCK_APPROACH := 1.42
const UPWARD_STEP := 0.055
const BRIDGE_SPAN := 2
const BANK_LEG_MIN := 20.0
const BANK_SEGMENT := 4.0
const NEIGHBORS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]

static func aim(session, pointer: Vector2) -> Vector3:
	if not session.get_viewport().get_visible_rect().has_point(pointer):
		return Vector3.INF
	var camera: Camera3D = session.camera
	var origin := camera.project_ray_origin(pointer)
	var direction := camera.project_ray_normal(pointer)
	var route := Search.new(session)
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + direction * camera.far, route.floor_ray.collision_mask)
	ray.exclude = route.floor_ray.exclude
	var hit := route.space.intersect_ray(ray)
	if hit.is_empty() or Vector3(hit.normal).y < route.min_floor_normal:
		return Vector3.INF
	var point: Vector3 = hit.position
	var floor_point := route.open_point(Search._flat(point))
	return floor_point if floor_point.is_finite() and absf(floor_point.y - point.y) <= 0.20 else Vector3.INF

static func find(session, from: Vector3, to: Vector3) -> PackedVector3Array:
	if not from.is_finite() or not to.is_finite():
		return PackedVector3Array()
	var route := Search.new(session)
	var start := route.ground(Search._flat(from))
	var goal := route.open_point(Search._flat(to))
	if not start.is_finite() or not goal.is_finite() or Search._flat(start).distance_to(Search._flat(goal)) < 0.12 \
			or absf(start.y - from.y) > FLOOR_TOLERANCE or absf(goal.y - to.y) > FLOOR_TOLERANCE:
		return PackedVector3Array()
	if route.line_is_clear(start, goal):
		return PackedVector3Array([goal])
	return route.find_around(start, goal)

class Search:
	var session
	var space: PhysicsDirectSpaceState3D
	var bounds: Rect2
	var floor_ray: PhysicsRayQueryParameters3D
	var clearance: PhysicsShapeQueryParameters3D
	var min_floor_normal: float
	var in_trial: bool
	var points: Dictionary[Vector2, Vector3] = {}
	var normals: Dictionary[Vector2, Vector3] = {}
	var docks: Dictionary[Vector2, int] = {}

	static func _flat(point: Vector3) -> Vector2:
		return Vector2(point.x, point.z)

	func _init(context, world_only := false) -> void:
		session = context
		in_trial = session.in_trial and not world_only
		var player: CharacterBody3D = session.player
		space = player.get_world_3d().direct_space_state
		min_floor_normal = cos(player.floor_max_angle)
		bounds = Rect2(Vector2.ONE * -Data.MAP_LIMIT, Vector2.ONE * Data.MAP_LIMIT * 2.0).merge(Rect2(Data.Yunling.ORIGIN, Data.Yunling.SPAN)).grow(-0.05)
		if in_trial:
			bounds = Enemy.PLATFORM_BOUNDS
			bounds.position += _flat(Data.TRIAL)
		floor_ray = PhysicsRayQueryParameters3D.new()
		floor_ray.collision_mask = player.collision_mask
		floor_ray.exclude = [player.get_rid()]
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.34
		capsule.height = 1.75
		clearance = PhysicsShapeQueryParameters3D.new()
		clearance.shape = capsule
		clearance.collision_mask = floor_ray.collision_mask
		clearance.exclude = floor_ray.exclude

	func ground(point: Vector2) -> Vector3:
		if not bounds.has_point(point) or (not in_trial and not Data.Yunling.on_ground_chart(point, Data.MAP_LIMIT)):
			return Vector3.INF
		# Limit support checks to the current terrain or arena deck.
		var height: float = Data.TRIAL.y if in_trial else session.landscape.road_height_at(point.x, point.y)
		floor_ray.from = Vector3(point.x, height + FLOOR_TOLERANCE, point.y)
		floor_ray.to = Vector3(point.x, height - FLOOR_TOLERANCE, point.y)
		var hit := space.intersect_ray(floor_ray)
		if hit.is_empty() or Vector3(hit.normal).y < min_floor_normal:
			return Vector3.INF
		var surface: Vector3 = hit.position
		if in_trial and session.frost_mechanics != null and session.frost_mechanics.blocks_walk(surface):
			return Vector3.INF
		if not in_trial and Data.WeaponArts.is_submerged(surface):
			return Vector3.INF
		normals[point] = hit.normal
		var body: Node = hit.collider
		match body.get_parent().name:
			&"NorthDock":
				docks[point] = -1
			&"SouthDock":
				docks[point] = 1
		return surface

	func open_point(point: Vector2) -> Vector3:
		if points.has(point):
			return points[point]
		var surface := ground(point)
		if surface.is_finite():
			_set_clearance(surface)
			if not space.intersect_shape(clearance, 1).is_empty():
				surface = Vector3.INF
		points[point] = surface
		return surface

	func _set_clearance(surface: Vector3, motion := Vector3.ZERO) -> void:
		# The floor ray checks the feet. The raised capsule checks overhead and side clearance.
		clearance.transform.origin = surface + Vector3.UP * 1.035
		clearance.motion = motion

	func line_is_clear(from: Vector3, to: Vector3, shore := 0) -> bool:
		var start := _flat(from)
		var finish := _flat(to)
		var segments := maxi(1, ceili(start.distance_to(finish) / STEP))
		var previous := from
		for step in range(1, segments + 1):
			var point := to if step == segments else open_point(start.lerp(finish, float(step) / segments))
			if not point.is_finite() or (shore != 0 and _shore(point) != shore):
				return false
			var movement := point - previous
			if absf(movement.y) > maxf(_flat(movement).length() * 0.93, 0.19):
				return false
			if movement.y > UPWARD_STEP and not _follows_slope(previous, point, movement):
				return false
			_set_clearance(previous, movement)
			var safe := space.cast_motion(clearance)
			if safe.is_empty() or safe[0] < 0.995:
				return false
			previous = point
		return true

	func _follows_slope(from: Vector3, to: Vector3, movement: Vector3) -> bool:
		# The character walks up slopes without stepping on ledges between surfaces.
		var earlier: Vector3 = normals[_flat(from)]
		var later: Vector3 = normals[_flat(to)]
		var rise := maxf(-_flat(earlier).dot(_flat(movement)) / earlier.y,
			-_flat(later).dot(_flat(movement)) / later.y)
		return movement.y <= rise + UPWARD_STEP

	func find_around(start: Vector3, goal: Vector3) -> PackedVector3Array:
		if not in_trial:
			var dock_route := _via_dock(start, goal)
			if not dock_route.is_empty():
				return dock_route
		return _between_shores(start, goal)

	func _between_shores(start: Vector3, goal: Vector3) -> PackedVector3Array:
		if line_is_clear(start, goal):
			return PackedVector3Array([goal])
		if not in_trial:
			var crossing := _via_bridges(start, goal)
			if not crossing.is_empty():
				return crossing
			var shore := _shore(start)
			if shore == _shore(goal):
				return _find_leg(start, goal, shore)
		return _grid(start, goal)

	func _via_dock(start: Vector3, goal: Vector3) -> PackedVector3Array:
		var start_side := int(docks.get(_flat(start), 0))
		var end_side := int(docks.get(_flat(goal), 0))
		if start_side == end_side:
			return PackedVector3Array()
		var from_bank := _dock_landward(start_side) if start_side != 0 else start
		var to_bank := _dock_landward(end_side) if end_side != 0 else goal
		if not from_bank.is_finite() or not to_bank.is_finite():
			return PackedVector3Array()
		var result := PackedVector3Array()
		if start_side != 0:
			result = _find_leg(start, from_bank)
			if result.is_empty():
				return result
		if _flat(from_bank).distance_squared_to(_flat(to_bank)) > 0.0001:
			var shores := _between_shores(from_bank, to_bank)
			if shores.is_empty():
				return shores
			result.append_array(shores)
		if end_side != 0:
			var arrival := _find_leg(to_bank, goal)
			if arrival.is_empty():
				return arrival
			result.append_array(arrival)
		return result

	func _dock_landward(side: int) -> Vector3:
		return open_point(Journey.landing(side) + Vector2(0.0, DOCK_APPROACH * side))

	func _via_bridges(start: Vector3, goal: Vector3) -> PackedVector3Array:
		var origin := _flat(start)
		var destination := _flat(goal)
		var start_bridge := Journey.bridge_at(origin)
		var goal_bridge := Journey.bridge_at(destination)
		if start_bridge.is_empty() and goal_bridge.is_empty() and _shore(start) == _shore(goal):
			return PackedVector3Array()
		if not start_bridge.is_empty() and start_bridge.id == goal_bridge.get("id", ""):
			var along_deck := _grid(start, goal, 0, _deck_bounds(start_bridge))
			if not along_deck.is_empty():
				return along_deck
		var start_shores := PackedInt32Array([_shore(start)]) if start_bridge.is_empty() else PackedInt32Array([1, -1])
		var goal_shores := PackedInt32Array([_shore(goal)]) if goal_bridge.is_empty() else PackedInt32Array([1, -1])
		var options: Array[Dictionary] = []
		for start_shore in start_shores:
			var departure := origin if start_bridge.is_empty() else Journey.bridge_approach(start_bridge, start_shore)
			for goal_shore in goal_shores:
				var arrival := destination if goal_bridge.is_empty() else Journey.bridge_approach(goal_bridge, goal_shore)
				if start_shore == goal_shore:
					_add_bridge_route(options, PackedVector2Array([origin, departure, arrival, destination]),
						PackedInt32Array([0, start_shore, 0]))
					continue
				for bridge: Dictionary in Journey.BRIDGES:
					var entrance := Journey.bridge_approach(bridge, start_shore)
					var exit := Journey.bridge_approach(bridge, goal_shore)
					_add_bridge_route(options, PackedVector2Array([origin, departure, entrance, exit, arrival, destination]),
						PackedInt32Array([0, start_shore, BRIDGE_SPAN, goal_shore, 0]), bridge)
		options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.minimum < b.minimum)
		var result := PackedVector3Array()
		var shortest := INF
		for option in options:
			if option.minimum >= shortest:
				break
			var route := _resolve_bridge_route(start, goal, option)
			if route.is_empty():
				continue
			var distance := 0.0
			var previous := start
			for point in route:
				distance += previous.distance_to(point)
				previous = point
			if distance < shortest:
				shortest = distance
				result = route
		return result

	func _add_bridge_route(options: Array[Dictionary], anchors: PackedVector2Array, legs: PackedInt32Array,
			bridge := {}) -> void:
		var minimum := 0.0
		for index in legs.size():
			minimum += anchors[index].distance_to(anchors[index + 1])
		options.append({"anchors": anchors, "legs": legs, "minimum": minimum, "bridge": bridge})

	func _resolve_bridge_route(start: Vector3, goal: Vector3, option: Dictionary) -> PackedVector3Array:
		var anchors: PackedVector2Array = option.anchors
		var legs: PackedInt32Array = option.legs
		var points := PackedVector3Array([start])
		for index in range(1, anchors.size() - 1):
			var point := start if anchors[index].is_equal_approx(anchors[0]) else open_point(anchors[index])
			if not point.is_finite():
				return PackedVector3Array()
			points.append(point)
		points.append(goal)
		# Confirm the physical crossing before searching for paths along the banks.
		var crossing := PackedVector3Array()
		for index in legs.size():
			if legs[index] == BRIDGE_SPAN:
				crossing = _find_leg(points[index], points[index + 1], 0, _deck_bounds(option.bridge))
				if crossing.is_empty():
					return crossing
		var path := PackedVector3Array()
		for index in legs.size():
			var from := points[index]
			var to := points[index + 1]
			if _flat(from).is_equal_approx(_flat(to)):
				continue
			if legs[index] == BRIDGE_SPAN:
				path.append_array(crossing)
				continue
			var route := _find_leg(from, to, legs[index])
			if route.is_empty():
				return route
			path.append_array(route)
		return path

	static func _shore(point: Vector3) -> int:
		return Journey.river_side(_flat(point))

	static func _deck_bounds(bridge: Dictionary) -> Rect2:
		var north := Journey.bridge_approach(bridge, -1)
		var south := Journey.bridge_approach(bridge, 1)
		var width: float = bridge.half_width
		return Rect2(north - Vector2(width, 0.01), Vector2(width * 2.0, south.y - north.y + 0.02))

	func _find_leg(start: Vector3, goal: Vector3, shore := 0, corridor := Rect2()) -> PackedVector3Array:
		if line_is_clear(start, goal, shore):
			return PackedVector3Array([goal])
		if shore != 0 and absf(start.x - goal.x) >= BANK_LEG_MIN:
			var bank_path := _follow_bank(start, goal, shore)
			if not bank_path.is_empty():
				return bank_path
		return _grid(start, goal, shore, corridor)

	func _follow_bank(start: Vector3, goal: Vector3, shore: int) -> PackedVector3Array:
		# Long legs need room to follow bends without exhausting the local grid search.
		var origin := _flat(start)
		var destination := _flat(goal)
		var count := ceili(absf(origin.x - destination.x) / BANK_SEGMENT)
		var previous := start
		var route := PackedVector3Array()
		for index in range(1, count + 1):
			var next := goal
			if index < count:
				var sample := origin.lerp(destination, float(index) / count)
				var bank := Journey.dry_bank(Vector2(sample.x, Journey.river_center(sample.x) + shore))
				if (sample.y - bank.y) * shore < 0.0:
					sample.y = bank.y
				next = open_point(sample)
				if not next.is_finite():
					next = open_point(sample + Vector2(0.0, 0.9 * shore))
				if not next.is_finite():
					continue
			if line_is_clear(previous, next, shore):
				route.append(next)
			else:
				var detour := _grid(previous, next, shore)
				if detour.is_empty():
					return detour
				route.append_array(detour)
			previous = next
		return route

	func _grid(start: Vector3, goal: Vector3, shore := 0, corridor := Rect2()) -> PackedVector3Array:
		var start_flat := _flat(start)
		var goal_flat := _flat(goal)
		var search_bounds := Rect2(start_flat, Vector2.ZERO).expand(goal_flat).grow(SEARCH_MARGIN).intersection(bounds)
		if corridor.has_area():
			search_bounds = search_bounds.intersection(corridor)
		var frontier: Array[Dictionary] = []
		var costs: Dictionary[Vector2i, float] = {}
		var visits: Dictionary[Vector2i, bool] = {}
		var parents: Dictionary[Vector2i, Vector2i] = {}
		var origin := Vector2i((start_flat / CELL).round())
		# A valid start can be closer to a solid object than its nearest grid cell.
		if search_bounds.has_point(Vector2(origin) * CELL):
			_open_start(origin, start, goal_flat, frontier, costs, shore)
		for offset in NEIGHBORS:
			var cell := origin + offset
			if search_bounds.has_point(Vector2(cell) * CELL):
				_open_start(cell, start, goal_flat, frontier, costs, shore)
		var expanded := 0
		while not frontier.is_empty() and expanded < MAX_EXPANSIONS:
			var current := _pop(frontier)
			if visits.has(current):
				continue
			visits[current] = true
			expanded += 1
			var point := open_point(Vector2(current) * CELL)
			if _flat(point).distance_squared_to(goal_flat) < 3.0 and line_is_clear(point, goal, shore):
				return _finish(start, goal, current, parents, shore)
			for offset in NEIGHBORS:
				var next := current + offset
				var next_flat := Vector2(next) * CELL
				if visits.has(next) or not search_bounds.has_point(next_flat):
					continue
				var cost := costs[current] + Vector2(offset).length() * CELL
				if cost >= costs.get(next, INF):
					continue
				var support := open_point(next_flat)
				if not support.is_finite() or not line_is_clear(point, support, shore):
					continue
				if offset.x != 0 and offset.y != 0 and not _diagonal_open(current, offset):
					continue
				parents[next] = current
				costs[next] = cost
				_push(frontier, next, cost + next_flat.distance_to(goal_flat) * 1.08)
		return PackedVector3Array()

	func _open_start(cell: Vector2i, start: Vector3, goal: Vector2, frontier: Array[Dictionary],
			costs: Dictionary[Vector2i, float], shore: int) -> void:
		var point := open_point(Vector2(cell) * CELL)
		if point.is_finite() and line_is_clear(start, point, shore):
			var cost := _flat(start).distance_to(_flat(point))
			costs[cell] = cost
			_push(frontier, cell, cost + _flat(point).distance_to(goal) * 1.08)

	func _diagonal_open(cell: Vector2i, offset: Vector2i) -> bool:
		return open_point(Vector2(cell + Vector2i(offset.x, 0)) * CELL).is_finite() \
			and open_point(Vector2(cell + Vector2i(0, offset.y)) * CELL).is_finite()

	func _finish(start: Vector3, goal: Vector3, current: Vector2i, parents: Dictionary[Vector2i, Vector2i],
			shore: int) -> PackedVector3Array:
		var raw := PackedVector3Array([goal, open_point(Vector2(current) * CELL)])
		while parents.has(current):
			current = parents[current]
			raw.append(open_point(Vector2(current) * CELL))
		raw.reverse()
		var result := PackedVector3Array()
		var previous := start
		var index := 0
		while index < raw.size():
			var next := mini(raw.size() - 1, index + 9)
			while next > index and not line_is_clear(previous, raw[next], shore):
				next -= 1
			result.append(raw[next])
			previous = raw[next]
			index = next + 1
		return result

	func _push(frontier: Array[Dictionary], cell: Vector2i, score: float) -> void:
		var entry := {"cell": cell, "score": score}
		var index := frontier.size()
		frontier.append(entry)
		while index > 0:
			var parent := (index - 1) >> 1
			if frontier[parent].score <= score:
				break
			frontier[index] = frontier[parent]
			index = parent
		frontier[index] = entry

	func _pop(frontier: Array[Dictionary]) -> Vector2i:
		var cell: Vector2i = frontier[0].cell
		var last: Dictionary = frontier.pop_back()
		if frontier.is_empty():
			return cell
		var index := 0
		while index * 2 + 1 < frontier.size():
			var child := index * 2 + 1
			if child + 1 < frontier.size() and frontier[child + 1].score < frontier[child].score:
				child += 1
			if frontier[child].score >= last.score:
				break
			frontier[index] = frontier[child]
			index = child
		frontier[index] = last
		return cell
