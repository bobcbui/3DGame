extends Node

signal frame_changed(snapshot: Dictionary)
signal camp_credit(camp: String, member: int, killed: bool)
signal road_completed
signal preparation_rejected(prepared: Array, held: String)
signal sale_preparation_resolved(weapon: String, accepted: bool)
signal weapon_switch_resolved(request: int, accepted: bool)
signal jump_resolved(accepted: bool)
signal practice_entered(anchor: Dictionary)
signal practice_exited(anchor: Dictionary)
signal practice_denied(message: String)

const Party := preload("res://games/cultivation/cultivation_party.gd")
const Arena := preload("res://games/cultivation/cultivation_wild_arena.gd")
const Frames := preload("res://games/cultivation/cultivation_room_frames.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const UPDATE_INTERVAL := 1.0 / 24.0

var attached := false
var practice_active := false
var practice_pending: bool:
	get: return _pending_practice > 0 or _applying_practice
var jump_pending: bool:
	get: return _pending_jump > 0
var local_tag := 0
var frame: Dictionary = {}
var _party: Party
var _arena: Arena
var _height_at: Callable
var _water_depth_at: Callable
var _jump_surface_factory: Callable
var _spell_sweep_factory: Callable
var _on_ground: Callable
var _may_fight: Callable
var _read_build: Callable
var _read_local_protection: Callable
var _patrol_surface: Callable
var _in_coop: Callable
var _members: Dictionary[int, Dictionary] = {}
var _reader := Frames.new()
var _seen_frame := 0
var _sequence := 0
var _elapsed := 0.0
var _loadout: Dictionary = {}
var _loadout_revision := 0
var _sale_ticket := 0
var _sale_weapon := ""
var _switch_ticket := 0
var _pending_switch := 0
var _confirmed_preparation: Dictionary = {}
var _jump_ticket := 0
var _pending_jump := 0
var _jump_requests: Dictionary[int, Dictionary] = {}
var _practice_ticket := 0
var _pending_practice := 0
var _applying_practice := false
var _road_stamp := 0
var _road_rewards: Dictionary[int, bool] = {}
var _road_receipt_seen := false

func setup(party: Party, height_at: Callable, on_ground: Callable, may_fight: Callable, read_build: Callable,
		jump_surface_factory := Callable(), local_protection := Callable(), patrol_surface := Callable(),
		in_coop := Callable(), spell_sweep_factory := Callable(), water_depth_at := Callable()) -> void:
	_party = party
	_height_at = height_at
	_water_depth_at = water_depth_at
	_on_ground = on_ground
	_may_fight = may_fight
	_read_build = read_build
	_jump_surface_factory = jump_surface_factory
	_spell_sweep_factory = spell_sweep_factory
	_read_local_protection = local_protection
	_patrol_surface = patrol_surface
	_in_coop = in_coop
	_party.state_changed.connect(_on_room_state)

func refresh_local() -> void:
	if _party.mode not in ["host", "guest"] or practice_active or practice_pending:
		return
	var eligible := bool(_may_fight.call())
	if eligible != attached:
		_attach(eligible)

func renew() -> void:
	if attached:
		_attach(false)
		refresh_local()

func ferry_boarding_allowed(id: int) -> bool:
	return not _jump_requests.has(id) and (not is_instance_valid(_arena) or _arena.ferry_boarding_allowed(id))

func can_refund_proficiency(id: int) -> bool:
	var pose := _party.ground_pose(id)
	if not is_instance_valid(_arena) or pose.is_empty() or not _members.get(id, {}).get("active", false):
		return false
	_sync_actor(id, pose)
	return _arena.can_refund_proficiency(id)

func apply_skill_proficiency(id: int, levels: Dictionary) -> void:
	if _members.has(id):
		_members[id].build["skill_levels"] = levels.duplicate()
	if is_instance_valid(_arena) and _arena.actors.has(id):
		_arena.actors[id].apply_skill_proficiency(levels)

func attack(slot: int, target := Vector3.INF) -> void:
	_action("attack", slot, target)

func cast_bound(slot: int, target: Vector3, weapon: String, art: String) -> void:
	_action("cast_bound", [slot, weapon, art], target)

func request_jump(target: Vector3) -> bool:
	refresh_local()
	if not attached or practice_active or practice_pending or jump_pending or not target.is_finite():
		return false
	_jump_ticket += 1
	_pending_jump = _jump_ticket
	if _party.mode == "host" and _queue_jump(1, local_tag, _jump_ticket, target, {"jump": _party.teleport_revision()}):
		return true
	if _party.mode == "guest" and rpc_id(1, &"_request_jump", local_tag, _jump_ticket, target, _party.capture_ground_intent()) == OK:
		return true
	_pending_jump = 0
	return false

func attack_selected(foe_id: Variant) -> void:
	_action("attack_selected", foe_id)

func request_practice(city: String, drill := false) -> bool:
	if not Data.Cities.SITES.has(city) or (drill and city != "pine_town") \
			or practice_active or _pending_switch > 0 or jump_pending \
			or not _sale_weapon.is_empty():
		return false
	refresh_local()
	return _send_practice(city, drill)

func request_practice_exit() -> bool:
	return practice_active and _send_practice("", false)

func _send_practice(city: String, drill: bool) -> bool:
	if not attached or practice_pending or _party.mode not in ["host", "guest"]:
		return false
	_practice_ticket += 1
	_pending_practice = _practice_ticket
	var intent := _party.capture_ground_intent() if not city.is_empty() and _party.mode == "guest" else {}
	if _party.mode == "host":
		_resolve_practice(1, local_tag, _practice_ticket, city, drill, intent)
	elif rpc_id(1, &"_request_practice", local_tag, _practice_ticket, city, drill, intent) != OK:
		_pending_practice = 0
		return false
	return true

func use_medicine(id: String) -> void:
	_action("medicine", id)

func restock_medicine(id: String) -> void:
	_action("restock", id)

func interact_road(action: String) -> void:
	_action("road", action)

func reset_road() -> void:
	if not attached or practice_active or practice_pending or _party.mode not in ["host", "guest"]:
		return
	_road_stamp += 1
	if _party.mode == "host":
		_reset_player_road(1, local_tag, _road_stamp)
	else:
		_cancel_road.rpc_id(1, local_tag, _road_stamp)

func resume_host_road(state: Dictionary) -> bool:
	if _party.mode != "host":
		return false
	refresh_local()
	if not attached:
		return false
	_sync_actor(1, _party.ground_pose(1))
	return _arena.adopt_local_road(1, state)

func update_loadout() -> void:
	if not attached or practice_active or practice_pending or not _sale_weapon.is_empty() or _pending_switch > 0:
		return
	var build: Dictionary = _read_build.call()
	var current := _loadout_fields(build)
	if current == _loadout:
		return
	_loadout = current
	_loadout_revision += 1
	if _party.mode == "host":
		_update_build(1, local_tag, _loadout_revision, current)
	elif _party.mode == "guest":
		_change_loadout.rpc_id(1, local_tag, _loadout_revision, current)

func request_weapon_switch(build: Dictionary) -> int:
	refresh_local()
	if not attached or practice_active or practice_pending or _party.mode not in ["host", "guest"] \
			or not _sale_weapon.is_empty() or _pending_switch > 0 \
			or not build.has_all(["weapon", "prepared", "slots", "levels"]):
		return 0
	var loadout := _loadout_fields(build, false).duplicate(true)
	_switch_ticket += 1
	var ticket := _switch_ticket
	_pending_switch = ticket
	_confirmed_preparation = {}
	if _party.mode == "host":
		_resolve_weapon_switch.call_deferred(1, local_tag, ticket, loadout)
	else:
		var error := rpc_id(1, &"_request_weapon_switch", local_tag, ticket, loadout)
		if error != OK:
			_pending_switch = 0
			return 0
	_loadout_revision += 1
	return ticket

func confirmed_weapon_preparation() -> Dictionary:
	return _confirmed_preparation.duplicate(true)

func prepare_weapon_sale(weapon: String) -> bool:
	if not attached or _party.mode not in ["host", "guest"] or not _sale_weapon.is_empty() or _pending_switch > 0:
		return false
	_sale_ticket += 1
	_sale_weapon = weapon
	if _party.mode == "host":
		var accepted := _remove_sale_slot(1, local_tag, weapon)
		_weapon_sale_reply.call_deferred(local_tag, _sale_ticket, accepted)
	else:
		var error := rpc_id(1, &"_prepare_weapon_sale", local_tag, _sale_ticket, weapon)
		if error != OK:
			_sale_weapon = ""
			return false
	return true

func _on_room_state(info: Dictionary) -> void:
	if info.mode != "offline":
		refresh_local()
		return
	attached = false
	practice_active = false
	_pending_practice = 0
	_applying_practice = false
	_party.set_local_practice(false)
	frame = {}
	_reader.reset()
	_seen_frame = 0
	_members.clear()
	_loadout = {}
	_cancel_weapon_sale()
	_cancel_weapon_switch()
	_cancel_pending_jump()
	_jump_requests.clear()
	_road_stamp = 0
	_road_rewards.clear()
	_road_receipt_seen = false
	if is_instance_valid(_arena):
		_arena.queue_free()
	_arena = null
	frame_changed.emit(frame)

func _attach(eligible: bool) -> void:
	local_tag += 1
	_road_stamp = 0
	attached = eligible
	var build: Dictionary = _read_build.call() if eligible else {}
	_loadout = _loadout_fields(build) if eligible else {}
	_cancel_weapon_sale()
	_cancel_weapon_switch()
	_cancel_pending_jump()
	if _party.mode == "host":
		_register(1, local_tag, eligible, build)
	else:
		_participate.rpc_id(1, local_tag, eligible, build)

func _cancel_weapon_sale() -> void:
	if not _sale_weapon.is_empty():
		var weapon := _sale_weapon
		_sale_weapon = ""
		sale_preparation_resolved.emit(weapon, false)

func _cancel_weapon_switch() -> void:
	_confirmed_preparation = {}
	if _pending_switch > 0:
		var ticket := _pending_switch
		_pending_switch = 0
		weapon_switch_resolved.emit(ticket, false)

func _cancel_pending_jump() -> void:
	if jump_pending:
		_pending_jump = 0
		jump_resolved.emit(false)

func _loadout_fields(build: Dictionary, include_rank := true) -> Dictionary:
	var weapon: Variant = build.get("weapon", "")
	var loadout := {"weapon": weapon, "prepared": build.get("prepared", [weapon, "", ""]),
		"slots": build.get("slots"), "levels": build.get("levels"),
		"max_health": build.get("max_health"), "mastery": build.get("mastery"), "star_form": build.get("star_form", ""),
		"tide_rune": build.get("tide_rune", "")}
	if include_rank and build.has("weapon_upgrades"):
		loadout["weapon_upgrades"] = build.weapon_upgrades
	if include_rank and build.has("cultivation_rank"):
		loadout["cultivation_rank"] = build.cultivation_rank
	if build.has("passive_levels"):
		loadout["passive_levels"] = build.passive_levels
	return loadout

func _action(action: String, value: Variant, target := Vector3.INF) -> void:
	refresh_local()
	if not attached or practice_active or practice_pending:
		return
	if _party.mode == "host":
		_act(1, local_tag, action, value, _party.ground_pose(1), target)
	elif _party.mode == "guest":
		_request_action.rpc_id(1, local_tag, action, value, _party.capture_ground_intent(), target)

func _physics_process(delta: float) -> void:
	if _party == null:
		return
	refresh_local()
	if _party.mode != "host":
		return
	_ensure_arena()
	for id: int in _members.keys():
		if not _party.members.has(id):
			_arena.part(id)
			_members.erase(id)
			_road_rewards.erase(id)
		elif _members[id].active and not _members[id].has("practice"):
			_sync_actor(id, _party.ground_pose(id))
	_apply_jump_requests()
	_arena.tick(delta)
	for id: int in _arena.actors:
		var actor = _arena.actors[id]
		_party.set_combat_jump(id, actor.position, actor.facing, actor.in_world and actor.jump_left > 0.0, actor.jump_scope)
		_sync_dash_pose(actor)
	_elapsed += delta
	if _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = fmod(_elapsed, UPDATE_INTERVAL)
	_sequence += 1
	var medicine_revisions := _party.medicine_revisions()
	for id: int in _party.members:
		var pose := _party.ground_pose(id)
		if pose.is_empty():
			continue
		var snapshot := _arena.snapshot(id, pose.point)
		var tag := int(_members.get(id, {}).get("tag", 0))
		if not snapshot.actor.is_empty():
			snapshot.actor["retreat_jump"] = int(_members.get(id, {}).get("retreat_jump", 0))
			snapshot.actor["combat_pose_tag"] = tag
		for peer_id: int in snapshot.combat_poses:
			snapshot.combat_poses[peer_id]["combat_pose_tag"] = int(_members.get(peer_id, {}).get("tag", 0))
		snapshot["medicine_revision"] = int(medicine_revisions.get(id, 0))
		snapshot["road_stamp"] = int(_members.get(id, {}).get("road_stamp", 0))
		snapshot["road_earned"] = _road_rewards.get(id, false)
		if id == 1:
			_receive_snapshot(_sequence, tag, snapshot)
		else:
			var parts := Frames.pack(snapshot)
			for index in parts.size():
				_wild_frame.rpc_id(id, _sequence, tag, index, parts.size(), parts[index])

func _ensure_arena() -> void:
	if is_instance_valid(_arena):
		return
	_arena = Arena.new()
	add_child(_arena)
	_arena.setup(_height_at, _jump_surface_factory, _patrol_surface, _spell_sweep_factory, _water_depth_at)
	_arena.credit.connect(_on_credit)
	_arena.road_reward.connect(_on_road_reward)
	_arena.jump_landed.connect(_anchor_combat_displacement)
	_arena.dash_landed.connect(_on_dash_landed)

func _validated_sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if _party.mode == "host" and id > 1 and _party.members.has(id) else 0

@rpc("any_peer", "call_remote", "reliable")
func _participate(tag: int, active: bool, build: Dictionary) -> void:
	var id := _validated_sender()
	var max_fields := 20 + int(build.has("weapon_upgrades")) + int(build.has("passive_levels")) + int(build.has("skill_levels"))
	if id != 0 and build.size() <= max_fields:
		_register(id, tag, active, build)

@rpc("any_peer", "call_remote", "reliable")
func _request_practice(tag: int, ticket: int, city: String, drill: bool, intent: Dictionary) -> void:
	var id := _validated_sender()
	if id > 0:
		_resolve_practice(id, tag, ticket, city, drill, intent)

func _resolve_practice(id: int, tag: int, ticket: int, city: String, drill: bool, intent: Dictionary) -> void:
	var state: Dictionary = _members.get(id, {})
	var entering := not city.is_empty()
	var anchor: Dictionary = {}
	if int(state.get("tag", -1)) == tag and ticket > int(state.get("practice_ticket", 0)):
		state["practice_ticket"] = ticket
		if entering:
			anchor = _suspend_for_practice(id, state, city, drill, intent)
		else:
			anchor = _resume_from_practice(id, state)
	if id == 1:
		_practice_reply.call_deferred(tag, ticket, entering, anchor, _sequence)
	else:
		_practice_reply.rpc_id(id, tag, ticket, entering, anchor, _sequence)

func _suspend_for_practice(id: int, state: Dictionary, city: String, drill: bool, intent: Dictionary) -> Dictionary:
	if not bool(state.get("active", false)) or state.has("practice") or _jump_requests.has(id) \
			or (_in_coop.is_valid() and bool(_in_coop.call(id))) or not Data.Cities.SITES.has(city) \
			or (drill and city != "pine_town"):
		return {}
	var pose := _party.ground_pose(1) if id == 1 else _party.resolve_ground_intent(id, intent)
	if pose.is_empty() or not _at_practice_entrance(pose.point, city, drill):
		return {}
	_sync_actor(id, pose)
	var actor := _arena.actors.get(id) as Arena.Hunter
	if actor == null or actor.ground_scope != int(pose.get("jump", -1)) \
			or not _at_practice_entrance(actor.position, city, drill):
		return {}
	var anchor := _arena.suspend_practice(id)
	if anchor.is_empty():
		return {}
	if not _party.suspend_practice_pose(id, anchor.point, anchor.facing, anchor.scope):
		_arena.abort_practice_suspension(id)
		return {}
	anchor["city"] = city
	state["practice"] = {"point": anchor.point, "facing": anchor.facing, "scope": anchor.scope, "city": city}
	return anchor

func _at_practice_entrance(point: Vector3, city: String, drill: bool) -> bool:
	var flat := Vector2(point.x, point.z)
	var table := Data.Cities.practice_point(city)
	if Data.Cities.practice_city_at(flat) == city and absf(point.y - float(_height_at.call(table.x, table.y))) < 1.15:
		return true
	if drill and city == "pine_town":
		for actor: Vector2 in [Data.site("pine_town").point, Data.Regions.PINE_MASTER_POINT]:
			if actor.distance_squared_to(flat) <= 2.5 * 2.5 and absf(point.y - float(_height_at.call(actor.x, actor.y))) < 1.20:
				return true
	return false

func _resume_from_practice(id: int, state: Dictionary) -> Dictionary:
	var anchor: Dictionary = state.get("practice", {})
	if anchor.is_empty() or not _party.practice_suspended(id):
		return {}
	var scope := int(anchor.scope) + 1
	var row := _arena.resume_practice(id, anchor.point, anchor.facing, scope)
	if row.is_empty():
		return {}
	_party.resume_practice_pose(id, scope, int(row.get("retreat_revision", 0)))
	state.erase("practice")
	state["retreat_jump"] = scope
	row["retreat_jump"] = scope
	row["combat_pose_tag"] = int(state.tag)
	return {"city": anchor.city, "point": anchor.point, "facing": anchor.facing, "scope": scope, "actor": row}

@rpc("authority", "call_remote", "reliable")
func _practice_reply(tag: int, ticket: int, entering: bool, anchor: Dictionary, sequence: int) -> void:
	if _party.mode not in ["host", "guest"] or tag != local_tag or _pending_practice == 0 or ticket != _pending_practice:
		return
	_pending_practice = 0
	if anchor.is_empty():
		practice_denied.emit("请在城内试法台旁脱战后再试" if entering else "房主暂未确认离开试法台，请再试一次")
		return
	_seen_frame = maxi(_seen_frame, sequence)
	_reader.reset()
	_applying_practice = true
	practice_active = entering
	_party.set_local_practice(true, int(anchor.scope))
	if entering:
		frame = {}
		practice_entered.emit(anchor)
	else:
		frame = {"actor": anchor.actor}
		practice_exited.emit(anchor)
		_party.set_local_practice(false)
	_applying_practice = false
	if not entering:
		update_loadout()

@rpc("any_peer", "call_remote", "reliable")
func _request_jump(tag: int, ticket: int, target: Vector3, intent: Dictionary) -> void:
	var id := _validated_sender()
	if id != 0 and ticket > 0 and not _queue_jump(id, tag, ticket, target, intent):
		_jump_reply.rpc_id(id, tag, ticket, false)

func _queue_jump(id: int, tag: int, ticket: int, target: Vector3, intent: Dictionary) -> bool:
	if not _registered(id, tag) or _jump_requests.has(id) or not target.is_finite() \
			or ticket <= int(_members[id].get("jump_ticket", 0)):
		return false
	_members[id]["jump_ticket"] = ticket
	_jump_requests[id] = {"tag": tag, "ticket": ticket, "target": target, "intent": intent}
	return true

func _apply_jump_requests() -> void:
	for id: int in _jump_requests.keys():
		var request := _jump_requests[id]
		_jump_requests.erase(id)
		var accepted := false
		if _registered(id, request.tag):
			var pose := _party.ground_pose(id) if id == 1 else _party.resolve_ground_intent(id, request.intent)
			if not pose.is_empty() and pose.get("jump") == request.intent.get("jump"):
				_sync_actor(id, pose)
				accepted = _arena.jump(id, request.target, int(pose.jump))
		if id == 1:
			_jump_reply(request.tag, request.ticket, accepted)
		elif _party.members.has(id):
			_jump_reply.rpc_id(id, request.tag, request.ticket, accepted)

@rpc("authority", "call_remote", "reliable")
func _jump_reply(tag: int, ticket: int, accepted: bool) -> void:
	if attached and tag == local_tag and jump_pending and ticket == _pending_jump:
		_pending_jump = 0
		jump_resolved.emit(accepted)

func _anchor_combat_displacement(id: int, point: Vector3, revision: int, scope: int) -> void:
	if not _members.has(id):
		return
	_members[id]["retreat_jump"] = scope
	_party.authorize_combat_displacement(id, point, revision)

func _on_dash_landed(id: int, point: Vector3, revision: int, scope: int) -> void:
	_anchor_combat_displacement(id, point, revision, scope)
	_elapsed = maxf(_elapsed, UPDATE_INTERVAL)

func _sync_dash_pose(actor: Arena.Hunter) -> void:
	_party.set_combat_dash(actor.id, actor.position, actor.dash_facing,
		actor.in_world and actor.health > 0.0 and actor.directional_dash_active(), actor.dash_scope)

@rpc("any_peer", "call_remote", "reliable")
func _change_loadout(tag: int, revision: int, build: Dictionary) -> void:
	var id := _validated_sender()
	var expected_size := 8 + int(build.has("weapon_upgrades")) + int(build.has("cultivation_rank")) + int(build.has("passive_levels"))
	if id != 0 and build.size() == expected_size and revision > 0:
		_update_build(id, tag, revision, build)

@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_switch(tag: int, ticket: int, build: Dictionary) -> void:
	var id := _validated_sender()
	if id != 0 and ticket > 0:
		_resolve_weapon_switch(id, tag, ticket, build)

func _resolve_weapon_switch(id: int, tag: int, ticket: int, build: Dictionary) -> void:
	if id == 1 and (_party.mode != "host" or tag != local_tag or ticket != _pending_switch):
		return
	var accepted := false
	var canonical: Dictionary = {}
	if _registered(id, tag):
		var state := _members[id]
		_sync_actor(id, _party.ground_pose(id))
		if ticket > int(state.get("switch_ticket", 0)):
			state["switch_ticket"] = ticket
			accepted = _arena.switch_prepared_weapon(id, build)
		canonical = _arena.loadout_snapshot(id)
		if accepted:
			state.build.merge(canonical, true)
	if id == 1:
		_weapon_switch_reply(tag, ticket, accepted, canonical)
	else:
		_weapon_switch_reply.rpc_id(id, tag, ticket, accepted, canonical)

@rpc("authority", "call_remote", "reliable")
func _weapon_switch_reply(tag: int, ticket: int, accepted: bool, canonical: Dictionary) -> void:
	if not attached or tag != local_tag or _pending_switch == 0 or _pending_switch != ticket:
		return
	_pending_switch = 0
	if not canonical.is_empty():
		_loadout.merge(canonical, true)
		_confirmed_preparation = {"prepared": canonical.prepared.duplicate(), "weapon": canonical.weapon}
	weapon_switch_resolved.emit(ticket, accepted)

@rpc("any_peer", "call_remote", "reliable")
func _prepare_weapon_sale(tag: int, ticket: int, weapon: String) -> void:
	var id := _validated_sender()
	if id != 0 and ticket > 0:
		_weapon_sale_reply.rpc_id(id, tag, ticket, _remove_sale_slot(id, tag, weapon))

@rpc("authority", "call_remote", "reliable")
func _weapon_sale_reply(tag: int, ticket: int, accepted: bool) -> void:
	if tag != local_tag or ticket != _sale_ticket or _sale_weapon.is_empty():
		return
	var weapon := _sale_weapon
	_sale_weapon = ""
	if accepted:
		var prepared: Array = _loadout.get("prepared", []).duplicate()
		var slot := prepared.find(weapon)
		if slot >= 0:
			prepared[slot] = ""
			_loadout["prepared"] = prepared
	sale_preparation_resolved.emit(weapon, accepted)
	update_loadout()

func _remove_sale_slot(id: int, tag: int, weapon: String) -> bool:
	if not _registered(id, tag) or Data.Equipment.sell_price(weapon) <= 0:
		return false
	var current: Dictionary = _members[id].build
	var stored: Variant = current.get("prepared")
	if not stored is Array:
		return false
	var prepared: Array = stored.duplicate()
	var slot := prepared.find(weapon)
	if slot < 0 or weapon == current.get("weapon", ""):
		return false
	prepared[slot] = ""
	var build := current.duplicate()
	build["prepared"] = prepared
	_sync_actor(id, _party.ground_pose(id))
	if not _arena.update_loadout(id, build):
		return false
	current["prepared"] = prepared
	return true

@rpc("authority", "call_remote", "reliable")
func _reject_loadout(tag: int, revision: int, prepared: Array, held: String, canonical_rank := -1,
		canonical_passives: Variant = null) -> void:
	var before_switch := _pending_switch > 0 and revision == _loadout_revision - 1
	if not attached or local_tag != tag or (revision != _loadout_revision and not before_switch):
		return
	var attempted_rank: Variant = _loadout.get("cultivation_rank")
	if canonical_rank >= 0 and attempted_rank is int and attempted_rank > canonical_rank and attempted_rank < Data.RANKS.size():
		_loadout["cultivation_rank"] = canonical_rank
	if canonical_passives is Dictionary and _loadout.has("passive_levels"):
		_loadout["passive_levels"] = canonical_passives
	if before_switch:
		# Reconcile equipment after the switch, then send any still-pending progression changes.
		return
	_loadout["prepared"] = prepared
	_loadout["weapon"] = held
	preparation_rejected.emit(prepared, held)

@rpc("any_peer", "call_remote", "reliable")
func _request_action(tag: int, action: String, value: Variant, intent: Dictionary, target: Vector3) -> void:
	var id := _validated_sender()
	if id != 0 and _registered(id, tag):
		_act(id, tag, action, value, _party.resolve_ground_intent(id, intent), target)

@rpc("any_peer", "call_remote", "reliable")
func _cancel_road(tag: int, stamp: int) -> void:
	var id := _validated_sender()
	if id != 0:
		_reset_player_road(id, tag, stamp)

@rpc("authority", "call_remote", "unreliable_ordered")
func _wild_frame(sequence: int, tag: int, index: int, count: int, data: PackedByteArray) -> void:
	if _party.mode != "guest" or sequence <= _seen_frame or not _on_ground.call():
		return
	var snapshot := _reader.receive(sequence, index, count, data)
	if not snapshot.is_empty():
		_receive_snapshot(sequence, tag, snapshot)

@rpc("authority", "call_remote", "reliable")
func _camp_defeated(camp: String, member: int, killed: bool) -> void:
	if _party.mode == "guest":
		camp_credit.emit(camp, member, killed)

@rpc("authority", "call_remote", "reliable")
func _road_paid() -> void:
	if _party.mode == "guest":
		_apply_road_receipt()

func _register(id: int, tag: int, active: bool, build: Dictionary) -> void:
	if _party.practice_suspended(id) or tag <= int(_members.get(id, {}).get("tag", 0)):
		return
	var host_start: Dictionary = {}
	if id == 1 and active and _party.mode == "host" and not _members.has(id) and _read_local_protection.is_valid():
		# Only the local host can carry a solo buff into the room. Never take it from a combat build.
		var scope := _party.teleport_revision()
		var protection: Variant = _read_local_protection.call()
		if protection is Dictionary and not protection.is_empty():
			host_start = {"scope": scope, "state": protection.duplicate(true)}
	_ensure_arena()
	_arena.part(id)
	_party.set_combat_jump(id, Vector3.ZERO, 0.0, false, -1)
	_party.set_combat_dash(id, Vector3.ZERO, 0.0, false, -1)
	_party.clear_combat_displacement(id)
	var verified := _party.verified_combat_build(id, build).duplicate() if active else {}
	# Saved completion suppresses replays. Only a room-earned completion is sent as a receipt.
	if verified.get("road_rewarded") == true and not _road_rewards.has(id):
		_road_rewards[id] = false
	verified["road_rewarded"] = _road_rewards.has(id)
	_members[id] = {"tag": tag, "active": active, "build": verified, "road_stamp": 0}
	if not host_start.is_empty():
		_members[id]["host_protection"] = host_start
	if active:
		_sync_actor(id, _party.ground_pose(id))

func _sync_actor(id: int, pose: Dictionary) -> void:
	var state := _members[id]
	if _in_coop.is_valid() and bool(_in_coop.call(id)):
		pose = {}
	_arena.sync_actor(id, pose if not pose.is_empty() else {"world": false}, state.build)
	if id != 1 or not state.has("host_protection"):
		return
	var seed: Dictionary = state.host_protection
	if _party.teleport_revision() != int(seed.scope):
		state.erase("host_protection")
		return
	var actor := _arena.actors.get(id) as Arena.Hunter
	if actor != null and actor.in_world and actor.ground_scope == int(seed.scope):
		state.erase("host_protection")
		actor.restore_trusted_protection(seed.state)

func _registered(id: int, tag: int) -> bool:
	var state: Dictionary = _members.get(id, {})
	return bool(state.get("active", false)) and not state.has("practice") and int(state.tag) == tag

func _update_build(id: int, tag: int, revision: int, build: Dictionary) -> void:
	if not _registered(id, tag):
		return
	_sync_actor(id, _party.ground_pose(id))
	if _arena.update_loadout(id, build):
		_members[id].build.merge(_arena.loadout_snapshot(id), true)
		if build.has("weapon_upgrades"):
			_members[id].build["weapon_upgrades"] = _arena.actors[id].weapon_upgrades.duplicate()
		if build.has("cultivation_rank"):
			_members[id].build["cultivation_rank"] = _arena.actors[id].cultivation_rank
			_party.remember_proficiency_rank(id, _arena.actors[id].cultivation_rank)
		return
	var previous: Dictionary = _members[id].build
	var held := str(previous.get("weapon", ""))
	var prepared: Array = previous.get("prepared", [held, "", ""])
	var actor := _arena.actors.get(id) as Arena.Hunter
	var canonical_rank := actor.cultivation_rank if actor != null else -1
	var canonical_passives: Variant = actor.passive_levels.duplicate() if actor != null else null
	if id == 1:
		_reject_loadout.call_deferred(tag, revision, prepared, held, canonical_rank, canonical_passives)
	else:
		_reject_loadout.rpc_id(id, tag, revision, prepared, held, canonical_rank, canonical_passives)

func _act(id: int, tag: int, action: String, value: Variant, pose: Dictionary, target: Vector3) -> void:
	if not _registered(id, tag) or pose.is_empty():
		return
	_sync_actor(id, pose)
	match action:
		"attack", "cast_bound":
			var actor = _arena.actors.get(id)
			if actor == null:
				return
			var before: int = actor.retreat_revision
			var before_dash: int = actor.dash_id
			var was_dashing: bool = actor.directional_dash_active()
			if action == "attack" and value is int and value >= -1 and value < Data.SKILL_KEYS.size():
				_arena.attack(id, value, target)
			elif action == "cast_bound" and value is Array and value.size() == 3 \
					and value[0] is int and value[1] is String and value[2] is String:
				_arena.cast_bound(id, value[0], target, value[1], value[2])
			if actor.retreat_revision > before:
				var scope := int(pose.get("jump", 0))
				if actor.retreat_revision == actor.dash_finished_revision:
					_on_dash_landed(id, actor.retreat_point, actor.retreat_revision, scope)
				else:
					_anchor_combat_displacement(id, actor.retreat_point, actor.retreat_revision, scope)
			if actor.dash_id != before_dash or (was_dashing and not actor.directional_dash_active()):
				_sync_dash_pose(actor)
		"attack_selected":
			_arena.attack_selected(id, value)
		"medicine":
			if value is String and _arena.use_medicine(id, value):
				_party.consume_medicine(id, value)
		"restock":
			if value is String:
				_arena.restock_medicine(id, value)
		"road":
			if value is String and value in ["escort", "track", "dispel"]:
				_arena.road_action(id, value)

func _reset_player_road(id: int, tag: int, stamp: int) -> void:
	if _registered(id, tag) and stamp > int(_members[id].road_stamp):
		_members[id].road_stamp = stamp
		_arena.cancel_road(id)

func _receive_snapshot(sequence: int, tag: int, snapshot: Dictionary) -> void:
	if sequence <= _seen_frame or practice_active or _applying_practice or not _on_ground.call():
		return
	_seen_frame = sequence
	if snapshot.get("road_earned", false):
		_apply_road_receipt()
	var stale_road := int(snapshot.get("road_stamp", 0)) < _road_stamp
	var current_actor := attached and tag == local_tag and not stale_road
	if not current_actor:
		snapshot["road"] = {}
	if not current_actor or int(snapshot.get("medicine_revision", 0)) > _party.medicine_revision:
		snapshot["actor"] = {}
	if stale_road:
		snapshot["effects"] = []
		snapshot["fields"] = []
	frame = snapshot
	frame_changed.emit(frame)

func _on_credit(id: int, camp: String, member: int, killed: bool) -> void:
	if not _party.members.has(id):
		return
	if id == 1:
		camp_credit.emit(camp, member, killed)
	else:
		_camp_defeated.rpc_id(id, camp, member, killed)

func _on_road_reward(id: int) -> void:
	if not _party.members.has(id) or _road_rewards.has(id):
		return
	_road_rewards[id] = true
	if id == 1:
		_apply_road_receipt()
	else:
		_road_paid.rpc_id(id)

func _apply_road_receipt() -> void:
	if not _road_receipt_seen:
		_road_receipt_seen = true
		road_completed.emit()
