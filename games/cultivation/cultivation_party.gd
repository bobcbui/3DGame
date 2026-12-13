extends Node

signal state_changed(info: Dictionary)
signal guest_arrived(point: Vector3, facing: float)
signal guest_returned(point: Vector3, facing: float)
signal ferry_departed(side: int, lane: int, serial: int)
signal ferry_arrived(shore: int, serial: int)
signal ferry_denied
signal city_arrived(origin: String, destination: String, returning: bool)
signal city_travel_denied(detail: String)
signal medicine_used(id: String)
signal proficiency_applied(peer_id: int, levels: Dictionary)
signal proficiency_resolved(ticket: int, id: String, accepted: bool, levels: Dictionary)

const Address := preload("res://games/cultivation/cultivation_party_address.gd")
const AvatarView := preload("res://games/cultivation/cultivation_party_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const FerryView := preload("res://games/cultivation/cultivation_ferry_view.gd")
const Journey := Data.Journey
const CAPACITY := 4
const UPDATE_INTERVAL := 1.0 / 24.0
const TIMEOUT := 8.0
const MAX_TRAVEL := 26.0

var mode := "offline"
var message := ""
var port := Address.DEFAULT_PORT
var address := ""
var remotes: Dictionary[int, AvatarView] = {}
var members: Dictionary[int, Dictionary] = {}
var ferry_rides: Dictionary[int, Dictionary] = {}
var ferry_pending := false
var travel_pending: bool:
	get: return ferry_pending or city_travel_pending
var city_travel_pending: bool:
	get: return _city_request > 0
var city_gate_at: Callable
var city_landing: Callable
var allow_city_travel: Callable
var medicine_revision := 0
var can_refund_proficiency: Callable
var _medicine_receipts: Dictionary[int, Array] = {}
# Keep confirmed levels when a member moves between world and realm fighters.
var _proficiency: Dictionary[int, Dictionary] = {}
var _sent_proficiency_rank := -1
var _sent_lessons: Dictionary = {}
var _endpoints: Array[String] = []
var _api: SceneMultiplayer
var _transport: ENetMultiplayerPeer
var _scope: NodePath
var _world: Node3D
var _ferry_view: Node3D
var _ferry_landing: Callable
var _ferry_boarding_allowed: Callable
var _local_pose: Callable
var _valid_transfer: Callable
var _config_path := ""
var _local_identity: Dictionary = {}
var _poses: Dictionary[int, Dictionary] = {}
var _practice_scopes: Dictionary[int, int] = {}
var _local_practice := false
var _combat_landings: Dictionary[int, int] = {}
var _pending: Dictionary[int, float] = {}
var _mirror_jumps: Dictionary[int, int] = {}
var _rides: Dictionary[int, Dictionary] = {}
var _rendered_riders: Dictionary[int, bool] = {}
var _ferry_serial := 0
var _ferry_frame_time := 0.0
var _render_sequence := 0
var _last_world := Vector3.ZERO
var _last_facing := 0.0
var _return_point := Vector3.ZERO
var _return_facing := 0.0
var _return_checkpoint := Vector2.INF
var _time := 0.0
var _accumulated := 0.0
var _last_server := 0.0
var _sequence := 0
var _seen_frame := 0
var _jump := 0
var _city_ticket := 0
var _city_request := 0
var _city_seen: Dictionary[int, int] = {}

func _ready() -> void:
	_scope = get_parent().get_path()
	_api = SceneMultiplayer.new()
	_api.server_relay = false
	get_tree().set_multiplayer(_api, _scope)
	_api.peer_connected.connect(_peer_connected)
	_api.peer_disconnected.connect(_peer_gone)
	_api.connected_to_server.connect(_connected)
	_api.connection_failed.connect(_connection_failed)
	_api.server_disconnected.connect(_server_gone)

func setup(world: Node3D, pose_reader: Callable, transfer_validator: Callable, config_path: String,
		ferry_view: Node3D, ferry_landing: Callable, ferry_boarding_allowed: Callable) -> void:
	_world = world
	_local_pose = pose_reader
	_valid_transfer = transfer_validator
	_ferry_view = ferry_view
	_ferry_landing = ferry_landing
	_ferry_boarding_allowed = ferry_boarding_allowed
	_config_path = config_path
	if not config_path.is_empty():
		var stored := Profile.read_record(config_path)
		if stored.get("format") == "morph-cultivation-party":
			var last_port: Variant = stored.get("port")
			if (last_port is int or last_port is float) and float(last_port) >= 1.0 and float(last_port) <= 65535.0:
				port = int(last_port)
			var last_address: Variant = stored.get("address")
			if last_address is String and not Address.parse(last_address).is_empty():
				address = last_address

func update_identity(profile: Dictionary, outfit: Dictionary, weapon: String, muted: Array[String]) -> void:
	var identity := _clean_identity({"profile": profile, "outfit": outfit, "weapon": weapon, "muted": muted})
	if identity.is_empty() or identity == _local_identity:
		return
	_local_identity = identity
	if mode == "host":
		members[1] = identity
		_publish_members()
	elif mode == "guest":
		_submit_identity.rpc_id(1, _local_identity)

func mark_teleport() -> void:
	if _local_practice:
		return
	_jump += 1
	if mode == "host" and _poses.has(1):
		_poses[1].erase("jumping")
		_poses[1].erase("dashing")

func teleport_revision() -> int:
	return _jump

func set_local_practice(active: bool, scope := -1) -> void:
	_local_practice = active
	if scope >= 0:
		_jump = maxi(_jump, scope)

func practice_suspended(peer_id: int) -> bool:
	return _practice_scopes.has(peer_id)

func suspend_practice_pose(peer_id: int, point: Vector3, facing: float, scope: int) -> bool:
	var current := ground_pose(peer_id)
	if current.is_empty() or int(current.get("jump", -1)) != scope or not _valid_pose(point, facing):
		return false
	var previous: Dictionary = _poses.get(peer_id, {})
	_practice_scopes[peer_id] = scope
	_poses[peer_id] = _pose(point, facing, false, int(previous.get("sequence", 0)), scope)
	clear_combat_displacement(peer_id)
	return true

func resume_practice_pose(peer_id: int, scope: int, retreat_revision: int) -> bool:
	if mode != "host" or not _practice_scopes.has(peer_id) or scope != _practice_scopes[peer_id] + 1:
		return false
	var pose := _poses[peer_id]
	pose.world = true
	pose.jump = scope
	pose.received = _time
	pose["retreat_revision"] = retreat_revision
	_practice_scopes.erase(peer_id)
	return true

func board_ferry(side: int) -> void:
	if _local_practice or travel_pending or mode not in ["host", "guest"]:
		return
	ferry_pending = true
	var pose: Dictionary = _local_pose.call()
	if mode == "host":
		_try_board(1, side, pose)
	else:
		_sequence += 1
		_ferry_intent.rpc_id(1, side, pose.point, pose.facing, _sequence, _jump, int(pose.get("retreat_revision", 0)))

func request_city_travel(origin: String, destination: String) -> bool:
	if _local_practice or travel_pending or mode not in ["host", "guest"] or not _local_pose.call().get("world", false):
		return false
	_city_ticket += 1
	_city_request = _city_ticket
	if mode == "host":
		_resolve_city_travel(1, _city_request, origin, destination, {})
	elif rpc_id(1, &"_city_intent", _city_request, origin, destination, capture_ground_intent()) != OK:
		_city_request = 0
		return false
	return true

@rpc("any_peer", "call_remote", "reliable")
func _city_intent(ticket: int, origin: String, destination: String, intent: Dictionary) -> void:
	var id := _api.get_remote_sender_id()
	if mode == "host" and id > 1 and members.has(id):
		_resolve_city_travel(id, ticket, origin, destination, intent)

func _resolve_city_travel(id: int, ticket: int, origin: String, destination: String, intent: Dictionary) -> void:
	if ticket <= _city_seen.get(id, 0):
		return
	_city_seen[id] = ticket
	var returning := origin.is_empty() and destination.is_empty()
	var pose := _city_travel_pose(id, intent, returning)
	var detail := ""
	if pose.is_empty():
		detail = "请先回到地面，再使用九城传送"
	elif returning:
		destination = Data.nearest_city(Vector2(pose.point.x, pose.point.z))
	elif not Data.Cities.SITES.has(origin) or not Data.Cities.SITES.has(destination) or origin == destination \
			or city_gate_at.call(pose.point) != origin:
		detail = "请在对应的主城阵台选择另一座主城"
	if not detail.is_empty() or destination.is_empty():
		_reply_city_travel(id, ticket, origin, "", -1, detail)
		return
	var scope := maxi(int(pose.jump), int(intent.get("jump", _jump))) + 1
	if id != 1:
		# Advance the room pose before confirmation so older walking frames cannot move the avatar back.
		var retreat := int(pose.get("retreat_revision", 0))
		clear_combat_displacement(id)
		_poses[id] = _pose(city_landing.call(destination), PI, true, int(pose.sequence), scope)
		_poses[id]["retreat_revision"] = retreat
	_reply_city_travel(id, ticket, origin, destination, scope, "")

func _city_travel_pose(id: int, intent: Dictionary, returning: bool) -> Dictionary:
	if is_sailing(id) or practice_suspended(id) or not bool(allow_city_travel.call(id)):
		return {}
	if id == 1:
		return ground_pose(id)
	if not _poses.has(id) or not _valid_ground_intent(intent):
		return {}
	var stored := _poses[id]
	var scope: int = intent.jump
	if scope < int(stored.jump) or scope >= 2147483647:
		return {}
	if not stored.world and (scope == int(stored.jump) or not bool(_valid_transfer.call(intent.point))):
		return {}
	var last := ground_pose(id)
	var pose := resolve_ground_intent(id, intent)
	# A recall can recover from a local landing the room did not accept.
	return last if returning and pose.is_empty() else pose

func _reply_city_travel(id: int, ticket: int, origin: String, destination: String, scope: int, detail: String) -> void:
	if id == 1:
		_accept_city_travel(ticket, origin, destination, scope, detail)
	else:
		_city_trip_reply.rpc_id(id, ticket, origin, destination, scope, detail)

@rpc("authority", "call_remote", "reliable")
func _city_trip_reply(ticket: int, origin: String, destination: String, scope: int, detail: String) -> void:
	if mode == "guest":
		_accept_city_travel(ticket, origin, destination, scope, detail)

func _accept_city_travel(ticket: int, origin: String, destination: String, scope: int, detail: String) -> void:
	if ticket != _city_request:
		return
	_city_request = 0
	if not Data.Cities.SITES.has(destination) or scope <= _jump:
		city_travel_denied.emit(detail if not detail.is_empty() else "传送未确认，请重新选择")
		return
	# The normal local teleport advances the remaining step to the room's revision.
	_jump = scope - 1
	city_arrived.emit(origin, destination, origin.is_empty())

func is_sailing(peer_id: int) -> bool:
	return _rides.has(peer_id) if mode == "host" else ferry_rides.has(peer_id)

func ground_pose(peer_id: int) -> Dictionary:
	if mode != "host" or not members.has(peer_id) or is_sailing(peer_id) or practice_suspended(peer_id):
		return {}
	var use_local := peer_id == 1 and not _local_practice
	var pose: Dictionary = _local_pose.call() if use_local else _poses.get(peer_id, {})
	if use_local:
		pose["jump"] = _jump
	return pose if pose.get("world", false) else {}

func capture_ground_intent() -> Dictionary:
	var local: Dictionary = _local_pose.call()
	_sequence += 1
	return {"point": local.point, "facing": local.facing, "sequence": _sequence, "jump": _jump,
		"retreat_revision": int(local.get("retreat_revision", 0))}

func resolve_ground_intent(peer_id: int, intent: Dictionary) -> Dictionary:
	if mode != "host" or not _poses.has(peer_id) or is_sailing(peer_id) or not _valid_ground_intent(intent):
		return {}
	var previous := _poses[peer_id]
	if int(intent.sequence) > int(previous.sequence):
		_receive_pose(peer_id, intent.point, intent.facing, true, intent.sequence, intent.jump, intent.retreat_revision)
		if int(_poses[peer_id].sequence) != int(intent.sequence):
			return {}
	# A newer walking sample is fine, but an action must never cross a later teleport.
	var current := ground_pose(peer_id)
	return current if int(current.get("jump", -1)) == int(intent.jump) else {}

func _valid_ground_intent(intent: Dictionary) -> bool:
	return intent.size() == 5 and intent.get("point") is Vector3 and intent.get("facing") is float \
		and intent.get("sequence") is int and intent.get("jump") is int and intent.get("retreat_revision") is int \
		and _valid_pose(intent.point, intent.facing)

func authorize_combat_displacement(peer_id: int, point: Vector3, revision: int) -> void:
	if mode != "host" or peer_id <= 1 or not _poses.has(peer_id):
		return
	var pose := _poses[peer_id]
	if not pose.world or not _valid_pose(point, pose.facing):
		return
	pose["point"] = point
	pose["received"] = _time
	pose["retreat_revision"] = revision
	_combat_landings[peer_id] = revision

func set_combat_jump(peer_id: int, point: Vector3, facing: float, active: bool, scope: int) -> void:
	_set_combat_motion(peer_id, point, facing, active, scope, "jumping")

func set_combat_dash(peer_id: int, point: Vector3, facing: float, active: bool, scope: int) -> void:
	_set_combat_motion(peer_id, point, facing, active, scope, "dashing")

func _set_combat_motion(peer_id: int, point: Vector3, facing: float, active: bool, scope: int, motion: String) -> void:
	if mode != "host" or not _poses.has(peer_id):
		return
	var pose := _poses[peer_id]
	if int(pose.jump) != scope and (active or scope != -1):
		return
	if not active:
		pose.erase(motion)
	elif pose.world and _valid_pose(point, facing):
		pose[motion] = true
		pose["point"] = point
		pose["facing"] = facing
		pose["received"] = _time

static func _in_combat_motion(pose: Dictionary) -> bool:
	return pose.get("jumping", false) or pose.get("dashing", false)

func clear_combat_displacement(peer_id: int) -> void:
	_combat_landings.erase(peer_id)
	if _poses.has(peer_id):
		_poses[peer_id].erase("retreat_revision")
		_poses[peer_id].erase("jumping")
		_poses[peer_id].erase("dashing")

func medicine_revisions() -> Dictionary:
	var revisions := {}
	for id: int in _medicine_receipts:
		revisions[id] = _medicine_receipts[id].size()
	return revisions

func consume_medicine(peer_id: int, item: String) -> void:
	if mode != "host" or not members.has(peer_id) or not Data.Equipment.CONSUMABLES.has(item):
		return
	if not _medicine_receipts.has(peer_id):
		_medicine_receipts[peer_id] = []
	var history: Array = _medicine_receipts[peer_id]
	history.append(item)
	if peer_id == 1:
		_apply_medicine_receipt(history.size(), item)
	else:
		_medicine_receipt.rpc_id(peer_id, history.size(), item)

func verified_medicine_stock(peer_id: int, build: Dictionary) -> Dictionary:
	var history: Array = _medicine_receipts.get(peer_id, [])
	var revision: Variant = build.get("medicine_revision", 0)
	var observed := clampi(int(revision), 0, history.size()) if revision is int else 0
	var raw_stock: Variant = build.get("medicines")
	if not raw_stock is Dictionary or observed == history.size():
		return build
	var corrected := build.duplicate()
	var stock: Dictionary = raw_stock.duplicate()
	for index in range(observed, history.size()):
		var item: String = history[index]
		var count: Variant = stock.get(item, 0)
		stock[item] = maxi(0, int(clampf(float(count), 0.0, 1e6)) - 1) if (count is int or count is float) and is_finite(float(count)) else 0
	corrected["medicines"] = stock
	return corrected

func verified_combat_build(peer_id: int, build: Dictionary) -> Dictionary:
	var verified := verified_medicine_stock(peer_id, build)
	if not _proficiency.has(peer_id) and not verified.has("skill_levels"):
		return verified
	var rank: Variant = verified.get("cultivation_rank", 0)
	var initial: int = rank if rank is int and rank in range(Data.RANKS.size()) else 0
	_remember_proficiency(peer_id, initial, verified.get("skill_levels"))
	var record := _proficiency[peer_id]
	verified = verified.duplicate()
	verified["skill_levels"] = record.levels.duplicate()
	verified["cultivation_rank"] = record.rank
	return verified

func remember_proficiency_rank(peer_id: int, rank: int) -> void:
	if _proficiency.has(peer_id):
		var record := _proficiency[peer_id]
		record.rank = maxi(int(record.rank), rank)

func sync_proficiency(rank: int, levels: Dictionary) -> void:
	if mode not in ["host", "guest"]:
		return
	var lessons := {}
	for id: String in levels:
		if id not in Data.STARTER_ARTS:
			lessons[id] = 1
	if rank == _sent_proficiency_rank and lessons == _sent_lessons:
		return
	if mode == "host":
		_remember_proficiency(1, rank, levels)
	elif rpc_id(1, &"_proficiency_build", rank, levels if _sent_proficiency_rank < 0 else lessons) != OK:
		return
	_sent_lessons = lessons
	_sent_proficiency_rank = rank

@rpc("any_peer", "call_remote", "reliable")
func _proficiency_build(rank: int, levels: Dictionary) -> void:
	var id := _api.get_remote_sender_id()
	if mode == "host" and id > 1 and members.has(id) and rank in range(Data.RANKS.size()):
		_remember_proficiency(id, rank, levels)

func _remember_proficiency(peer_id: int, rank: int, levels: Variant) -> void:
	if not _proficiency.has(peer_id):
		_proficiency[peer_id] = {"rank": rank, "ticket": 0, "levels": Data.normal_skill_levels(levels, rank)}
	else:
		remember_proficiency_rank(peer_id, rank)
		var record := _proficiency[peer_id]
		var changed := false
		if levels is Dictionary:
			for id: String in Data.SKILLS:
				if id not in Data.STARTER_ARTS and levels.get(id) == 1 and not record.levels.has(id):
					record.levels[id] = 1
					changed = true
		if changed:
			proficiency_applied.emit(peer_id, record.levels)

func request_proficiency(ticket: int, id: String, expected: int, invest: bool) -> bool:
	if mode == "host":
		_apply_proficiency(1, ticket, id, expected, invest)
		return true
	return mode == "guest" and rpc_id(1, &"_proficiency_intent", ticket, id, expected, invest) == OK

@rpc("any_peer", "call_remote", "reliable")
func _proficiency_intent(ticket: int, id: String, expected: int, invest: bool) -> void:
	var peer_id := _api.get_remote_sender_id()
	if mode == "host" and peer_id > 1 and members.has(peer_id):
		_apply_proficiency(peer_id, ticket, id, expected, invest)

func _apply_proficiency(peer_id: int, ticket: int, id: String, expected: int, invest: bool) -> void:
	var record: Dictionary = _proficiency.get(peer_id, {})
	var accepted := false
	if not record.is_empty() and ticket > int(record.ticket):
		record.ticket = ticket
		if not practice_suspended(peer_id) and (invest or bool(can_refund_proficiency.call(peer_id))):
			accepted = Data.change_skill_proficiency(record.levels, record.rank, id, expected, invest)
			if accepted:
				proficiency_applied.emit(peer_id, record.levels)
	var levels: Dictionary = record.get("levels", {}).duplicate()
	if peer_id == 1:
		proficiency_resolved.emit(ticket, id, accepted, levels)
	else:
		_proficiency_reply.rpc_id(peer_id, ticket, id, accepted, levels)

@rpc("authority", "call_remote", "reliable")
func _proficiency_reply(ticket: int, id: String, accepted: bool, levels: Dictionary) -> void:
	if mode == "guest":
		proficiency_resolved.emit(ticket, id, accepted, levels)

@rpc("authority", "call_remote", "reliable")
func _medicine_receipt(revision: int, item: String) -> void:
	if mode == "guest":
		_apply_medicine_receipt(revision, item)

func _apply_medicine_receipt(revision: int, item: String) -> void:
	if revision == medicine_revision + 1 and Data.Equipment.CONSUMABLES.has(item):
		medicine_revision = revision
		medicine_used.emit(item)

func status() -> Dictionary:
	var rows: Array[Dictionary] = []
	for id: int in members:
		rows.append({"id": id, "name": members[id].profile.name, "host": id == 1})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return {"mode": mode, "message": message, "port": port, "address": address, "members": rows, "endpoints": _endpoints.duplicate()}

func host_game(room_port: int) -> Error:
	if mode != "offline":
		return ERR_ALREADY_IN_USE
	if room_port < 1 or room_port > 65535:
		return _fail(ERR_INVALID_PARAMETER, "端口应在 1 到 65535 之间")
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(room_port, CAPACITY - 1, 2)
	if error != OK:
		return _fail(error, "无法开启房间，请检查本机端口是否已占用")
	port = room_port
	_endpoints = Address.local_addresses(port)
	mode = "host"
	members[1] = _local_identity
	var pose: Dictionary = _local_pose.call()
	_last_world = pose.point
	_last_facing = pose.facing
	_activate(peer)
	_save_config()
	_emit("房间已开启")
	return OK

func join_game(endpoint: String) -> Error:
	if mode != "offline":
		return ERR_ALREADY_IN_USE
	var parsed := Address.parse(endpoint)
	if parsed.is_empty():
		return _fail(ERR_INVALID_PARAMETER, "请输入房主地址或地址:端口")
	var peer := ENetMultiplayerPeer.new()
	var error := _connect_link_local(peer, parsed) if Address.is_link_local(parsed.host) else peer.create_client(parsed.host, parsed.port, 2)
	if error != OK:
		var detail := "没有找到可用于该地址的本地网卡" if error == ERR_DOES_NOT_EXIST and Address.is_link_local(parsed.host) else "无法连接该地址，请检查输入"
		return _fail(error, detail)
	var pose: Dictionary = _local_pose.call()
	_return_point = pose.point
	_return_facing = pose.get("view", pose.facing)
	_return_checkpoint = pose.get("journey_ground", Vector2(_return_point.x, _return_point.z))
	address = endpoint.strip_edges()
	mode = "connecting"
	_activate(peer)
	_save_config()
	_emit("正在连接房间…")
	return OK

func guest_checkpoint() -> Dictionary:
	if mode != "guest":
		return {}
	return {"point": _return_checkpoint, "facing": _return_facing}

func leave_game(restore_guest := true) -> void:
	match mode:
		"host":
			for id: int in members:
				if id != 1:
					_closing.rpc_id(id)
			_transport.host.flush()
			_end("房间已关闭", false)
		"guest":
			_end("已离队，返回加入前的位置", restore_guest)
		"connecting":
			_end("已取消连接", false)

func _activate(peer: ENetMultiplayerPeer) -> void:
	_transport = peer
	_api.multiplayer_peer = peer
	_last_server = _time
	_accumulated = 0.0
	_sequence = 0
	_seen_frame = 0

func _end(detail: String, restore_guest: bool) -> void:
	var return_guest := mode == "guest" and restore_guest
	mode = "offline"
	if _transport != null:
		_transport.close()
		_transport = null
	_api.multiplayer_peer = OfflineMultiplayerPeer.new()
	for remote in remotes.values():
		remote.hide()
		remote.queue_free()
	remotes.clear()
	_mirror_jumps.clear()
	for id: int in _rendered_riders:
		FerryView.clear_passenger(_ferry_view, id)
	_rendered_riders.clear()
	_rides.clear()
	ferry_rides.clear()
	ferry_pending = false
	_city_request = 0
	_city_seen.clear()
	_medicine_receipts.clear()
	_proficiency.clear()
	_sent_proficiency_rank = -1
	_sent_lessons.clear()
	medicine_revision = 0
	members.clear()
	_poses.clear()
	_practice_scopes.clear()
	_local_practice = false
	_combat_landings.clear()
	_pending.clear()
	_endpoints.clear()
	if return_guest:
		guest_returned.emit(_return_point, _return_facing)
	_emit(detail)

func _process(delta: float) -> void:
	if mode == "offline":
		return
	_time += delta
	if mode in ["connecting", "guest"] and _time - _last_server > TIMEOUT:
		_end("连接超时，已返回单人世界", mode == "guest")
		return
	if mode == "connecting":
		return
	if mode == "host":
		for id: int in _pending.keys():
			if _time > _pending[id]:
				_pending.erase(id)
				_transport.disconnect_peer(id)
		_tick_ferries()
	_accumulated += delta
	if _accumulated < UPDATE_INTERVAL:
		if not ferry_rides.is_empty():
			_sync_remotes()
		return
	_accumulated = fmod(_accumulated, UPDATE_INTERVAL)
	_sequence += 1
	var pose: Dictionary = _local_pose.call()
	if mode == "host":
		if not _rides.has(1) and not _local_practice and not practice_suspended(1):
			var current: Dictionary = _poses.get(1, {})
			if pose.world and _in_combat_motion(current) and int(current.jump) == _jump:
				current["sequence"] = _sequence
			else:
				_poses[1] = _pose(pose.point, pose.facing, pose.world, _sequence, _jump)
		if pose.world and not _local_practice and not practice_suspended(1):
			_last_world = pose.point
			_last_facing = pose.facing
		_publish_ferry_frame()
		var grounded := _poses.duplicate()
		for id: int in _rides:
			grounded.erase(id)
		for id: int in members:
			if id != 1:
				_room_frame.rpc_id(id, _sequence, grounded, ferry_rides)
		_sync_remotes()
	else:
		if not _local_practice and int(pose.get("ferry", 0)) == 0:
			_submit_pose.rpc_id(1, pose.point, pose.facing, pose.world, _sequence, _jump, int(pose.get("retreat_revision", 0)))
		_sync_remotes()

func _peer_connected(id: int) -> void:
	if mode == "host":
		_pending[id] = _time + TIMEOUT

func _peer_gone(id: int) -> void:
	if mode == "host":
		_pending.erase(id)
		clear_combat_displacement(id)
		_poses.erase(id)
		_practice_scopes.erase(id)
		_rides.erase(id)
		ferry_rides.erase(id)
		_medicine_receipts.erase(id)
		_city_seen.erase(id)
		_proficiency.erase(id)
		if members.erase(id):
			_publish_members()

func _connected() -> void:
	if mode == "connecting":
		_last_server = _time
		_hello.rpc_id(1, _local_identity.merged({"world_seed": Data.Frontier.Landform.world_seed}))

func _connection_failed() -> void:
	if mode == "connecting":
		_end("连接失败，请检查房主地址和端口", false)

func _server_gone() -> void:
	if mode in ["connecting", "guest"]:
		_end("房主已断开，已返回单人世界", mode == "guest")

@rpc("any_peer", "call_remote", "reliable")
func _hello(raw: Dictionary) -> void:
	var id := _api.get_remote_sender_id()
	if mode != "host" or not _pending.has(id):
		return
	if int(raw.get("world_seed", Data.Frontier.Landform.DEFAULT_SEED)) != Data.Frontier.Landform.world_seed:
		_seed_mismatch.rpc_id(id, Data.Frontier.Landform.world_seed)
		return
	_pending.erase(id)
	var identity := _clean_identity(raw)
	if identity.is_empty() or members.size() >= CAPACITY:
		_transport.disconnect_peer(id)
		return
	members[id] = identity
	var angle := TAU * float(members.size() - 2) / float(CAPACITY - 1)
	var point := _last_world + Vector3(cos(angle) * 1.35, 0.0, sin(angle) * 1.35)
	var arrival := Data.Yunling.clamp_ground(Vector2(point.x, point.z), Data.MAP_LIMIT)
	point.x = arrival.x
	point.z = arrival.y
	_poses[id] = _pose(point, _last_facing, true, 0, 0)
	_welcome.rpc_id(id, members, point, _last_facing)
	_publish_members()

@rpc("authority", "call_remote", "reliable")
func _seed_mismatch(host_seed: int) -> void:
	if mode == "connecting":
		_end("地形种子不同。房主的世界种子为 %d。" % host_seed, false)

@rpc("authority", "call_remote", "reliable")
func _welcome(roster: Dictionary, point: Vector3, facing: float) -> void:
	if mode != "connecting" or not _valid_pose(point, facing) or not _receive_members(roster):
		return
	mode = "guest"
	_last_server = _time
	guest_arrived.emit(point, facing)
	if members[_api.get_unique_id()] != _local_identity:
		_submit_identity.rpc_id(1, _local_identity)
	_emit("已加入房间")

@rpc("any_peer", "call_remote", "reliable")
func _submit_identity(raw: Dictionary) -> void:
	var id := _api.get_remote_sender_id()
	if mode != "host" or not members.has(id):
		return
	var identity := _clean_identity(raw)
	if not identity.is_empty() and members[id] != identity:
		members[id] = identity
		_publish_members()

@rpc("authority", "call_remote", "reliable")
func _room_members(roster: Dictionary) -> void:
	if mode == "guest" and _receive_members(roster):
		_sync_remotes(true)
		_emit(message)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _submit_pose(point: Vector3, facing: float, world: bool, sequence: int, jump: int, retreat: int) -> void:
	var id := _api.get_remote_sender_id()
	if mode == "host" and members.has(id):
		_receive_pose(id, point, facing, world, sequence, jump, retreat)

func _receive_pose(id: int, point: Vector3, facing: float, world: bool, sequence: int, jump: int, retreat: int) -> void:
	if _rides.has(id) or practice_suspended(id) or not _poses.has(id) or not _valid_pose(point, facing):
		return
	var previous: Dictionary = _poses[id]
	if sequence <= int(previous.sequence) or jump < int(previous.jump):
		return
	var last_point: Vector3 = previous.point
	if world:
		if _in_combat_motion(previous) and jump == int(previous.jump):
			previous["sequence"] = sequence
			return
		if _combat_landings.has(id) and jump == int(previous.jump) and retreat != _combat_landings[id]:
			return
		var distance := Vector2(point.x - last_point.x, point.z - last_point.z).length()
		var allowance := 0.65 + MAX_TRAVEL * clampf(_time - float(previous.received), UPDATE_INTERVAL, 0.5)
		var far_travel := distance > allowance and (int(previous.sequence) != 0 or distance > 5.0)
		if far_travel and (jump == int(previous.jump) or not bool(_valid_transfer.call(point))):
			return
		_poses[id] = _pose(point, facing, true, sequence, jump)
		_poses[id]["retreat_revision"] = int(previous.get("retreat_revision", 0))
		_combat_landings.erase(id)
	else:
		# The last approved world anchor remains available while the teammate is in a private activity.
		previous.world = false
		previous.sequence = sequence
		previous.received = _time
		clear_combat_displacement(id)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _room_frame(frame: int, poses: Dictionary, rides: Dictionary) -> void:
	if mode != "guest" or frame <= _seen_frame or poses.size() > CAPACITY or rides.size() > CAPACITY:
		return
	_seen_frame = frame
	_last_server = _time
	for id: int in members:
		var pose: Variant = poses.get(id)
		if pose is Dictionary and pose.get("point") is Vector3 and pose.get("facing") is float \
			and pose.get("world") is bool and pose.get("sequence") is int and pose.get("jump") is int \
			and _valid_pose(pose.point, pose.facing):
			_poses[id] = pose
	_receive_ferry_frame(rides)
	_sync_remotes()

@rpc("any_peer", "call_remote", "reliable")
func _ferry_intent(side: int, point: Vector3, facing: float, sequence: int, jump: int, retreat: int) -> void:
	var id := _api.get_remote_sender_id()
	if mode != "host" or id <= 1 or not members.has(id):
		return
	# This reliable intent can arrive before the first normal pose after a return to the bank.
	_receive_pose(id, point, facing, true, sequence, jump, retreat)
	_try_board(id, side, _poses.get(id, {}))

@rpc("authority", "call_remote", "reliable")
func _ferry_departure(side: int, lane: int, serial: int) -> void:
	if mode == "guest" and ferry_pending:
		_confirm_departure(side, lane, serial)

@rpc("authority", "call_remote", "reliable")
func _ferry_landing_notice(shore: int, serial: int) -> void:
	if mode == "guest":
		ferry_arrived.emit(shore, serial)

func _try_board(id: int, side: int, pose: Dictionary) -> void:
	if _rides.has(id) or practice_suspended(id) or not pose.get("world", false) or _in_combat_motion(_poses.get(id, {})) \
			or not _shore_matches(pose.point, side) or not bool(_ferry_boarding_allowed.call(id, pose.point)):
		if id == 1:
			_confirm_departure(0, 0, 0)
		else:
			_ferry_departure.rpc_id(id, 0, 0, 0)
		return
	var used: Array[int] = []
	for existing: Dictionary in _rides.values():
		used.append(existing.lane)
	var lane := 0
	while lane in used:
		lane += 1
	_ferry_serial += 1
	_rides[id] = {"side": side, "lane": lane, "serial": _ferry_serial, "started": _time}
	if id == 1:
		_last_world = pose.point
		_last_facing = pose.facing
		_confirm_departure(side, lane, _ferry_serial)
	else:
		_ferry_departure.rpc_id(id, side, lane, _ferry_serial)

func _shore_matches(point: Vector3, side: int) -> bool:
	if side not in [-1, 1] or Journey.ferry_side(Vector2(point.x, point.z)) != side:
		return false
	var bank: Vector3 = _ferry_landing.call(side)
	return absf(point.y - bank.y) <= 1.65

func _confirm_departure(side: int, lane: int, serial: int) -> void:
	ferry_pending = false
	if serial > 0:
		ferry_departed.emit(side, lane, serial)
	else:
		ferry_denied.emit()

func _tick_ferries() -> void:
	for id: int in _rides.keys():
		var ride := _rides[id]
		if _time - float(ride.started) < Journey.FERRY_SECONDS:
			continue
		_rides.erase(id)
		var shore := -int(ride.side)
		if id == 1:
			ferry_arrived.emit(shore, int(ride.serial))
		else:
			var previous := _poses[id]
			var point: Vector3 = _ferry_landing.call(shore)
			var arrival := FerryView.ferry_pose(int(ride.side), Journey.FERRY_SECONDS, int(ride.lane))
			_poses[id] = _pose(point, arrival.facing, true, previous.sequence, previous.jump)
			_ferry_landing_notice.rpc_id(id, shore, int(ride.serial))

func _publish_ferry_frame() -> void:
	ferry_rides.clear()
	for id: int in _rides:
		var ride := _rides[id]
		ferry_rides[id] = {"side": ride.side, "lane": ride.lane, "serial": ride.serial,
			"elapsed": clampf(_time - float(ride.started), 0.0, Journey.FERRY_SECONDS)}
	_ferry_frame_time = _time

func _receive_ferry_frame(rides: Dictionary) -> void:
	ferry_rides.clear()
	for id: int in members:
		var entry: Variant = rides.get(id)
		if entry is Dictionary and entry.get("side") in [-1, 1] and entry.get("lane") is int \
				and int(entry.lane) in range(CAPACITY) and entry.get("serial") is int \
				and entry.get("elapsed") is float and is_finite(entry.elapsed) \
				and float(entry.elapsed) >= 0.0 and float(entry.elapsed) <= Journey.FERRY_SECONDS:
			ferry_rides[id] = entry
	_ferry_frame_time = _time

@rpc("authority", "call_remote", "reliable")
func _closing() -> void:
	if mode in ["connecting", "guest"]:
		_end("房主已关闭房间，已返回单人世界", mode == "guest")

func _publish_members() -> void:
	for id: int in members:
		if id != 1:
			_room_members.rpc_id(id, members)
	_sync_remotes(true)
	_emit(message)

func _receive_members(raw: Dictionary) -> bool:
	if raw.size() < 2 or raw.size() > CAPACITY or not raw.has(1) or not raw.has(_api.get_unique_id()):
		return false
	var validated: Dictionary[int, Dictionary] = {}
	for id in raw:
		if not id is int or id <= 0 or not raw[id] is Dictionary:
			return false
		var identity := _clean_identity(raw[id])
		if identity.is_empty():
			return false
		validated[id] = identity
	members = validated
	for id: int in _poses.keys():
		if not members.has(id):
			_poses.erase(id)
	return true

func sync_ground_combat_poses(rows: Dictionary) -> void:
	for peer_id: int in remotes:
		var remote: AvatarView = remotes[peer_id]
		var pose: Dictionary = _poses.get(peer_id, {})
		var scope := int(pose.get("jump", -1))
		var combat: Variant = rows.get(peer_id)
		if pose.get("world", false) and not is_sailing(peer_id) and scope == int(_mirror_jumps.get(peer_id, -2)) \
				and combat is Dictionary and int(combat.get("combat_pose_scope", -2)) == scope:
			remote.sync_combat_pose(combat)
			remote.sync_protection(combat)
		else:
			remote.sync_protection({})

func _sync_remotes(refresh_appearance := false) -> void:
	for id: int in remotes.keys():
		if not members.has(id):
			remotes[id].hide()
			remotes[id].queue_free()
			remotes.erase(id)
			_mirror_jumps.erase(id)
	var local: Dictionary = _local_pose.call()
	var outside := bool(local.world) or int(local.get("ferry", 0)) != 0
	for id: int in _rendered_riders:
		if not outside or not ferry_rides.has(id) or not members.has(id):
			FerryView.clear_passenger(_ferry_view, id)
	var rendered: Dictionary[int, bool] = {}
	_render_sequence += 1
	for id: int in members:
		if id == _api.get_unique_id():
			continue
		var appearance: Dictionary = members[id]
		var remote: AvatarView = remotes.get(id)
		var needs_avatar := not is_instance_valid(remote)
		if needs_avatar:
			remote = AvatarView.new()
			remote.name = "PartyAvatar_%d" % id
			_world.add_child(remote)
			remotes[id] = remote
		if needs_avatar or refresh_appearance:
			remote.configure(appearance.profile, appearance.outfit, appearance.weapon, appearance.muted)
		if outside and ferry_rides.has(id):
			var ride := ferry_rides[id]
			var elapsed := minf(Journey.FERRY_SECONDS, float(ride.elapsed) + _time - _ferry_frame_time)
			var deck := FerryView.set_passenger(_ferry_view, id, int(ride.side), elapsed, false, int(ride.lane))
			remote.set_pose(deck.deck, float(deck.facing), _render_sequence, true)
			remote.set_present(true)
			rendered[id] = true
			continue
		var pose: Dictionary = _poses.get(id, {})
		var visible: bool = outside and pose.get("world", false) and not ferry_rides.has(id)
		remote.set_present(visible)
		if not pose.is_empty():
			var snap: bool = _rendered_riders.has(id) or pose.jump != _mirror_jumps.get(id, -1)
			var depth := 0.0
			if visible and _world.has_method("water_depth_at"):
				depth = float(_world.call("water_depth_at", pose.point))
			remote.set_pose(pose.point, pose.facing, _render_sequence, snap,
				bool(pose.get("jumping", false)), bool(pose.get("dashing", false)), depth)
			_mirror_jumps[id] = pose.jump
	_rendered_riders = rendered

func _pose(point: Vector3, facing: float, world: bool, sequence: int, jump: int) -> Dictionary:
	return {"point": point, "facing": wrapf(facing, -PI, PI), "world": world, "sequence": sequence, "jump": jump, "received": _time}

func _valid_pose(point: Vector3, facing: float) -> bool:
	if not point.is_finite() or not is_finite(facing):
		return false
	var flat := Vector2(point.x, point.z)
	var ground := Data.Frontier.height(flat) if Data.Frontier.exterior(flat) else Data.Yunling.floor_at(flat)
	var ceiling := maxf(maxf(0.0, ground), Data.Yunling.bridge_floor(flat)) + 22.0
	return flat.distance_to(Data.Yunling.clamp_travel(flat, Journey.SWIM_LIMIT)) <= 0.25 and point.y >= -8.0 and point.y <= ceiling

func _clean_identity(raw: Dictionary) -> Dictionary:
	var profile: Variant = raw.get("profile")
	if not profile is Dictionary or not profile.get("name") is String or profile.name.length() > 64:
		return {}
	# Legacy profiles omit gender. Current male profiles carry an extra
	# outfit migration marker, so each template has its own field budget.
	var gender: Variant = profile.get("gender", "female")
	if not gender is String or gender not in Profile.GENDERS or profile.size() > Profile.defaults(gender).size():
		return {}
	var outfit := {}
	var worn: Variant = raw.get("outfit")
	if worn is Dictionary and worn.size() <= Data.Wardrobe.SLOTS.size():
		for slot: String in Data.Wardrobe.SLOTS:
			var id: Variant = worn.get(slot)
			if id is String and Data.Wardrobe.ITEMS.has(id) and Data.Wardrobe.ITEMS[id].slot == slot:
				outfit[slot] = id
	var muted: Array[String] = []
	var effects: Variant = raw.get("muted")
	if effects is Array and effects.size() <= Data.Wardrobe.EFFECTS.size():
		for id: String in Data.Wardrobe.EFFECTS:
			if id in effects:
				muted.append(id)
	var weapon: Variant = raw.get("weapon")
	return {"profile": Profile.validate(profile), "outfit": outfit, "muted": muted,
		"weapon": weapon if weapon is String and Data.Equipment.WEAPONS.has(weapon) else ""}

func _connect_link_local(peer: ENetMultiplayerPeer, endpoint: Dictionary) -> Error:
	for interface: Dictionary in Address.link_interfaces():
		if int(endpoint.scope) != 0 and int(interface.index) != int(endpoint.scope):
			continue
		peer.set_bind_ip(interface.ip)
		var result := ERR_CANT_CREATE
		for attempt in 3:
			var reservation := PacketPeerUDP.new()
			result = reservation.bind(0, interface.ip)
			if result != OK:
				break
			var local_port := reservation.get_local_port()
			reservation.close()
			result = peer.create_client(endpoint.host, endpoint.port, 2, 0, 0, local_port)
			if result == OK:
				return OK
		return result
	return ERR_DOES_NOT_EXIST

func _save_config() -> void:
	if not _config_path.is_empty():
		Profile.write_record({"format": "morph-cultivation-party", "port": port, "address": address}, _config_path)

func _fail(error: Error, detail: String) -> Error:
	_emit(detail)
	return error

func _emit(detail: String) -> void:
	message = detail
	state_changed.emit(status())

func _exit_tree() -> void:
	if _transport != null:
		_transport.close()
	if not _scope.is_empty():
		get_tree().set_multiplayer(null, _scope)
