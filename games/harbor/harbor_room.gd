extends Node
## The host simulates vehicles and arbitrates their two seats.

signal changed
signal notice(text: String)
signal disembarked(at: Vector3)
signal driver_stopped(peer: int)
signal member_removed(peer: int)
signal activity_received(kind: String, values: Dictionary)

const Address := preload("res://games/cultivation/cultivation_party_address.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Map := preload("res://games/harbor/harbor_map.gd")
const Boat := preload("res://games/harbor/harbor_boat.gd")
const Aircraft := preload("res://games/harbor/harbor_plane.gd")
const DEFAULT_PORT := 29763
const MAX_GUESTS := 3
const PROTOCOL := 1
enum Mode { SOLO, HOST, CONNECTING, GUEST }

var mode := Mode.SOLO
var address := ""
var members := {}
var positions := {}
var seats := {}
var frames := {}
var _controls := {}
var _join_left := 0.0
var _peer_id := 1
var _scene: SceneMultiplayer
var _identity: Inventory
var _appearance := {}
var _game: Node

func setup(session: Node, profile_path: String, appearance: Dictionary) -> void:
	_game = session
	_identity = Inventory.new(profile_path)
	_appearance = Profile.validate(appearance)
	_scene = SceneMultiplayer.new()
	get_tree().set_multiplayer(_scene, get_path())
	_scene.connected_to_server.connect(_introduce)
	_scene.connection_failed.connect(_lost_connection)
	_scene.server_disconnected.connect(_lost_connection)
	_scene.peer_connected.connect(_peer_connected)
	_scene.peer_disconnected.connect(_peer_left)

func host(port := DEFAULT_PORT) -> String:
	if mode != Mode.SOLO or port < 1 or port > 65535:
		return "请先离开当前房间"
	if _identity.ensure_saved() != OK:
		return "无法保存联机角色标识"
	var transport := ENetMultiplayerPeer.new()
	if transport.create_server(port, MAX_GUESTS, 2) != OK:
		return "无法开启潮汐港房间，端口可能已被占用"
	_scene.multiplayer_peer = transport
	mode = Mode.HOST
	var endpoints := Address.local_addresses(port)
	for candidate: String in endpoints:
		var ip: String = Address.parse(candidate).host
		if _is_lan(ip) and (address.is_empty() or not ip.contains(":")):
			address = candidate
			if not ip.contains(":"):
				break
	if address.is_empty():
		address = endpoints[0]
	members[1] = {"id": _identity.player_id(), "appearance": _appearance}
	var vehicle: CharacterBody3D = _game._ridden_vehicle()
	if is_instance_valid(vehicle):
		seats[String(vehicle.name)] = [1, 0]
	changed.emit()
	return ""

func join(endpoint: String) -> String:
	if mode != Mode.SOLO:
		return "请先离开当前房间"
	var parsed := Address.parse(endpoint)
	if parsed.is_empty():
		return "请输入房主分享的局域网地址"
	if _identity.ensure_saved() != OK:
		return "无法保存联机角色标识"
	var transport := ENetMultiplayerPeer.new()
	var port: int = parsed.port if endpoint.contains(":") else DEFAULT_PORT
	if transport.create_client(parsed.host, port, 2) != OK:
		return "无法连接这个房间"
	mode = Mode.CONNECTING
	address = Address.format(parsed.host, port)
	_join_left = 12.0
	_scene.multiplayer_peer = transport
	changed.emit()
	return ""

func leave() -> void:
	if mode == Mode.SOLO:
		return
	var occupied := assignment(local_peer())
	if not occupied.is_empty():
		var vehicle: CharacterBody3D = _game.vehicle_named(occupied.vehicle)
		if is_instance_valid(vehicle):
			disembarked.emit(_safe_for(vehicle))
	mode = Mode.SOLO
	if _scene.multiplayer_peer != null:
		_scene.multiplayer_peer.close()
		_scene.multiplayer_peer = null
	address = ""
	members.clear()
	positions.clear()
	seats.clear()
	frames.clear()
	_controls.clear()
	_peer_id = 1
	changed.emit()

func local_peer() -> int:
	return _peer_id

func _introduce() -> void:
	_peer_id = _scene.get_unique_id()
	_hello.rpc_id(1, PROTOCOL, _identity.player_id(), _appearance)

func assignment(peer: int) -> Dictionary:
	for vehicle: String in seats:
		var row: Array = seats[vehicle]
		if row[0] == peer:
			return {"vehicle": vehicle, "driver": true}
		if row[1] == peer:
			return {"vehicle": vehicle, "driver": false}
	return {}

func has_seat(vehicle: String) -> bool:
	var row: Array = seats.get(vehicle, [0,0])
	return row[0] == 0 or row[1] == 0

func driver_of(vehicle: String) -> int:
	return int(seats.get(vehicle, [0,0])[0])

func interact(vehicle: String) -> void:
	if mode == Mode.HOST:
		_change_seat(1, vehicle)
	elif mode == Mode.GUEST:
		_request_seat.rpc_id(1, vehicle)

func report_pilot(input: Vector3) -> void:
	if mode == Mode.GUEST:
		_pilot.rpc_id(1, input)

func pilot_for(peer: int, fallback := Vector3(0,0,1)) -> Vector3:
	var input: Dictionary = _controls.get(peer, {})
	if input.is_empty() or Time.get_ticks_msec() - int(input.time) > 450:
		return fallback
	return input.axes

func request_vehicle_repair(id: String) -> void:
	if mode == Mode.HOST:
		_reply(1, _game.repair_vehicle(1, id))
	elif mode == Mode.GUEST:
		_repair_request.rpc_id(1, id)

func presence(at: Vector3, heading: float, swimming: bool, vehicle_frames: Dictionary) -> void:
	if mode == Mode.HOST:
		positions[1] = [at, heading, swimming]
		frames = vehicle_frames
		if members.size() > 1:
			_snapshot.rpc(positions, frames)
	elif mode == Mode.GUEST:
		_walk.rpc_id(1, at, heading, swimming)

func send_activity(peer: int, kind: String, values: Dictionary) -> void:
	if mode == Mode.HOST and peer != 1 and members.has(peer) and peer in _scene.get_peers():
		_activity.rpc_id(peer, kind, values)

func submit_activity(kind: String, id: String) -> void:
	if mode == Mode.HOST:
		_game.receive_room_activity(1, kind, id)
	elif mode == Mode.GUEST:
		_activity_request.rpc_id(1, kind, id)

func _process(delta: float) -> void:
	if mode == Mode.CONNECTING:
		_join_left -= delta
		if _join_left <= 0.0:
			_lost_connection()

func _lost_connection() -> void:
	if mode in [Mode.CONNECTING, Mode.GUEST]:
		leave()
		notice.emit("已离开房间，探索进度保留在本机")

func _peer_connected(peer: int) -> void:
	if mode != Mode.HOST:
		return
	var transport := _scene.multiplayer_peer as ENetMultiplayerPeer
	var remote := transport.get_peer(peer)
	if remote != null and not _is_lan(remote.get_remote_address()):
		transport.disconnect_peer(peer)
		return
	get_tree().create_timer(12.0).timeout.connect(func():
		if mode == Mode.HOST and not members.has(peer) and peer in _scene.get_peers():
			_scene.multiplayer_peer.disconnect_peer(peer))

static func _is_lan(host: String) -> bool:
	host = host.to_lower().trim_prefix("::ffff:")
	if host.contains(":"):
		return host == "::1" or host.begins_with("fc") or host.begins_with("fd") or Address.is_link_local(host)
	var octets := host.split(".")
	if octets.size() != 4:
		return false
	return int(octets[0]) in [10,127] or (int(octets[0]) == 192 and int(octets[1]) == 168) \
		or (int(octets[0]) == 172 and int(octets[1]) in range(16,32)) or (int(octets[0]) == 169 and int(octets[1]) == 254)

func _peer_left(peer: int) -> void:
	if mode != Mode.HOST or not members.has(peer):
		return
	var occupied := assignment(peer)
	if not occupied.is_empty():
		var id: String = occupied.vehicle
		var row: Array = seats[id]
		if occupied.driver:
			driver_stopped.emit(peer)
			var other := int(row[1])
			if other > 0:
				_give_landing(other, _safe_for(_game.vehicle_named(id)), "驾驶员已断线，你已回到附近的安全点")
			seats.erase(id)
		else:
			row[1] = 0
			if row[0] == 0:
				seats.erase(id)
	members.erase(peer)
	positions.erase(peer)
	_controls.erase(peer)
	member_removed.emit(peer)
	_publish()

func _safe_for(vehicle: CharacterBody3D) -> Vector3:
	return Map.safe_position(Map.nearest_safe(vehicle.position, vehicle is Boat))

func _change_seat(peer: int, id: String) -> void:
	if mode != Mode.HOST or not members.has(peer):
		return
	var occupied := assignment(peer)
	if not occupied.is_empty():
		var name_here: String = occupied.vehicle
		var vehicle: CharacterBody3D = _game.vehicle_named(name_here)
		var stop: Vector3 = _game.vehicle_landing(vehicle)
		if not stop.is_finite():
			_reply(peer, "将载具停稳并停在可安全离开的地方")
			return
		var row: Array = seats[name_here]
		row[0 if occupied.driver else 1] = 0
		if occupied.driver:
			_controls.erase(peer)
			driver_stopped.emit(peer)
		if row == [0,0]:
			seats.erase(name_here)
		_give_landing(peer, stop, "已离开载具")
		_publish()
		return
	var candidate: CharacterBody3D = _game.vehicle_named(id)
	if not is_instance_valid(candidate):
		return
	if candidate is Aircraft and not candidate.can_board():
		_reply(peer, "请先将飞机停回北湾飞行场")
		return
	var previous: Array = positions.get(peer, [])
	var point: Vector3 = _game.player.position if peer == 1 else (previous[0] if not previous.is_empty() else Vector3.INF)
	if not point.is_finite() or point.distance_to(candidate.position) > (5.2 if candidate is Boat else 4.4):
		_reply(peer, "请先靠近载具")
		return
	if absf(candidate.speed) > 2.0:
		_reply(peer, "请等待载具停稳")
		return
	var update: Array = seats.get(id, [0,0])
	var place := 0 if update[0] == 0 else 1
	if update[place] != 0:
		_reply(peer, "这辆载具已经坐满")
		return
	update[place] = peer
	seats[id] = update
	_publish()

func _give_landing(peer: int, at: Vector3, text: String) -> void:
	if peer == 1:
		disembarked.emit(at)
		notice.emit(text)
	elif members.has(peer):
		_land.rpc_id(peer, at, text)

func _reply(peer: int, text: String) -> void:
	if peer == 1:
		notice.emit(text)
	else:
		_status.rpc_id(peer, text)

func _publish() -> void:
	for peer: int in members:
		if peer != 1:
			_roster.rpc_id(peer, members, seats)
	changed.emit()

@rpc("any_peer", "reliable")
func _hello(version: int, id: String, appearance: Dictionary) -> void:
	var peer := _scene.get_remote_sender_id()
	if mode != Mode.HOST or members.has(peer):
		return
	if version != PROTOCOL or not Inventory.valid_id(id) or appearance.size() > 100 \
		or members.values().any(func(member: Dictionary): return member.id == id):
		_reject.rpc_id(peer, "角色已在房间中，或两边游戏版本不匹配")
		return
	members[peer] = {"id": id, "appearance": Profile.validate(appearance)}
	_welcome.rpc_id(peer, members, seats, frames)
	_publish()

@rpc("authority", "reliable")
func _reject(text: String) -> void:
	leave()
	notice.emit(text)

@rpc("authority", "reliable")
func _welcome(roster: Dictionary, allocation: Dictionary, state: Dictionary) -> void:
	if mode != Mode.CONNECTING:
		return
	mode = Mode.GUEST
	members = roster
	seats = allocation
	frames = state
	changed.emit()

@rpc("authority", "reliable")
func _roster(roster: Dictionary, allocation: Dictionary) -> void:
	if mode == Mode.GUEST:
		members = roster
		seats = allocation
		changed.emit()

@rpc("any_peer", "reliable")
func _request_seat(id: String) -> void:
	if id.length() <= 48:
		_change_seat(_scene.get_remote_sender_id(), id)

@rpc("any_peer", "reliable")
func _repair_request(id: String) -> void:
	var peer := _scene.get_remote_sender_id()
	if mode == Mode.HOST and id.length() <= 48 and members.has(peer):
		_reply(peer, _game.repair_vehicle(peer, id))

@rpc("authority", "reliable")
func _land(at: Vector3, text: String) -> void:
	if mode == Mode.GUEST:
		disembarked.emit(at)
		notice.emit(text)

@rpc("authority", "reliable")
func _status(text: String) -> void:
	if mode == Mode.GUEST:
		notice.emit(text)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _pilot(input: Vector3) -> void:
	var peer := _scene.get_remote_sender_id()
	if mode == Mode.HOST and bool(assignment(peer).get("driver", false)) and input.is_finite():
		_controls[peer] = {"axes": input.clamp(Vector3(-1,-1,-1), Vector3.ONE), "time": Time.get_ticks_msec()}

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _walk(at: Vector3, heading: float, swimming: bool) -> void:
	var peer := _scene.get_remote_sender_id()
	if mode == Mode.HOST and members.has(peer) and at.is_finite() and is_finite(heading) \
		and Map.BOUNDS.grow(1.0).has_point(Map.xz(at)) and at.y > -8 and at.y < 40:
		positions[peer] = [at, wrapf(heading, -PI, PI), swimming]

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snapshot(walkers: Dictionary, vehicles: Dictionary) -> void:
	if mode == Mode.GUEST:
		positions = walkers
		frames = vehicles

@rpc("any_peer", "reliable")
func _activity_request(kind: String, id: String) -> void:
	var peer := _scene.get_remote_sender_id()
	if mode == Mode.HOST and members.has(peer) and kind.length() <= 25 and id.length() <= 48:
		_game.receive_room_activity(peer, kind, id)

@rpc("authority", "reliable")
func _activity(kind: String, values: Dictionary) -> void:
	if mode == Mode.GUEST:
		activity_received.emit(kind, values)

func _exit_tree() -> void:
	if _scene != null:
		mode = Mode.SOLO
		if _scene.multiplayer_peer != null:
			_scene.multiplayer_peer.close()
			_scene.multiplayer_peer = null
		get_tree().set_multiplayer(null, get_path())
