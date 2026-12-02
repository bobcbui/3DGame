extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Book := preload("res://games/cultivation/cultivation_station_book.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const View := preload("res://games/cultivation/cultivation_station_camp_view.gd")
const SCAN_INTERVAL := 0.24
const VISUAL_RADIUS := 27.0
const FOE_RADIUS := 13.0
const CULL_MARGIN := 3.0
const SIMULATION_RADIUS := 21.6
const RESPAWN_DELAY := 22.0
const RESPAWN_CLEARANCE := 5.0

class Camp:
	var view: Node3D
	var members: Array[Enemy] = [null, null]

var enemies: Array[Enemy] = []
var shared_enemies: Array[Enemy] = []
var _ground: Node3D
var _height_at: Callable
var _order: Book
var _spawn: Callable
var _loaded: Dictionary[String, Camp] = {}
var _dead_until: Dictionary[String, Vector2] = {}
var _patrol_memory: Dictionary[String, Dictionary] = {}
var _shared := false
var _shared_rows: Dictionary[String, Dictionary] = {}
var _shared_cleared: Dictionary = {}
var _player_position := Vector2.INF
var _time := 0.0
var _scan_timer := 0.0

func setup(ground: Node3D, height_at: Callable, order: Book, spawn: Callable) -> void:
	_ground = ground
	_height_at = height_at
	_order = order
	_spawn = spawn

func tick(delta: float, player: Vector2) -> void:
	_player_position = player
	_time += delta
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		refresh(player)

func refresh(player: Vector2) -> void:
	_player_position = player
	_scan_timer = SCAN_INTERVAL
	for id: String in Data.Stations.CAMPS:
		var entry: Dictionary = Data.Stations.CAMPS[id]
		var distance := player.distance_squared_to(entry.point)
		var camp: Camp = _loaded.get(id)
		var view_range := VISUAL_RADIUS + (CULL_MARGIN if camp != null else 0.0)
		if distance > view_range * view_range:
			if camp != null:
				_unload(id, camp)
			continue
		if camp == null:
			var center: Vector2 = entry.point
			var ground := Vector3(center.x, float(_height_at.call(center.x, center.y)), center.y)
			camp = Camp.new()
			var first: Dictionary = entry.enemies[0]
			camp.view = View.build(_ground, ground, entry.title, first.behavior)
			_loaded[id] = camp
		if _shared:
			_update_shared_camp(id, camp, entry, distance)
		else:
			_update_solo_camp(id, camp, entry, distance)

func _update_solo_camp(id: String, camp: Camp, entry: Dictionary, distance: float) -> void:
	var unavailable := 0
	var cooldowns: Vector2 = _dead_until.get(id, Vector2.ZERO)
	for member in Book.CAMP_SIZE:
		var foe := camp.members[member]
		var foe_range := FOE_RADIUS + (CULL_MARGIN if is_instance_valid(foe) else 0.0)
		var waiting := _order.bounty_member_defeated(id, member) or (cooldowns[member] > 0.0 and (
			_time < cooldowns[member] or distance < RESPAWN_CLEARANCE * RESPAWN_CLEARANCE))
		if waiting:
			unavailable += 1
		var within_simulation := is_instance_valid(foe) and foe.patrol_needs_tick() and _within_simulation(foe.position)
		if waiting or (distance > foe_range * foe_range and not within_simulation):
			_unload_member(id, camp, member)
		elif not is_instance_valid(foe):
			foe = _spawn_member(id, member, entry, camp.view.position, false)
			if foe == null:
				continue
			cooldowns[member] = 0.0
			var memory: Dictionary = _patrol_memory.get(id, {})
			if memory.has(member):
				foe.restore_patrol(memory[member])
				memory.erase(member)
				if memory.is_empty():
					_patrol_memory.erase(id)
			camp.members[member] = foe
			enemies.append(foe)
	if cooldowns == Vector2.ZERO:
		_dead_until.erase(id)
	else:
		_dead_until[id] = cooldowns
	View.sync(camp.view, _order.bounty_camp == id, unavailable if unavailable == Book.CAMP_SIZE else 0)

func set_shared(value: bool) -> void:
	if value != _shared:
		clear()
		_shared = value

func apply_shared(rows: Array, cleared: Dictionary) -> void:
	if not _shared:
		return
	_shared_rows.clear()
	_shared_cleared = cleared.duplicate()
	for row: Dictionary in rows:
		var id: String = row.get("camp", "")
		var member: int = row.get("member", -1)
		if not Data.Stations.CAMPS.has(id) or member not in range(Book.CAMP_SIZE) or int(row.get("health", 0)) <= 0:
			continue
		if not _shared_rows.has(id):
			_shared_rows[id] = {}
		_shared_rows[id][member] = row
	for id: String in _loaded:
		var entry: Dictionary = Data.Stations.CAMPS[id]
		_update_shared_camp(id, _loaded[id], entry, _player_position.distance_squared_to(entry.point))

func animate_shared(delta: float) -> void:
	for foe: Enemy in shared_enemies:
		foe.animate_replica(delta)

func _update_shared_camp(id: String, camp: Camp, entry: Dictionary, distance: float) -> void:
	var members: Dictionary = _shared_rows.get(id, {})
	for member in Book.CAMP_SIZE:
		var foe := camp.members[member]
		var first := not is_instance_valid(foe)
		var foe_range := FOE_RADIUS if first else FOE_RADIUS + CULL_MARGIN
		var row: Dictionary = members.get(member, {})
		var within_simulation := bool(row.get("patrol_active", false)) and _within_simulation(row.get("point", Vector3.INF))
		if row.is_empty() or (distance > foe_range * foe_range and not within_simulation):
			_remove_foe(foe)
			camp.members[member] = null
			continue
		var entity: Variant = row.get("target_id", row.get("id", 0))
		if first:
			foe = _spawn_member(id, member, entry, camp.view.position, true)
			camp.members[member] = foe
			shared_enemies.append(foe)
		var changed: bool = first or foe.get_meta("shared_id", 0) != entity
		foe.set_meta("shared_id", entity)
		foe.set_meta("pursuit_key", row.get("target_id", 0))
		foe.apply_replica(row, changed)
	var cleared := int(_shared_cleared.get(id, 0)) == Book.ALL_MEMBERS
	View.sync(camp.view, _order.bounty_camp == id, Book.CAMP_SIZE if cleared else 0)

func _within_simulation(point: Vector3) -> bool:
	return _player_position.distance_squared_to(Vector2(point.x, point.z)) <= SIMULATION_RADIUS * SIMULATION_RADIUS

static func spawn_surface(point: Vector3, center: Vector3, surface: Callable) -> Vector3:
	var home: Vector3 = surface.call(Vector2(point.x, point.z))
	return home if home.is_finite() else surface.call(Vector2(center.x, center.z))

func _spawn_member(id: String, member: int, entry: Dictionary, ground: Vector3, replica: bool) -> Enemy:
	var spec: Dictionary = entry.enemies[member].duplicate()
	spec["encounter"] = "station"
	spec["station_camp"] = id
	spec["station_member"] = member
	spec["appearance_seed"] = "%s_%d" % [id, member]
	if replica:
		return _spawn.call(spec, ground, true)
	return _spawn.call(spec, ground)

func start_order(player: Vector2) -> void:
	if not _shared:
		_dead_until.erase(_order.bounty_camp)
	refresh(player)

func defeat(foe: Enemy) -> void:
	if foe not in enemies:
		return
	var id := foe.station_camp
	var member := foe.station_member
	var cooldowns: Vector2 = _dead_until.get(id, Vector2.ZERO)
	cooldowns[member] = _time + RESPAWN_DELAY
	_dead_until[id] = cooldowns
	var camp: Camp = _loaded[id]
	camp.members[member] = null
	_remove_foe(foe)

func clear() -> void:
	for id: String in _loaded.keys():
		_unload(id, _loaded[id])
	_shared_rows.clear()
	_shared_cleared.clear()
	_scan_timer = 0.0

func _unload(id: String, camp: Camp) -> void:
	for member in camp.members.size():
		_unload_member(id, camp, member)
	camp.view.hide()
	camp.view.queue_free()
	_loaded.erase(id)

func _unload_member(id: String, camp: Camp, member: int) -> void:
	var foe := camp.members[member]
	if not _shared and is_instance_valid(foe):
		var memory := foe.patrol_memory()
		if not memory.is_empty():
			if not _patrol_memory.has(id):
				_patrol_memory[id] = {}
			_patrol_memory[id][member] = memory
	_remove_foe(foe)
	camp.members[member] = null

func _remove_foe(foe: Enemy) -> void:
	if is_instance_valid(foe):
		enemies.erase(foe)
		shared_enemies.erase(foe)
		foe.hide()
		foe.queue_free()
