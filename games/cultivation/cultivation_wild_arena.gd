extends SubViewport

signal credit(peer_id: int, camp: String, member: int, killed: bool)
signal road_reward(peer_id: int)
signal jump_landed(peer_id: int, point: Vector3, revision: int, scope: int)
signal dash_landed(peer_id: int, point: Vector3, revision: int, scope: int)

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Coop := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Patrols := preload("res://games/cultivation/cultivation_station_patrols.gd")
const Road := preload("res://games/cultivation/cultivation_road_simulation.gd")
const ASSIST_SECONDS := 12.0
const ASSIST_RADIUS := 11.7
const EFFECT_SECONDS := 0.4

class Hunter extends Coop.Fighter:
	var in_world := false
	var swimming := false
	var practice_suspended := false
	var ground_scope := 0
	var dash_scope := 0
	var dash_surface: Callable
	var jump_scope := 0
	var road := Road.new()

	func _start_directional_dash(direction: Vector3, duration: float, speed: float) -> bool:
		if not super._start_directional_dash(direction, duration, speed):
			return false
		dash_scope = ground_scope
		dash_surface = Callable()
		return true

	func interrupt_dash() -> void:
		super.interrupt_dash()
		dash_surface = Callable()

	func scoped_combat_pose() -> Dictionary:
		var pose := combat_pose_snapshot()
		pose["combat_pose_scope"] = ground_scope
		pose.merge(protection_snapshot())
		return pose

class Patrol extends RefCounted:
	var id: String
	var target_id := ""
	var camp: String
	var index: int
	var spec: Dictionary
	var center: Vector2
	var memory: Dictionary = {}
	var foe: Enemy
	var target := 0
	var respawn_at := 0.0
	var contributors: Dictionary[int, float] = {}

var actors: Dictionary[int, Hunter] = {}
var landscape: Node3D
var _height_at: Callable
var _water_depth_at: Callable
var _jump_surface_factory: Callable
var _spell_sweep_factory: Callable
var _patrol_surface: Callable
var _patrols: Dictionary[String, Patrol] = {}
var _loaded: Dictionary[String, Patrol] = {}
var _targets: Dictionary[String, Patrol] = {}
var _clock := 0.0
var _scan_left := 0.0
var _effect_id := 0
var _effects: Array[Dictionary] = []

func _init() -> void:
	own_world_3d = true
	size = Vector2i(2, 2)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	handle_input_locally = false

func _ready() -> void:
	landscape = Node3D.new()
	landscape.name = "WildSimulation"
	add_child(landscape)
	for actor: Hunter in actors.values():
		actor.road.setup(landscape, _ground, actor.road.rewarded)

func setup(height_at: Callable, jump_surface_factory := Callable(), patrol_surface := Callable(),
		spell_sweep_factory := Callable(), water_depth_at := Callable()) -> void:
	_height_at = height_at
	_water_depth_at = water_depth_at
	_jump_surface_factory = jump_surface_factory
	_spell_sweep_factory = spell_sweep_factory
	_patrol_surface = patrol_surface if patrol_surface.is_valid() else _jump_surface
	_scan_left = 0.0

func sync_actor(id: int, pose: Dictionary, build := {}) -> void:
	if id <= 0:
		return
	var actor := actors.get(id) as Hunter
	if actor != null and actor.practice_suspended:
		return
	if pose.get("world", false) != true:
		if actor != null and actor.in_world:
			actor.in_world = false
			_clear_actions(actor)
			_scan_left = 0.0
		return
	var point: Variant = pose.get("point")
	var facing: Variant = pose.get("facing")
	if not (point is Vector3 and point.is_finite()) or not _finite_number(facing):
		return
	var scope := int(pose.get("jump", actor.ground_scope if actor != null else 0))
	if actor != null:
		if scope < actor.ground_scope:
			return
		if scope > actor.ground_scope:
			actor.clear_combat_pose()
			actor.clear_protection()
		if actor.directional_dash_active():
			if scope == actor.dash_scope:
				return
			actor.interrupt_dash()
	if actor != null and pose.get("retreat_revision", 0) != actor.retreat_revision:
		return
	if actor != null and actor.jump_left > 0.0:
		if int(pose.get("jump", actor.jump_scope)) == actor.jump_scope:
			return
		actor.cancel_jump()
	if actor == null:
		if build.is_empty():
			return
		actor = Hunter.new()
		actor.arena = self
		actor.id = id
		actor.spells.trace_cast.connect(_record_trace)
		actor.spells.projectile_cast.connect(_record_trace)
		actor.load_build(build)
		actor.road.setup(landscape, _ground, build.get("road_rewarded", false) == true)
		actor.road.wolf_struck.connect(_road_wolf_struck.bind(id))
		actors[id] = actor
	if not actor.in_world:
		_scan_left = 0.0
	elif _flat_distance_squared(actor.position, point) > Patrols.CULL_MARGIN * Patrols.CULL_MARGIN:
		_scan_left = 0.0
	actor.in_world = true
	actor.ground_scope = scope
	actor.position = point
	var shallow := Data.Journey.SHALLOW_LIMIT - (0.16 if actor.swimming else 0.0)
	actor.swimming = _water_depth_at.is_valid() and float(_water_depth_at.call(point)) > shallow
	actor.airborne = not actor.swimming and _height_at.is_valid() and point.y - _ground(point.x, point.z) > Data.WeaponArts.AIRBORNE_CLEARANCE
	actor.facing = wrapf(float(facing), -PI, PI)
	actor.rotation.y = actor.facing

func practice_suspended(id: int) -> bool:
	var actor := actors.get(id) as Hunter
	return actor != null and actor.practice_suspended

func suspend_practice(id: int) -> Dictionary:
	var actor := _living(id)
	if actor == null or actor.swimming or actor.airborne or actor.jump_left > 0.0 or actor.dash_left > 0.0 or actor.dodged_this_step:
		return {}
	if _scan_left <= 0.0 and is_instance_valid(landscape) and _height_at.is_valid():
		_refresh(_available_actors())
	if _weapon_preparation_locked(actor):
		return {}
	var row := _actor_row(actor)
	actor.practice_suspended = true
	actor.in_world = false
	_scan_left = 0.0
	return {"point": actor.position, "facing": actor.facing, "scope": actor.ground_scope,
		"actor": row}

func resume_practice(id: int, point: Vector3, facing: float, scope: int) -> Dictionary:
	var actor := actors.get(id) as Hunter
	if actor == null or not actor.practice_suspended or scope <= actor.ground_scope \
			or not point.is_finite() or not is_finite(facing):
		return {}
	actor.position = point
	actor.facing = wrapf(facing, -PI, PI)
	actor.rotation.y = actor.facing
	actor.ground_scope = scope
	actor.clear_combat_pose()
	_restore_practice_presence(actor)
	return _actor_row(actor)

func abort_practice_suspension(id: int) -> void:
	var actor := actors.get(id) as Hunter
	if actor != null and actor.practice_suspended:
		_restore_practice_presence(actor)

func _restore_practice_presence(actor: Hunter) -> void:
	actor.practice_suspended = false
	actor.in_world = true
	_scan_left = 0.0

func part(id: int) -> void:
	var actor := actors.get(id) as Hunter
	if actor == null:
		return
	_clear_actions(actor)
	actor.road.cancel()
	actors.erase(id)
	for patrol: Patrol in _patrols.values():
		patrol.contributors.erase(id)
	_scan_left = 0.0

func update_loadout(id: int, build: Dictionary) -> bool:
	var actor := _living(id)
	if actor == null:
		return false
	if _scan_left <= 0.0 and is_instance_valid(landscape) and _height_at.is_valid():
		_refresh(_available_actors())
	return actor.apply_loadout(build, _weapon_preparation_locked(actor))

func can_refund_proficiency(id: int) -> bool:
	var actor := _living(id)
	if actor == null or actor.recovery_left > 0.0:
		return false
	if _scan_left <= 0.0 and is_instance_valid(landscape) and _height_at.is_valid():
		_refresh(_available_actors())
	return not _weapon_preparation_locked(actor)

func switch_prepared_weapon(id: int, loadout: Dictionary) -> bool:
	var actor := _living(id)
	return actor != null and actor.switch_prepared_weapon(loadout)

func loadout_snapshot(id: int) -> Dictionary:
	var actor := actors.get(id) as Hunter
	return actor.loadout_snapshot() if actor != null else {}

func jump(id: int, target: Vector3, scope: int) -> bool:
	var actor := _living(id)
	if actor == null or actor.swimming or not _height_at.is_valid() or scope < 0 or not actor.can_jump(target):
		return false
	var surface: Callable = _jump_surface_factory.call() if _jump_surface_factory.is_valid() else _jump_surface
	if not actor.begin_jump(target, surface):
		return false
	actor.jump_scope = scope
	return true

func ferry_boarding_allowed(id: int) -> bool:
	var actor := actors.get(id) as Hunter
	return actor == null or (actor.health > 0.0 and not actor.practice_suspended \
		and not actor.swimming and actor.jump_left <= 0.0 and actor.dash_left <= 0.0 and not actor.dodged_this_step \
		and actor.recovery_left <= 0.0 and actor.combat_left <= 0.0)

func _weapon_preparation_locked(actor: Hunter) -> bool:
	if actor.combat_left > 0.0:
		return true
	var reach := Data.WeaponArts.ENGAGEMENT_RADIUS
	for foe: Enemy in combat_enemies(actor.id):
		if foe.health > 0 and (foe.encounter != "station" or foe.patrol_engaged) \
				and _flat_distance_squared(actor.position, foe.position) <= reach * reach:
			return true
	return false

func use_medicine(id: int, medicine: String) -> bool:
	var actor := _living(id)
	return actor != null and actor.use_medicine(medicine)

func restock_medicine(id: int, medicine: String) -> void:
	var actor := _living(id)
	if actor != null:
		actor.restock_medicine(medicine)

func road_action(peer_id: int, action: String) -> bool:
	var actor := _living(peer_id)
	if actor == null or not _height_at.is_valid():
		return false
	var completed := actor.road.rewarded
	var accepted := actor.road.interact(action, actor.position)
	_finish_road_step(actor, completed)
	return accepted

func cancel_road(peer_id: int) -> void:
	var actor := actors.get(peer_id) as Hunter
	if actor != null and not actor.practice_suspended:
		actor.road.cancel()
		actor.notice = ""

func adopt_local_road(peer_id: int, state: Dictionary) -> bool:
	var actor := _living(peer_id)
	return actor != null and _height_at.is_valid() and actor.road.adopt(state)

func _finish_road_step(actor: Hunter, previously_rewarded: bool) -> void:
	actor.notify(actor.road.take_notice())
	if not previously_rewarded and actor.road.rewarded:
		road_reward.emit(actor.id)

func attack(id: int, slot: int, aim := Vector3.INF) -> bool:
	var actor := _fighter_for_attack(id)
	if actor == null:
		return false
	if slot == -1:
		return actor.basic_attack()
	return actor.cast_slot(slot, aim)

func cast_bound(id: int, slot: int, aim: Vector3, weapon: String, art: String) -> bool:
	var actor := _fighter_for_attack(id)
	return actor != null and actor.cast_bound(slot, aim, weapon, art)

func _fighter_for_attack(id: int) -> Hunter:
	var actor := _living(id)
	if actor == null or actor.swimming or not is_instance_valid(landscape) or not _height_at.is_valid():
		return null
	if _scan_left <= 0.0:
		_refresh(_available_actors())
	return actor

func attack_selected(id: int, foe_id: Variant) -> bool:
	var actor := _living(id)
	if actor == null or actor.swimming or not is_instance_valid(landscape) or not _height_at.is_valid():
		return false
	var foe: Enemy
	if foe_id is int and foe_id > 0:
		foe = actor.road.wolf(foe_id)
	elif foe_id is String and foe_id.length() <= 96:
		var patrol := _targets.get(foe_id) as Patrol
		if patrol != null:
			foe = patrol.foe
	return not Data.Sect.contains(actor.position) and actor.basic_attack_selected(foe)

func tick(delta: float) -> void:
	if delta <= 0.0 or not is_finite(delta) or not is_instance_valid(landscape) or not _height_at.is_valid():
		return
	var remaining := delta
	while remaining > 0.000001:
		var step := minf(remaining, 0.05)
		_tick_step(step)
		remaining -= step

func _tick_step(delta: float) -> void:
	_clock += delta
	while not _effects.is_empty() and float(_effects[0].until) <= _clock:
		_effects.pop_front()
	var participants := _available_actors()
	_scan_left -= delta
	if _scan_left <= 0.0:
		_refresh(participants)
	for actor in participants:
		if actor.health <= 0.0:
			continue
		actor.tick_resources(delta)
		actor.spells.tick_protection(actor, delta)
		if actor.directional_dash_active():
			if not actor.dash_surface.is_valid():
				actor.dash_surface = _jump_surface_factory.call() if _jump_surface_factory.is_valid() else _jump_surface
			if actor.advance_directional_dash(delta, actor.dash_surface):
				actor.dash_surface = Callable()
				dash_landed.emit(actor.id, actor.position, actor.dash_finished_revision, actor.dash_scope)
		else:
			if actor.dash_surface.is_valid():
				actor.dash_surface = Callable()
			actor.dodged_this_step = actor.dash_left > 0.0
			actor.dash_left = maxf(0.0, actor.dash_left - delta)
		if actor.advance_jump(delta):
			jump_landed.emit(actor.id, actor.position, actor.jump_landing_revision, actor.jump_scope)
	for actor in participants:
		if _living(actor.id) != actor:
			continue
		var completed := actor.road.rewarded
		actor.road.tick(delta, actor.position, actor.cultivation_rank + 1)
		_finish_road_step(actor, completed)
	for patrol: Patrol in _loaded.values():
		if not is_instance_valid(patrol.foe) or patrol.foe.is_queued_for_deletion():
			continue
		var foe := patrol.foe
		var nearest := _nearest_target(foe, participants)
		patrol.target = nearest.id if nearest != null else 0
		if nearest != null:
			foe.raise_level(nearest.cultivation_rank + 1)
			foe.tick(delta, nearest.position)
		elif foe.patrol_needs_tick():
			foe.tick(delta, Vector3.INF)
	for actor in participants:
		if _living(actor.id) == actor:
			actor.spells.tick_effects(actor, delta)

func _refresh(participants: Array[Hunter]) -> void:
	_scan_left = Patrols.SCAN_INTERVAL
	if participants.is_empty():
		for patrol: Patrol in _loaded.values():
			_unload(patrol)
		return
	for camp: String in Data.Stations.CAMPS:
		var entry: Dictionary = Data.Stations.CAMPS[camp]
		var point: Vector2 = entry.point
		var nearest := INF
		for actor in participants:
			nearest = minf(nearest, point.distance_squared_to(Vector2(actor.position.x, actor.position.z)))
		for index in entry.enemies.size():
			var key := _member_id(camp, index)
			var patrol := _patrols.get(key) as Patrol
			var loaded := patrol != null and is_instance_valid(patrol.foe)
			var reach := Patrols.FOE_RADIUS + (Patrols.CULL_MARGIN if loaded else 0.0)
			if nearest > reach * reach:
				if loaded:
					var foe := patrol.foe
					if not foe.patrol_needs_tick() or _nearest_target(foe, participants) == null:
						_unload(patrol)
				continue
			if patrol == null:
				patrol = _create_patrol(camp, index, entry, point)
			if patrol.respawn_at > 0.0:
				if _clock < patrol.respawn_at or nearest < Patrols.RESPAWN_CLEARANCE * Patrols.RESPAWN_CLEARANCE:
					continue
				patrol.respawn_at = 0.0
				patrol.memory = {}
			if not loaded:
				_spawn(patrol)

func _create_patrol(camp: String, index: int, entry: Dictionary, point: Vector2) -> Patrol:
	var patrol := Patrol.new()
	patrol.id = _member_id(camp, index)
	patrol.camp = camp
	patrol.index = index
	patrol.center = point
	patrol.spec = entry.enemies[index].duplicate(true)
	patrol.spec["encounter"] = "station"
	patrol.spec["station_camp"] = camp
	patrol.spec["station_member"] = index
	patrol.spec["appearance_seed"] = "%s_%d" % [camp, index]
	_patrols[patrol.id] = patrol
	return patrol

func _spawn(patrol: Patrol) -> void:
	var point := patrol.center
	var center := Vector3(point.x, _ground(point.x, point.y), point.y)
	var offset: Vector3 = patrol.spec.offset
	var foot := Patrols.spawn_surface(center + offset, center, _patrol_surface)
	if not foot.is_finite():
		return
	var foe := Enemy.new()
	foe.configure_encounter(patrol.spec, center)
	foe.position = foot
	foe.setup_patrol_surface(_patrol_surface)
	foe.set_meta("wild_member", patrol.id)
	landscape.add_child(foe)
	foe.restore_patrol(patrol.memory)
	foe.hazards_struck.connect(_enemy_hazards.bind(foe))
	patrol.foe = foe
	_loaded[patrol.id] = patrol
	if patrol.target_id.is_empty():
		patrol.target_id = "%s@%d" % [patrol.id, foe.get_instance_id()]
	_targets[patrol.target_id] = patrol

func _unload(patrol: Patrol) -> void:
	var foe := patrol.foe
	if is_instance_valid(foe):
		patrol.memory = foe.patrol_memory()
		foe.hide()
		foe.queue_free()
	patrol.foe = null
	patrol.target = 0
	_loaded.erase(patrol.id)
	_targets.erase(patrol.target_id)

static func _nearest_target(foe: Enemy, participants: Array[Hunter]) -> Hunter:
	var chosen: Hunter
	var best := Patrols.SIMULATION_RADIUS * Patrols.SIMULATION_RADIUS
	for actor in participants:
		if not actor.in_world or actor.health <= 0.0 or Data.Sect.contains(actor.position):
			continue
		var distance := _flat_distance_squared(actor.position, foe.position)
		if distance > best:
			continue
		if chosen == null or distance < best or actor.id < chosen.id:
			chosen = actor
			best = distance
	return chosen

func combat_enemies(peer_id := 0) -> Array[Enemy]:
	var result: Array[Enemy] = []
	var viewer := _living(peer_id)
	if viewer != null and Data.Sect.contains(viewer.position):
		return result
	for patrol: Patrol in _loaded.values():
		if is_instance_valid(patrol.foe) and not patrol.foe.is_queued_for_deletion():
			result.append(patrol.foe)
	var actor := _living(peer_id)
	if actor != null:
		result.append_array(actor.road.wolves())
	return result

func hit_enemy(foe: Enemy, damage: int, peer_id: int) -> void:
	var attacker := _living(peer_id)
	if damage <= 0 or attacker == null or not is_instance_valid(foe) or Data.Sect.contains(attacker.position):
		return
	if foe.encounter == "road":
		if foe.health <= 0 or not attacker.road.owns(foe):
			return
		attacker.defer_recovery()
		var previous_health := foe.health
		var point := foe.position
		attacker.road.hit(foe, damage)
		if foe.health < previous_health:
			_record_effect({"point": point, "feedback": "enemy_damage", "amount": previous_health - foe.health, "visible_to": peer_id})
		attacker.notify(attacker.road.take_notice())
		return
	var patrol := _loaded.get(foe.get_meta("wild_member", "")) as Patrol
	if patrol == null or patrol.foe != foe or foe.health <= 0:
		return
	attacker.defer_recovery()
	patrol.contributors[peer_id] = _clock
	var previous_health := foe.health
	var defeated := foe.hit(damage)
	attacker._combat_feedback("enemy_damage", foe.position, previous_health - foe.health)
	if not defeated:
		return
	var defeated_at := foe.position
	record_sound(defeated_at, "foe")
	var assistants: Array[int] = []
	for id in patrol.contributors:
		if id == peer_id or _clock - patrol.contributors[id] >= ASSIST_SECONDS:
			continue
		var actor := _living(id)
		if actor != null and _flat_distance_squared(actor.position, defeated_at) < ASSIST_RADIUS * ASSIST_RADIUS:
			assistants.append(id)
	patrol.contributors.clear()
	patrol.respawn_at = _clock + Patrols.RESPAWN_DELAY
	_unload(patrol)
	patrol.target_id = ""
	credit.emit(peer_id, patrol.camp, patrol.index, true)
	for id in assistants:
		credit.emit(id, patrol.camp, patrol.index, false)

func _road_wolf_struck(point: Vector3, radius: float, damage: int, source: Enemy, owner: int) -> void:
	var actor := _living(owner)
	if actor != null and actor.road.owns(source) and absf(actor.position.y - point.y) <= 0.80 \
			and _flat_distance_squared(actor.position, point) <= radius * radius:
		_damage(actor, damage, source)

func _enemy_hazards(zones: Array[Dictionary], damage: int, source: Enemy) -> void:
	var patrol := _loaded.get(source.get_meta("wild_member", "")) as Patrol
	if patrol == null or patrol.foe != source or source.is_queued_for_deletion():
		return
	var actor := _living(patrol.target)
	if actor != null and source.hits_hazards(zones, actor.position):
		_damage(actor, damage, source)

func _damage(actor: Hunter, amount: int, source: Enemy) -> void:
	if not actor.in_world or actor.health <= 0.0 or amount <= 0 or Data.Sect.contains(actor.position):
		return
	actor.defer_recovery()
	if actor.dodged_this_step or actor.dash_left > 0.0:
		return
	if is_instance_valid(source):
		amount = Data.Frontier.hit_damage(amount, source.level, actor.cultivation_rank + 1)
	var blocked := actor.apply_incoming_damage(amount)
	if actor.health <= 0.0:
		_clear_actions(actor)
		actor.recovery_left = 0.0
		actor.road.cancel()
		_scan_left = 0.0
		return
	actor.check_lotus()
	if blocked > 0.0 and is_instance_valid(source):
		var counter := actor.spells.take_counter()
		if counter > 0:
			record_impact(source.position, 0.82, Color("ffe3af"))
			hit_enemy(source, counter, actor.id)
	actor.trigger_reactions()

func snapshot(id: int, viewer_point := Vector3.INF) -> Dictionary:
	var packet := {"actor": {}, "enemies": [], "effects": [], "cleared": {}, "road": {}, "fields": [], "combat_poses": {}}
	var actor := actors.get(id) as Hunter
	var focus := viewer_point
	if actor != null and actor.in_world:
		if not focus.is_finite():
			focus = actor.position
		packet.actor = _actor_row(actor)
		packet.road = actor.road.snapshot()
	if not focus.is_finite():
		return packet
	for patrol: Patrol in _loaded.values():
		if is_instance_valid(patrol.foe) and _flat_distance_squared(focus, patrol.foe.position) <= Patrols.VISUAL_RADIUS * Patrols.VISUAL_RADIUS:
			packet.enemies.append(_enemy_row(patrol))
	var point := Vector2(focus.x, focus.z)
	for patrol: Patrol in _patrols.values():
		if patrol.respawn_at > 0.0 and point.distance_squared_to(patrol.center) <= Patrols.VISUAL_RADIUS * Patrols.VISUAL_RADIUS:
			packet.cleared[patrol.camp] = int(packet.cleared.get(patrol.camp, 0)) | (1 << patrol.index)
	for effect in _effects:
		if effect.get("visible_to", id) == id and _flat_distance_squared(focus, effect.point) <= Patrols.VISUAL_RADIUS * Patrols.VISUAL_RADIUS:
			packet.effects.append(effect.duplicate())
	for member: Hunter in actors.values():
		if member.in_world and member.health > 0.0:
			if member.id != id:
				packet.combat_poses[member.id] = member.scoped_combat_pose()
			for field: Dictionary in member.spells.field_snapshot():
				if _flat_distance_squared(focus, field.point) <= Patrols.VISUAL_RADIUS * Patrols.VISUAL_RADIUS:
					field["owner"] = member.id
					packet.fields.append(field)
	return packet

func _actor_row(actor: Hunter) -> Dictionary:
	var row := {"id": actor.id, "point": actor.position, "facing": actor.facing, "health": actor.health,
		"max_health": actor.health_cap, "qi": actor.qi, "cooldowns": actor.cooldowns.duplicate(),
		"basic_cooldown": actor.basic_cooldown, "medicine_cooldown": actor.medicine_cooldown,
		"notice": actor.notice, "recovery_left": actor.recovery_left,
		"notice_id": actor.notice_id, "dash_scope": actor.dash_scope, "jump_scope": actor.jump_scope}
	row.merge(actor.preparation_snapshot(_weapon_preparation_locked(actor)))
	row.merge(actor.jump_snapshot())
	row.merge(actor.dash_snapshot())
	row.merge(actor.scoped_combat_pose())
	return row

func spell_surface(point: Vector2) -> Vector3:
	var safe := Data.Yunling.clamp_ground(point, Data.MAP_LIMIT)
	return Vector3(safe.x, _ground(safe.x, safe.y), safe.y)

func spell_pull(foe: Enemy, toward: Vector3, distance: float) -> Vector3:
	var result := Data.WeaponArts.pull_toward(foe.position, toward, distance, _pull_surface, _spell_sweep())
	return foe.position if Data.Sect.contains(result) else result

func spell_displace(from: Vector3, direction: Vector2, distance: float) -> Vector3:
	var toward := from + Vector3(direction.x, 0.0, direction.y) * distance
	var landing := Data.WeaponArts.pull_toward(from, toward, distance, _pull_surface, _spell_sweep())
	return landing + Vector3.UP * 0.10

func _spell_sweep() -> Callable:
	if _spell_sweep_factory.is_valid():
		return _spell_sweep_factory.call()
	return Data.WeaponArts.displacement_sweep(landscape.get_world_3d().direct_space_state)

func _pull_surface(point: Vector2) -> Vector3:
	var surface := spell_surface(point)
	return Vector3.INF if Data.WeaponArts.is_submerged(surface) else surface

func _jump_surface(point: Vector2) -> Vector3:
	if not Data.Yunling.on_ground_chart(point, Data.MAP_LIMIT - 0.05):
		return Vector3.INF
	return _pull_surface(point)

func _enemy_row(patrol: Patrol) -> Dictionary:
	var foe := patrol.foe
	var warnings: Array[Vector3] = []
	for marker in foe._warnings:
		if marker.visible:
			warnings.append(marker.global_position - Vector3.UP * 0.13)
	return {"id": patrol.id, "target_id": patrol.target_id, "camp": patrol.camp, "member": patrol.index,
		"point": foe.position, "facing": foe.body.rotation.y, "health": foe.health, "max_health": foe._max_health, "level": foe.level,
		"target": patrol.target, "windup": foe.windup, "patrol_engaged": foe.patrol_engaged,
		"patrol_active": foe.patrol_needs_tick(),
		"hazards": foe._active_hazards.duplicate(true), "warnings": warnings}

func record_impact(point: Vector3, radius: float, tint: Color) -> void:
	_record_effect({"point": point, "radius": radius, "tint": tint})

func record_sound(point: Vector3, cue: String, is_art := false) -> void:
	_record_effect({"point": point, "sound": cue, "sound_is_art": is_art})

func _record_trace(start: Vector3, finish: Vector3, width: float, tint: Color, style := "", weapon_id := "", caster := 0) -> void:
	var effect := {"trace": true, "point": start, "finish": finish, "width": width, "tint": tint}
	if not style.is_empty():
		effect.projectile = style
	if not weapon_id.is_empty():
		effect.weapon_id = weapon_id
		effect.caster = caster
	_record_effect(effect)

func _record_effect(effect: Dictionary) -> void:
	_effect_id += 1
	effect["id"] = _effect_id
	effect["until"] = _clock + EFFECT_SECONDS
	_effects.append(effect)
	if _effects.size() > 30:
		_effects.pop_front()

func _available_actors() -> Array[Hunter]:
	var participants: Array[Hunter] = []
	for actor: Hunter in actors.values():
		if actor.in_world and actor.health > 0.0:
			participants.append(actor)
	return participants

func _living(id: int) -> Hunter:
	var actor := actors.get(id) as Hunter
	return actor if actor != null and actor.in_world and actor.health > 0.0 else null

func _ground(x: float, z: float) -> float:
	var height: Variant = _height_at.call(x, z)
	return float(height) if _finite_number(height) else 0.0

static func _clear_actions(actor: Hunter) -> void:
	actor.cancel_jump()
	actor.spells.clear()
	actor.clear_protection()
	actor.interrupt_dash()
	actor.clear_combat_pose()

static func _member_id(camp: String, index: int) -> String:
	return "%s:%d" % [camp, index]

static func _flat_distance_squared(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()

static func _finite_number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
