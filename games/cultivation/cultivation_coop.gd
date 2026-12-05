extends Node

signal entered(realm: String, rule: String)
signal failed(resources: Dictionary)
signal frame_changed(frame: Dictionary)
signal reward_received(receipt: Dictionary)
signal defeat_rewarded
signal cache_claimed
signal notice(detail: String)
signal jump_resolved(accepted: bool)
signal weapon_switch_resolved(request: int, accepted: bool)
signal room_runs_changed

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Party := preload("res://games/cultivation/cultivation_party.gd")
const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Frames := preload("res://games/cultivation/cultivation_room_frames.gd")
const UPDATE_INTERVAL := 1.0 / 24.0

var run_id := 0
var jump_pending: bool:
	get: return _pending_jump > 0
var frame: Dictionary = {}
var pending := 0
var room_runs: Dictionary = {}
var _party: Party
var _read_pose: Callable
var _arenas: Dictionary[int, Arena] = {}
var _assignments: Dictionary[int, int] = {}
var _assignment_tickets: Dictionary[int, int] = {}
var _pose_sequences: Dictionary[int, int] = {}
var _jump_sequences: Dictionary[int, int] = {}
var _jump_requests: Dictionary[int, Dictionary] = {}
var _jump_ticket := 0
var _pending_jump := 0
var _serial := 0
var _tickets := 0
var _pose_sequence := 0
var _frame_sequence := 0
var _seen_frame := 0
var _frame_reader := Frames.new()
var _elapsed := 0.0
var _reward_received := false
var _pending_claims: Dictionary[int, bool] = {}
var _admitted_run := 0
var _admitted_ticket := 0
var _admitted_run_awarded := false
var _defeat_receipt := 0
var _seen_defeat_receipt := 0
var _last_loadout: Dictionary = {}
var _pending_loadout: Dictionary = {}
var _run_view_seen_members: Array[int] = []
var _weapon_switch_sequence := 0
var _weapon_switch_pending := 0
var _weapon_switch_run := 0
var _weapon_switch_seen: Dictionary[int, int] = {}
var _confirmed_preparation: Dictionary = {}

func setup(party: Party, read_pose: Callable) -> void:
	_party = party
	_read_pose = read_pose
	party.state_changed.connect(_on_party_state)

func available(realm: String) -> bool:
	return _party.mode in ["host", "guest"] and Data.Wishes.TOKEN_NAMES.has(realm)

func has_assignment(peer_id: int) -> bool:
	return _assignments.has(peer_id)

func apply_skill_proficiency(peer_id: int, levels: Dictionary) -> void:
	var serial: int = _assignments.get(peer_id, 0)
	if _arenas.has(serial) and _arenas[serial].actors.has(peer_id):
		_arenas[serial].actors[peer_id].apply_skill_proficiency(levels)

func request(realm: String, rule: String, build: Dictionary) -> void:
	if not available(realm) or pending > 0:
		return
	_tickets += 1
	pending = _tickets
	_pending_loadout = _loadout_fields(build)
	if _party.mode == "host":
		_admit(1, pending, realm, rule, build)
	elif rpc_id(1, &"_request_entry", pending, realm, rule, build) != OK:
		_accept_entry(pending, 0, realm, rule, {}, "暂时无法联系房主")

func release() -> void:
	if run_id == 0 and pending == 0:
		return
	_reset_view()
	match _party.mode:
		"host":
			_remove_actor(1)
			_publish_room_runs()
		"guest":
			_request_exit.rpc_id(1)

func attack(slot: int, target := Vector3.INF) -> void:
	_send_action("attack", slot, target)

func request_jump(target: Vector3) -> bool:
	if run_id == 0 or jump_pending or not target.is_finite():
		return false
	_jump_ticket += 1
	_pending_jump = _jump_ticket
	if _send_action("jump", _jump_ticket, target):
		return true
	_pending_jump = 0
	return false

func cast_bound(slot: int, target: Vector3, weapon: String, art: String) -> void:
	_send_action("cast_bound", [slot, weapon, art], target)

func attack_selected(foe_id: int) -> void:
	_send_action("attack_selected", foe_id)

func strike_bell_face(side: int, epoch: int) -> void:
	_send_action("strike_bell_face", [side, epoch])

func interact(action: String) -> void:
	_send_action(action, 0)

func claim() -> void:
	if not _reward_received:
		_request_claim("claim")

func claim_and_return() -> void:
	_request_claim("claim_team")

func _request_claim(action: String) -> void:
	var serial := run_id
	if serial == 0 or _pending_claims.has(serial):
		return
	_pending_claims[serial] = true
	if not _send_action(action, 0):
		_pending_claims.erase(serial)

func use_medicine(id: String) -> void:
	_send_action("medicine", id)

func restock_medicine(id: String) -> void:
	_send_action("restock", id)

func update_loadout(build: Dictionary) -> void:
	if run_id == 0 or _weapon_switch_pending != 0:
		return
	var loadout := _loadout_fields(build)
	if loadout == _last_loadout:
		return
	_last_loadout = loadout
	if _party.mode == "host":
		_apply_loadout(1, run_id, loadout)
	elif _party.mode == "guest":
		_request_loadout.rpc_id(1, run_id, loadout)

func request_weapon_switch(build: Dictionary) -> int:
	if _party == null or run_id <= 0 or pending != 0 or _weapon_switch_pending != 0 or _party.mode not in ["host", "guest"]:
		return 0
	var loadout := _loadout_fields(build, false).duplicate(true)
	_weapon_switch_sequence += 1
	_weapon_switch_pending = _weapon_switch_sequence
	_weapon_switch_run = run_id
	_confirmed_preparation.clear()
	if _party.mode == "host":
		call_deferred("_switch_local_weapon", run_id, _weapon_switch_pending, loadout)
	else:
		var error := rpc_id(1, &"_request_weapon_switch", run_id, _weapon_switch_pending, loadout)
		if error != OK:
			_weapon_switch_pending = 0
			_weapon_switch_run = 0
			return 0
	return _weapon_switch_pending

func confirmed_weapon_preparation() -> Dictionary:
	return _confirmed_preparation.duplicate(true)

func _switch_local_weapon(serial: int, ticket: int, loadout: Dictionary) -> void:
	if _party.mode == "host" and _matches_weapon_switch(serial, ticket):
		_process_weapon_switch(1, serial, ticket, loadout)

func _matches_weapon_switch(serial: int, ticket: int) -> bool:
	return ticket > 0 and serial == run_id and serial == _weapon_switch_run and ticket == _weapon_switch_pending

func _cancel_weapon_switch() -> void:
	var ticket := _weapon_switch_pending
	_weapon_switch_pending = 0
	_weapon_switch_run = 0
	_confirmed_preparation.clear()
	if ticket > 0:
		call_deferred("_emit_canceled_weapon_switch", ticket)

func _emit_canceled_weapon_switch(ticket: int) -> void:
	weapon_switch_resolved.emit(ticket, false)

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

func _send_action(action: String, value: Variant, target := Vector3.INF) -> bool:
	if run_id == 0:
		return false
	_pose_sequence += 1
	var pose: Dictionary = _read_pose.call()
	var retreat := int(pose.get("retreat_revision", 0))
	if _party.mode == "host":
		_act(1, run_id, _pose_sequence, pose.point, pose.facing, pose.view, retreat, action, value, target)
		return true
	elif _party.mode == "guest":
		return rpc_id(1, &"_request_action", run_id, _pose_sequence, pose.point, pose.facing, pose.view, retreat, action, value, target) == OK
	return false

func _physics_process(delta: float) -> void:
	if _party == null:
		return
	if _party.mode == "host":
		_apply_jump_requests()
		for arena: Arena in _arenas.values():
			arena.tick(delta)
		_settle_fallen_members()
	_elapsed += delta
	if _elapsed < UPDATE_INTERVAL:
		return
	_elapsed = fmod(_elapsed, UPDATE_INTERVAL)
	if run_id > 0 and _party.mode in ["guest", "host"]:
		_send_pose()
	if _party.mode != "host":
		return
	_frame_sequence += 1
	for id: int in _assignments.keys():
		if not _party.members.has(id):
			_remove_actor(id)
	for id: int in _weapon_switch_seen.keys():
		if not _party.members.has(id):
			_weapon_switch_seen.erase(id)
	_publish_room_runs()
	var frames: Dictionary[int, Dictionary] = {}
	var packed_frames: Dictionary[Vector2i, Array] = {}
	var medicine_revisions := _party.medicine_revisions()
	for serial: int in _arenas:
		frames[serial] = _arenas[serial].snapshot()
		frames[serial]["medicine_revisions"] = medicine_revisions
	for id: int in _assignments.keys():
		var serial := _assignments[id]
		var snapshot := frames[serial]
		var hide_bell_side := _hides_bell_side(snapshot, id)
		if id == 1:
			_receive_frame(serial, _frame_sequence, _public_bell_frame(snapshot) if hide_bell_side else snapshot)
		else:
			var cache_key := Vector2i(serial, int(hide_bell_side))
			if not packed_frames.has(cache_key):
				packed_frames[cache_key] = Frames.pack(_public_bell_frame(snapshot) if hide_bell_side else snapshot)
			var parts: Array = packed_frames[cache_key]
			for index in parts.size():
				_arena_frame.rpc_id(id, serial, _frame_sequence, index, parts.size(), parts[index])

func _settle_fallen_members() -> void:
	for id: int in _assignments.keys():
		var serial: int = _assignments.get(id, 0)
		if serial == 0:
			continue
		var fighter: Arena.Fighter = _arenas[serial].actors[id]
		if fighter.health > 0.0:
			continue
		var ticket: int = _assignment_tickets[id]
		var resources := {"cooldowns": fighter.cooldowns.duplicate(), "medicine_cooldown": fighter.medicine_cooldown,
			"jump_cooldown": fighter.jump_cooldown}
		_remove_actor(id)
		if id == 1:
			_accept_failure(serial, ticket, resources)
		elif _party.members.has(id):
			_arena_failure.rpc_id(id, serial, ticket, resources)

static func _hides_bell_side(snapshot: Dictionary, viewer: int) -> bool:
	var bell: Dictionary = snapshot.get("bell", {})
	return not bell.is_empty() and int(bell.side) >= 0 and not bool(bell.marked) and int(bell.peer) != viewer

func _publish_room_runs() -> void:
	var runs := {}
	for arena: Arena in _arenas.values():
		runs[arena.realm] = {"serial": arena.serial, "rule": arena.rule, "closed": arena.closed,
			"members": arena.actors.size()}
	var members: Array[int] = []
	members.assign(_party.members.keys())
	if runs == room_runs and members == _run_view_seen_members:
		return
	_run_view_seen_members = members
	_apply_room_runs(runs)
	for id: int in members:
		if id != 1:
			_room_runs_frame.rpc_id(id, runs)

@rpc("authority", "call_remote", "reliable")
func _room_runs_frame(runs: Dictionary) -> void:
	if _party.mode == "guest" and runs.size() <= Party.CAPACITY:
		_apply_room_runs(runs)

func _apply_room_runs(runs: Dictionary) -> void:
	if room_runs == runs:
		return
	room_runs = runs
	room_runs_changed.emit()

static func _public_bell_frame(snapshot: Dictionary) -> Dictionary:
	var frame := snapshot.duplicate()
	var bell: Dictionary = snapshot.bell.duplicate()
	bell["side"] = -1
	frame["bell"] = bell
	# The captive's capture notice can also name the hidden crack.
	var participants: Array = snapshot.participants.duplicate()
	for index in participants.size():
		if participants[index].id == bell.peer:
			var actor: Dictionary = participants[index].duplicate()
			actor["notice"] = ""
			participants[index] = actor
			break
	frame["participants"] = participants
	return frame

func _send_pose() -> void:
	_pose_sequence += 1
	var pose: Dictionary = _read_pose.call()
	var retreat := int(pose.get("retreat_revision", 0))
	if _party.mode == "host":
		_accept_pose(1, run_id, _pose_sequence, pose.point, pose.facing, pose.view, retreat)
	else:
		_submit_pose.rpc_id(1, run_id, _pose_sequence, pose.point, pose.facing, pose.view, retreat)

func _on_party_state(info: Dictionary) -> void:
	if info.mode != "offline":
		return
	_reset_view()
	_pending_claims.clear()
	_admitted_run = 0
	_admitted_ticket = 0
	_admitted_run_awarded = false
	_defeat_receipt = 0
	_seen_defeat_receipt = 0
	for arena: Arena in _arenas.values():
		arena.queue_free()
	_arenas.clear()
	_assignments.clear()
	_assignment_tickets.clear()
	_pose_sequences.clear()
	_jump_sequences.clear()
	_jump_requests.clear()
	_weapon_switch_seen.clear()
	_run_view_seen_members.clear()
	_apply_room_runs({})

func _reset_view() -> void:
	_cancel_weapon_switch()
	pending = 0
	run_id = 0
	frame = {}
	_seen_frame = 0
	_frame_reader.reset()
	_reward_received = false
	_last_loadout.clear()
	_pending_loadout.clear()
	if jump_pending:
		_pending_jump = 0
		jump_resolved.emit(false)

func _authorized_sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if _party.mode == "host" and id > 1 and _party.members.has(id) else 0

@rpc("any_peer", "call_remote", "reliable")
func _request_entry(ticket: int, realm: String, rule: String, build: Dictionary) -> void:
	var id := _authorized_sender()
	if id != 0 and ticket > 0:
		_admit(id, ticket, realm, rule, build)

@rpc("any_peer", "call_remote", "reliable")
func _request_exit() -> void:
	var id := _authorized_sender()
	if id != 0:
		_remove_actor(id)
		_publish_room_runs()

@rpc("any_peer", "call_remote", "reliable")
func _request_loadout(serial: int, loadout: Dictionary) -> void:
	var id := _authorized_sender()
	if id != 0:
		_apply_loadout(id, serial, loadout)

@rpc("any_peer", "call_remote", "reliable")
func _request_weapon_switch(serial: int, ticket: int, loadout: Dictionary) -> void:
	var id := _authorized_sender()
	if id != 0 and ticket > 0:
		_process_weapon_switch(id, serial, ticket, loadout)

@rpc("authority", "call_remote", "reliable")
func _weapon_switch_reply(serial: int, ticket: int, accepted: bool, loadout: Dictionary) -> void:
	if _party.mode == "guest":
		_accept_weapon_switch(serial, ticket, accepted, loadout)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _submit_pose(serial: int, sequence: int, point: Vector3, facing: float, aim: float, retreat: int) -> void:
	var id := _authorized_sender()
	if id != 0:
		_accept_pose(id, serial, sequence, point, facing, aim, retreat)

@rpc("any_peer", "call_remote", "reliable")
func _request_action(serial: int, sequence: int, point: Vector3, facing: float, aim: float, retreat: int,
		action: String, value: Variant, target: Vector3) -> void:
	var id := _authorized_sender()
	if id != 0:
		_act(id, serial, sequence, point, facing, aim, retreat, action, value, target)

@rpc("authority", "call_remote", "reliable")
func _entry_reply(ticket: int, serial: int, realm: String, rule: String, initial: Dictionary, detail: String) -> void:
	if _party.mode == "guest":
		_accept_entry(ticket, serial, realm, rule, initial, detail)

@rpc("authority", "call_remote", "unreliable_ordered")
func _arena_frame(serial: int, sequence: int, index: int, count: int, payload: PackedByteArray) -> void:
	if _party.mode != "guest" or serial != run_id or sequence <= _seen_frame:
		return
	var snapshot := _frame_reader.receive(sequence, index, count, payload)
	if not snapshot.is_empty():
		_receive_frame(serial, sequence, snapshot)

@rpc("authority", "call_remote", "reliable")
func _arena_reward(serial: int, receipt: Dictionary) -> void:
	if _party.mode == "guest":
		_accept_reward(serial, receipt)

@rpc("authority", "call_remote", "reliable")
func _arena_team_reward(serial: int, receipt: Dictionary) -> void:
	if _party.mode == "guest":
		_accept_team_reward(serial, receipt)

@rpc("authority", "call_remote", "reliable")
func _arena_defeat(serial: int, receipt_id: int) -> void:
	if _party.mode == "guest":
		_accept_defeat(serial, receipt_id)

@rpc("authority", "call_remote", "reliable")
func _arena_failure(serial: int, ticket: int, resources: Dictionary) -> void:
	if _party.mode == "guest":
		_accept_failure(serial, ticket, resources)

@rpc("authority", "call_remote", "reliable")
func _arena_cache(serial: int) -> void:
	if _party.mode == "guest" and serial > 0:
		cache_claimed.emit()

@rpc("authority", "call_remote", "reliable")
func _arena_jump_reply(serial: int, ticket: int, accepted: bool) -> void:
	if serial == run_id and jump_pending and ticket == _pending_jump:
		_pending_jump = 0
		jump_resolved.emit(accepted)

func _admit(peer_id: int, ticket: int, realm: String, rule: String, build: Dictionary) -> void:
	if _party.is_sailing(peer_id) or _party.practice_suspended(peer_id) \
			or not Data.Wishes.TOKEN_NAMES.has(realm) or (not rule.is_empty() and not Data.OATHS.has(rule)):
		_reply(peer_id, ticket, 0, realm, rule, {}, "请先回到地面，再进入秘境")
		return
	var arena: Arena
	for candidate: Arena in _arenas.values():
		if candidate.realm == realm:
			arena = candidate
			break
	if arena != null:
		var detail := ""
		if _assignments.get(peer_id, 0) == arena.serial:
			detail = "你已在本轮秘境，离场后可重新选择"
		elif arena.closed:
			detail = "本轮首领已倒下，无法加入。请等队友离场后再进入。"
		elif arena.rule != rule:
			detail = "队友正在进行%s，请选择相同的挑战规则" % Data.realm_rule_title(arena.rule)
		if not detail.is_empty():
			_reply(peer_id, ticket, 0, realm, rule, {}, detail)
			return
	if arena == null:
		_serial += 1
		arena = Arena.new()
		add_child(arena)
		arena.setup(realm, rule, _serial)
		_arenas[_serial] = arena
		arena.foe_defeated.connect(_reward_defeat.bind(arena.serial))
	if not arena.join(peer_id, _party.verified_combat_build(peer_id, build)):
		_if_empty_remove(arena.serial)
		_reply(peer_id, ticket, 0, realm, rule, {}, "本轮秘境人数已满，暂时无法加入")
		return
	_remove_actor(peer_id)
	_assignments[peer_id] = arena.serial
	_assignment_tickets[peer_id] = ticket
	var snapshot := arena.snapshot()
	snapshot["medicine_revisions"] = _party.medicine_revisions()
	_reply(peer_id, ticket, arena.serial, realm, rule, snapshot)
	_publish_room_runs()

func _reply(peer_id: int, ticket: int, serial: int, realm: String, rule: String, snapshot: Dictionary, detail := "") -> void:
	var initial := _public_bell_frame(snapshot) if _hides_bell_side(snapshot, peer_id) else snapshot
	if peer_id == 1:
		_accept_entry(ticket, serial, realm, rule, initial, detail)
	else:
		_entry_reply.rpc_id(peer_id, ticket, serial, realm, rule, initial, detail)

func _accept_entry(ticket: int, serial: int, realm: String, rule: String, initial: Dictionary, detail: String) -> void:
	if pending != ticket:
		return
	if serial == 0:
		pending = 0
		_pending_loadout.clear()
		notice.emit(detail)
		return
	var loadout := _pending_loadout.duplicate()
	_reset_view()
	_last_loadout = loadout
	run_id = serial
	_admitted_ticket = ticket
	# Earlier settlements arrive before this reply on the same reliable channel.
	if _admitted_run != serial:
		_admitted_run = serial
		_admitted_run_awarded = false
	_seen_frame = -1
	_reward_received = false
	entered.emit(realm, rule)
	_receive_frame(serial, 0, initial)

func _receive_frame(serial: int, sequence: int, snapshot: Dictionary) -> void:
	if serial != run_id or sequence <= _seen_frame:
		return
	var required := int(snapshot.get("medicine_revisions", {}).get(multiplayer.get_unique_id(), 0))
	if required > _party.medicine_revision:
		return
	_seen_frame = sequence
	frame = snapshot
	frame_changed.emit(frame)

func _accept_pose(peer_id: int, serial: int, sequence: int, point: Vector3, facing: float, aim: float, retreat: int) -> void:
	if _assignments.get(peer_id, 0) != serial or not _arenas.has(serial) or sequence <= int(_pose_sequences.get(peer_id, 0)):
		return
	_pose_sequences[peer_id] = sequence
	_arenas[serial].update_pose(peer_id, point, facing, aim, retreat)

func _act(peer_id: int, serial: int, sequence: int, point: Vector3, facing: float, aim: float, retreat: int,
		action: String, value: Variant, target: Vector3) -> void:
	if _assignments.get(peer_id, 0) != serial or not _arenas.has(serial):
		if action == "jump" and value is int:
			_reply_jump(peer_id, serial, value, false)
		elif action == "claim_team":
			_reply_team_reward(peer_id, serial, {})
		return
	_accept_pose(peer_id, serial, sequence, point, facing, aim, retreat)
	var arena := _arenas[serial]
	match action:
		"jump":
			if value is int:
				_queue_jump(peer_id, serial, value, target)
		"attack":
			if value is int and int(value) >= -1 and int(value) < Data.SKILL_KEYS.size():
				arena.attack(peer_id, int(value), target)
		"cast_bound":
			if value is Array and value.size() == 3 and value[0] is int and value[1] is String and value[2] is String:
				arena.cast_bound(peer_id, value[0], target, value[1], value[2])
		"attack_selected":
			if value is int and value > 0:
				arena.attack_selected(peer_id, value)
		"strike_bell_face":
			if value is Array and value.size() == 2 and value[0] is int and value[1] is int:
				arena.strike_bell_face(peer_id, value[0], value[1])
		"claim":
			var receipt := arena.claim(peer_id)
			if not receipt.is_empty():
				receipt["realm"] = arena.realm
				receipt["rule"] = arena.rule
			if peer_id == 1:
				_accept_reward(serial, receipt)
			else:
				_arena_reward.rpc_id(peer_id, serial, receipt)
		"claim_team":
			_complete_team_claim(peer_id, arena)
		"medicine":
			if value is String and arena.use_medicine(peer_id, value):
				_party.consume_medicine(peer_id, value)
		"restock":
			if value is String:
				arena.restock_medicine(peer_id, value)
		"cache":
			if arena.interact(peer_id, action):
				if peer_id == 1:
					cache_claimed.emit()
				else:
					_arena_cache.rpc_id(peer_id, serial)
		"rescue", "cargo", "bell", "bell_strike":
			arena.interact(peer_id, action)

func _queue_jump(peer_id: int, serial: int, ticket: int, target: Vector3) -> void:
	if not target.is_finite() or _jump_requests.has(peer_id) or ticket <= int(_jump_sequences.get(peer_id, 0)):
		_reply_jump(peer_id, serial, ticket, false)
		return
	_jump_sequences[peer_id] = ticket
	_jump_requests[peer_id] = {"serial": serial, "ticket": ticket, "target": target}

func _apply_jump_requests() -> void:
	for peer_id: int in _jump_requests.keys():
		var request := _jump_requests[peer_id]
		_jump_requests.erase(peer_id)
		var arena := _arenas.get(request.serial) as Arena
		var accepted: bool = _assignments.get(peer_id, 0) == request.serial and arena != null and arena.jump(peer_id, request.target)
		_reply_jump(peer_id, request.serial, request.ticket, accepted)

func _reply_jump(peer_id: int, serial: int, ticket: int, accepted: bool) -> void:
	if peer_id == 1:
		_arena_jump_reply(serial, ticket, accepted)
	elif _party.members.has(peer_id):
		_arena_jump_reply.rpc_id(peer_id, serial, ticket, accepted)

func _accept_reward(serial: int, receipt: Dictionary) -> void:
	if not _pending_claims.erase(serial) or not receipt.get("seed") is int:
		return
	if serial == _admitted_run:
		_admitted_run_awarded = true
	if serial == run_id:
		_reward_received = true
	receipt["serial"] = serial
	reward_received.emit(receipt)

func _complete_team_claim(opener: int, arena: Arena) -> void:
	var serial := arena.serial
	var receipts := arena.claim_and_return(opener)
	if receipts.is_empty():
		_reply_team_reward(opener, serial, {})
		return
	for id: int in receipts.keys():
		if _assignments.get(id, 0) != serial:
			receipts.erase(id)
			continue
		receipts[id]["realm"] = arena.realm
		receipts[id]["rule"] = arena.rule
		_remove_actor(id)
	for id: int in receipts:
		if id != 1:
			_reply_team_reward(id, serial, receipts[id])
	if receipts.has(1):
		_reply_team_reward(1, serial, receipts[1])
	_publish_room_runs()

func _reply_team_reward(peer_id: int, serial: int, receipt: Dictionary) -> void:
	if peer_id == 1:
		_accept_team_reward(serial, receipt)
	elif _party.members.has(peer_id):
		_arena_team_reward.rpc_id(peer_id, serial, receipt)

func _accept_team_reward(serial: int, receipt: Dictionary) -> void:
	if receipt.is_empty():
		if _pending_claims.erase(serial) and serial == run_id:
			notice.emit("请清除余敌，并靠近首领宝匣")
		return
	if serial <= 0 or serial != _admitted_run or not receipt.get("seed") is int or not receipt.get("award") is bool:
		return
	var award := bool(receipt.award) and not _admitted_run_awarded
	_admitted_run = 0
	_admitted_ticket = 0
	_admitted_run_awarded = false
	_pending_claims.erase(serial)
	var return_to_origin := serial == run_id
	var next_entry := pending if return_to_origin else 0
	var next_loadout := _pending_loadout.duplicate() if next_entry > 0 else {}
	if return_to_origin:
		_reset_view()
	if award or return_to_origin:
		receipt["serial"] = serial
		receipt["team"] = true
		receipt["award"] = award
		receipt["return_to_origin"] = return_to_origin
		reward_received.emit(receipt)
	# A queued entry can follow the completed run on the same reliable channel.
	_restore_pending_entry(next_entry, next_loadout)

func _accept_failure(serial: int, ticket: int, resources: Dictionary) -> void:
	if serial <= 0 or serial != _admitted_run or ticket != _admitted_ticket:
		return
	_admitted_run = 0
	_admitted_ticket = 0
	_admitted_run_awarded = false
	_pending_claims.erase(serial)
	if serial != run_id:
		return
	var next_entry := pending
	var next_loadout := _pending_loadout.duplicate()
	_reset_view()
	failed.emit(resources)
	_restore_pending_entry(next_entry, next_loadout)

func _restore_pending_entry(ticket: int, loadout: Dictionary) -> void:
	if ticket > 0 and ticket == _tickets and pending == 0 and run_id == 0 and _party.mode == "guest":
		pending = ticket
		_pending_loadout = loadout

func _reward_defeat(eligible_peers: Array[int], serial: int) -> void:
	_defeat_receipt += 1
	var receipt_id := _defeat_receipt
	for peer_id in eligible_peers:
		if peer_id != 1 and _assignments.get(peer_id, 0) == serial and _party.members.has(peer_id):
			_arena_defeat.rpc_id(peer_id, serial, receipt_id)
	if 1 in eligible_peers and _assignments.get(1, 0) == serial:
		_accept_defeat(serial, receipt_id)

func _accept_defeat(serial: int, receipt_id: int) -> void:
	# Receipts and entry replies share the reliable channel, also when the local view just closed.
	if serial <= 0 or serial != _admitted_run or receipt_id <= _seen_defeat_receipt:
		return
	_seen_defeat_receipt = receipt_id
	defeat_rewarded.emit()

func _apply_loadout(peer_id: int, serial: int, loadout: Dictionary) -> void:
	if _assignments.get(peer_id, 0) != serial or not _arenas.has(serial):
		return
	var arena := _arenas[serial]
	if arena.update_loadout(peer_id, loadout) and loadout.has("cultivation_rank"):
		_party.remember_proficiency_rank(peer_id, arena.actors[peer_id].cultivation_rank)

func _process_weapon_switch(peer_id: int, serial: int, ticket: int, loadout: Dictionary) -> void:
	var accepted := false
	var canonical: Dictionary = {}
	if _assignments.get(peer_id, 0) == serial and _arenas.has(serial):
		var arena := _arenas[serial]
		if ticket > _weapon_switch_seen.get(peer_id, 0):
			_weapon_switch_seen[peer_id] = ticket
			accepted = arena.switch_prepared_weapon(peer_id, loadout)
		var actor := arena.actors.get(peer_id) as Arena.Fighter
		if actor != null:
			canonical = actor.loadout_snapshot()
	if peer_id == 1:
		_accept_weapon_switch(serial, ticket, accepted, canonical)
	else:
		_weapon_switch_reply.rpc_id(peer_id, serial, ticket, accepted, canonical)

func _accept_weapon_switch(serial: int, ticket: int, accepted: bool, loadout: Dictionary) -> void:
	if not _matches_weapon_switch(serial, ticket):
		return
	_weapon_switch_pending = 0
	_weapon_switch_run = 0
	if not loadout.is_empty():
		_last_loadout.merge(loadout.duplicate(true), true)
		_confirmed_preparation = {"prepared": _last_loadout.prepared, "weapon": _last_loadout.weapon}
	weapon_switch_resolved.emit(ticket, accepted)

func _remove_actor(peer_id: int) -> void:
	if not _assignments.has(peer_id):
		return
	var serial := _assignments[peer_id]
	_assignments.erase(peer_id)
	_assignment_tickets.erase(peer_id)
	_pose_sequences.erase(peer_id)
	_jump_sequences.erase(peer_id)
	_jump_requests.erase(peer_id)
	_arenas[serial].part(peer_id)
	_if_empty_remove(serial)

func _if_empty_remove(serial: int) -> void:
	var arena := _arenas[serial]
	if arena.actors.is_empty():
		_arenas.erase(serial)
		arena.queue_free()
