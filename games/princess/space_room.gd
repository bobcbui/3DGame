extends Node
## ENet room state is isolated from the lobby and other game sessions.

signal changed
signal message(text: String)
signal hunt_rewarded
signal positions_changed
signal world_seed_changed(value: int)
signal visitor_left(id: String)
signal activity_received(kind: String, values: Dictionary, actor: String)

const Address := preload("res://engine/network/room_address.gd")
const Inventory := preload("res://scripts/space_inventory.gd")
const Pets := preload("res://games/princess/estate_pet_data.gd")
const Seed := preload("res://games/princess/estate_world_seed.gd")
const Construction := preload("res://games/princess/space_construction.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Harbor := Construction.Estate.Geo.Harbor
const Gondola := preload("res://games/princess/estate_gondola.gd")
const Caves := Construction.Estate.Underground.Plan
# One-shot events must never be included in the world snapshot sent on join.
const TRANSIENT := ["hunt_damage","combat_cast","combat_impact","pet_impact","party_bloom"]
const DEFAULT_PORT := 29762
const MAX_GUESTS := 5
const JOIN_TIMEOUT := 12.0
const ACTIONS := ["place", "move", "remove", "undo", "finish"]
enum Mode { SOLO, HOST, CONNECTING, GUEST }

var sandbox
var mode := Mode.SOLO
var address := ""
var host_id := ""
var members := {}
var avatars := {}
var positions := {}
var actor_states := {}
var world_seed := Seed.FALLBACK
var _local_seed := Seed.FALLBACK
var _visiting: Dictionary[int, String] = {}
var _available_props: Dictionary[String, Dictionary] = {}
var _api: SceneMultiplayer
var _inventory: Inventory
var _construction: Construction
var _profile := {}
var _join_left := 0.0
var _clock_sync_left := 30.0
var _leaving := false

func setup(inventory: Inventory, construction: Construction, character: Dictionary) -> void:
	_inventory = inventory
	_local_seed = Seed.for_store(inventory)
	world_seed = _local_seed
	_construction = construction
	_construction.finish_edits()
	_profile = Profile.validate(character)
	_api = SceneMultiplayer.new()
	get_tree().set_multiplayer(_api, get_path())
	_api.connected_to_server.connect(_send_hello)
	_api.connection_failed.connect(_server_lost)
	_api.server_disconnected.connect(_server_lost)
	_api.peer_connected.connect(_peer_connected)
	_api.peer_disconnected.connect(_peer_left)

func host(port := DEFAULT_PORT) -> String:
	if mode != Mode.SOLO or port < 1 or port > 65535:
		return "当前无法创建房间"
	if _inventory.commit(_inventory.snapshot()) != OK:
		return Construction.WRITE_FAILED
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_GUESTS, 2)
	if error != OK:
		return "无法监听端口 %d，可能已被占用" % port
	mode = Mode.HOST
	_api.multiplayer_peer = peer
	address = Address.lan_endpoint(port, Address.local_addresses(port))
	host_id = _inventory.player_id()
	members[host_id] = {"name": _profile.name, "build": true}
	avatars[host_id] = _profile
	publish_boss_report()
	changed.emit()
	return ""

func join(endpoint: String) -> String:
	if mode != Mode.SOLO:
		return "请先退出当前房间"
	var parsed := Address.parse_endpoint(endpoint, DEFAULT_PORT)
	if parsed.is_empty():
		return "请输入房主分享的 IP 地址和端口"
	if _inventory.commit(_inventory.snapshot()) != OK:
		return Construction.WRITE_FAILED
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(parsed.host, parsed.port, 2) != OK:
		return "无法连接房主地址"
	mode = Mode.CONNECTING
	_join_left = JOIN_TIMEOUT
	address = endpoint.strip_edges()
	_api.multiplayer_peer = peer
	changed.emit()
	return ""

func leave() -> void:
	if mode == Mode.SOLO:
		return
	if mode==Mode.HOST:
		_construction.finish_edits()
		_replay_refunds()
	_leaving = true
	_construction.estate.clock.return_home()
	mode = Mode.SOLO
	if _api.multiplayer_peer != null:
		_api.multiplayer_peer.close()
		_api.multiplayer_peer = null
	_leaving = false
	_visiting.clear()
	_available_props.clear()
	members.clear()
	avatars.clear()
	positions.clear()
	actor_states.clear()
	host_id = ""
	address = ""
	_use_world_seed(_local_seed)
	if sandbox: sandbox.restore(sandbox.craft.world())
	_construction.apply_snapshot(_inventory.data.placements)
	changed.emit()
	positions_changed.emit()

func _use_world_seed(value: int) -> void:
	if world_seed != value:
		world_seed = value
		# Listeners must switch the ground before the corresponding props are placed.
		world_seed_changed.emit(value)

func publish_sandbox() -> void:
	if mode==Mode.HOST and sandbox and not _visiting.is_empty():
		var data: Dictionary = sandbox.data()
		for peer: int in _visiting: _terrain_snapshot.rpc_id(peer,data)

@rpc("authority","call_remote","reliable")
func _terrain_snapshot(data: Dictionary) -> void:
	if mode==Mode.GUEST and sandbox: sandbox.restore(data)

func request_module(point: Vector2,part: int,turn: int,remove: bool,revision: int) -> void:
	if not can_build() or not sandbox: return
	if mode==Mode.GUEST:
		_module_edit.rpc_id(1,point,part,turn,remove,revision)
	else:
		var error: String = sandbox.home.edit(_inventory.player_id(),point,part,turn,remove,revision)
		message.emit(error if error else ("已拆除" if remove else "建造完成"))

@rpc("any_peer","call_remote","reliable")
func _module_edit(point: Vector2,part: int,turn: int,remove: bool,revision: int) -> void:
	var peer := _api.get_remote_sender_id()
	if mode!=Mode.HOST or not sandbox or not _visiting.has(peer): return
	var error: String = sandbox.home.edit(_visiting[peer],point,part,turn,remove,revision)
	_module_notice.rpc_id(peer,error if error else ("已拆除" if remove else "建造完成"))

@rpc("authority","call_remote","reliable")
func _module_notice(caption: String) -> void:
	if mode==Mode.GUEST: message.emit(caption)

func can_build() -> bool:
	if mode in [Mode.SOLO, Mode.HOST]:
		return true
	return mode == Mode.GUEST and bool(members.get(_inventory.player_id(), {}).get("build", false))

func authorize(id: String, allowed: bool) -> void:
	if mode == Mode.HOST and id != host_id and id in members:
		if not allowed:
			_construction.finish_edits(id)
			_replay_refunds()
		members[id].build = allowed
		_publish()

func update_outfit(outfit: Dictionary) -> void:
	_profile.wardrobe = Profile.Wardrobe.clean(outfit)
	if mode == Mode.HOST:
		avatars[host_id] = _profile
		_publish()
	elif mode == Mode.GUEST:
		_report_outfit.rpc_id(1, _profile.wardrobe)

@rpc("any_peer", "call_remote", "reliable")
func _report_outfit(outfit: Dictionary) -> void:
	var id: String = _visiting.get(_api.get_remote_sender_id(), "")
	if mode == Mode.HOST and not id.is_empty() and outfit.size() <= Profile.Wardrobe.SLOTS.size():
		avatars[id].wardrobe = Profile.Wardrobe.clean(outfit)
		_publish()

func submit(kind: String, item: String, point: Vector2, yaw: float, details := {}) -> void:
	if not can_build():
		message.emit("房主尚未授予创建权限")
		return
	details=details.duplicate(true)
	if kind=="place" and item in Inventory.Specimens.ITEMS:
		var piece:=_inventory.choose_piece(item,str(details.get("piece",{}).get("id","")))
		if piece.is_empty():
			message.emit("请选择背包里可用的标本")
			return
		details.piece=piece
	var operation := Inventory.make_id()
	if mode != Mode.GUEST:
		var reason := _construction.edit(kind, _inventory.player_id(), operation, item, point, yaw, true, details)
		if reason.is_empty() and mode == Mode.HOST:
			_publish()
			_replay_refunds()
		_report_edit(kind, reason)
		return
	var request := {"kind": kind, "item": item, "point": [point.x, point.y], "yaw": yaw, "details": details}
	if not _inventory.reserve(host_id, operation, request):
		message.emit("无法预留摆件，请检查库存和存档")
		return
	message.emit("等待房主确认")
	_request_edit.rpc_id(1, operation, kind, item, point, yaw, details)
	changed.emit()

func _store_presence(id:String,state:Array,pet_id:String,pet_auto:bool) -> void:
	# The first eleven fields stay compatible with rooms without companions.
	if not Pets.PETS.has(pet_id): pet_id=""
	state.append(pet_id)
	state.append(pet_auto and not pet_id.is_empty())
	positions[id]=state

func update_presence(point: Vector3, heading: float, mount: int, vehicle := "rose", crouched := false, rank := 1,gear := "",stowed := false,tiger_cloth := false,finish := "original",health := 100,pet_id:="",pet_auto:=false) -> void:
	var id := _inventory.player_id()
	if mount in [1,2] and Construction.Estate.Geo.pedestrian_only(Vector2(point.x,point.z)):
		mount = 0
	if mount==Harbor.FERRY_RIDE and not Harbor.validated_passenger(point): return
	if mount==Gondola.RIDE and not Gondola.valid_passenger(point): return
	if mode == Mode.HOST:
		_store_presence(id,[point,heading,mount,vehicle,crouched,rank,gear,stowed,tiger_cloth,finish,clampi(health,0,100)],pet_id,pet_auto)
		if not _visiting.is_empty():
			_mirror_positions.rpc(positions)
	elif mode == Mode.GUEST:
		_report_position.rpc_id(1,point,heading,mount,vehicle,crouched,rank,gear,stowed,tiger_cloth,finish,health,pet_id,pet_auto)

func broadcast_activity(kind: String, values: Dictionary) -> void:
	if mode == Mode.HOST:
		if kind not in TRANSIENT:
			actor_states[kind] = values.duplicate(true)
		if not _visiting.is_empty():
			_sync_activity.rpc(kind, values)
	elif mode == Mode.GUEST:
		_report_activity.rpc_id(1, kind, values)

func _process(delta: float) -> void:
	if mode == Mode.CONNECTING:
		_join_left -= delta
		if _join_left <= 0.0:
			_server_lost()
	elif mode == Mode.HOST and not _visiting.is_empty():
		_clock_sync_left -= delta
		if _clock_sync_left <= 0.0:
			_clock_sync_left = 30.0
			_sync_activity.rpc("estate_clock", {"hour": _construction.estate.clock.hours()})

func _peer_connected(peer_id: int) -> void:
	if mode != Mode.HOST:
		return
	var connected := _api.multiplayer_peer as ENetMultiplayerPeer
	var remote := connected.get_peer(peer_id)
	if remote != null and not Address.is_lan(remote.get_remote_address()):
		connected.disconnect_peer(peer_id)
		return
	get_tree().create_timer(JOIN_TIMEOUT).timeout.connect(func():
		if mode == Mode.HOST and not _visiting.has(peer_id) and peer_id in _api.get_peers():
			_api.multiplayer_peer.disconnect_peer(peer_id))

func _peer_left(peer_id: int) -> void:
	if mode == Mode.HOST and _visiting.has(peer_id):
		var id := _visiting[peer_id]
		_construction.finish_edits(id)
		_visiting.erase(peer_id)
		_available_props.erase(id)
		members.erase(id)
		avatars.erase(id)
		positions.erase(id)
		visitor_left.emit(id)
		_publish()
		_replay_refunds()
		positions_changed.emit()

func _server_lost() -> void:
	if not _leaving and mode in [Mode.CONNECTING, Mode.GUEST]:
		var notice := "已离开房间，待确认物品会在重连时结算" if mode == Mode.GUEST else "未能加入房间，请核对局域网地址和端口"
		leave()
		message.emit(notice)

func _local_stock() -> Dictionary:
	var stock := {}
	var held := {}
	for id: String in Construction.PROPS:
		stock[id] = _inventory.count(id)
	for operation: String in _inventory.data.outbox:
		var request: Dictionary = _inventory.data.outbox[operation]
		if request.kind == "place" and held.size() < Construction.MAX_PLACEMENTS:
			held[operation] = [request.host, request.item]
	return {"stock":stock,"held":held}

func _send_hello() -> void:
	var bag:=_local_stock()
	_hello.rpc_id(1, _inventory.player_id(), _inventory.data.identity_token, _profile, bag.stock, bag.held)

@rpc("any_peer", "call_remote", "reliable")
func _hello(id: String, token: String, appearance: Dictionary, stock: Dictionary, held: Dictionary) -> void:
	var peer := _api.get_remote_sender_id()
	if mode != Mode.HOST or _visiting.has(peer):
		return
	var digest := token.sha256_text()
	if id == host_id or members.has(id) or not Inventory.valid_id(id) or not Inventory.valid_id(token) \
		or _inventory.data.visitors.get(id, digest) != digest or appearance.size() > 100:
		_rejected.rpc_id(peer, "这个角色无法加入，或已在当前房间")
		return
	if not _inventory.data.visitors.has(id):
		var next := _inventory.snapshot()
		next.visitors[id] = digest
		if _inventory.commit(next) != OK:
			_rejected.rpc_id(peer, Construction.WRITE_FAILED)
			return
	var avatar := Profile.validate(appearance)
	_visiting[peer] = id
	_available_props[id] = _join_stock(id, stock, held)
	members[id] = {"name": avatar.name, "build": false}
	avatars[id] = avatar
	var snapshot := actor_states.duplicate()
	snapshot["estate_clock"] = {"hour": _construction.estate.clock.hours()}
	snapshot["estate_world"] = {"seed": world_seed}
	if sandbox: snapshot.estate_world.sandbox = sandbox.data()
	_receive_world.rpc_id(peer, host_id, members, avatars, _construction.rows, snapshot)
	_publish()
	_replay_refunds()
	deliver_hunt_rewards()

func _join_stock(owner: String, stock: Dictionary, held: Dictionary) -> Dictionary:
	var available := {}
	for id: String in Construction.PROPS:
		var count: Variant = stock.get(id, 0)
		available[id] = clampi(int(count), 0, Construction.MAX_PLACEMENTS) if count is int else 0
	if held.size() <= Construction.MAX_PLACEMENTS:
		for operation: Variant in held:
			var entry: Variant = held[operation]
			if operation is String and Inventory.valid_id(operation) and entry is Array and entry.size() == 2 and entry[0] == host_id \
				and available.has(entry[1]) and not _inventory.data.outcomes.has(owner + "/" + operation):
				available[entry[1]] += 1
	return available

@rpc("authority", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	leave()
	message.emit(reason)

@rpc("authority", "call_remote", "reliable")
func _receive_world(owner: String, roster: Dictionary, appearances: Dictionary, placements: Dictionary, state: Dictionary) -> void:
	if mode != Mode.CONNECTING or not Inventory.valid_id(owner):
		return
	var world: Variant = state.get("estate_world", {"seed": Seed.FALLBACK})
	if not world is Dictionary or not Seed.valid(world.get("seed")):
		_rejected("房主的地图种子无效")
		return
	host_id = owner
	members = roster
	avatars = appearances
	actor_states = state.duplicate()
	actor_states.erase("estate_world")
	if actor_states.has("estate_clock"):
		_construction.estate.clock.follow_host(float(actor_states.estate_clock.get("hour", -1.0)))
		actor_states.erase("estate_clock")
	_use_world_seed(int(world.seed))
	_construction.apply_snapshot(placements)
	mode = Mode.GUEST
	if sandbox: sandbox.restore(world.get("sandbox",{}))
	changed.emit()
	for activity: String in actor_states:
		activity_received.emit(activity, actor_states[activity], host_id)
	for operation: String in _inventory.data.outbox:
		var request: Dictionary = _inventory.data.outbox[operation]
		if request.host == host_id:
			_request_edit.rpc_id(1, operation, request.kind, request.item, Vector2(request.point[0], request.point[1]), request.yaw,request.get("details",{}))

func _publish() -> void:
	for peer_id: int in _visiting:
		_world_change.rpc_id(peer_id, members, avatars, _construction.rows)
	changed.emit()

@rpc("authority", "call_remote", "reliable")
func _world_change(roster: Dictionary, appearances: Dictionary, placements: Dictionary) -> void:
	if mode == Mode.GUEST:
		members = roster
		avatars = appearances
		_construction.apply_snapshot(placements)
		changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _request_edit(operation: String, kind: String, item: String, point: Vector2, yaw: float, details := {}) -> void:
	var peer := _api.get_remote_sender_id()
	var id: String = _visiting.get(peer, "")
	if mode != Mode.HOST or id.is_empty() or not Inventory.valid_id(operation) or kind not in ACTIONS or item.length() > 64 or details.size()>6 or not details.get("piece",{}) is Dictionary:
		return
	var outcome_key := id + "/" + operation
	var reason: String
	if _inventory.data.outcomes.has(outcome_key):
		reason = _inventory.data.outcomes[outcome_key]
	else:
		reason = _edit_denial(id, kind, item, point, details.get("upper",false) == true)
	if not _inventory.data.outcomes.has(outcome_key) and not reason.is_empty():
		var next := _inventory.snapshot()
		next.outcomes[outcome_key] = reason
		if _inventory.commit(next) != OK:
			reason = Construction.WRITE_FAILED
	elif not _inventory.data.outcomes.has(outcome_key):
		reason = _construction.edit(kind, id, operation, item, point, yaw, false, details)
		if reason.is_empty():
			if kind == "place":
				_available_props[id][item] -= 1
			_publish()
			_replay_refunds()
	_result.rpc_id(peer, operation, reason)

func _edit_denial(actor: String, kind: String, item: String, point: Vector2, upper := false) -> String:
	if kind=="finish": return ""
	if not members[actor].build:
		return "房主尚未授予创建权限"
	if kind == "place" and int(_available_props[actor].get(item, 0)) <= 0:
		return "房间库存没有可用的这个摆件"
	return "" if _edit_in_reach(actor, kind, item, point, upper) else "请走近可建造的地面"

func _edit_in_reach(actor: String, kind: String, item: String, point: Vector2, upper := false) -> bool:
	var state: Array = positions.get(actor, [])
	if state.is_empty() or int(state[2]) != 0:
		return false
	var position: Vector3 = state[0]
	var near := Vector2(position.x, position.z)
	var actor_upstairs := _construction.estate.on_upper_floor(position)
	if kind in ["place","move"] and upper != actor_upstairs: return false
	if kind == "remove" and bool(_construction.rows.get(item,{}).get("upper",false)) != actor_upstairs: return false
	if kind=="undo":
		var prev: Dictionary=_inventory.data.undo_edits.get(actor,{})
		if prev.is_empty(): return true
		var row: Dictionary=_construction.rows.get(prev.id,prev.before)
		return not row.is_empty() and bool(row.get("upper",false)) == actor_upstairs and near.distance_to(_construction.position_of(row))<=9.0
	if kind != "remove" and (not point.is_finite() or near.distance_to(point) > 9.0):
		return false
	return kind != "remove" or (_construction.rows.has(item) and near.distance_to(_construction.position_of(_construction.rows[item])) < 6.5)

@rpc("authority", "call_remote", "reliable")
func _result(operation: String, reason: String) -> void:
	if mode != Mode.GUEST or not _inventory.data.outbox.has(operation):
		return
	var action: String = _inventory.data.outbox[operation].kind
	if reason == Construction.WRITE_FAILED or not _inventory.settle(host_id, operation, reason.is_empty()):
		message.emit("无法写入确认记录，重连后将重试")
		return
	_report_edit(action, reason)

func _report_edit(action: String, reason: String) -> void:
	message.emit(reason if not reason.is_empty() else {"place": "已摆放", "move": "已移动", "remove": "已拆除，退出试摆后返还原主", "finish":"已结束试摆", "undo":"已撤销上一步"}[action])
	changed.emit()

func _replay_refunds() -> void:
	for id: String in _inventory.data.refunds:
		var entry: Dictionary = _inventory.data.refunds[id]
		var peer: Variant = _visiting.find_key(entry.owner)
		if peer != null:
			_receive_refund.rpc_id(int(peer), id, entry.item,entry.get("piece",{}))

@rpc("authority", "call_remote", "reliable")
func _receive_refund(id: String, item: String, piece := {}) -> void:
	if mode == Mode.GUEST and Inventory.valid_id(id) and Construction.PROPS.has(item) and _inventory.receive_refund(host_id, id, item,piece):
		_confirm_refund.rpc_id(1, id,_local_stock())
		message.emit("已返还%s至背包" % Inventory.ITEMS[item].title)
		changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _confirm_refund(id: String, bag: Dictionary) -> void:
	var owner: String = _visiting.get(_api.get_remote_sender_id(), "")
	if owner.is_empty() or _inventory.data.refunds.get(id, {}).get("owner") != owner:
		return
	var next := _inventory.snapshot()
	var item: String = next.refunds[id].item
	next.refunds.erase(id)
	if _inventory.commit(next) == OK and _available_props.has(owner):
		_available_props[owner][item] = _join_stock(owner,bag.get("stock",{}),bag.get("held",{})).get(item,0)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _report_position(point: Vector3, heading: float, mount: int, vehicle: String, crouched := false, rank := 1,gear := "",stowed := false,tiger_cloth := false,finish := "original",health := 100,pet_id:="",pet_auto:=false) -> void:
	var id: String = _visiting.get(_api.get_remote_sender_id(), "")
	if mode != Mode.HOST or id.is_empty() or not is_finite(heading) or not _position_allowed(point,mount):
		return
	if mount in [1,2] and Construction.Estate.Geo.pedestrian_only(Vector2(point.x,point.z)):
		mount = 0
	if vehicle not in ["rose", "touring", "sprint"]:
		vehicle = "rose"
	const Armory=preload("res://games/princess/estate_armory.gd")
	if Armory.slot_for(gear)<0: gear=""
	if not Armory.FINISHES.has(finish): finish="original"
	_store_presence(id,[point,wrapf(heading,-PI,PI),mount,vehicle,crouched and mount==0,clampi(rank,1,Inventory.LEVEL_CAP),
		gear,stowed,tiger_cloth,finish,clampi(health,0,100)],pet_id,pet_auto)
	positions_changed.emit()

static func _position_allowed(point: Vector3,mount: int) -> bool:
	if not point.is_finite() or absf(point.y)>800.0: return false
	if point.y<Caves.origin.y+25.0: return mount==0 and Caves.has_passenger(point)
	if mount==Harbor.FERRY_RIDE: return Harbor.validated_passenger(point)
	if mount==Gondola.RIDE: return Gondola.valid_passenger(point)
	var site:=Vector2(point.x,point.z)
	const Geo:=Construction.Estate.Geo
	if not Geo.can_explore(site): return false
	if mount!=0: return mount in [1,2] and Geo.playable(site)
	# Decks and piers are valid at their own heights. In open water allow
	# floating, jumping and entering, but not walking at cable-car altitude.
	if Geo.playable(site): return true
	var water:=Geo.surface_water(site)
	if not is_finite(water) or Geo.floor_at(site)>=water: return true
	return point.y>=water-2.4 and point.y<=water+3.5

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _mirror_positions(next: Dictionary) -> void:
	if mode == Mode.GUEST:
		positions = next
		positions_changed.emit()

@rpc("any_peer", "call_remote", "reliable")
func _report_activity(kind: String, values: Dictionary) -> void:
	var id := str(_visiting.get(_api.get_remote_sender_id(), ""))
	if not id.is_empty() and values.size() <= 8 and kind not in ["estate_clock", "estate_world"]:
		activity_received.emit(kind, values, id)

@rpc("authority", "call_remote", "reliable")
func _sync_activity(kind: String, values: Dictionary) -> void:
	if mode == Mode.GUEST:
		if kind == "estate_clock":
			_construction.estate.clock.follow_host(float(values.get("hour", -1.0)))
			return
		if kind not in TRANSIENT:
			actor_states[kind] = values
		activity_received.emit(kind, values, host_id)

func _exit_tree() -> void:
	if mode in [Mode.SOLO,Mode.HOST] and is_instance_valid(_construction): _construction.finish_edits()
	if _api != null:
		_leaving = true
		if _api.multiplayer_peer != null:
			_api.multiplayer_peer.close()
			_api.multiplayer_peer = null
		get_tree().set_multiplayer(null, get_path())

func deliver_hunt_rewards() -> void:
	for key: String in _inventory.data.hunting_rewards.keys():
		var slip: Dictionary = _inventory.data.hunting_rewards[key]
		if slip.owner == _inventory.player_id():
			if _inventory.claim_hunt(key,slip):
				_acknowledge_hunt(key,slip.owner,_loot_receipt(key),{})
				hunt_rewarded.emit()
		elif mode == Mode.HOST:
			var peer: Variant = _visiting.find_key(slip.owner)
			if peer != null:
				_hunt_delivery.rpc_id(int(peer),key,slip)
			elif slip.boss and key==str(_inventory.data.last_boss.get("encounter",""))+"/"+str(slip.owner):
				var next:=_inventory.snapshot()
				var member: Dictionary=next.last_boss.players.get(slip.owner,{})
				if not member.is_empty() and member.status!="离线待补领":
					member.status="离线待补领"
					if _inventory.commit(next)==OK: publish_boss_report()

@rpc("authority","call_remote","reliable")
func _hunt_delivery(key: String, slip: Dictionary) -> void:
	if mode == Mode.GUEST and slip.get("owner") == _inventory.player_id() and _inventory.claim_hunt(key,slip):
		_hunt_receipt.rpc_id(1,key,_loot_receipt(key),_local_stock())
		hunt_rewarded.emit()
		changed.emit()

@rpc("any_peer","call_remote","reliable")
func _hunt_receipt(key: String, loot: Array, bag: Dictionary) -> void:
	if mode == Mode.HOST: _acknowledge_hunt(key,str(_visiting.get(_api.get_remote_sender_id(),"")),loot,bag)

func _loot_receipt(key: String) -> Array:
	var loot: Variant=_inventory.data.awards.get("hunt/"+key,[])
	return loot if loot is Array else []

func publish_boss_report() -> void:
	var report: Dictionary=_inventory.data.last_boss
	if mode==Mode.HOST and not report.is_empty() and actor_states.get("boss_report",{})!=report:
		broadcast_activity("boss_report",report)

func _acknowledge_hunt(key: String, owner: String, loot: Array, bag: Dictionary) -> void:
	if owner.is_empty() or _inventory.data.hunting_rewards.get(key,{}).get("owner") != owner: return
	var next := _inventory.snapshot()
	var slip: Dictionary=next.hunting_rewards[key]
	next.hunting_rewards.erase(key)
	if key==str(next.last_boss.get("encounter",""))+"/"+owner and next.last_boss.get("players",{}).has(owner):
		var labels: Array[String]=[]
		for line in loot.slice(0,5): labels.append(str(line).strip_edges().left(50))
		next.last_boss.players[owner].items=labels
		next.last_boss.players[owner].status="已领取"
	if _inventory.commit(next)!=OK: return
	if _available_props.has(owner):
		var stock:=_join_stock(owner,bag.get("stock",{}),bag.get("held",{}))
		var special:=Inventory.Specimens.for_kill(int(slip.get("region",-1)),int(slip.get("species",-1)))
		for item in [special,Inventory.CRYSTAL_CARBINE if slip.boss and int(slip.get("species",-1)) in [-1,6] else ""]:
			if not str(item).is_empty(): _available_props[owner][item]=stock[item]
	publish_boss_report()
