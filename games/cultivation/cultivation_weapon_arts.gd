extends RefCounted

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const STEP_METERS := preload("res://games/cultivation/cultivation_field_arts.gd").STEP_METERS
const COMBAT_SECONDS := 6.0
const ENGAGEMENT_RADIUS := 184.0 * STEP_METERS
const AIRBORNE_CLEARANCE := 0.45
const DISPLACEMENT_RADIUS := 0.27
const DISPLACEMENT_HEIGHT := 1.95
const DISPLACEMENT_CENTER := Vector3.UP * 1.10
const DISPLACEMENT_REFINEMENTS := 8
const SKILLS := {
	"willow_flurry": {"name": "青篁三叠", "type": "攻诀", "family": "flying", "effect": "willow_flurry", "aimed": true,
		"description": "朝鼠标方向依次斩出三道飞剑。每轮在起手时的扇面内造成 14 点基础伤害，轮间隔 0.13 秒。",
		"aliases": "飞剑 三连 扇面 翡翠 叠剑", "cost": 16, "cooldown": 4.0, "color": Color("a3edb3"),
		"radius": 112.0 * STEP_METERS, "half_angle": 0.85, "damage": 14, "waves": 3, "interval": 0.13},
	"mountain_quake": {"name": "八荒地锁", "type": "攻诀", "family": "saber", "effect": "mountain_quake",
		"description": "在脚下布下地锁。0.55 秒后，原落点周围的敌人受到 54 点基础伤害，正在蓄力的术法会被打断。",
		"aliases": "玄刀 延时 打断 地脉 预告 镇岳", "cost": 26, "cooldown": 12.0, "color": Color("ffb47e"),
		"radius": 145.0 * STEP_METERS, "damage": 54, "delay": 0.55, "interrupt": true},
	"spear_hook": {"name": "赤龙摄魂", "type": "攻诀", "family": "spear", "effect": "spear_hook", "aimed": true,
		"description": "朝鼠标方向掷出火索，对直线上的第一只敌人造成 29 点基础伤害，并将存活的目标向自己拉近最多 3.15 米。遇到墙壁、石柱或地形边界时停止拉拽。",
		"aliases": "龙枪 火索 拉近 拉拽 拉怪 首个目标", "cost": 20, "cooldown": 9.0, "color": Color("ff8768"),
		"reach": 235.0 * STEP_METERS, "half_width": 24.0 * STEP_METERS, "pull": 90.0 * STEP_METERS, "damage": 29},
	"willow_retreat": {"name": "飞叶归身", "type": "攻诀", "family": "flying", "effect": "willow_retreat", "aimed": true, "requires_ground": true,
		"description": "飞剑贯穿瞄准线上的敌人，造成 32 点基础伤害。出剑后朝反方向迅速退开，遇到墙壁、石柱或地形边界即停。",
		"aliases": "飞剑 后撤 穿刺 退步 穿行", "cost": 24, "cooldown": 8.0, "color": Color("8feab9"),
		"reach": 165.0 * STEP_METERS, "half_width": 22.0 * STEP_METERS, "retreat": 95.0 * STEP_METERS, "damage": 32},
	"mountain_cleave": {"name": "镇岳翻印", "type": "攻诀", "family": "saber", "effect": "mountain_cleave", "aimed": true,
		"description": "朝瞄准方向挥出宽阔刀势，前方扇面内的敌人各承受 62 点基础伤害。",
		"aliases": "玄刀 宽扇 扇面 扇斩 山印", "cost": 25, "cooldown": 6.0, "color": Color("ffc08f"),
		"radius": 145.0 * STEP_METERS, "half_angle": 1.12, "damage": 62},
	"spear_thrust": {"name": "离火贯虹", "type": "攻诀", "family": "spear", "effect": "spear_thrust", "aimed": true,
		"description": "朝瞄准方向引出细长火虹，贯穿直线内的敌人，各造成 41 点基础伤害。",
		"aliases": "龙枪 贯穿 火虹 细线 穿刺", "cost": 19, "cooldown": 4.0, "color": Color("ff9477"),
		"reach": 335.0 * STEP_METERS, "half_width": 17.0 * STEP_METERS, "damage": 41},
	"tide_blade": {"name": "分海月轮", "type": "攻诀", "family": "tide", "effect": "tide_blade", "aimed": true,
		"description": "沿瞄准方向放出宽幅水月，水刃路径上的敌人各承受 42 点基础伤害。",
		"aliases": "潮剑 宽幅 贯穿 水月 水刃", "cost": 21, "cooldown": 5.0, "color": Color("8de5eb"),
		"reach": 310.0 * STEP_METERS, "half_width": 37.0 * STEP_METERS, "damage": 42},
}

static func displacement_sweep(space: PhysicsDirectSpaceState3D, collision_mask := 1,
		exclude: Array[RID] = []) -> Callable:
	if space == null or collision_mask == 0:
		return Callable()
	var capsule := CapsuleShape3D.new()
	capsule.radius = DISPLACEMENT_RADIUS
	capsule.height = DISPLACEMENT_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = collision_mask
	query.exclude = exclude
	return _segment_is_clear.bind(space, query)

static func _segment_is_clear(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D,
		query: PhysicsShapeQueryParameters3D) -> bool:
	# The surface handles foot support. The raised capsule checks solid obstacles at body height.
	query.transform.origin = from + DISPLACEMENT_CENTER
	query.motion = to - from
	var fractions := space.cast_motion(query)
	if fractions.is_empty() or fractions[0] < 0.9999:
		return false
	query.transform.origin = to + DISPLACEMENT_CENTER
	query.motion = Vector3.ZERO
	return space.intersect_shape(query, 1).is_empty()

static func pull_toward(from: Vector3, toward: Vector3, distance: float, surface: Callable,
		sweep := Callable(), step_size := 0.24, ledge_limit := 0.75) -> Vector3:
	var start := Vector2(from.x, from.z)
	var movement := (Vector2(toward.x, toward.z) - start).limit_length(distance)
	if movement.is_zero_approx():
		return from
	var steps := maxi(1, ceili(movement.length() / step_size))
	var safe := from
	for index in range(1, steps + 1):
		var probe := start + movement * (float(index) / steps)
		var next := _displacement_sample(safe, probe, surface, sweep, ledge_limit)
		if next.is_finite():
			safe = next
			continue
		if sweep.is_valid():
			safe = _refine_displacement(safe, probe, surface, sweep, ledge_limit)
		break
	return safe

static func _displacement_sample(from: Vector3, probe: Vector2, surface: Callable, sweep: Callable,
		ledge_limit: float) -> Vector3:
	var point: Vector3 = surface.call(probe)
	if not point.is_finite() or Vector2(point.x, point.z).distance_squared_to(probe) > 0.0001 \
			or absf(point.y - from.y) > ledge_limit or (sweep.is_valid() and not sweep.call(from, point)):
		return Vector3.INF
	return point

static func _refine_displacement(from: Vector3, blocked: Vector2, surface: Callable, sweep: Callable,
		ledge_limit: float) -> Vector3:
	var safe := from
	for _refinement in DISPLACEMENT_REFINEMENTS:
		var probe := Vector2(safe.x, safe.z).lerp(blocked, 0.5)
		var next := _displacement_sample(from, probe, surface, sweep, ledge_limit)
		if next.is_finite():
			safe = next
		else:
			blocked = probe
	return safe

static func is_submerged(point: Vector3) -> bool:
	return point.y < Journey.water_level(Vector2(point.x, point.z))
