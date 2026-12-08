extends RefCounted
## Timed routes advance through their geometric checkpoints on the authority.

const Progress := preload("res://games/harbor/harbor_progress.gd")
const Room := preload("res://games/harbor/harbor_room.gd")
const Boat := preload("res://games/harbor/harbor_boat.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const Aircraft := preload("res://games/harbor/harbor_plane.gd")
const Map := preload("res://games/harbor/harbor_map.gd")

var running := {}
var local_run := {}
var _beacon: MeshInstance3D
var _sign: Label3D
var _trail := 0.0
var _last_check := 0.0

func install(game) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 2.15
	ring.outer_radius = 2.27
	ring.rings = 44
	ring.ring_segments = 7
	var light := StandardMaterial3D.new()
	light.albedo_color = Color("e5d887")
	light.emission_enabled = true
	light.emission = Color("e5b666")
	light.emission_energy_multiplier = 1.1
	_beacon = MeshInstance3D.new()
	_beacon.name = "ChallengeGate"
	_beacon.mesh = ring
	_beacon.material_override = light
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.harbor.add_child(_beacon)
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = .055
	beam_mesh.bottom_radius = .18
	beam_mesh.height = 12.0
	beam.mesh = beam_mesh
	beam.position.y = 6.0
	var beam_material := StandardMaterial3D.new()
	beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_material.albedo_color = Color("b8e9c5", .24)
	beam_material.emission_enabled = true
	beam_material.emission = Color("9bddad")
	beam_material.emission_energy_multiplier = .65
	beam.material_override = beam_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon.add_child(beam)
	_sign = Label3D.new()
	_sign.font = preload("res://assets/ui_font.ttc")
	_sign.font_size = 27
	_sign.pixel_size = .006
	_sign.modulate = Color("ffe3a1")
	_sign.outline_size = 7
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon.add_child(_sign)
	_beacon.hide()

func available(vehicle: CharacterBody3D) -> String:
	if not is_instance_valid(vehicle):
		return ""
	var mode := "plane" if vehicle is Aircraft else ("boat" if vehicle is Boat else "car")
	for id: String in Progress.CHALLENGES:
		var course: Dictionary = Progress.CHALLENGES[id]
		if course.mode == mode and Map.xz(vehicle.position).distance_to(course.gates[0]) < 6.0:
			return id
	return ""

func available_foot(position: Vector2) -> String:
	for id: String in Progress.CHALLENGES:
		var course: Dictionary = Progress.CHALLENGES[id]
		if course.mode == "foot" and position.distance_to(course.gates[0]) < 6.0:
			return id
	return ""

func request(game) -> void:
	var key := ""
	if local_run.is_empty():
		var vehicle: CharacterBody3D = game._ridden_vehicle()
		if vehicle:
			key = available(vehicle)
		elif game.room.mode == Room.Mode.SOLO and game.progress.foot_trial_ready:
			key = available_foot(Map.xz(game.player.position))
	if local_run.is_empty() and (key.is_empty() or game._passenger):
		game._message("请步行到霓光站挑战起点" if not game._ridden_vehicle() else "请在挑战起点驾驶对应载具")
		return
	var kind := "start" if local_run.is_empty() else "cancel"
	if game.room.mode == Room.Mode.SOLO:
		receive(game, 1, kind, key)
	else:
		game.room.submit_activity(kind, key)

func receive(game, peer: int, kind: String, id: String) -> void:
	if kind == "cancel":
		stop(game, peer, "挑战已结束")
		return
	if kind != "start" or not Progress.CHALLENGES.has(id) or running.has(peer):
		return
	var course: Dictionary = Progress.CHALLENGES[id]
	var driver: CharacterBody3D
	if course.mode == "foot":
		if game.room.mode != Room.Mode.SOLO or not game.progress.foot_trial_ready or game._ridden_vehicle():
			return
		if available_foot(Map.xz(game.player.position)) != id:
			return
		driver = game.player
	else:
		driver = _driver(game, peer, id)
		if available(driver) != id:
			return
	running[peer] = {"id": id, "gate":1, "elapsed":0.0, "vehicle":String(driver.name)}
	_send(game, peer, "progress", running[peer])

func stop(game, peer: int, caption := "驾驶已结束，计时取消") -> void:
	if running.has(peer):
		running.erase(peer)
		_send(game, peer, "stop", {"text":caption})

func _driver(game, peer: int, id: String) -> CharacterBody3D:
	if game.room.mode == Room.Mode.SOLO:
		if Progress.CHALLENGES[id].mode == "foot":
			return game.player if not game._ridden_vehicle() else null
		return game._ridden_vehicle() if not game._passenger else null
	var record: Dictionary = game.room.assignment(peer)
	return game.vehicle_named(record.vehicle) if record.get("driver", false) else null

func step(game, delta: float) -> void:
	if game.room.mode in [Room.Mode.SOLO, Room.Mode.HOST]:
		for peer: int in running.keys():
			var row: Dictionary = running[peer]
			var vehicle := _driver(game, peer, row.id)
			if vehicle == null or String(vehicle.name) != row.vehicle:
				stop(game, peer)
				continue
			row.elapsed += delta
			var route: Array = Progress.CHALLENGES[row.id].gates
			var position := Map.xz(vehicle.position)
			if position.distance_to(route[row.gate]) < 4.25:
				if vehicle is Aircraft and row.gate == route.size() - 1 \
					and (vehicle.airborne or vehicle.speed > 2.0):
					continue
				row.gate += 1
				if row.gate == route.size():
					running.erase(peer)
					_send(game, peer, "finish", {"id":row.id, "millis":maxi(1,roundi(row.elapsed * 1000.0))})
					continue
				_send(game, peer, "progress", row)
		_trail += delta
		if _trail >= .22:
			_trail = 0.0
			for peer: int in running:
				_send(game, peer, "progress", running[peer])
	_last_check -= delta
	if _last_check <= 0.0:
		_last_check = .4
		_explore(game)
	_show_gate(game)

func _send(game, peer: int, kind: String, values: Dictionary) -> void:
	if peer == 1:
		read(game, kind, values)
	else:
		game.room.send_activity(peer, kind, values)

func read(game, kind: String, values: Dictionary) -> void:
	match kind:
		"progress":
			local_run = values.duplicate()
		"finish":
			local_run.clear()
			var time := int(values.millis)
			var best: bool = game.progress.record(values.id, time)
			var title: String = Progress.CHALLENGES[values.id].title
			var mode: String = Progress.CHALLENGES[values.id].mode
			var reward := 100 if mode == "foot" else (180 if mode == "car" else (220 if mode == "boat" else 200))
			var earned: bool = game.progress.grant_credits(reward)
			game._message("%s · %.2f 秒%s%s" % [title, time / 1000.0,
				" · 新纪录" if best else "", " · 港币 +%d" % reward if earned else ""])
		"stop":
			local_run.clear()
			game._message(str(values.text))

func _explore(game) -> void:
	var point := Map.xz(game.player.position)
	var is_water: bool = game.swimming or game._ridden_vehicle() is Boat
	var aircraft: CharacterBody3D = game._ridden_vehicle()
	if not (aircraft is Aircraft and aircraft.airborne):
		game.progress.remember(Map.nearest_safe(game.player.position, is_water))
	for id: String in Map.LANDMARKS:
		if is_water and id != "east_channel_buoy":
			continue
		var site: Dictionary = Map.LANDMARKS[id]
		if point.distance_squared_to(site.point) < 100.0 and game.progress.discover(id):
			game._message("发现地标 · %s" % site.title)

func _show_gate(game) -> void:
	if not _beacon:
		return
	if not local_run.is_empty():
		_beacon.visible = true
		var course: Dictionary = Progress.CHALLENGES[local_run.id]
		var point: Vector2 = course.gates[local_run.gate]
		var h := Map.WATER_LEVEL if course.mode == "boat" else Map.ground(point)
		_beacon.position = Vector3(point.x, h + .13, point.y)
		_sign.position.y = 1.58
		_sign.text = "检查点 %d / %d" % [local_run.gate, course.gates.size() - 1]
		return
	var site: Dictionary = game.navigation.destination()
	_beacon.visible = not site.is_empty()
	if _beacon.visible:
		var point: Vector2 = site.point
		_beacon.position = Vector3(point.x, Map.ground(point) + .13, point.y)
		_sign.position.y = 1.58
		_sign.text = "目标 · " + str(site.title)

func status(game) -> String:
	if not local_run.is_empty():
		var course: Dictionary = Progress.CHALLENGES[local_run.id]
		var actor: CharacterBody3D = game._ridden_vehicle() if game._ridden_vehicle() else game.player
		var delta: Vector2 = course.gates[local_run.gate] - Map.xz(actor.position)
		var bearing := roundi(rad_to_deg(atan2(delta.x, -delta.y))) % 360
		if bearing < 0:
			bearing += 360
		return "%s · %d / %d · %.0f 米 · 方位 %03d° · %.1f 秒" % [course.title,
			local_run.gate - 1, course.gates.size() - 1, delta.length(), bearing, float(local_run.elapsed)]
	if game._passenger:
		return ""
	var id := available(game._ridden_vehicle())
	if id.is_empty() and game.room.mode == Room.Mode.SOLO and game.progress.foot_trial_ready:
		id = available_foot(Map.xz(game.player.position))
	if id.is_empty():
		return ""
	var best := int(game.progress.best.get(id,0))
	var title: String = Progress.CHALLENGES[id].title
	return "G 开始%s%s" % [title, " · 最快 %.2f 秒" % (best / 1000.0) if best > 0 else ""]
