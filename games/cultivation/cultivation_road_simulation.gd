extends RefCounted

signal wolf_struck(point: Vector3, radius: float, damage: int, source: Enemy)

const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const RoadEvent := preload("res://games/cultivation/cultivation_road_event.gd")

var event := RoadEvent.new()
var rewarded := false
var _wolves: Dictionary[int, Enemy] = {}
var _notice := ""
var _parent: Node3D
var _height_at: Callable

func setup(parent: Node3D, height_at: Callable, already_rewarded: bool) -> void:
	_parent = parent
	_height_at = height_at
	rewarded = already_rewarded
	event.reset(rewarded)

func interact(action: String, player: Vector3) -> bool:
	if not _is_ready() or action.is_empty() or absf(player.y - _ground(player.x, player.z)) > 1.4:
		return false
	if event.action(Vector2(player.x, player.z)) != action:
		return false
	match action:
		"escort":
			event.start(action)
			_notice = "跟紧药车。遇到狼群，先击退它们再过桥。"
		"track":
			event.start(action)
			_add_wolf(RoadEvent.TRACK_WOLF)
			_notice = "沿拖痕去南岸草坡，击退守符妖狼后按 F 收掉引妖符。"
		"dispel":
			if not _wolves.is_empty():
				_notice = "妖狼还在守着引妖符"
				return false
			_complete()
	return true

func tick(delta: float, player: Vector3, hero_level := 1) -> void:
	if not _is_ready() or event.phase not in [RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK]:
		return
	match event.tick(delta, Vector2(player.x, player.z), not _wolves.is_empty()):
		"ambush":
			for point: Vector2 in RoadEvent.AMBUSH_WOLVES:
				_add_wolf(point)
			_notice = "妖狼拦住药车。%d 秒内击退它们。" % RoadEvent.AMBUSH_SECONDS
		"timeout":
			cancel()
			_notice = "药车退回南岸。回到西桥可以再试。"
		"abandon":
			cancel()
			_notice = "已离开药商附近，回到西桥可重新选择。"
		"complete":
			_complete()
	for foe: Enemy in _wolves.values():
		if foe.is_queued_for_deletion():
			continue
		foe.position.y = _ground(foe.position.x, foe.position.z)
		foe.raise_level(hero_level)
		foe.tick(delta, player)
		if not foe.is_queued_for_deletion():
			foe.position.y = _ground(foe.position.x, foe.position.z)

func cancel() -> void:
	event.reset(rewarded)
	_clear_wolves()
	_notice = ""

func wolves() -> Array[Enemy]:
	var result: Array[Enemy] = []
	result.assign(_wolves.values())
	return result

func wolf(id: int) -> Enemy:
	return _wolves.get(id) as Enemy

func owns(foe: Enemy) -> bool:
	return is_instance_valid(foe) and _wolves.get(foe.get_meta("road_wolf_id", 0)) == foe

func hit(foe: Enemy, damage: int) -> void:
	if not owns(foe) or not foe.hit(damage):
		return
	_wolves.erase(foe.get_meta("road_wolf_id"))
	_remove_wolf(foe)
	if _wolves.is_empty():
		_notice = "妖狼已退，跟上药车" if event.phase == RoadEvent.Phase.ESCORT else "妖狼已退，靠近引妖符按 F 收掉"

func take_notice() -> String:
	var line := _notice
	_notice = ""
	return line

func snapshot() -> Dictionary:
	var state := event.snapshot()
	var rows: Array[Dictionary] = []
	for id: int in _wolves:
		var foe := _wolves[id]
		var warnings: Array[Vector3] = []
		for marker in foe._warnings:
			if marker.visible:
				warnings.append(marker.global_position - Vector3.UP * 0.13)
		rows.append({"id": id, "point": foe.position, "center": foe.center, "facing": foe.body.rotation.y,
			"health": foe.health, "max_health": foe._max_health, "level": foe.level, "windup": foe.windup, "warnings": warnings})
	state["wolves"] = rows
	return state

func adopt(state: Dictionary) -> bool:
	if not _is_ready() or rewarded:
		return false
	var phase: Variant = state.get("phase")
	var cart: Variant = state.get("cart")
	var leg: Variant = state.get("leg", 0)
	var seconds: Variant = state.get("time_left")
	var rows: Variant = state.get("wolves", [])
	if phase not in [RoadEvent.Phase.WAITING, RoadEvent.Phase.ESCORT, RoadEvent.Phase.TRACK] \
			or not (cart is Vector2 and cart.is_finite()) or not (leg is int and leg in range(RoadEvent.PATH.size())) \
			or not ((seconds is float or seconds is int) and is_finite(float(seconds))) or not rows is Array:
		return false
	var limit := 2 if phase == RoadEvent.Phase.ESCORT else (1 if phase == RoadEvent.Phase.TRACK else 0)
	if rows.size() > limit:
		return false
	for row in rows:
		if not row is Dictionary or not (row.get("point") is Vector3 and row.point.is_finite()) \
				or not (row.get("center") is Vector3 and row.center.is_finite()) \
				or not (row.get("health") is int and int(row.health) > 0):
			return false
	_clear_wolves()
	event.apply_snapshot({"phase": phase, "cart": cart, "leg": leg,
		"time_left": clampf(float(seconds), 0.0, RoadEvent.AMBUSH_SECONDS)})
	for row in rows:
		_spawn_wolf(row.center, row.point, mini(int(row.health), int(RoadEvent.WOLF_SPEC.health)))
	return true

func _complete() -> void:
	rewarded = true
	event.reset(true)
	_clear_wolves()

func _add_wolf(point: Vector2) -> void:
	var center := Vector3(point.x, _ground(point.x, point.y), point.y)
	_spawn_wolf(center, center, int(RoadEvent.WOLF_SPEC.health))

func _spawn_wolf(center: Vector3, point: Vector3, health: int) -> void:
	var wolf := Enemy.new()
	var id := wolf.get_instance_id()
	wolf.configure_encounter(RoadEvent.WOLF_SPEC, center)
	wolf.position = point
	wolf.set_meta("road_wolf_id", id)
	_parent.add_child(wolf)
	wolf.hit(wolf.health - health)
	wolf.struck.connect(_relay_wolf_strike.bind(wolf))
	_wolves[id] = wolf

func _relay_wolf_strike(point: Vector3, radius: float, damage: int, source: Enemy) -> void:
	wolf_struck.emit(point, radius, damage, source)

func _clear_wolves() -> void:
	for wolf: Enemy in _wolves.values():
		_remove_wolf(wolf)
	_wolves.clear()

static func _remove_wolf(wolf: Enemy) -> void:
	if is_instance_valid(wolf):
		wolf.hide()
		wolf.queue_free()

func _ground(x: float, z: float) -> float:
	return float(_height_at.call(x, z))

func _is_ready() -> bool:
	return is_instance_valid(_parent) and _parent.is_inside_tree() and _height_at.is_valid()
