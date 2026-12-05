extends "res://scripts/exploration.gd"

enum Phase { PREPARING, FIGHTING, PAUSED, VICTORY, DEFEAT }

const Rule := preload("res://games/defense/defense_rules.gd")
const Board := preload("res://games/defense/defense_board.gd")
const Dash := preload("res://games/defense/defense_hud.gd")
const PULSE_SECONDS := 2.45
const LOOK_SPEED := 0.0034
const BUILD_REACH := 22.0

class Trap extends RefCounted:
	var kind: String
	var slot: int
	var tier := 1
	var invested := 0
	var cooldown := 0.0
	var model: Node3D

class Enemy extends RefCounted:
	var kind: String
	var spot := 0.0
	var health := 0
	var maximum := 0
	var slowed := 0.0
	var model: Node3D
	var caption: Label3D

var board: Board
var defense_hud: Dash
var traps: Dictionary[int, Trap] = {}
var enemies: Array[Enemy] = []
var phase := Phase.PREPARING
var wave := 1
var gold := Rule.START_GOLD
var energy := 0
var active_relay := 0
var relay_health: Array[int] = []
var selected := 5
var cleared := 0
var defeated_enemies := 0
var pulse_left := 0.0
var tactical_open := false
var pointer_locked := false

var _known: Array[String] = []
var _stock: Array[String] = []
var _shop_open := false
var _window_focused := true
var _held_alt := false
var _total_refresh := 0
var _covered_phase := Phase.PREPARING
var _spawned := 0
var _spawn_left := 0.0
var _map_refresh_left := 0.0
var _note_time := 0.0
var _random := RandomNumberGenerator.new()

func _prepare_session() -> void:
	_random.randomize()

func _create_world() -> Node3D:
	board = Board.new()
	return board

func _attach_initial_world(world: Node3D) -> void:
	await _initial_load_step(37, "正在准备星灯堡地形")
	viewport.add_child(world)
	board.prepare()
	await _initial_load_step(54, "正在布置敌军路线与建造位")
	board.build_route()
	await _initial_load_step(71, "正在安装三道防线")
	board.decorate()

func _spawn_position() -> Vector3:
	return Board.START

func _movement_speed(running: bool) -> float:
	return 7.2 if running else 3.95

func _hud() -> void:
	defense_hud = Dash.new()
	add_child(defense_hud)
	defense_hud.build(world_title, str(character_data.get("name", "守卫")), exit_text, Board.RELAY_LABELS)
	stamina_bar = defense_hud.movement_meter
	defense_hud.draw_requested.connect(_draw_trap)
	defense_hud.upgrade_requested.connect(_upgrade)
	defense_hud.sell_requested.connect(_sell)
	defense_hud.wave_requested.connect(_start_wave)
	defense_hud.view_requested.connect(_toggle_tactical)
	defense_hud.pad_requested.connect(_select_from_map)
	defense_hud.shop_requested.connect(_toggle_shop)
	defense_hud.refresh_requested.connect(_refresh_shop)
	defense_hud.bought.connect(_purchase)
	defense_hud.primary_requested.connect(_modal_action)
	defense_hud.leave_requested.connect(_exit)
	var sight := CenterContainer.new()
	sight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_reticle = Cursor.aim_reticle()
	aim_reticle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aim_reticle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	aim_reticle.custom_minimum_size = Vector2(14, 14)
	sight.add_child(aim_reticle)
	add_child(sight)

func _finish_session_setup() -> void:
	var window := get_window()
	_window_focused = DisplayServer.get_name() == "headless" or window.has_focus()
	window.focus_entered.connect(_set_window_focus.bind(true))
	window.focus_exited.connect(_set_window_focus.bind(false))
	_reset()
	_announce("先建造机关，再开始第一波。", 5.5)

func _input(event: InputEvent) -> void:
	if is_loading() or not is_instance_valid(defense_hud) or not _window_focused:
		return
	if event is InputEventMouseMotion:
		if not event.relative.is_zero_approx() or not event.screen_relative.is_zero_approx():
			if _held_alt != event.alt_pressed:
				_held_alt = event.alt_pressed
				_sync_pointer()
				return
		if pointer_locked:
			_apply_mouse_look(_mouse_look.motion_from_event(event))
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and pointer_locked:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var index := _aimed_pad()
			if index >= 0:
				_select(index)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_ALT or event.keycode == KEY_ALT:
			_held_alt = event.pressed
			_sync_pointer()
			get_viewport().set_input_as_handled()
			return
		if not event.pressed:
			return
		if key == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if tactical_open:
				_toggle_tactical()
			elif _shop_open:
				_toggle_shop()
			elif phase == Phase.PAUSED:
				_modal_action()
			elif phase in [Phase.VICTORY, Phase.DEFEAT]:
				_exit()
			else:
				_pause()
			return
		if phase in [Phase.VICTORY, Phase.DEFEAT]:
			if key in [KEY_R, KEY_ENTER]:
				_modal_action()
				get_viewport().set_input_as_handled()
			return
		if phase == Phase.PAUSED:
			return
		if tactical_open and key != KEY_M:
			return
		match key:
			KEY_E:
				_draw_trap()
			KEY_U:
				_upgrade()
			KEY_Z:
				_toggle_shop()
			KEY_M:
				_toggle_tactical()
			KEY_SPACE:
				_start_wave()
			KEY_F:
				_pulse()
			_:
				return
		get_viewport().set_input_as_handled()

func _capture_on_click(_event: InputEvent) -> void:
	# UI overlays and Alt decide whether the pointer belongs to the world.
	pass

func _loading_visibility_changed() -> void:
	_held_alt = Input.is_physical_key_pressed(KEY_ALT)
	_sync_pointer()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_set_window_focus(false)
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_set_window_focus(true)

func _set_window_focus(focused: bool) -> void:
	_window_focused = focused
	_held_alt = focused and Input.is_physical_key_pressed(KEY_ALT)
	_sync_pointer()

func _sync_pointer() -> void:
	if not is_instance_valid(defense_hud):
		return
	var locked := _window_focused and not _held_alt and not is_loading() and not tactical_open and not _shop_open and _can_build()
	var mode := _pointer_capture_mode() if locked else Input.MOUSE_MODE_VISIBLE
	if pointer_locked != locked or Input.mouse_mode != mode or aim_reticle.visible != locked:
		pointer_locked = locked
		super._set_pointer_capture(locked)
	if not locked:
		defense_hud.aim_hint.hide()

func _apply_mouse_look(motion: Vector2) -> void:
	yaw = wrapf(yaw - motion.x * LOOK_SPEED, -PI, PI)
	pitch = clampf(pitch - motion.y * LOOK_SPEED, -1.46, 1.46)
	camera.rotation = Vector3(pitch, yaw, 0)
	_update_aim_hint()

func _movement_axis() -> Vector2:
	return super._movement_axis() if pointer_locked else Vector2.ZERO

func _aimed_pad() -> int:
	var origin := camera.global_position
	var direction := -camera.global_basis.z
	if direction.y >= -0.015:
		return -1
	var distance_to_pad := (Board.SOCKET_TOP - origin.y) / direction.y
	if distance_to_pad < 0.0 or distance_to_pad > BUILD_REACH:
		return -1
	var hit := origin + direction * distance_to_pad
	var location := Vector2(hit.x, hit.z)
	var nearest := -1
	var radius := 1.46
	for i in Board.PADS.size():
		var gap: float = location.distance_to(Board.PADS[i])
		if gap < radius:
			radius = gap
			nearest = i
	return nearest

func _update_aim_hint() -> void:
	if not pointer_locked:
		return
	var index := _aimed_pad()
	defense_hud.aim_hint.visible = index >= 0
	if index >= 0:
		defense_hud.aim_hint.text = ("已选 %02d 号位" if index == selected else "左键选中 %02d 号位") % (index + 1)

func _toggle_tactical() -> void:
	if not _can_build():
		return
	tactical_open = not tactical_open
	_shop_open = false
	_update_ui()

func _select_from_map(index: int) -> void:
	if tactical_open:
		tactical_open = false
		_select(index)

func _physics_process(delta: float) -> void:
	if is_loading():
		super._physics_process(delta)
		return
	_sync_pointer()
	if phase not in [Phase.PREPARING, Phase.FIGHTING]:
		return
	super._physics_process(delta)
	_update_aim_hint()
	if _note_time > 0.0:
		_note_time = maxf(0.0, _note_time - delta)
		defense_hud.note.visible = _note_time > 0.0
	var pulse_changed := ceili(pulse_left)
	pulse_left = maxf(0.0, pulse_left - delta)
	if phase == Phase.FIGHTING:
		_fight(delta)
	if tactical_open and phase == Phase.FIGHTING:
		_map_refresh_left -= delta
		if _map_refresh_left <= 0.0:
			_track_map_enemies()
	if pulse_changed != ceili(pulse_left):
		_update_ui()

func _track_map_enemies() -> void:
	var positions := PackedVector2Array()
	for enemy in enemies:
		if enemy.health > 0:
			positions.append(Vector2(enemy.model.position.x, enemy.model.position.z))
	defense_hud.tactical_map.track_enemies(positions)
	_map_refresh_left = 0.10

func _select(index: int) -> void:
	selected = index
	board.select(selected)
	_update_ui()

func _can_build() -> bool:
	return phase in [Phase.PREPARING, Phase.FIGHTING]

func _draw_trap() -> void:
	if not _can_build() or traps.has(selected):
		return
	if gold < Rule.DRAW_PRICE:
		_announce("需要 %d 金币才能抽取机关。" % Rule.DRAW_PRICE)
		return
	var tier := 2 if energy >= Rule.ENERGY_LIMIT else 1
	if tier == 2:
		energy = 0
	else:
		energy = mini(Rule.ENERGY_LIMIT, energy + _random.randi_range(3, 6))
	var kind := _roll()
	_place_trap(kind, selected, Rule.DRAW_PRICE, tier)
	_announce("星能强化 · 获得二阶%s" % Rule.TRAPS[kind].title if tier == 2 else "已抽取 %s" % Rule.TRAPS[kind].title)

func _roll() -> String:
	if _known.is_empty():
		_known.assign(Rule.TRAPS.keys())
		for i in range(_known.size() - 1, 0, -1):
			var next := _random.randi_range(0, i)
			var previous := _known[i]
			_known[i] = _known[next]
			_known[next] = previous
	if traps.is_empty() and _known.size() > 1 and _known.back() == "frost":
		var frost: String = _known.pop_back()
		var damage: String = _known.pop_front()
		_known.push_front(frost)
		return damage
	return _known.pop_back()

func _place_trap(kind: String, slot: int, cost: int, tier: int) -> void:
	gold -= cost
	var trap := Trap.new()
	trap.kind = kind
	trap.slot = slot
	trap.tier = tier
	trap.invested = cost
	trap.model = board.make_trap(trap.kind, trap.slot, Rule.TRAPS[trap.kind].color, tier)
	traps[slot] = trap
	_update_ui()

func _upgrade_cost(trap: Trap) -> int:
	return 80 if trap.tier == 1 else 125

func _upgrade() -> void:
	var trap: Trap = traps.get(selected)
	if not _can_build() or not trap or trap.tier >= 3:
		return
	var cost := _upgrade_cost(trap)
	if gold < cost:
		_announce("金币不足，升级需要 %d。" % cost)
		return
	gold -= cost
	trap.invested += cost
	trap.tier += 1
	trap.model.queue_free()
	trap.model = board.make_trap(trap.kind, trap.slot, Rule.TRAPS[trap.kind].color, trap.tier)
	_announce("%s已升至%d阶" % [Rule.TRAPS[trap.kind].title, trap.tier])
	_update_ui()

func _refund(trap: Trap) -> int:
	return roundi(trap.invested * 0.60)

func _sell() -> void:
	var trap: Trap = traps.get(selected)
	if not _can_build() or not trap:
		return
	var refund := _refund(trap)
	gold += refund
	trap.model.queue_free()
	traps.erase(selected)
	_announce("已出售 · 返还%d金币" % refund)
	_update_ui()

func _toggle_shop() -> void:
	if wave < 2 or phase != Phase.PREPARING:
		return
	_shop_open = not _shop_open
	tactical_open = false
	_update_ui()

func _stock_shop() -> void:
	var choices: Array = Rule.TRAPS.keys()
	_stock.clear()
	for i in 3:
		var index := _random.randi_range(0, choices.size() - 1)
		_stock.append(choices.pop_at(index))

func _refresh_price() -> int:
	return 0 if _total_refresh == 0 else 36 + 14 * (_total_refresh - 1)

func _refresh_shop() -> void:
	if not _shop_open or phase != Phase.PREPARING or gold < _refresh_price():
		return
	gold -= _refresh_price()
	_total_refresh += 1
	_stock_shop()
	_update_ui()

func _purchase(index: int) -> void:
	if not _shop_open or phase != Phase.PREPARING or traps.has(selected) or index < 0 or index >= _stock.size():
		return
	var kind := _stock[index]
	if kind.is_empty() or gold < int(Rule.TRAPS[kind].cost):
		return
	_stock[index] = ""
	_place_trap(kind, selected, Rule.TRAPS[kind].cost, 1)
	_announce("已购买 %s" % Rule.TRAPS[kind].title)

func _start_wave() -> void:
	if phase != Phase.PREPARING:
		return
	_shop_open = false
	tactical_open = false
	_spawned = 0
	_spawn_left = 0.26
	phase = Phase.FIGHTING
	_announce("第%d波来袭" % wave)
	_update_ui()

func _fight(delta: float) -> void:
	var order: Array = Rule.WAVES[wave - 1]
	_spawn_left -= delta
	if _spawned < order.size() and _spawn_left <= 0.0:
		_spawn_enemy(order[_spawned])
		_spawned += 1
		_spawn_left = maxf(0.52, 1.02 - 0.09 * wave)
	for trap in traps.values():
		trap.cooldown = maxf(0.0, trap.cooldown - delta)
		if trap.cooldown == 0.0:
			_fire(trap)
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if enemy.health <= 0:
			enemy.model.queue_free()
			enemies.remove_at(i)
			continue
		enemy.slowed = maxf(0.0, enemy.slowed - delta)
		var stride: float = Rule.ENEMIES[enemy.kind].speed * (0.53 if enemy.slowed > 0.0 else 1.0)
		enemy.spot += stride * delta
		var direction := (board.sample(enemy.spot + 0.51) - board.sample(enemy.spot - 0.21)).normalized()
		enemy.model.position = board.sample(enemy.spot) + Vector3.UP * (0.08 + sin(enemy.spot * 3.21) * 0.062)
		if direction.length_squared() > 0.01:
			enemy.model.rotation.y = lerp_angle(enemy.model.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 14.0))
		if enemy.spot >= board.relay_distances[active_relay]:
			enemies.remove_at(i)
			_breach(enemy)
			if phase == Phase.DEFEAT:
				return
	if _spawned == order.size() and enemies.is_empty():
		_finish_wave()

func _spawn_enemy(kind: String) -> void:
	var spec: Dictionary = Rule.ENEMIES[kind]
	var enemy := Enemy.new()
	enemy.kind = kind
	enemy.maximum = roundi(float(spec.hp) * (1.0 + 0.105 * (wave - 1)))
	enemy.health = enemy.maximum
	enemy.model = board.make_enemy(spec.color, spec.scale)
	enemy.model.position = board.sample(0.0)
	enemy.caption = board.title_3d("", Vector3.UP * 1.46, Color("#fff3d3"), 33 if kind == "boss" else 25, enemy.model)
	_update_enemy(enemy)
	enemies.append(enemy)

func _fire(trap: Trap) -> void:
	var spec: Dictionary = Rule.TRAPS[trap.kind]
	var center := trap.model.position
	var options := _targets(center, float(spec.reach) + (trap.tier - 1) * 0.68)
	if options.is_empty():
		return
	var first := options[0]
	var shot := first.model.position + Vector3.UP * 0.67
	var muzzle := center + Vector3.UP * 0.90
	var path := (shot - muzzle) * Vector3(1, 0, 1)
	trap.model.rotation.y = atan2(-path.x, -path.z)
	trap.cooldown = float(spec.delay) * pow(0.90, trap.tier - 1)
	var power := float(spec.damage) * (1.0 + 0.56 * (trap.tier - 1))
	var tint: Color = spec.color
	board.trace(muzzle, shot, tint)
	match trap.kind:
		"frost":
			for target in options:
				target.slowed = 1.25 + 0.20 * trap.tier
				_damage(target, power, false)
			board.burst(shot, tint, 0.95)
		"blast":
			for target in _targets(shot, 2.75):
				_damage(target, power, false)
			board.burst(shot, tint, 1.46)
		"arc":
			var previous := shot
			for i in mini(3, options.size()):
				var target := options[i]
				var point := target.model.position + Vector3.UP * 0.60
				if i > 0:
					board.trace(previous, point, tint)
				_damage(target, power * pow(0.76, i), true)
				previous = point
		_:
			_damage(first, power, false)

func _targets(point: Vector3, reach: float) -> Array[Enemy]:
	var found: Array[Enemy] = []
	for enemy in enemies:
		var difference := enemy.model.position - point
		if enemy.health > 0 and Vector2(difference.x, difference.z).length_squared() <= reach * reach:
			found.append(enemy)
	found.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.spot > b.spot)
	return found

func _damage(enemy: Enemy, power: float, pierce: bool) -> void:
	if enemy.health <= 0:
		return
	var armor: float = 1.0 if pierce else Rule.ENEMIES[enemy.kind].armor
	enemy.health = maxi(0, enemy.health - roundi(power * armor))
	if enemy.health == 0:
		gold += int(Rule.ENEMIES[enemy.kind].reward)
		defeated_enemies += 1
		enemy.model.hide()
		_update_ui()
	else:
		_update_enemy(enemy)

func _update_enemy(enemy: Enemy) -> void:
	enemy.caption.text = "%s  %d / %d" % [Rule.ENEMIES[enemy.kind].title, enemy.health, enemy.maximum] if enemy.kind == "boss" \
		else "▰".repeat(maxi(1, ceili(4.0 * enemy.health / enemy.maximum)))

func _pulse() -> void:
	if phase != Phase.FIGHTING or pulse_left > 0.0:
		return
	var closest: Enemy
	var distance_to := 11.5
	for enemy in enemies:
		var range_to := player.position.distance_to(enemy.model.position)
		if enemy.health > 0 and range_to < distance_to:
			distance_to = range_to
			closest = enemy
	if not closest:
		_announce("靠近敌人后再释放支援脉冲。")
		return
	pulse_left = PULSE_SECONDS
	var impact := closest.model.position + Vector3.UP * 0.70
	var aim := impact - player.position
	character.rotation.y = atan2(aim.x, aim.z)
	character.play_combat_pose("cast")
	board.trace(player.position + Vector3.UP * 1.14, impact, Color("#8cffe0"))
	board.burst(impact, Color("#9bfff0"), 1.52)
	for target in _targets(impact, 3.10):
		_damage(target, 40.0, true)
	_update_ui()

func _breach(enemy: Enemy) -> void:
	var stage := active_relay
	var point := board.sample(board.relay_distances[stage])
	var damage: int = Rule.ENEMIES[enemy.kind].breach
	relay_health[stage] = maxi(0, relay_health[stage] - damage)
	board.burst(point + Vector3.UP * 0.70, Color("#ff9b85"), 1.27)
	enemy.model.queue_free()
	if relay_health[stage] == 0:
		active_relay += 1
		if active_relay == relay_health.size():
			_finish(false)
		else:
			_announce("%s失守，%s接替" % [Board.RELAY_LABELS[stage], Board.RELAY_LABELS[active_relay]])
	else:
		_announce("%s受到%d点伤害" % [Board.RELAY_LABELS[stage], damage])
	board.show_relays(active_relay, relay_health)
	_update_ui()

func _finish_wave() -> void:
	cleared += 1
	cosmetic_earned.emit("berry_beanie")
	if wave == Rule.WAVES.size():
		_finish(true)
		return
	var bonus := 103 + wave * 27
	gold += bonus
	wave += 1
	phase = Phase.PREPARING
	_total_refresh = 0
	_stock_shop()
	_announce("本波清除 · 奖励%d金币" % bonus, 4.1)
	_update_ui()

func _finish(won: bool) -> void:
	phase = Phase.VICTORY if won else Phase.DEFEAT
	if won:
		cosmetic_earned.emit("violet_pack")
	_shop_open = false
	tactical_open = false
	defense_hud.show_modal("星灯堡守住了" if won else "星灯堡失守",
		"守住 %d / %d 波 · 拦截 %d 个敌人\n剩余防线耐久 %d" % [cleared, Rule.WAVES.size(), defeated_enemies, _total_health()], "再守一局")
	_update_ui()

func _total_health() -> int:
	var total := 0
	for hitpoints in relay_health:
		total += hitpoints
	return total

func _pause() -> void:
	_covered_phase = phase
	phase = Phase.PAUSED
	defense_hud.show_modal("防守暂停", "第 %d 波 · 剩余防线耐久 %d" % [wave, _total_health()], "继续防守")
	_update_ui()

func _modal_action() -> void:
	if phase == Phase.PAUSED:
		phase = _covered_phase
		defense_hud.hide_modal()
		_update_ui()
	elif phase in [Phase.VICTORY, Phase.DEFEAT]:
		_reset()

func _reset() -> void:
	for enemy in enemies:
		enemy.model.queue_free()
	enemies.clear()
	for trap in traps.values():
		trap.model.queue_free()
	traps.clear()
	phase = Phase.PREPARING
	wave = 1
	cleared = 0
	defeated_enemies = 0
	gold = Rule.START_GOLD
	energy = 0
	active_relay = 0
	relay_health.assign([Rule.RELAY_HEALTH, Rule.RELAY_HEALTH, Rule.RELAY_HEALTH])
	selected = 5
	_spawned = 0
	_spawn_left = 0.0
	_note_time = 0.0
	pulse_left = 0.0
	_known.clear()
	_stock.clear()
	_shop_open = false
	_total_refresh = 0
	tactical_open = false
	player.position = Board.START
	player.velocity = Vector3.ZERO
	var forward: Vector2 = Board.PADS[selected] - Vector2(Board.START.x, Board.START.z)
	yaw = atan2(-forward.x, -forward.y)
	pitch = -0.15
	_update_camera(1.0)
	character.clear_combat_pose()
	board.select(selected)
	board.show_relays(active_relay, relay_health)
	defense_hud.note.hide()
	defense_hud.hide_modal()
	_update_ui()

func _announce(caption: String, duration := 2.4) -> void:
	defense_hud.note.text = caption
	defense_hud.note.show()
	_note_time = duration

func _update_ui() -> void:
	var situation := "布置机关，待命"
	match phase:
		Phase.FIGHTING:
			situation = "防守中 · 脉冲%s" % ("%d秒" % ceili(pulse_left) if pulse_left > 0.0 else "就绪")
		Phase.PAUSED:
			situation = "已暂停"
		Phase.VICTORY, Phase.DEFEAT:
			situation = "防守结束"
	defense_hud.update_top(wave, Rule.WAVES.size(), situation, gold, energy, Rule.ENERGY_LIMIT,
		active_relay, relay_health, Rule.RELAY_HEALTH, Board.RELAY_LABELS)
	var trap: Trap = traps.get(selected)
	if trap:
		var note: String = Rule.TRAPS[trap.kind].note
		defense_hud.occupied_pad(selected, Rule.TRAPS[trap.kind].title, note, trap.tier, _upgrade_cost(trap),
			_refund(trap), trap.tier < 3 and gold >= _upgrade_cost(trap) and _can_build())
	else:
		defense_hud.empty_pad(selected, _can_build() and gold >= Rule.DRAW_PRICE, Rule.DRAW_PRICE,
			energy >= Rule.ENERGY_LIMIT)
	defense_hud.next_button.text = "空格  开始第 %d 波" % wave if phase == Phase.PREPARING else ("防守进行中" if phase == Phase.FIGHTING else "本局已暂停")
	defense_hud.next_button.disabled = phase != Phase.PREPARING
	defense_hud.shop_button.disabled = wave < 2 or phase != Phase.PREPARING
	defense_hud.shop_button.tooltip_text = "守住第一波后开放" if wave < 2 else "先选择空闲地块，再购买机关"
	defense_hud.shop_panel.visible = _shop_open and phase == Phase.PREPARING
	defense_hud.readouts.visible = not tactical_open
	defense_hud.map_modal.visible = tactical_open
	if tactical_open:
		defense_hud.tactical_map.show_board(selected, traps, player.position, yaw, active_relay)
		_track_map_enemies()
	_sync_pointer()
	if defense_hud.shop_panel.visible:
		for i in _stock.size():
			var kind := _stock[i]
			defense_hud.offers[i].text = "已售出" if kind.is_empty() else "%s · %d" % [Rule.TRAPS[kind].title, Rule.TRAPS[kind].cost]
			defense_hud.offers[i].disabled = kind.is_empty() or traps.has(selected) or gold < int(Rule.TRAPS[kind].cost)
		var cost := _refresh_price()
		defense_hud.refresh_button.text = "本波免费刷新" if cost == 0 else "刷新 · %d 金币" % cost
		defense_hud.refresh_button.disabled = cost > gold
