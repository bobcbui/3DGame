extends Node3D

const Sect := preload("res://games/cultivation/cultivation_sect.gd")

signal struck(origin: Vector3, radius: float, damage: int)
signal hazards_struck(zones: Array[Dictionary], damage: int)
signal rite_started
signal rite_struck(zones: Array[Dictionary], damage: int)
signal rite_interrupted
signal interrupt_requested

const RoadView := preload("res://games/cultivation/cultivation_road_view.gd")
const BeastView := preload("res://games/cultivation/cultivation_station_beast_view.gd")
const Rites := preload("res://games/cultivation/cultivation_guardian_rites.gd")
static var _stone_spirit: PackedScene
static var _rune_colors: Dictionary[Color, StandardMaterial3D] = {}
const COLORS := {
	"frost": Color("b0e7f8"),
	"thunder": Color("edd084"),
	"tide": Color("92d9d2"),
	"grove": Color("b6e994"),
	"sand": Color("e8bd72"),
	"bell": Color("e4a872"),
	"mirror": Color("c8f0ff"),
	"kiln": Color("fb9070"),
	"loom": Color("c8b6fb"),
	"practice": Color("dce8bc"),
}
const RITE_CUES := {"stone_guard": "quake", "thunder": "thunder", "tide": "water", "grove": "quake",
	"sand": "gust", "bell": "road_bell", "mirror": "frost", "kiln": "fire_seal", "loom": "stars", "pine_fire": "fire_seal"}
const HAZARD_FILL := Color(0.94, 0.31, 0.11, 0.29)
const HAZARD_EDGE := Color(1.0, 0.62, 0.35, 0.94)
const PATROL_AGGRO_RADIUS := 3.312
const PATROL_LEASH_RADIUS := 8.64
const PATROL_STRIKE_RANGE := 1.584
const PATROL_STRIKE_TRIGGER := 1.116
const PATROL_WINDUP := 0.55
const PATROL_DAMAGE := 14
const PATROL_SWEEP := acos(0.38)
const PATROL_CHASE_SPEED := 1.872
const PATROL_WALK_SPEED := 0.468
const PATROL_RETURN_SPEED := 2.07
const PATROL_HOME_RADIUS := 1.17
const PATROL_HEAL_PER_SECOND := 2.0
const PLATFORM_BOUNDS := Rect2(-8.45, -7.20, 16.90, 14.40)
static var _platform_polygon := PackedVector2Array([
	Vector2(-8.45, -7.20), Vector2(8.45, -7.20), Vector2(8.45, 7.20), Vector2(-8.45, 7.20),
])

var guardian := false
var display_name := ""
var health_override := 0
var behavior := ""
var encounter := ""
var appearance_seed := ""
var species := ""
var station_camp := ""
var station_member := -1
var road_wolf: Node3D
var station_beast: Node3D
var health := 65
var show_name_health := true
var body: Node3D
var hp_bar: CultivationNearbyCaption
var windup := 0.0
var recovery := 0.0
var rite_kind := ""
var followup_rite := ""
var _casting_kind := ""
var frontier_tier := 0
var _feint_left := 0.0
var _feint_cooldown := 0.0
var rite_phase := 0
var rite_name := ""
var rite_left := Rites.INITIAL_WAIT
var rite_afterglow := 0.0
var root_left := 0.0
var elapsed := 0.0
var center: Vector3
var patrol_engaged := false
var patrol_recovery_fraction := 0.0
var _patrol_home: Vector3
var _patrol_phase := 0.0
var _patrol_surface: Callable
var _patrol_warning_triangles := PackedVector2Array()
var _patrol_warning_clipped := false
var level := 1
var _base_health := 65
var _max_health := 65
var _attack_radius := 1.58
var _attack_reach := 1.25
var _attack_delay := 0.63
var _attack_damage := 16
var _move_speed := 1.80
var _guardian_basic: Dictionary = {}
var _warnings: Array[MeshInstance3D] = []
var _active_hazards: Array[Dictionary] = []
var _hazard_marker: MeshInstance3D

var _replica_point := Vector3.ZERO
var _replica_facing := 0.0

func configure_encounter(entry: Dictionary, origin: Vector3) -> void:
	guardian = entry.guardian
	display_name = entry.get("display_name", "")
	health_override = entry.get("health", 0)
	behavior = entry.get("behavior", "")
	encounter = entry.get("encounter", "")
	appearance_seed = entry.get("appearance_seed", "")
	species = entry.get("species", "")
	station_camp = entry.get("station_camp", "")
	station_member = entry.get("station_member", -1)
	center = origin
	position = origin + entry.offset

func _ready() -> void:
	var default_tint := Color("eec17a") if guardian else Color("83e8dd")
	var tint: Color = COLORS.get(behavior, default_tint)
	_configure_attack()
	_max_health = health_override if health_override > 0 else (148 if guardian else 65)
	_base_health = _max_health
	health = _max_health
	_patrol_home = global_position
	_patrol_phase = float(posmod(appearance_seed.hash(), 360)) * PI / 180.0
	body = Node3D.new()
	add_child(body)
	if behavior == "practice":
		_build_target()
	elif species in ["wolf", "crane", "stag", "serpent"]:
		var seed_text := behavior if appearance_seed.is_empty() else appearance_seed
		station_beast = BeastView.build(body, species, seed_text)
		if guardian:
			station_beast.scale *= 1.55
			for side: float in [-1.0, 1.0]:
				_shard(Vector3(side * 0.41, 1.17, 0.39), Vector3(0.13, 0.37, 0.16), Color("b5eaf9"), true)
	elif behavior == "road_wolf":
		road_wolf = RoadView.build_wolf(body)
	else:
		if _stone_spirit == null:
			_stone_spirit = load("res://games/cultivation/assets/models/golem.scn")
		var spirit := _stone_spirit.instantiate()
		body.add_child(spirit)
		var rock := spirit.get_node("Geometry") as MeshInstance3D
		for i in rock.mesh.get_surface_count():
			var material := rock.mesh.surface_get_material(i) as StandardMaterial3D
			if material != null and material.resource_name == "Runes":
				if not _rune_colors.has(tint):
					var rune: StandardMaterial3D = material.duplicate()
					rune.albedo_color = tint
					rune.emission_enabled = true
					rune.emission = tint
					rune.emission_energy_multiplier = 0.30
					_rune_colors[tint] = rune
				rock.set_surface_override_material(i, _rune_colors[tint])
		body.scale *= 1.38 if guardian else 1.0
	if behavior != "practice" and encounter != "station" and _guardian_basic.is_empty():
		_build_warnings()
	hp_bar = CultivationNearbyCaption.new()
	hp_bar.practice_target = behavior == "practice"
	hp_bar.combat_only = not hp_bar.practice_target
	hp_bar.font = preload("res://assets/ui_font.ttc")
	hp_bar.font_size = 36
	hp_bar.pixel_size = 0.006
	hp_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hp_bar.position.y = 2.42 if guardian else 2.02
	add_child(hp_bar)
	_update_name()

func raise_level(next: int) -> void:
	if next <= level or behavior == "practice" or encounter in ["fire_drill", "practice_sandbox"]:
		return
	level = mini(next, 6)
	var fraction := float(health) / _max_health
	_max_health = roundi(_base_health * (1.0 + 0.24 * (level - 1)))
	health = maxi(1, roundi(_max_health * fraction)) if health > 0 else 0
	_update_name()

func _build_target() -> void:
	var stand := BoxMesh.new()
	stand.size = Vector3(0.15, 1.25, 0.15)
	_target_part(stand, Vector3.UP * 0.63, Color("77513f"))
	var foot := BoxMesh.new()
	foot.size = Vector3(0.88, 0.12, 0.45)
	_target_part(foot, Vector3.UP * 0.06, Color("765948"))
	var radii := [0.54, 0.40, 0.27, 0.12]
	var colors := [Color("694438"), Color("d8b482"), Color("a84b42"), Color("f6e1a6")]
	for index in radii.size():
		var disk := CylinderMesh.new()
		disk.rings = 0
		disk.top_radius = radii[index]
		disk.bottom_radius = radii[index]
		disk.radial_segments = 28
		disk.height = 0.056 if index == 0 else 0.008
		var plate := _target_part(disk, Vector3(0, 1.12, 0.02 + index * 0.016), colors[index])
		plate.rotation.x = PI * 0.5

func _target_part(mesh: PrimitiveMesh, center: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.95
	part.material_override = surface
	body.add_child(part)
	return part

func _configure_attack() -> void:
	if encounter == "station":
		_attack_delay = PATROL_WINDUP
		_attack_damage = PATROL_DAMAGE
		return
	if guardian:
		_attack_radius = 2.55
		_attack_reach = 2.05
		_attack_delay = 0.88
		_attack_damage = 29
		_move_speed = 2.22
		var kind := "stone_guard" if behavior.is_empty() else behavior
		_guardian_basic = Rites.basic(kind)
		if Rites.supports(kind):
			rite_kind = kind
		if not _guardian_basic.is_empty():
			_attack_delay = _guardian_basic.time
			_attack_damage = _guardian_basic.damage
			_attack_reach = float(_guardian_basic.reach) * 0.9
			_move_speed = _guardian_basic.speed
			return
	match behavior:
		"road_wolf":
			_attack_radius = 1.65
			_attack_reach = 1.35
			_attack_delay = 0.76
			_attack_damage = 12
			_move_speed = 2.02
		"frost":
			_attack_delay = 0.94 if guardian else 0.72
			_attack_damage = 21 if guardian else 13
		"thunder":
			_attack_radius = 2.02 if guardian else 1.48
			_attack_reach = 8.1 if guardian else 6.2
			_attack_delay = 0.99 if guardian else 0.80
			_attack_damage = 27 if guardian else 13
		"tide":
			_attack_radius = 1.28
			_attack_reach = 3.9 if guardian else 3.3
			_attack_delay = 1.03 if guardian else 0.82
			_attack_damage = 25 if guardian else 15

func _build_warnings() -> void:
	var ring := TorusMesh.new()
	ring.ring_segments = 8
	ring.outer_radius = _attack_radius
	ring.inner_radius = _attack_radius - 0.105
	ring.rings = 40
	var marker := StandardMaterial3D.new()
	marker.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.albedo_color = Color("ffa66b")
	var warning := MeshInstance3D.new()
	warning.mesh = ring
	warning.material_override = marker
	warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warning.top_level = true
	warning.hide()
	add_child(warning)
	_warnings.append(warning)

func tick(delta: float, target: Vector3) -> void:
	var patrol_move_delta := maxf(0.0, delta - root_left)
	root_left = maxf(0.0, root_left - delta)
	if behavior == "practice" or health <= 0:
		return
	elapsed += delta
	if encounter == "fire_drill":
		recovery = _decay(recovery, delta)
		_tick_rite(delta, target)
		_animate_fighter(delta, 0.0)
		return
	if road_wolf == null and station_beast == null:
		body.position.y = 1.1 + sin(elapsed * 3.1) * 0.13
	if encounter == "road" and Sect.contains(target):
		windup = 0.0
		_animate_fighter(delta, 0.0)
		return
	if encounter == "station":
		_tick_patrol(delta, patrol_move_delta, target)
		return
	recovery = _decay(recovery, delta)
	if _flank_step(delta,target):
		return
	if _tick_rite(delta, target):
		_animate_fighter(delta, 0.0)
		return
	if windup > 0:
		_animate_fighter(delta, 0.0)
		windup = _decay(windup, delta)
		if windup == 0:
			_strike()
		return
	var offset := target - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance > 0.1:
		body.rotation.y = atan2(offset.x, offset.z)
	if recovery > 0 or distance > 12.0:
		_animate_fighter(delta, 0.0)
		return
	var previous := position
	if distance <= _attack_reach:
		_begin_attack(target, offset)
	elif root_left <= 0.0:
		var step := minf(_move_speed * delta, distance - _attack_reach)
		position += offset.normalized() * step
		position.x = clampf(position.x, center.x - 7.7, center.x + 7.7)
		position.z = clampf(position.z, center.z - 6.7, center.z + 6.7)
		if encounter == "road" and Sect.contains(position):
			position = previous
	_animate_fighter(delta, position.distance_to(previous) / maxf(delta, 0.0001))

func animate_mechanic(delta: float, motion: Vector3) -> void:
	root_left = maxf(0.0, root_left - delta)
	if motion.length_squared() > 0.00001:
		body.rotation.y = atan2(motion.x, motion.z)
	_animate_fighter(delta, minf(6.0, motion.length() / maxf(delta, 0.0001)))

func setup_patrol_surface(surface: Callable) -> void:
	_patrol_surface = surface

func patrol_can_target(point: Vector3) -> bool:
	if encounter != "station" or health <= 0 or not point.is_finite() or Sect.contains(point):
		return false
	var target := Vector2(point.x, point.z)
	var home := Vector2(_patrol_home.x, _patrol_home.z)
	var here := Vector2(global_position.x, global_position.z)
	return home.distance_squared_to(target) <= PATROL_LEASH_RADIUS * PATROL_LEASH_RADIUS \
		and (patrol_engaged or here.distance_squared_to(target) < PATROL_AGGRO_RADIUS * PATROL_AGGRO_RADIUS)

func patrol_memory() -> Dictionary:
	if not patrol_needs_tick():
		return {}
	var cooldown := maxf(recovery, windup + Rites.BASIC_RECOVERY) if windup > 0.0 else recovery
	return {"health": health, "recovery_fraction": patrol_recovery_fraction, "recovery": cooldown,
		"root_left": root_left, "elapsed": elapsed, "position": global_position}

func patrol_needs_tick() -> bool:
	if encounter != "station" or health <= 0:
		return false
	var offset := Vector2(global_position.x - _patrol_home.x, global_position.z - _patrol_home.z)
	return health < _max_health or patrol_engaged or windup > 0.0 or recovery > 0.0 \
		or root_left > 0.0 or offset.length_squared() > PATROL_HOME_RADIUS * PATROL_HOME_RADIUS

func restore_patrol(memory: Dictionary) -> void:
	if encounter != "station" or memory.is_empty():
		return
	cancel_attack()
	patrol_engaged = false
	health = clampi(int(memory.get("health", _max_health)), 1, _max_health)
	patrol_recovery_fraction = clampf(_patrol_time(memory.get("recovery_fraction", 0.0)), 0.0, 0.999999)
	recovery = _patrol_time(memory.get("recovery", 0.0))
	root_left = _patrol_time(memory.get("root_left", 0.0))
	elapsed = _patrol_time(memory.get("elapsed", 0.0))
	var saved: Vector3 = memory.get("position", _patrol_home)
	var point := Vector2(saved.x, saved.z)
	var home := Vector2(_patrol_home.x, _patrol_home.z)
	if saved.is_finite() and point.distance_to(home) <= PATROL_LEASH_RADIUS + 0.05:
		var grounded := _patrol_ground(point, saved.y)
		if grounded.is_finite():
			global_position = grounded
	_update_name()

static func _patrol_time(value: float) -> float:
	return maxf(0.0, value) if is_finite(value) else 0.0

func _tick_patrol(delta: float, move_delta: float, target: Vector3) -> void:
	recovery = _decay(recovery, delta)
	if windup > 0.0:
		_animate_fighter(delta, 0.0)
		windup = _decay(windup, delta)
		if windup == 0.0:
			_strike()
		return
	patrol_engaged = patrol_can_target(target)
	var here := Vector2(global_position.x, global_position.z)
	if patrol_engaged:
		var destination := Vector2(target.x, target.z)
		var offset := destination - here
		if offset.length_squared() < PATROL_STRIKE_TRIGGER * PATROL_STRIKE_TRIGGER:
			var aim := offset.normalized() if not offset.is_zero_approx() else Vector2.LEFT
			body.rotation.y = atan2(aim.x, aim.y)
			if recovery == 0.0:
				_active_hazards.assign([_cone(global_position, body.rotation.y, PATROL_STRIKE_RANGE, PATROL_SWEEP)])
				windup = PATROL_WINDUP
				_draw_hazards()
			_animate_fighter(delta, 0.0)
			return
		_step_patrol(here, destination, PATROL_CHASE_SPEED * move_delta, delta)
		return
	var home := Vector2(_patrol_home.x, _patrol_home.z)
	var angle := _patrol_phase + elapsed * 0.42
	var returning := here.distance_squared_to(home) > PATROL_HOME_RADIUS * PATROL_HOME_RADIUS
	if not returning:
		_heal_patrol(delta)
	var pace := PATROL_RETURN_SPEED if returning else PATROL_WALK_SPEED
	var patrol_point := home + Vector2(cos(angle) * 0.504, sin(angle * 1.5) * 0.234)
	_step_patrol(here, patrol_point, pace * move_delta, delta)

func _step_patrol(here: Vector2, target: Vector2, travel: float, delta: float) -> void:
	var moved := Vector2.ZERO
	if travel > 0.0 and here.distance_squared_to(target) > 0.036 * 0.036:
		var next := here.move_toward(target, travel)
		var grounded := _patrol_ground(next, global_position.y)
		var maximum_step := maxf(0.19, here.distance_to(next) * 0.93)
		if grounded.is_finite() and absf(grounded.y - global_position.y) <= maximum_step:
			global_position = grounded
			moved = next - here
	if not moved.is_zero_approx():
		body.rotation.y = atan2(moved.x, moved.y)
	_animate_fighter(delta, moved.length() / maxf(delta, 0.0001))

func _heal_patrol(delta: float) -> void:
	if health == _max_health:
		patrol_recovery_fraction = 0.0
		return
	patrol_recovery_fraction += delta * PATROL_HEAL_PER_SECOND
	var points := mini(_max_health - health, floori(patrol_recovery_fraction + 0.000001))
	if points > 0:
		health += points
		patrol_recovery_fraction = maxf(0.0, patrol_recovery_fraction - points) if health < _max_health else 0.0
		_update_name()

func _patrol_ground(point: Vector2, fallback_y: float) -> Vector3:
	if Sect.GROUNDS.grow(0.65).has_point(point):
		return Vector3.INF
	if not _patrol_surface.is_valid():
		return Vector3(point.x, fallback_y, point.y)
	var sample: Vector3 = _patrol_surface.call(point)
	return Vector3(point.x, sample.y, point.y) if sample.is_finite() else Vector3.INF

func flee(delta: float, exit: Vector3, speed: float) -> bool:
	var available := maxf(0, delta - root_left)
	root_left = maxf(0, root_left - delta)
	var offset := exit - position
	body.rotation.y = atan2(offset.x, offset.z)
	position = position.move_toward(exit, available * speed)
	_animate_fighter(delta, speed * available / maxf(delta, 0.0001))
	return position.distance_squared_to(exit) <= 0.02

func _animate_fighter(delta: float, speed: float) -> void:
	if road_wolf != null:
		RoadView.pose_wolf(road_wolf, delta, speed)
	elif station_beast != null:
		BeastView.pose(station_beast, delta, speed)

func _begin_attack(target: Vector3, offset: Vector3) -> void:
	if frontier_tier>0 and species=="wolf":
		var pounce:=body.create_tween()
		pounce.tween_property(body,"position:y",-.12,_attack_delay*.5)
		pounce.tween_property(body,"position:y",.26,_attack_delay*.48)
		pounce.tween_property(body,"position:y",0,.19)
	var origin := global_position
	if not _guardian_basic.is_empty():
		var aim := _attack_aim(offset)
		var angle := atan2(aim.x, aim.y)
		var reach: float = _guardian_basic.reach
		var width: float = _guardian_basic.width
		if width > 0.0:
			var middle := origin + Vector3(aim.x, 0, aim.y) * (reach * 0.5)
			_active_hazards.assign([_strip(middle, angle, reach * 0.5, width)])
		else:
			_active_hazards.assign([_cone(origin, angle, reach, Rites.BASIC_ANGLE)])
		_draw_hazards()
		windup = _attack_delay
		return
	match behavior:
		"thunder":
			_place_warning(0, Vector3(target.x, origin.y, target.z))
		"tide":
			var facing := offset.normalized()
			if facing.is_zero_approx():
				facing = Vector3.BACK
			var crest := origin + facing * 2.86
			_place_warning(0, crest)
		_:
			_place_warning(0, origin)
	windup = _attack_delay

func _place_warning(index: int, origin: Vector3) -> void:
	var warning := _warnings[index]
	warning.global_position = origin + Vector3.UP * 0.13
	warning.show()

func _strike() -> void:
	if not _active_hazards.is_empty():
		var attack := _active_hazards.duplicate()
		_clear_hazards()
		recovery = Rites.BASIC_RECOVERY
		hazards_struck.emit(attack, _attack_damage)
		return
	for warning in _warnings:
		struck.emit(warning.global_position - Vector3.UP * 0.13, _attack_radius, _attack_damage)
		if is_queued_for_deletion():
			return
		warning.hide()
	recovery = 1.55 if guardian else 1.8

func _flank_step(delta: float, target: Vector3) -> bool:
	if frontier_tier < 4 or species != "wolf" or windup > 0 or rite_phase > 0 or root_left > 0:
		return false
	_feint_cooldown = maxf(0,_feint_cooldown-delta)
	var flat := Vector2(target.x-position.x,target.z-position.z)
	if _feint_left <= 0 and _feint_cooldown <= 0 and flat.length_squared() < 6*6 and flat.length_squared() > 1.0:
		_feint_left = 0.65
		_feint_cooldown = 5.5
	if _feint_left <= 0:
		return false
	_feint_left -= delta
	body.rotation.y = atan2(flat.x,flat.y)
	if _feint_left < 0.43:
		var side := flat.normalized().orthogonal() * (1.0 if station_member%2 == 0 else -1.0)
		var p := Vector2(position.x,position.z) + side * 3.4 * delta
		p = p.clamp(Vector2(center.x-7.7,center.z-6.7),Vector2(center.x+7.7,center.z+6.7))
		position = _patrol_ground(p,position.y)
	_animate_fighter(delta,2.8)
	return true

func _tick_rite(delta: float, target: Vector3) -> bool:
	if rite_kind.is_empty():
		return false
	rite_left = _decay(rite_left, delta)
	if rite_afterglow > 0.0:
		rite_afterglow = _decay(rite_afterglow, delta)
		if rite_afterglow == 0.0:
			var chain := not followup_rite.is_empty() and _casting_kind == rite_kind
			var phase := rite_phase
			_clear_hazards()
			if chain and global_position.distance_squared_to(target) < 12*12:
				_begin_rite(followup_rite,phase,target)
		else:
			_update_hazard_ink()
		return true
	if rite_phase > 0:
		windup = _decay(windup, delta)
		if windup == 0.0:
			var cast := Rites.spec(_casting_kind, rite_phase)
			rite_afterglow = Rites.AFTERGLOW
			recovery = Rites.RECOVERY
			rite_left = cast.interval
			_update_hazard_ink()
			rite_struck.emit(_active_hazards.duplicate(), cast.damage)
		return true
	if windup > 0.0 or recovery > 0.0 or rite_left > 0.0:
		return false
	var phase := 2 if health * 2 <= _max_health else 1
	var next := Rites.spec(rite_kind, phase)
	var origin := global_position
	var offset := target - origin
	if Vector2(offset.x, offset.z).length_squared() > float(next.trigger) * float(next.trigger):
		return false
	_begin_rite(rite_kind,phase,target)
	return true

func _begin_rite(kind: String, phase: int, target: Vector3) -> void:
	var origin := global_position
	var aim := _attack_aim(target-origin)
	var next := Rites.spec(kind,phase)
	_casting_kind = kind
	body.rotation.y = atan2(aim.x, aim.y)
	rite_phase = phase
	rite_name = next.name
	windup = next.time
	_active_hazards = Rites.zones(kind, phase, origin, aim, target)
	_draw_hazards()
	rite_started.emit()

func rite_cue() -> String:
	return RITE_CUES.get(_casting_kind if not _casting_kind.is_empty() else rite_kind, "")

static func _attack_aim(offset: Vector3) -> Vector2:
	var flat := Vector2(offset.x, offset.z)
	return Vector2.RIGHT if flat.length_squared() <= 0.000001 else flat.normalized()

static func _decay(value: float, delta: float) -> float:
	var left := value - delta
	return left if left > 0.000001 else 0.0

func interrupt_attack() -> void:
	interrupt_requested.emit()
	if windup <= 0.0:
		return
	var stopped_rite := rite_phase > 0
	if stopped_rite:
		rite_left = Rites.INTERRUPT_WAIT
	recovery = maxf(recovery, Rites.INTERRUPT_RECOVERY)
	cancel_attack()
	if stopped_rite:
		rite_interrupted.emit()

func cancel_attack() -> void:
	windup = 0.0
	_clear_hazards()
	for warning in _warnings:
		warning.hide()

func _clear_hazards() -> void:
	_casting_kind = ""
	rite_phase = 0
	rite_name = ""
	rite_afterglow = 0.0
	_active_hazards.clear()
	if is_instance_valid(_hazard_marker):
		_hazard_marker.hide()

static func _disk(origin: Vector3, radius: float, inner := 0.0) -> Dictionary:
	return {"shape": "disk", "origin": origin, "radius": radius, "inner": inner, "angle": 0.0, "arc": PI}

static func _cone(origin: Vector3, angle: float, radius: float, arc: float) -> Dictionary:
	return {"shape": "cone", "origin": origin, "radius": radius, "inner": 0.0, "angle": angle, "arc": arc}

static func _strip(origin: Vector3, angle: float, extent: float, width: float) -> Dictionary:
	return {"shape": "strip", "origin": origin, "angle": angle, "extent": extent, "width": width}

static func _heading(angle: float) -> Vector2:
	return Vector2(sin(angle), cos(angle))

static func contains_hazard(zone: Dictionary, point: Vector3) -> bool:
	var origin: Vector3 = zone.origin
	if absf(point.y - origin.y) > 0.80:
		return false
	var offset := Vector2(point.x - origin.x, point.z - origin.z)
	if zone.shape == "strip":
		var direction := _heading(zone.angle)
		return absf(offset.dot(direction)) <= zone.extent and absf(offset.cross(direction)) <= zone.width
	var distance_squared := offset.length_squared()
	var radius: float = zone.radius
	var inner: float = zone.inner
	if distance_squared > radius * radius or distance_squared < inner * inner:
		return false
	return zone.shape != "cone" or offset.is_zero_approx() or offset.normalized().dot(_heading(zone.angle)) >= cos(zone.arc)

func hits_hazards(zones: Array[Dictionary], point: Vector3) -> bool:
	if encounter in ["station", "frontier"]:
		var flat := Vector2(point.x, point.z)
		var surface := _patrol_ground(flat, global_position.y)
		if not surface.is_finite() or absf(point.y - surface.y) > 0.80:
			return false
		for zone in zones:
			var origin: Vector3 = zone.origin
			if contains_hazard(zone, Vector3(point.x, origin.y, point.z)):
				return not _patrol_warning_clipped or _within_patrol_warning(flat)
		return false
	if not PLATFORM_BOUNDS.has_point(Vector2(point.x - center.x, point.z - center.z)):
		return false
	for zone in zones:
		if contains_hazard(zone, point):
			return true
	return false

func _draw_hazards() -> void:
	if not is_instance_valid(_hazard_marker):
		_hazard_marker = MeshInstance3D.new()
		if encounter == "station":
			_hazard_marker.name = "PatrolAttackWarning"
		_hazard_marker.top_level = true
		_hazard_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader := StandardMaterial3D.new()
		shader.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shader.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shader.cull_mode = BaseMaterial3D.CULL_DISABLED
		shader.vertex_color_use_as_albedo = true
		_hazard_marker.material_override = shader
		add_child(_hazard_marker)
		_hazard_marker.global_transform = Transform3D.IDENTITY
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	if encounter in ["station","frontier"]:
		_patrol_warning_triangles.clear()
		_patrol_warning_clipped = false
	for zone in _active_hazards:
		if zone.shape == "strip":
			_paint_strip(paint, zone)
		else:
			_paint_radial(paint, zone)
	_hazard_marker.mesh = paint.commit()
	_hazard_marker.show()
	_update_hazard_ink()

func _update_hazard_ink() -> void:
	if not is_instance_valid(_hazard_marker):
		return
	var ink := _hazard_marker.material_override as StandardMaterial3D
	ink.albedo_color = Color.WHITE if rite_afterglow <= 0.0 else Color(1.0, 0.82, 0.56, rite_afterglow / Rites.AFTERGLOW)

func _paint_strip(paint: SurfaceTool, zone: Dictionary) -> void:
	var origin: Vector3 = zone.origin
	var axis := _heading(zone.angle)
	var direction := axis * float(zone.extent)
	var side := Vector2(axis.y, -axis.x)
	var edge := side * float(zone.width)
	var rim := side * maxf(0.0, float(zone.width) - 0.048)
	var end_rim := axis * maxf(0.0, float(zone.extent) - 0.048)
	_paint_quad(paint, origin, -direction - edge, -direction + edge, direction + edge, direction - edge, HAZARD_FILL)
	_paint_quad(paint, origin, -direction + rim, -direction + edge, direction + edge, direction + rim, HAZARD_EDGE)
	_paint_quad(paint, origin, -direction - edge, -direction - rim, direction - rim, direction - edge, HAZARD_EDGE)
	_paint_quad(paint, origin, -direction - rim, -direction + rim, -end_rim + rim, -end_rim - rim, HAZARD_EDGE)
	_paint_quad(paint, origin, end_rim - rim, end_rim + rim, direction + rim, direction - rim, HAZARD_EDGE)

func _paint_radial(paint: SurfaceTool, zone: Dictionary) -> void:
	var origin: Vector3 = zone.origin
	var inner: float = zone.inner
	var outer: float = zone.radius
	var count := 48 if zone.shape == "disk" else 18
	var bands := maxi(1, ceili((outer - inner) / 0.35)) if encounter == "station" else 1
	var start: float = zone.angle - zone.arc
	var span: float = 2.0 * zone.arc
	var last := _heading(start)
	for i in range(1, count + 1):
		var next := _heading(start + span * float(i) / count)
		for band in bands:
			var low := lerpf(inner, outer, float(band) / bands)
			var high := lerpf(inner, outer, float(band + 1) / bands)
			_paint_quad(paint, origin, last * low, last * high, next * high, next * low, HAZARD_FILL)
		_paint_quad(paint, origin, last * (outer - 0.045), last * outer, next * outer, next * (outer - 0.045), HAZARD_EDGE)
		if inner > 0.0:
			_paint_quad(paint, origin, last * inner, last * (inner + 0.045), next * (inner + 0.045), next * inner, HAZARD_EDGE)
		last = next
	if zone.shape == "cone":
		for angle: float in [start, start + span]:
			var direction := _heading(angle)
			var side := Vector2(-direction.y, direction.x) * 0.032
			for band in bands:
				var low := direction * (outer * float(band) / bands)
				var high := direction * (outer * float(band + 1) / bands)
				_paint_quad(paint, origin, low - side, low + side, high + side, high - side, HAZARD_EDGE)

func _paint_quad(paint: SurfaceTool, origin: Vector3, a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
	var surface_height := origin.y + (0.133 if color == HAZARD_EDGE else 0.13)
	paint.set_color(color)
	if encounter in ["station","frontier"]:
		var from := Vector2(origin.x, origin.z)
		var edge := color == HAZARD_EDGE
		_paint_patrol_triangle(paint, from + a, from + b, from + c, origin.y, edge)
		_paint_patrol_triangle(paint, from + a, from + c, from + d, origin.y, edge)
		return
	var offset := Vector2(origin.x - center.x, origin.z - center.z)
	var polygon := PackedVector2Array([offset + a, offset + b, offset + c, offset + d])
	for point in polygon:
		if not PLATFORM_BOUNDS.has_point(point):
			for clipped in Geometry2D.intersect_polygons(polygon, _platform_polygon):
				_paint_polygon(paint, clipped, surface_height)
			return
	_paint_polygon(paint, polygon, surface_height)

func _paint_patrol_triangle(paint: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, y: float, edge: bool) -> void:
	if absf((b - a).cross(c - a)) <= 0.000001:
		return
	var first := _patrol_ground(a, y)
	var second := _patrol_ground(b, y)
	var third := _patrol_ground(c, y)
	if not first.is_finite() or not second.is_finite() or not third.is_finite():
		_patrol_warning_clipped = _patrol_warning_clipped or not edge
		return
	var lift := 0.133 if edge else 0.13
	for vertex: Vector3 in [first, second, third]:
		paint.add_vertex(vertex + Vector3.UP * lift)
	if not edge:
		_patrol_warning_triangles.append(a)
		_patrol_warning_triangles.append(b)
		_patrol_warning_triangles.append(c)

func _within_patrol_warning(point: Vector2) -> bool:
	for index in range(0, _patrol_warning_triangles.size(), 3):
		if Geometry2D.point_is_inside_triangle(point, _patrol_warning_triangles[index],
				_patrol_warning_triangles[index + 1], _patrol_warning_triangles[index + 2]):
			return true
	return false

func _paint_polygon(paint: SurfaceTool, polygon: PackedVector2Array, surface_height: float) -> void:
	for i in range(1, polygon.size() - 1):
		for point: Vector2 in [polygon[0], polygon[i], polygon[i + 1]]:
			paint.add_vertex(Vector3(center.x + point.x, surface_height, center.z + point.y))

func hit(amount: int, provoke := true) -> bool:
	if encounter == "station" and provoke and amount > 0 and health > 0:
		patrol_engaged = true
	health = maxi(0, health - amount)
	_update_name()
	return health == 0

func boss_status() -> Dictionary:
	if not guardian or health <= 0:
		return {}
	var cast := ""
	var cast_total := 0.0
	if windup > 0.0:
		cast = "普通攻击" if rite_phase == 0 else rite_name
		cast_total = _attack_delay if rite_phase == 0 else float(Rites.spec(_casting_kind if not _casting_kind.is_empty() else rite_kind, rite_phase).get("time", 0.0))
	return {"id": str(get_instance_id()), "title": _title(), "hp": health, "max_hp": _max_health,
		"phase": 2 if health * 2 <= _max_health else 1, "cast": cast, "cast_left": windup, "cast_total": cast_total}

func apply_replica(row: Dictionary, first: bool) -> void:
	raise_level(int(row.get("level", 1)))
	_replica_point = row.point
	_replica_facing = float(row.facing)
	if first:
		position = _replica_point
		body.rotation.y = _replica_facing
	var next_health := int(row.health)
	if health != next_health:
		health = next_health
		_update_name()
	var zones: Array = row.get("hazards", [])
	rite_phase = int(row.get("rite_phase", 0))
	rite_name = str(row.get("rite_name", ""))
	rite_afterglow = float(row.get("rite_afterglow", 0.0))
	if _active_hazards != zones:
		_active_hazards.assign(zones)
		if not _active_hazards.is_empty():
			_draw_hazards()
		elif is_instance_valid(_hazard_marker):
			_hazard_marker.hide()
	_update_hazard_ink()
	var warnings: Array = row.get("warnings", [])
	for index in _warnings.size():
		if index < warnings.size():
			_place_warning(index, warnings[index])
		else:
			_warnings[index].hide()
	windup = float(row.get("windup", 0.0))

func animate_replica(delta: float) -> void:
	var previous := position
	var weight := 1.0 - exp(-18.0 * delta)
	position = position.lerp(_replica_point, weight)
	body.rotation.y = lerp_angle(body.rotation.y, _replica_facing, weight)
	_animate_fighter(delta, minf(6.0, previous.distance_to(position) / maxf(delta, 0.0001)))

func _update_name() -> void:
	var title := _title()
	hp_bar.reading_distance = 15.0 if hp_bar.combat_only else 3.5
	hp_bar.text = title if not show_name_health or encounter in ["practice_sandbox", "fire_drill"] else "%s  %d" % [title, health]

func _title() -> String:
	var fallback := "照脉石灵" if guardian else "碎岩石灵"
	var caption := display_name if not display_name.is_empty() else fallback
	return caption if behavior == "practice" or encounter == "fire_drill" else "%s  Lv.%d" % [caption, level]

func _shard(pos: Vector3, dimensions: Vector3, color: Color, glow := false) -> void:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 5
	mesh.rings = 3
	var shard := MeshInstance3D.new()
	shard.mesh = mesh
	shard.position = pos
	shard.scale = dimensions
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	surface.roughness = 0.87
	if glow:
		surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard.material_override = surface
	body.add_child(shard)
