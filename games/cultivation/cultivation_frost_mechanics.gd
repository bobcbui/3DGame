extends RefCounted

const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
const DISTANCE_SCALE := 0.018
const ARENA_BOUNDS := Rect2(-8.08, -6.83, 16.16, 13.66)
const PILLAR_OFFSETS := [
	Vector2(-282, 67) * DISTANCE_SCALE,
	Vector2(-90, -168) * DISTANCE_SCALE,
	Vector2(92, 154) * DISTANCE_SCALE,
	Vector2(285, 12) * DISTANCE_SCALE,
]
const PILLAR_RADIUS := 26.0 * DISTANCE_SCALE
const RUSH_COLLISION_RADIUS := 35.0 * DISTANCE_SCALE
const RUSH_SPEED := 1150.0 * DISTANCE_SCALE
const STAGGER_SECONDS := 3.2
const STAGGER_MULTIPLIER := 1.5
const LUNGES := [
	{"windup": 1.25, "damage": 17, "trigger": 246 * DISTANCE_SCALE,
		"reach": 330 * DISTANCE_SCALE, "width": 24 * DISTANCE_SCALE, "interval": 3.5},
	{"windup": 1.08, "damage": 21, "trigger": 270 * DISTANCE_SCALE,
		"reach": 365 * DISTANCE_SCALE, "width": 31 * DISTANCE_SCALE, "interval": 2.8},
]

var clean := true
var shattered := 0
var exposed := 0.0
var phase := 1
var active: bool:
	get:
		return _windup > 0.0 or _rush > 0.0 or exposed > 0.0
var windup_left: float:
	get:
		return _windup

var _wait := 0.55
var _windup := 0.0
var _rush := 0.0
var _contacted := false
var _destination := Vector2.ZERO
var _lane_start := Vector2.ZERO
var _origin := Vector3.ZERO
var _root: Node3D
var _lane: Node3D
var _lane_fill: MeshInstance3D
var _lane_edges: Array[MeshInstance3D] = []
var _lane_tip: MeshInstance3D
var _pillars: Array[StaticBody3D] = []
var _pillar_ice: StandardMaterial3D
var _pillar_light: StandardMaterial3D

func bind(parent: Node3D, origin: Vector3) -> void:
	clear()
	_origin = origin
	_root = Node3D.new()
	_root.name = "FrostEncounter"
	parent.add_child(_root)
	_root.global_position = origin
	_pillar_ice = _material(Color("52889f"))
	_pillar_light = _material(Color("a4e2f5"))
	for offset: Vector2 in PILLAR_OFFSETS:
		_pillars.append(_build_pillar(offset))
	_build_lane()

func clear() -> void:
	if is_instance_valid(_root):
		_root.hide()
		_root.queue_free()
	_root = null
	_lane = null
	_lane_fill = null
	_lane_tip = null
	_lane_edges.clear()
	_pillars.clear()
	_wait = 0.55
	_windup = 0.0
	_rush = 0.0
	_contacted = false
	clean = true
	exposed = 0.0
	shattered = 0
	phase = 1

func damage_multiplier() -> float:
	return STAGGER_MULTIPLIER if exposed > 0.0 else 1.0

func interrupt_windup() -> void:
	if _windup <= 0.0:
		return
	_windup = 0.0
	_wait = Rites.INTERRUPT_WAIT
	_lane.hide()

func replica_frame() -> Dictionary:
	return {"shattered": shattered, "exposed": exposed, "windup": _windup, "phase": phase,
		"start": _lane_start, "finish": _destination, "lane": is_instance_valid(_lane) and _lane.visible}

func apply_replica(state: Dictionary) -> void:
	if state.is_empty():
		return
	var broken := int(state.shattered)
	for index in PILLAR_OFFSETS.size():
		if (broken & ~shattered & (1 << index)) != 0:
			_break_pillar(index)
	exposed = float(state.exposed)
	_windup = float(state.windup)
	phase = int(state.phase)
	if state.lane:
		var start: Vector2 = state.start
		var finish: Vector2 = state.finish
		_show_lane(start, finish, start.direction_to(finish), float(LUNGES[phase - 1].width))
	else:
		_lane.hide()

func blocks_walk(point: Vector3) -> bool:
	var local := _flat(point - _origin)
	for index in PILLAR_OFFSETS.size():
		if (shattered & (1 << index)) == 0 and local.distance_squared_to(PILLAR_OFFSETS[index]) < PILLAR_RADIUS * PILLAR_RADIUS:
			return true
	return false

func tick(delta: float, boss: Node3D, player: Vector3, dash_immune: bool) -> Dictionary:
	if not is_instance_valid(_root):
		return {}
	if not is_instance_valid(boss) or boss.is_queued_for_deletion():
		_windup = 0.0
		exposed = 0.0
		_end_rush()
		return {}
	if exposed > 0.0:
		exposed = maxf(0.0, exposed - delta)
		return {"recovered": true} if exposed == 0.0 else {}
	_wait = maxf(0.0, _wait - delta)
	if _rush > 0.0:
		return _advance_rush(delta, boss, player, dash_immune)
	if _windup > 0.0:
		_windup = maxf(0.0, _windup - delta)
		if _windup == 0.0:
			_wait = LUNGES[phase - 1].interval
			_rush = _flat(boss.global_position).distance_to(_destination) / RUSH_SPEED + 0.02
		return {}
	if _wait > 0.0 or float(boss.get("windup")) > 0.0 or float(boss.get("recovery")) > 0.0:
		return {}
	phase = 2 if int(boss.get("health")) * 2 <= int(boss.get("_max_health")) else 1
	var lunge: Dictionary = LUNGES[phase - 1]
	var start := _flat(boss.global_position)
	var target := _flat(player)
	if start.distance_to(target) > float(lunge.trigger):
		return {}
	var aim := start.direction_to(target) if start.distance_squared_to(target) > 0.0001 else Vector2.RIGHT
	_destination = start + aim * _clear_reach(start, aim, float(lunge.reach))
	_contacted = false
	_windup = lunge.windup
	var body := boss.get("body") as Node3D
	if is_instance_valid(body):
		body.rotation.y = atan2(aim.x, aim.y)
	_show_lane(start, _destination, aim, float(lunge.width))
	return {"windup": true}

func _clear_reach(start: Vector2, aim: Vector2, reach: float) -> float:
	var near_edge := _flat(_origin) + ARENA_BOUNDS.position
	var far_edge := _flat(_origin) + ARENA_BOUNDS.end
	for axis in 2:
		var component := aim[axis]
		if absf(component) > 0.0001:
			var edge := far_edge[axis] if component > 0.0 else near_edge[axis]
			reach = minf(reach, (edge - start[axis]) / component)
	return maxf(0.0, reach)

func _advance_rush(delta: float, boss: Node3D, player: Vector3, dash_immune: bool) -> Dictionary:
	var travelled := minf(delta, _rush) * RUSH_SPEED
	_rush = maxf(0.0, _rush - delta)
	if float(boss.get("root_left")) > 0.0:
		if _rush == 0.0:
			_lane.hide()
		return {}

	var start := _flat(boss.global_position)
	var candidate := start.move_toward(_destination, travelled)
	var first := 1.0
	var pillar_hit := -1
	if not start.is_equal_approx(candidate):
		for index in PILLAR_OFFSETS.size():
			if (shattered & (1 << index)) != 0:
				continue
			var pillar: Vector2 = _flat(_origin) + PILLAR_OFFSETS[index]
			var hit_at := Geometry2D.segment_intersects_circle(start, candidate, pillar, RUSH_COLLISION_RADIUS)
			if start.distance_squared_to(pillar) <= RUSH_COLLISION_RADIUS * RUSH_COLLISION_RADIUS:
				hit_at = 0.0
			if hit_at >= 0.0 and hit_at <= first:
				pillar_hit = index
				first = hit_at
	var finish := start.lerp(candidate, first)
	boss.global_position = Vector3(finish.x, boss.global_position.y, finish.y)
	var result := {}
	if not _contacted:
		var nearest := start if start.is_equal_approx(finish) else Geometry2D.get_closest_point_to_segment(_flat(player), start, finish)
		var lunge: Dictionary = LUNGES[phase - 1]
		if _flat(player).distance_squared_to(nearest) <= float(lunge.width) * float(lunge.width):
			_contacted = true
			result["lunge_contact"] = true
			if not dash_immune:
				clean = false
				result["lunge_hit"] = true
				result["damage"] = lunge.damage
	if pillar_hit >= 0:
		_break_pillar(pillar_hit)
		exposed = STAGGER_SECONDS
		result["blocked"] = pillar_hit
		result["stagger"] = true
		_end_rush()
	elif _rush == 0.0 or finish.is_equal_approx(_destination):
		_end_rush()
	return result

func _end_rush() -> void:
	_rush = 0.0
	_lane.hide()

func _build_pillar(offset: Vector2) -> StaticBody3D:
	var pillar := StaticBody3D.new()
	pillar.position = Vector3(offset.x, 0, offset.y)
	_root.add_child(pillar)
	var collider := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.height = 2.9
	cylinder.radius = PILLAR_RADIUS
	collider.shape = cylinder
	collider.position.y = 1.45
	pillar.add_child(collider)
	_part(pillar, _crystal(0.58, 0.43, 0.13), Vector3.UP * 0.29, _pillar_ice)
	_part(pillar, _crystal(2.25, 0.34, 0.23), Vector3.UP * 1.43, _pillar_ice)
	_part(pillar, _crystal(0.66, 0.23, 0.0), Vector3.UP * 2.88, _pillar_light)
	for index in 3:
		var angle := TAU * float(index) / 3.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var shard := _part(pillar, _crystal(1.48, 0.14, 0.04), radial * 0.27 + Vector3.UP * 0.90, _pillar_light)
		shard.rotation.z = -0.16 * radial.x
		shard.rotation.x = 0.16 * radial.z
	return pillar

func _break_pillar(index: int) -> void:
	shattered |= 1 << index
	var pillar := _pillars[index]
	var point := pillar.position
	pillar.hide()
	(pillar.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	pillar.queue_free()
	var fragments := Node3D.new()
	fragments.position = point
	_root.add_child(fragments)
	var tween := fragments.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in 8:
		var angle := TAU * (float(i) / 8.0 + float(index) * 0.09)
		var direction := Vector3(cos(angle), 0, sin(angle))
		var height := 0.35 + 0.30 * float(i % 6)
		var material := _pillar_light if i % 2 == 0 else _pillar_ice
		var shard := _part(fragments, _crystal(0.45 + 0.15 * (i % 3), 0.13, 0.025),
			direction * 0.18 + Vector3.UP * height, material)
		tween.tween_property(shard, "position", direction * (0.9 + 0.15 * (i % 4)) + Vector3.UP * 0.15, 0.48)
		tween.tween_property(shard, "rotation", direction * 2.8, 0.48)
		tween.tween_property(shard, "scale", Vector3.ZERO, 0.48)
	tween.chain().tween_callback(fragments.queue_free)

func _build_lane() -> void:
	_lane = Node3D.new()
	_root.add_child(_lane)
	var fill := _material(Color(0.23, 0.62, 0.98, 0.32), true)
	fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var edge := _material(Color("8cddff"), true)
	_lane_fill = _part(_lane, BoxMesh.new(), Vector3.ZERO, fill)
	for i in 2:
		_lane_edges.append(_part(_lane, BoxMesh.new(), Vector3.ZERO, edge))
	var tip := TorusMesh.new()
	tip.inner_radius = 0.19
	tip.outer_radius = 0.25
	tip.rings = 16
	tip.ring_segments = 8
	_lane_tip = _part(_lane, tip, Vector3.ZERO, edge)
	_lane.hide()

func _show_lane(start: Vector2, finish: Vector2, aim: Vector2, width: float) -> void:
	_lane_start = start
	var local := start - _flat(_origin)
	var length := maxf(0.07, start.distance_to(finish))
	_lane.position = Vector3(local.x, 0.13, local.y)
	_lane.rotation.y = atan2(aim.x, aim.y)
	(_lane_fill.mesh as BoxMesh).size = Vector3(width * 2.0, 0.012, length)
	_lane_fill.position.z = length * 0.5
	_lane_edges[0].position = Vector3(-width, 0.012, length * 0.5)
	_lane_edges[1].position = Vector3(width, 0.012, length * 0.5)
	for edge: MeshInstance3D in _lane_edges:
		(edge.mesh as BoxMesh).size = Vector3(0.046, 0.018, length)
	_lane_tip.position = Vector3(0, 0.018, length - 0.05)
	_lane.show()

static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

static func _crystal(height: float, base: float, top: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.height = height
	mesh.bottom_radius = base
	mesh.top_radius = top
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh

static func _part(parent: Node3D, mesh: Mesh, point: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = point
	part.material_override = material
	if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _material(tint: Color, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.68
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
