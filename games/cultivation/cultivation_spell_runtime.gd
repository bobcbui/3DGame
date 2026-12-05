extends RefCounted

signal trace_cast(start: Vector3, finish: Vector3, width: float, tint: Color)
signal projectile_cast(start: Vector3, finish: Vector3, width: float, tint: Color, style: String)

const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const FieldArts := preload("res://games/cultivation/cultivation_field_arts.gd")
const FieldView := preload("res://games/cultivation/cultivation_spell_field_view.gd")
const SpellVfx := preload("res://games/cultivation/cultivation_spell_vfx.gd")
const STAR_LINGER := 0.48
const SANDSEAL_LINGER := 0.35
const TIDE_ARC := Color("a1eff3")
const TIMER_SLOP := 0.000001
const DISTANCE_SLOP := 0.00002

static var _field_serial := 0
var _pending_waves: Array[Dictionary] = []
var _healing_fields: Array[Dictionary] = []
var _ground_waves: Array[Dictionary] = []
var _ground_fields: Dictionary[int, Dictionary] = {}
var _ground_epoch := 0
var _counter_damage := 0
var counter_source := ""
var hit_source := ""
var health_cap_override := 0
var guard_left := 0.0
var _guard_scale := 1.0

func cast(session, art: Dictionary, scale: float, aim := Vector3.INF, source := "", star_form_override: Variant = null) -> bool:
	var previous := hit_source
	hit_source = source
	var accepted := _cast(session, art, scale, aim, star_form_override)
	hit_source = previous
	return accepted

func _cast(session, art: Dictionary, scale: float, aim: Vector3, star_form_override: Variant) -> bool:
	var effect: String = art.effect
	var center: Vector3 = session.player.position
	var reach := float(art.get("reach", 0.0))
	# Keep each cast's damage independent of equipment changes between its hits.
	var damage := float(art.get("damage", 0.0)) * scale * float(session._spell_damage_scale())
	match effect:
		"ranged_volley":
			var axis := _cast_direction(session, center, aim, reach)
			var axes: Array[Vector2] = [axis]
			if art.has("spread"):
				axes.assign([axis.rotated(-art.spread), axis, axis.rotated(art.spread)])
			_cast_strips(session, center, axes, Vector2(0, reach), art.half_width, roundi(damage), art.color, art.style)
			return true
		"ranged_burst":
			var point: Vector3 = session._spell_target(aim, reach)
			if not point.is_finite():
				return false
			_projectile(session, center + Vector3.UP * 1.08, point + Vector3.UP * 0.18, 0.22, art.color, art.style)
			_area(session, point, art.radius, roundi(damage), art.color, 0.0, false)
			return true
		"starfall", "tide_pool", "mountain_quake":
			var requested := center if effect == "mountain_quake" else aim
			var point: Vector3 = session._spell_target(requested, 0.0 if effect == "mountain_quake" else reach)
			return point.is_finite() and _cast_ground(session, art, point, damage, star_form_override)
		"storm_canon", "earth_verdict", "moon_confluence":
			return _cast_awakening_field(session, art, center, aim, roundi(damage))
		"bamboo_gale":
			_cast_bamboo_gale(session, art, center, aim, roundi(damage))
			return true
		"sun_lance":
			_cast_sun_lance(session, art, center, aim, damage)
			return true
		"willow_flurry":
			_cast_willow(session, art, center, aim, roundi(damage))
			return true
		"mountain_cleave":
			_cast_cleave(session, art, center, aim, roundi(damage))
			return true
		"pierce", "willow_retreat", "spear_thrust", "tide_blade":
			_cast_weapon_line(session, art, center, aim, roundi(damage))
			return true
		"nova", "reactive_counter":
			var radius := float(art.radius)
			var epoch := _ground_epoch
			session._impact(center, radius, art.color)
			for foe in _ground_enemies(session, center, radius + DISTANCE_SLOP):
				if is_instance_valid(foe) and not foe.is_queued_for_deletion() and foe.health > 0:
					session._hit(foe, roundi(damage))
					if epoch != _ground_epoch:
						break
			return true
		"spear_hook":
			_cast_hook(session, art, center, aim, roundi(damage))
			return true
		"gust":
			_cast_gust(session, art, center, aim, roundi(damage))
			return true
		"sandseal":
			return _cast_sandseal(session, art, center, aim, damage)
		"hushbell":
			_cast_hushbell(session, art, center, roundi(damage))
			return true
		"mirrorleaf":
			return _cast_mirrorleaf(session, art, center, aim, roundi(damage))
		"hearth":
			_cast_hearth(session, art, center, roundi(damage))
			return true
		"fold":
			return _cast_fold(session, art, center, aim, damage)
		"fan":
			_cast_fan(session, art, center, aim, roundi(damage))
			return true
		"frost", "wave", "springwell":
			return _cast_aimed_ground(session, art, aim, roundi(damage), scale)
		"shadowstep":
			_cast_shadowstep(session, art, center, aim, scale)
			return true
	if effect == "chain" and art.get("discharge_pool", false) and _discharge_pool(session, aim, reach, roundi(damage)):
		return true
	var target: Enemy
	if reach > 0.0 and effect != "line":
		target = session._closest_enemy(reach)
		if target == null:
			session.journal.notify("术法范围内没有敌人")
			return false
		center = target.position
	var tint: Color = art.color
	var interrupt := bool(art.get("interrupt", false))
	match effect:
		"bolt", "drain":
			_projectile(session, session.player.position + Vector3.UP * 1.08, center + Vector3.UP * 1.05, 0.16, tint, "bolt")
			session._impact(center, float(art.get("visual_radius", 1.12)), tint)
			session._hit(target, roundi(damage))
			if effect == "drain":
				_heal(session, roundi(float(art.heal) * scale), tint, 1.05)
		"burst", "ring", "root":
			_ground_projectile(session, center, tint)
			var root_seconds := float(art.duration) if effect == "root" else 0.0
			_area(session, center, art.radius, roundi(damage), tint, root_seconds, interrupt)
		"chain":
			_chain(session, target, art, damage)
		"line":
			_line(session, center, art, roundi(damage))
		"waves":
			_ground_projectile(session, center, tint)
			var epoch := _ground_epoch
			_area(session, center, art.radius, roundi(damage), tint, 0.0, interrupt)
			if epoch == _ground_epoch:
				_pending_waves.append({
					"remaining": int(art.waves) - 1, "interval": art.interval, "until_hit": art.interval,
					"center": center, "radius": art.radius, "damage": roundi(damage), "tint": tint,
					"interrupt": interrupt, "source": hit_source,
				})
		"heal":
			if session.health >= _health_cap(session) and not art.get("cast_when_full", false):
				session.journal.notify("气血已满")
				return false
			_heal(session, roundi(float(art.heal) * scale), tint, float(art.get("visual_radius", 1.05)))
		"healing_field":
			_start_healing_field(session, art, center, scale)
		"guard":
			guard_left = float(art.duration)
			_guard_scale = float(art.damage_scale)
			_heal(session, roundi(float(art.heal) * scale), tint, 1.25)
		"ward", "counter":
			session.ward_left = float(art.duration)
			session.ward_health = roundi(float(art.shield) * scale)
			_counter_damage = roundi(damage) if effect == "counter" else 0
			counter_source = hit_source if effect == "counter" else ""
			session._impact(center, float(art.get("visual_radius", 1.25)), tint)
			session.journal.notify("护印已展开，可吸收 %d 点伤害" % session.ward_health)
		"dash":
			var duration := float(art.duration)
			var speed := float(art.speed) * scale
			if art.get("directional_dash", false):
				var axis := _aim_axis(session, center, aim)
				if not session._start_directional_dash(Vector3(axis.x, 0.0, axis.y), duration, speed):
					return false
			else:
				var facing: float = session.character.rotation.y
				var direction := Vector3(sin(facing), 0.0, cos(facing)) * (-1.0 if art.get("retreat", false) else 1.0)
				session._start_legacy_dash(direction, duration, speed)
			session._impact(center, float(art.get("visual_radius", 0.72)), tint)
		_:
			return false
	return true

func tick(session, delta: float) -> void:
	tick_protection(session, delta)
	tick_effects(session, delta)

func tick_protection(session, delta: float) -> void:
	guard_left = maxf(0.0, guard_left - delta)
	if guard_left <= TIMER_SLOP:
		guard_left = 0.0
	if session.ward_left <= 0.0 or session.ward_health <= 0.0:
		_counter_damage = 0
		counter_source = ""

func tick_effects(session, delta: float) -> void:
	var epoch := _ground_epoch
	_tick_healing_fields(session, delta)
	if epoch != _ground_epoch:
		return
	_tick_ground_waves(session, delta)
	if epoch != _ground_epoch:
		return
	_tick_ground_fields(delta)
	if session.enemies.is_empty() and session.station_patrols.enemies.is_empty():
		_pending_waves.clear()
		return
	for index in range(_pending_waves.size() - 1, -1, -1):
		var wave := _pending_waves[index]
		wave.until_hit -= delta
		while wave.until_hit <= 0.0 and wave.remaining > 0:
			var previous := hit_source
			hit_source = wave.source
			_area(session, wave.center, wave.radius, wave.damage, wave.tint, 0.0, wave.interrupt)
			hit_source = previous
			if epoch != _ground_epoch:
				return
			wave.remaining -= 1
			wave.until_hit += wave.interval
		if wave.remaining <= 0:
			_pending_waves.remove_at(index)

func take_counter() -> int:
	var damage := _counter_damage
	_counter_damage = 0
	counter_source = ""
	return damage

func guarded_damage(incoming: float) -> float:
	return incoming * _guard_scale if guard_left > 0.0 else incoming

func protection_state() -> Dictionary:
	return {"guard_left": guard_left, "guard_scale": _guard_scale,
		"counter_damage": _counter_damage, "counter_source": counter_source}

func restore_protection(state: Dictionary) -> void:
	clear_protection()
	guard_left = maxf(0.0, float(state.get("guard_left", 0.0)))
	if guard_left > 0.0:
		_guard_scale = clampf(float(state.get("guard_scale", 1.0)), 0.0, 1.0)
	if float(state.get("ward_health", 0.0)) > 0.0 and float(state.get("ward_left", 0.0)) > 0.0:
		_counter_damage = maxi(0, int(state.get("counter_damage", 0)))
		if _counter_damage > 0:
			counter_source = str(state.get("counter_source", ""))

func clear_protection() -> void:
	guard_left = 0.0
	_guard_scale = 1.0
	_counter_damage = 0
	counter_source = ""

func clear() -> void:
	_ground_epoch += 1
	clear_protection()
	_pending_waves.clear()
	_ground_waves.clear()
	for id: int in _ground_fields.keys():
		_remove_ground_field(id)
	for field in _healing_fields:
		if field.has("marker"):
			_remove_field_marker(field.marker)
	_healing_fields.clear()

func clear_starfall() -> void:
	_clear_ground_kind("starfall")

func clear_tide_preview() -> void:
	_clear_ground_kind("tide_pool")

func _clear_ground_kind(kind: String) -> void:
	for id: int in _ground_fields.keys():
		if _ground_fields[id].row.kind == kind:
			_remove_ground_field(id)
	for index in range(_ground_waves.size() - 1, -1, -1):
		if _ground_waves[index].kind == kind:
			_ground_waves.remove_at(index)

func field_snapshot() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for field in _ground_fields.values():
		rows.append(field.row.duplicate())
	return rows

static func create_field_view(parent: Node3D, row: Dictionary) -> Node3D:
	return FieldView.create(parent, row)

static func update_field_view(view: Node3D, row: Dictionary) -> void:
	FieldView.update(view, row)

func _cast_ground(session, art: Dictionary, center: Vector3, damage: float, star_form_override: Variant) -> bool:
	var kind: String = art.effect
	var tide := kind == "tide_pool"
	var form := ""
	var rune := ""
	var radius := float(art.radius)
	var tint: Color = art.color
	var waves := 1
	var interval := 0.0
	var delay: float
	var duration: float
	if kind == "starfall":
		form = FieldArts.normalized_form(session.progress.star_form if star_form_override == null else star_form_override)
		var spec: Dictionary = FieldArts.FORMS[form]
		radius = float(spec.radius)
		damage *= float(spec.multiplier)
		tint = spec.tint
		waves = int(art.waves)
		interval = float(art.interval)
		delay = float(art.delay)
		duration = delay + (waves - 1) * interval + STAR_LINGER
	elif tide:
		rune = FieldArts.normalized_tide_rune(session._tide_rune())
		var spec: Dictionary = FieldArts.TIDE_RUNES[rune]
		radius *= float(spec.radius_scale)
		interval = float(spec.interval)
		delay = interval
		duration = float(spec.duration)
		waves = int(art.waves) - 1
	else:
		delay = float(art.delay)
		duration = delay + (SANDSEAL_LINGER if kind == "sandseal" else 0.0)
	var row := {"kind": kind, "point": center, "radius": radius, "tint": tint,
		"form": form, "rune": rune, "left": duration, "duration": duration, "pulses": 0}
	if kind == "sandseal":
		row.delay = delay
	var id := _add_ground_field(session, row)
	if kind in ["starfall", "tide_pool"]:
		_ground_projectile(session, center, tint)
	var wave := {"id": id, "kind": kind, "point": center, "radius": radius, "tint": tint,
		"damage": roundi(damage), "next_hit": delay, "interval": interval,
		"remaining": waves, "pulse": 0, "interrupt": bool(art.get("interrupt", false)), "source": hit_source}
	_ground_waves.append(wave)
	if tide:
		_land_ground_wave(session, wave)
	return true

func _cast_sandseal(session, art: Dictionary, center: Vector3, aim: Vector3, damage: float) -> bool:
	var reach: float = art.reach
	var point: Vector3 = session._spell_target(aim, reach)
	if not point.is_finite():
		return false
	var axis := _aim_axis(session, center, point)
	_ground_projectile(session, point, art.color)
	var forward := axis * float(art.spacing)
	for index: int in [-1, 0, 1]:
		var flat := Vector2(point.x, point.z) + forward * index
		var surface: Vector3 = session._spell_surface(flat)
		# At the edge of the arena, keep the spacing even if the ground sample clamps to the deck.
		_cast_ground(session, art, Vector3(flat.x, surface.y if surface.is_finite() else point.y, flat.y), damage, null)
	return true

func _cast_hushbell(session, art: Dictionary, center: Vector3, damage: int) -> void:
	var outer: float = art.radius
	var inner: float = art.inner
	session._impact(center, inner, art.color)
	session._impact(center, outer, art.color)
	var inner_limit := maxf(0.0, inner - DISTANCE_SLOP)
	for foe in _ground_enemies(session, center, outer + DISTANCE_SLOP):
		if _planar_distance_squared(foe.position, center) < inner_limit * inner_limit:
			continue
		foe.interrupt_attack()
		session._hit(foe, damage)

func _cast_mirrorleaf(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> bool:
	var point: Vector3 = session._spell_target(aim, float(art.reach))
	if not point.is_finite():
		return false
	var aim_axis := _aim_axis(session, center, point)
	var axes: Array[Vector2] = [aim_axis.rotated(PI * 0.25), aim_axis.rotated(-PI * 0.25)]
	var half_length: float = art.half_length
	_cast_strips(session, point, axes, Vector2(-half_length, half_length), float(art.half_width), damage, art.color)
	return true

func _cast_fan(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var reach: float = art.reach
	var axis := _cast_direction(session, center, aim, reach)
	var spread: float = art.spread
	var axes: Array[Vector2] = [axis.rotated(-spread), axis, axis.rotated(spread)]
	_cast_strips(session, center, axes, Vector2(0.0, reach), float(art.half_width), damage, art.color)

func _cast_strips(session, point: Vector3, axes: Array[Vector2], bounds: Vector2, half_width: float, damage: int, tint: Color, style := "line") -> void:
	var origin := point + Vector3.UP * (0.22 if style == "line" else 1.08)
	for axis in axes:
		var edge := Vector3(axis.x, 0, axis.y)
		if style == "line":
			_trace(session, origin + edge * bounds.x, origin + edge * bounds.y, half_width * 2.0, tint)
		else:
			_projectile(session, origin + edge * bounds.x, origin + edge * bounds.y, 0.11 if style == "tracer" else 0.22, tint, style)
	var bound := Vector2(maxf(absf(bounds.x), absf(bounds.y)), half_width).length() + DISTANCE_SLOP
	for foe in _ground_enemies(session, point, bound):
		var offset := Vector2(foe.position.x - point.x, foe.position.z - point.z)
		for axis in axes:
			var along := offset.dot(axis)
			if along >= bounds.x - DISTANCE_SLOP and along <= bounds.y + DISTANCE_SLOP \
					and absf(offset.cross(axis)) <= half_width + DISTANCE_SLOP:
				session._hit(foe, damage)
				break

func _cast_fold(session, art: Dictionary, center: Vector3, aim: Vector3, damage: float) -> bool:
	var reach: float = art.reach
	var focus: Vector3 = session._spell_target(aim, reach)
	if not focus.is_finite():
		return false
	session._impact(center, 0.68, art.color)
	if _discharge_pool(session, aim, reach, roundi(damage)):
		return true
	var primary: Enemy
	var closest := INF
	var cast_limit := (reach + DISTANCE_SLOP) * (reach + DISTANCE_SLOP)
	for foe in _ground_enemies(session, focus, float(art.lock_radius) + DISTANCE_SLOP):
		if _planar_distance_squared(foe.position, center) > cast_limit:
			continue
		var gap := _planar_distance_squared(foe.position, focus)
		if gap < closest:
			closest = gap
			primary = foe
	if primary == null:
		_projectile(session, center + Vector3.UP * 1.08, focus + Vector3.UP * 0.19, 0.12, art.color, "lightning")
	else:
		_chain(session, primary, art, damage, true)
	return true

func _cast_aimed_ground(session, art: Dictionary, aim: Vector3, damage: int, scale: float) -> bool:
	var point: Vector3 = session._spell_target(aim, float(art.reach))
	if not point.is_finite():
		return false
	_ground_projectile(session, point, art.color)
	if art.effect == "springwell":
		_start_healing_field(session, art, point, scale)
		return true
	var radius: float = art.radius
	session._impact(point, radius, art.color)
	for foe in _ground_enemies(session, point, radius + DISTANCE_SLOP):
		session._hit(foe, damage)
		if art.effect == "frost" and foe.health > 0 and not foe.is_queued_for_deletion():
			foe.root_left = maxf(foe.root_left, float(art.duration))
	return true

func _cast_shadowstep(session, art: Dictionary, center: Vector3, aim: Vector3, scale: float) -> void:
	var from := Vector2(center.x, center.z)
	var requested := FieldArts.aimed_point(center, session.character.rotation.y, aim, float(art.reach) * scale)
	var move := requested - from
	session._spell_displace(move.normalized(), move.length())
	var landing: Vector3 = session.player.position
	session._impact(center, 0.55, art.color)
	if not landing.is_equal_approx(center):
		session._impact(landing, 0.55, art.color.lightened(0.18))

func _cast_hearth(session, art: Dictionary, center: Vector3, damage: int) -> void:
	var radius: float = art.radius
	session._impact(center, radius, art.color)
	var targets := _ground_enemies(session, center, radius + DISTANCE_SLOP)
	for foe in targets:
		session._hit(foe, damage)
	if not targets.is_empty() and session.health < _health_cap(session):
		_heal(session, int(art.leech) * mini(targets.size(), int(art.limit)), art.color, 1.05)

func _cast_willow(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var radius := float(art.radius)
	var interval := float(art.interval)
	var wave := {"kind": "willow_flurry", "point": center, "radius": radius, "tint": art.color,
		"damage": damage, "axis": _cast_direction(session, center, aim, radius), "half_angle": float(art.half_angle),
		"next_hit": interval, "interval": interval, "remaining": int(art.waves) - 1, "pulse": 0, "source": hit_source}
	_ground_waves.append(wave)
	_land_ground_wave(session, wave)

func _cast_awakening_field(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> bool:
	var fixed_to_caster: bool = art.effect == "earth_verdict"
	var reach := 0.0 if fixed_to_caster else float(art.reach)
	var point: Vector3 = session._spell_target(center if fixed_to_caster else aim, reach)
	if not point.is_finite():
		return false
	var wave := {"kind": art.effect, "point": point, "radius": float(art.radius), "tint": art.color,
		"damage": damage, "waves": int(art.waves), "pulse": 0, "remaining": int(art.waves) - 1,
		"next_hit": float(art.interval), "interval": float(art.interval),
		"interrupt": bool(art.get("interrupt", false)), "source": hit_source}
	if not fixed_to_caster:
		_ground_projectile(session, point, art.color)
	if art.effect == "moon_confluence":
		var side := _cast_direction(session, center, aim, reach).orthogonal() * float(art.spacing)
		wave.side = Vector3(side.x, 0.0, side.y)
		wave.final_radius = float(art.final_radius)
	if int(wave.remaining) > 0:
		_ground_waves.append(wave)
	_land_ground_wave(session, wave)
	return true

func _tick_ground_waves(session, delta: float) -> void:
	# Keep scheduled strikes even in an empty area or after their water pool is spent.
	var epoch := _ground_epoch
	for wave in _ground_waves.duplicate():
		wave.next_hit -= delta
		while float(wave.next_hit) <= TIMER_SLOP and int(wave.remaining) > 0:
			wave.remaining -= 1
			wave.next_hit += wave.interval
			var previous := hit_source
			hit_source = wave.source
			_land_ground_wave(session, wave)
			hit_source = previous
			if epoch != _ground_epoch:
				return
		if int(wave.remaining) <= 0:
			_ground_waves.erase(wave)

func _tick_ground_fields(delta: float) -> void:
	for id: int in _ground_fields.keys():
		var field := _ground_fields[id]
		var row: Dictionary = field.row
		row.left = maxf(0.0, float(row.left) - delta)
		if float(row.left) <= TIMER_SLOP:
			_remove_ground_field(id)
		else:
			update_field_view(field.view, row)

func _land_ground_wave(session, wave: Dictionary) -> void:
	match wave.kind:
		"willow_flurry":
			_land_willow_wave(session, wave)
			return
		"storm_canon", "earth_verdict", "moon_confluence":
			_land_awakening_wave(session, wave)
			return
	var field: Dictionary = _ground_fields.get(wave.id, {})
	if not field.is_empty():
		field.row.pulses += 1
	var point: Vector3 = wave.point
	var tint: Color = wave.tint
	var radius := float(wave.radius)
	if wave.kind == "starfall":
		var angle := float(wave.pulse) * 2.40
		var side := Vector3(sin(angle), 0, cos(angle)) * radius * 0.32
		var landing := point + side + Vector3.UP * 0.12
		_projectile(session, landing + Vector3(0.67, 3.55, -0.51), landing, 0.17, tint.lightened(0.18), "meteor")
		landing = point - side * 0.66 + Vector3.UP * 0.09
		_projectile(session, landing + Vector3(-0.45, 2.60, 0.47), landing, 0.11, tint, "meteor")
	wave.pulse += 1
	session._impact(point, radius, tint)
	for foe in _ground_enemies(session, point, radius):
		if wave.interrupt:
			foe.interrupt_attack()
		session._hit(foe, int(wave.damage))

func _land_awakening_wave(session, wave: Dictionary) -> void:
	var point: Vector3 = wave.point
	var tint: Color = wave.tint
	var outer := float(wave.radius)
	var inner := 0.0
	var pulse := int(wave.pulse)
	wave.pulse += 1
	var centers: Array[Vector3] = [point]
	match wave.kind:
		"storm_canon":
			var angle := float(pulse) * TAU / float(wave.waves)
			var side := Vector3(cos(angle), 0.0, sin(angle))
			var landing := point + side * outer * 0.33 + Vector3.UP * 0.12
			var elbow := landing + side * 0.52 + Vector3.UP * 1.3
			_trace(session, elbow + Vector3.UP * 2.3 - side * 0.83, elbow, 0.11, tint.lightened(0.24))
			_trace(session, elbow, landing, 0.15, tint)
		"earth_verdict":
			var span := outer / float(wave.waves)
			inner = span * pulse
			outer = span * (pulse + 1)
			if inner > 0.0:
				session._impact(point, inner, Color(tint, 0.51))
		"moon_confluence":
			var side: Vector3 = wave.side
			if pulse == 0:
				centers = [point - side, point + side]
			else:
				outer = float(wave.final_radius)
				var crescent := point + Vector3.UP * 0.45
				_trace(session, crescent - side, crescent, 0.19, tint.lightened(0.18))
				_trace(session, crescent + side, crescent, 0.19, tint.lightened(0.18))
	var struck: Dictionary[Enemy, bool] = {}
	for center in centers:
		session._impact(center, outer, tint)
		for foe in _ground_enemies(session, center, outer):
			if struck.has(foe) or _planar_distance_squared(foe.position, center) < inner * inner:
				continue
			struck[foe] = true
			if wave.interrupt:
				foe.interrupt_attack()
			session._hit(foe, int(wave.damage))

func _land_willow_wave(session, wave: Dictionary) -> void:
	var point: Vector3 = wave.point
	var radius := float(wave.radius)
	var axis: Vector2 = wave.axis
	var half_angle := float(wave.half_angle)
	var tint: Color = wave.tint
	var sweep := (int(wave.pulse) - 1) * half_angle * 0.38
	var enter := axis.rotated(sweep - half_angle * 0.62)
	var exit := axis.rotated(sweep + half_angle * 0.52)
	var start := point + Vector3(enter.x * radius * 0.48, 0.40, enter.y * radius * 0.48)
	var finish := point + Vector3(exit.x * radius, 0.42, exit.y * radius)
	_trace(session, start, finish, 0.16, tint)
	wave.pulse += 1
	_arc_hits(session, point, axis, radius, half_angle, int(wave.damage), tint)

func _cast_cleave(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var radius := float(art.radius)
	var half_angle := float(art.half_angle)
	var axis := _cast_direction(session, center, aim, radius)
	var tint: Color = art.color
	var edge := axis.rotated(-half_angle) * radius
	var previous := center + Vector3(edge.x, 0.24, edge.y)
	for segment in range(1, 5):
		edge = axis.rotated(lerpf(-half_angle, half_angle, float(segment) / 4.0)) * radius
		var point := center + Vector3(edge.x, 0.24, edge.y)
		_trace(session, previous, point, 0.24, tint)
		previous = point
	_arc_hits(session, center, axis, radius, half_angle, damage, tint)

func _arc_hits(session, point: Vector3, axis: Vector2, radius: float, half_angle: float, damage: int, tint: Color) -> void:
	var minimum := cos(half_angle)
	for foe in _ground_enemies(session, point, radius):
		var offset := Vector2(foe.position.x - point.x, foe.position.z - point.z)
		if axis.dot(offset.normalized()) >= minimum:
			session._impact(foe.position, 0.58, tint)
			session._hit(foe, damage)

func _cast_weapon_line(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var reach := float(art.reach)
	var half_width := float(art.half_width)
	var axis := _cast_direction(session, center, aim, reach)
	var along := Vector3(axis.x, 0, axis.y) * reach
	var tint: Color = art.color
	match art.effect:
		"pierce":
			var start := center + Vector3.UP * 0.54
			var across := Vector3(-axis.y, 0, axis.x) * half_width
			_trace(session, start, start + along, 0.16, tint)
			for side: float in [-1.0, 1.0]:
				var edge := across * side
				_trace(session, start + edge * 0.82, start + along + edge, 0.044, tint.lightened(0.18))
		"willow_retreat":
			var start := center + Vector3.UP * 0.38
			_trace(session, start, start + along, 0.14, tint)
		"spear_thrust":
			var start := center + Vector3.UP * 0.69
			_trace(session, start, start + along, 0.22, tint)
		"tide_blade":
			var start := center + Vector3.UP * 0.32
			var across := Vector3(-axis.y, 0, axis.x) * half_width
			_trace(session, start, start + along, 0.31, tint)
			for side: float in [-1.0, 1.0]:
				_trace(session, start + along * 0.13 + across * side * 0.81,
					start + along + across * side * 0.24, 0.14, tint.lightened(0.16))
	_line_hits(session, center, axis, reach, half_width, damage)
	if art.effect == "willow_retreat":
		session._spell_displace(-axis, float(art.retreat))
		var landing: Vector3 = session.player.position
		if landing.is_finite() and not landing.is_equal_approx(center):
			_trace(session, center + Vector3.UP * 0.11, landing + Vector3.UP * 0.11, 0.25, tint)

func _cast_bamboo_gale(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var reach := float(art.reach)
	var half_width := float(art.half_width)
	var direction := _cast_direction(session, center, aim, reach)
	session._spell_displace(direction, reach)
	var landing: Vector3 = session.player.position
	var displacement := Vector2(landing.x - center.x, landing.z - center.z)
	if not landing.is_finite() or displacement.length_squared() < 0.0001:
		return
	var distance := displacement.length()
	var axis := displacement / distance
	var wing := Vector3(-axis.y, 0.0, axis.x) * half_width
	var start := center + Vector3.UP * 0.32
	var finish := landing + Vector3.UP * 0.32
	var tint: Color = art.color
	_trace(session, start, finish, 0.24, tint.lightened(0.17))
	for side: float in [-1.0, 1.0]:
		_trace(session, start + wing * side, finish + wing * side * 0.25, 0.12, tint)
	_line_hits(session, center, axis, distance, half_width, damage)

func _cast_sun_lance(session, art: Dictionary, center: Vector3, aim: Vector3, damage: float) -> void:
	var reach := float(art.reach)
	var half_width := float(art.half_width)
	var critical_from := float(art.critical_from)
	var axis := _cast_direction(session, center, aim, reach)
	var direction := Vector3(axis.x, 0.0, axis.y)
	var across := Vector3(-axis.y, 0.0, axis.x)
	var tint: Color = art.color
	var start := center + Vector3.UP * 0.61
	var finish := start + direction * reach
	var hot_start := start.lerp(finish, critical_from)
	_trace(session, start, finish, 0.24, tint)
	_trace(session, hot_start, finish, 0.34, tint.lightened(0.36))
	for side: float in [-1.0, 1.0]:
		_trace(session, hot_start + across * half_width * side, finish, 0.14, tint)
	_line_hits(session, center, axis, reach, half_width, roundi(damage), reach * critical_from,
		roundi(damage * float(art.critical_multiplier)))

func _cast_hook(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var reach := float(art.reach)
	var half_width := float(art.half_width)
	var direction := _cast_direction(session, center, aim, reach)
	var tint: Color = art.color
	var source := center + Vector3.UP * 0.68
	var nearest: Enemy
	var nearest_depth := INF
	var nearest_lateral := INF
	for foe: Enemy in session._combat_enemies():
		if not is_instance_valid(foe) or foe.health <= 0:
			continue
		var offset := Vector2(foe.position.x - center.x, foe.position.z - center.z)
		var depth := offset.dot(direction)
		var lateral := absf(offset.cross(direction))
		if depth < 0.0 or depth > reach or lateral > half_width:
			continue
		if depth < nearest_depth or (depth == nearest_depth and lateral < nearest_lateral):
			nearest = foe
			nearest_depth = depth
			nearest_lateral = lateral
	if nearest == null:
		_trace(session, source, source + Vector3(direction.x, 0, direction.y) * reach, 0.12, tint)
		return
	var original := nearest.position
	_trace(session, source, original + Vector3.UP * 0.64, 0.14, tint)
	session._impact(original, 0.76, tint)
	session._hit(nearest, damage)
	if not is_instance_valid(nearest) or nearest.is_queued_for_deletion() or nearest.health <= 0:
		return
	var pulled: Vector3 = session._spell_pull(nearest, center, float(art.pull))
	if pulled.is_finite() and not pulled.is_equal_approx(original):
		nearest.position = pulled
		_trace(session, original + Vector3.UP * 0.49, pulled + Vector3.UP * 0.49, 0.11, tint.lightened(0.22))

static func _cast_direction(session, origin: Vector3, aim: Vector3, reach: float) -> Vector2:
	var focused: Vector3 = session._spell_target(aim, reach) if aim.is_finite() else Vector3.INF
	return _aim_axis(session, origin, focused)

static func _aim_axis(session, origin: Vector3, focused: Vector3) -> Vector2:
	if focused.is_finite():
		var offset := Vector2(focused.x - origin.x, focused.z - origin.z)
		if not offset.is_zero_approx():
			return offset.normalized()
	var facing: float = session.character.rotation.y
	return Vector2(sin(facing), cos(facing))

func _discharge_pool(session, aim: Vector3, reach: float, damage: int) -> bool:
	var focus := Vector3.INF
	for id: int in _ground_fields.keys():
		var row: Dictionary = _ground_fields[id].row
		if row.kind != "tide_pool":
			continue
		if not focus.is_finite():
			focus = session._spell_target(aim, reach)
			if not focus.is_finite():
				return false
		var center: Vector3 = row.point
		var radius := float(row.radius)
		if _planar_distance_squared(focus, center) > radius * radius:
			continue
		_remove_ground_field(id)
		var source := center + Vector3.UP * 0.20
		var caster: Vector3 = session.player.position
		_projectile(session, caster + Vector3.UP * 1.08, source, 0.14, TIDE_ARC, "lightning")
		session._impact(center, radius, TIDE_ARC)
		for foe in _ground_enemies(session, center, radius):
			var target := foe.position + Vector3.UP * 0.75
			_projectile(session, source, target, 0.12, TIDE_ARC, "lightning")
			source = target
			session._hit(foe, damage)
		return true
	return false

func _remove_ground_field(id: int) -> void:
	var view := _ground_fields[id].view as Node3D
	if is_instance_valid(view):
		view.hide()
		view.queue_free()
	_ground_fields.erase(id)

func _add_ground_field(session, row: Dictionary) -> int:
	_field_serial += 1
	row.id = _field_serial
	_ground_fields[_field_serial] = {"row": row, "view": create_field_view(session.current_map, row)}
	return _field_serial

static func _ground_enemies(session, center: Vector3, radius: float) -> Array[Enemy]:
	var result: Array[Enemy] = []
	for foe: Enemy in session._combat_enemies():
		if is_instance_valid(foe) and foe.health > 0 and foe not in result \
				and _planar_distance_squared(foe.position, center) <= radius * radius:
			result.append(foe)
	return result

static func _planar_distance_squared(point: Vector3, center: Vector3) -> float:
	return Vector2(point.x - center.x, point.z - center.z).length_squared()

func _heal(session, amount: int, tint: Color, radius: float) -> void:
	var previous_health := float(session.health)
	session.health = minf(_health_cap(session), previous_health + amount)
	session._combat_feedback("heal", session.player.position, roundi(float(session.health) - previous_health))
	session._impact(session.player.position, radius, tint)

func _health_cap(session) -> int:
	return health_cap_override if health_cap_override > 0 else int(session.progress.max_health())

func _start_healing_field(session, art: Dictionary, center: Vector3, scale: float) -> void:
	var field := {"remaining": int(art.waves), "interval": art.interval, "until_pulse": art.interval,
		"center": Vector2(center.x, center.z), "radius": art.radius,
		"heal": roundi(float(art.heal) * scale), "tint": art.color}
	if art.effect == "springwell":
		field.id = _add_ground_field(session, {"kind": "springwell", "point": center, "radius": art.radius,
			"tint": art.color, "left": art.duration, "duration": art.duration, "pulses": 0})
	else:
		field.marker = _field_ring(session, center, art.radius, art.color)
	_healing_fields.append(field)

func _tick_healing_fields(session, delta: float) -> void:
	var epoch := _ground_epoch
	var point := Vector2(session.player.position.x, session.player.position.z)
	for index in range(_healing_fields.size() - 1, -1, -1):
		var field := _healing_fields[index]
		field.until_pulse -= delta
		while field.until_pulse <= TIMER_SLOP and field.remaining > 0:
			var radius := float(field.radius) + DISTANCE_SLOP
			if field.has("id") and _ground_fields.has(field.id):
				var row: Dictionary = _ground_fields[field.id].row
				row.pulses += 1
				session._impact(row.point, float(field.radius), field.tint)
				if epoch != _ground_epoch:
					return
			if point.distance_squared_to(field.center) <= radius * radius \
					and session.health < _health_cap(session) and (field.has("marker") or session.health > 0.0):
				_heal(session, field.heal, field.tint, 1.05)
				if epoch != _ground_epoch:
					return
			field.remaining -= 1
			field.until_pulse += field.interval
		if field.remaining <= 0:
			if field.has("marker"):
				_remove_field_marker(field.marker)
			_healing_fields.remove_at(index)

func _remove_field_marker(marker: MeshInstance3D) -> void:
	marker.hide()
	marker.queue_free()

func _field_ring(session, center: Vector3, radius: float, tint: Color) -> MeshInstance3D:
	var rim := TorusMesh.new()
	rim.ring_segments = 8
	rim.inner_radius = radius * 0.975
	rim.outer_radius = radius
	rim.rings = 48
	var ring := MeshInstance3D.new()
	ring.mesh = rim
	ring.position = center + Vector3.UP * 0.12
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.albedo_color = Color(tint, 0.82)
	ring.material_override = surface
	session.current_map.add_child(ring)
	return ring

func _cast_gust(session, art: Dictionary, center: Vector3, aim: Vector3, damage: int) -> void:
	var radius: float = art.radius
	var floor: Vector3 = session._spell_target(center, 0.0)
	session._impact(floor, radius, art.color)
	for foe: Enemy in session._combat_enemies().duplicate():
		var offset := Vector2(foe.position.x - center.x, foe.position.z - center.z)
		if offset.length_squared() > radius * radius:
			continue
		session._hit(foe, damage)
		if foe.health <= 0 or foe.is_queued_for_deletion():
			continue
		if foe.behavior != "practice" and foe.encounter != "fire_drill":
			var direction := offset.normalized() if not offset.is_zero_approx() else _cast_direction(session, center, aim, radius)
			var goal := foe.position + Vector3(direction.x, 0, direction.y) * float(art.push)
			foe.position = session._spell_pull(foe, goal, float(art.push))
		foe.interrupt_attack()

func _area(session, center: Vector3, radius: float, damage: int, tint: Color, root_seconds := 0.0, interrupt := false) -> void:
	var epoch := _ground_epoch
	session._impact(center, radius, tint)
	var radius_squared := radius * radius
	for foe: Enemy in session._combat_enemies().duplicate():
		if epoch != _ground_epoch:
			return
		if foe.position.distance_squared_to(center) > radius_squared:
			continue
		if root_seconds > 0.0:
			foe.root_left = maxf(foe.root_left, root_seconds)
		if interrupt:
			foe.interrupt_attack()
		session._hit(foe, damage)

func _chain(session, target: Enemy, art: Dictionary, damage: float, planar := false) -> void:
	var visited: Array[Enemy] = []
	var previous: Vector3 = session.player.position
	var jump_radius := float(art.jump_radius)
	var jumps := int(art.jumps)
	for hop in range(jumps + 1):
		var center := target.position
		visited.append(target)
		_projectile(session, previous + Vector3.UP * 1.10, center + Vector3.UP * 1.10, 0.13, art.color, "lightning")
		session._impact(center, 0.62, art.color)
		session._hit(target, roundi(damage))
		if hop == jumps:
			return
		target = null
		previous = center
		damage *= float(art.falloff)
		var limit := jump_radius + (DISTANCE_SLOP if planar else 0.0)
		var best_distance := limit * limit
		for foe: Enemy in session._combat_enemies():
			var distance := _planar_distance_squared(foe.position, center) if planar else foe.position.distance_squared_to(center)
			if foe not in visited and foe.health > 0 and distance <= best_distance and (not planar or target == null or distance < best_distance):
				target = foe
				best_distance = distance
		if target == null:
			return

func _line(session, center: Vector3, art: Dictionary, damage: int) -> void:
	var rotation: float = session.character.rotation.y
	var direction := Vector2(sin(rotation), cos(rotation))
	var reach := float(art.reach)
	var width := float(art.width)
	var start := center + Vector3.UP * 0.24
	_trace(session, start, start + Vector3(direction.x, 0.0, direction.y) * reach, width, art.color)
	_line_hits(session, center, direction, reach, width * 0.5, damage)

func _line_hits(session, center: Vector3, direction: Vector2, reach: float, half_width: float, damage: int,
		tip_from := INF, tip_damage := 0) -> void:
	var hit: Dictionary[Enemy, bool] = {}
	for foe: Enemy in session._combat_enemies().duplicate():
		if not is_instance_valid(foe) or foe.health <= 0 or hit.has(foe):
			continue
		var offset := Vector2(foe.position.x - center.x, foe.position.z - center.z)
		var along := offset.dot(direction)
		var across := absf(offset.cross(direction))
		if along >= -DISTANCE_SLOP and along <= reach + DISTANCE_SLOP and across <= half_width + DISTANCE_SLOP:
			hit[foe] = true
			session._hit(foe, tip_damage if along + TIMER_SLOP >= tip_from else damage)

func _trace(session, start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	trace_cast.emit(start, end, width, tint)
	draw_trace(session.current_map, start, end, width, tint)

static func draw_trace(parent: Node3D, start: Vector3, end: Vector3, width: float, tint: Color) -> void:
	SpellVfx.flight(parent, start, end, width, tint, "line")

func _ground_projectile(session, point: Vector3, tint: Color) -> void:
	var start: Vector3 = session.player.position
	if _planar_distance_squared(start, point) > 0.36:
		_projectile(session, start + Vector3.UP * 1.08, point + Vector3.UP * 0.19, 0.14, tint, "arc")

func _projectile(session, start: Vector3, finish: Vector3, width: float, tint: Color, style: String) -> void:
	projectile_cast.emit(start, finish, width, tint, style)
	SpellVfx.flight(session.current_map, start, finish, width, tint, style)
